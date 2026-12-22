import 'package:drift/drift.dart';

import '../model/enums.dart';
import '../model/formation.dart';
import '../sync/sync_record_kind.dart';

// Design: docs/design/storage.md. `dance_figures` is a derived, rebuildable
// index over `dances.figures_json` (the authoritative store); `dance_fts` is
// a second derived index, created as a raw FTS5 virtual table (see
// database.dart) rather than a typed drift table: it keys rows by an
// UNINDEXED `dance_id` column rather than a contentless `content=''` rowid,
// and it is only ever written by the repository layer that also owns
// `dance_figures` — a typed table adds no safety there.
//
// ---------------------------------------------------------------------------
// The sync timestamp triple (`updated_at`, `deleted_at`, `existence_at`)
// ---------------------------------------------------------------------------
//
// Every *syncable kind* — dances, programs, choreographers, tags, published
// sources, custom field defs, venues, and settings keys — carries all three,
// as of schema v25 (issue #898). They answer three different questions and
// deliberately are not collapsed into fewer columns:
//
//   * `updated_at`   — which copy's **content** is newer. The merge
//                      discriminator. Advanced by any write that changes what
//                      the record would serialise.
//   * `deleted_at`   — **retention**: NULL means live, non-NULL is a
//                      tombstone and starts the purge / "Recently deleted"
//                      countdown.
//   * `existence_at` — which **existence transition** (live -> deleted, or
//                      deleted -> live) happened later. Stamped *causally*,
//                      as `max(localNow, currentExistenceAt + 1 tick)`, rather
//                      than from a bare clock, so a transition is always
//                      strictly later than the one it supersedes even when the
//                      local clock is behind or has not advanced.
//
// `existence_at` is separate from `updated_at` because an ordinary content
// edit must NOT read as an existence transition, and separate from
// `deleted_at` because a *revival* has no `deleted_at` to order by — the
// column is NULL precisely when the record is live. Merging any pair of them
// re-creates a defect the third exists to prevent; see `docs/design/sync.md`
// before attempting to simplify.
//
// **Nullability.** All three are nullable on the tables that gained them in
// v25. That is a SQLite constraint, not a semantic one: `ALTER TABLE ... ADD
// COLUMN` refuses a NOT NULL column unless it carries a *constant* default,
// and there is no constant that is a truthful timestamp. The alternative — a
// full 12-step table rebuild per table — was judged disproportionate for a
// migration whose whole design goal is a reviewable blast radius. The v25
// migration backfills every pre-existing row and the repository layer stamps
// every write, so a NULL only appears if a row is written by something that
// bypasses the repositories.
//
// Nothing reads `existence_at` for a merge decision yet; there is no sync
// client. Its only writers are the causal stamping helper and the `restore()`
// paths.

/// Dance transcriptions. `figures_json` is authoritative; `dance_figures`
/// (below) is rebuilt from it on every write.
@DataClassName('DanceRow')
class Dances extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get form =>
      text().map(const EnumNameConverter(DanceForm.values))();
  TextColumn get formationShape =>
      text().map(const EnumNameConverter(FormationShape.values))();
  TextColumn get formationDetail => text().nullable()();

  /// ECD's proper/improper checkbox, `Formation.improper` (ADR-006 §12, F2).
  /// Added in schema v42; existing rows read `false`, proper.
  BoolColumn get formationImproper =>
      boolean().withDefault(const Constant(false))();

  /// What an English formation states beyond its shape, `Formation.ecdFields`,
  /// as JSON (ADR-009); NULL when the shape says it all, and always NULL for a
  /// form other than ECD. A value this build cannot read is taken as NULL.
  /// Added in schema v44.
  TextColumn get formationFields => text().nullable()();
  TextColumn get progression =>
      text().map(const EnumNameConverter(Progression.values))();

  /// Persisted [PhraseStructure.raw] (`''` = the standard 4x16 structure).
  TextColumn get phraseStructure => text().withDefault(const Constant(''))();

  /// `figures_json` — see `serialization/figure_codec.dart`.
  TextColumn get figuresJson => text().withDefault(const Constant('[]'))();
  TextColumn get hook => text().withDefault(const Constant(''))();
  TextColumn get callingNotes => text().withDefault(const Constant(''))();

  /// Free-form step-by-step walkthrough of the dance; dialect-aware free text,
  /// distinct from the short [callingNotes]. Defaults to `''`. Added in schema
  /// v15 (issue #370). Dance-scalar content (not figure text), so it does NOT
  /// feed the derived `dance_figures`/`dance_fts` indexes.
  TextColumn get walkthrough => text().withDefault(const Constant(''))();

  /// The tune's written meter, `Dance.meter`, as free text; `''` when not
  /// given. Added in schema v42 (ADR-006 §12, F3).
  TextColumn get meter => text().withDefault(const Constant(''))();

  /// The tune's key, `Dance.musicalKey`, as free text; `''` when not given.
  /// Added in schema v42 (ADR-006 §12, F3). Not named `key`, which SQL
  /// reserves.
  TextColumn get musicalKey => text().withDefault(const Constant(''))();

  /// The dance's other titles, `Dance.alternateTitles`, one per line in the
  /// order entered; `''` when it has none. One line per title is safe because
  /// a title never holds a line break (`normalizeAlternateTitles`), and it
  /// keeps the value plain text that cannot fail to decode. Added in schema
  /// v42 while v42 was unreleased.
  TextColumn get alternateTitles => text().withDefault(const Constant(''))();

  /// Where the tune is printed in the Barnes books, `Dance.barnesReference`,
  /// as free text ("BIII p. 92", "NiB"); `''` when not given. Added in schema
  /// v42 while v42 was unreleased.
  TextColumn get barnesReference => text().withDefault(const Constant(''))();

  /// The dance's tempo, `Dance.tempo`, in whole beats per minute; NULL when
  /// not stated, and always NULL for a form other than ECD. The 30..300 range
  /// is held at the `Dance` boundary, as [rating]'s is. Added in schema v43
  /// (#2969).
  IntColumn get tempo => integer().nullable()();

  /// The beats (steps) a bar of the dance is counted in as its source states
  /// it, `Dance.beatsPerBar`; NULL when not stated, and always NULL for a
  /// form other than ECD. The 1..12 range is held at the `Dance` boundary, as
  /// [tempo]'s is. Added in schema v43 while v43 was unreleased (#2970).
  IntColumn get beatsPerBar => integer().nullable()();

  /// What a square dance record holds, `Dance.squareKind`, as its wire name
  /// (`main`, `break`, `patter`); `main` by default. Kept for every form
  /// (ADR-007 §8.1). Plain text rather than an enum converter, so a value
  /// this build does not know reads as the default instead of failing. Added
  /// in schema v42 while v42 was unreleased, as are the square columns below.
  TextColumn get squareKind => text().withDefault(const Constant('main'))();

  /// How a square's main part is repeated, `Dance.repeatOrder`, as its wire
  /// name (`HHSS`, `HSHS`, `allFour`, `other`); `unstated` by default.
  TextColumn get repeatOrder =>
      text().withDefault(const Constant('unstated'))();

  /// What `other` means for [repeatOrder], `Dance.repeatOrderText`; `''`
  /// unless the order is `other`.
  TextColumn get repeatOrderText => text().withDefault(const Constant(''))();

  /// Who the new partner is each time through a square, `Dance.newPartner`,
  /// as its wire name; `unstated` by default.
  TextColumn get newPartner => text().withDefault(const Constant('unstated'))();

  /// What `other` means for [newPartner], `Dance.newPartnerText`; `''` unless
  /// the new partner is `other`.
  TextColumn get newPartnerText => text().withDefault(const Constant(''))();

  /// Whether a square's main part is a singing call, `Dance.singing`.
  BoolColumn get singing => boolean().withDefault(const Constant(false))();

  /// Whether a square is free-form patter, `Dance.freeForm`; NULL follows its
  /// kind.
  BoolColumn get freeForm => boolean().nullable()();
  TextColumn get status =>
      text().map(const EnumNameConverter(DanceStatus.values))();

  /// Selected [DifficultyLevels] row, nullable when unspecified. Added in
  /// schema v34; the migration maps v4's enum-name `level` column to stable
  /// vocabulary IDs.
  TextColumn get levelId =>
      text().nullable().references(DifficultyLevels, #id)();

  /// Marks a dance that spans the difficulty scale; kept separate from
  /// [levelId]. Added in schema v4 (CC `Mixed Level`).
  BoolColumn get mixedLevel => boolean().withDefault(const Constant(false))();

  /// Whether the dance is a **mixer** (dancers change partners each time
  /// through). A boolean flag orthogonal to [formationShape], not a
  /// [FormationShape] value — see `Dance.mixer` for the measured corpus
  /// asymmetry that rules out folding it into the formation enum. Added in
  /// schema v24 (issue #732).
  BoolColumn get mixer => boolean().withDefault(const Constant(false))();

  /// Curatorial star rating on the closed `1..5` scale; nullable (`null` =
  /// unrated). A first-class dance-scalar column (the `1..5` range is validated
  /// at the [Dance] boundary), not an enum or custom field. Added in schema v6
  /// (CC-parity `Rating`).
  IntColumn get rating => integer().nullable()();

  /// JSON array of tune name strings.
  TextColumn get tunesJson => text().withDefault(const Constant('[]'))();

  /// Author composition date at partial precision, persisted as the canonical
  /// [PartialDate] string (`YYYY` / `YYYY-MM` / `YYYY-MM-DD`); nullable.
  /// Added in schema v5. Distinct from the record stamp [createdAt].
  TextColumn get composedOn => text().nullable()();

  /// Interpretation date at partial precision (`Dance.interpretedOn`), the
  /// canonical [PartialDate] string like [composedOn]; nullable. Added in
  /// schema v42 (ADR-006 §9.2): ECD dances are often reconstructed from their
  /// original publication by a later interpreter.
  TextColumn get interpretedOn => text().nullable()();

  /// Author revision date at partial precision, persisted as the canonical
  /// [PartialDate] string; nullable. Added in schema v5. Distinct from the
  /// record stamp [updatedAt].
  TextColumn get revisedOn => text().nullable()();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  /// Existence-transition stamp; see the sync-triple note at the top of this
  /// file. Added in schema v25 (issue #898); `dances` already carried the
  /// other two.
  DateTimeColumn get existenceAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// User-configurable vocabulary for dance difficulty. The three shipped entries
/// use fixed IDs; custom entries receive UUIDv4 IDs from the repository.
@DataClassName('DifficultyLevelRow')
class DifficultyLevels extends Table {
  TextColumn get id => text()();
  TextColumn get label => text().unique()();
  IntColumn get position => integer()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get existenceAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Dance authors (choreographers). "Traditional"/"Unknown" are real rows.
@DataClassName('ChoreographerRow')
class Choreographers extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().unique()();
  TextColumn get website => text().nullable()();
  TextColumn get notes => text().nullable()();

  /// Private contact email; nullable freeform. Added in schema v7 (CC-parity
  /// author contact). Never emitted in shareable exports (see [Choreographer]).
  TextColumn get email => text().nullable()();

  /// Private freeform locality; nullable. Added in schema v7.
  TextColumn get location => text().nullable()();

  /// Whether the author is deceased; defaults to false. Added in schema v7.
  BoolColumn get deceased => boolean().withDefault(const Constant(false))();

  /// Sync timestamp triple; see the note at the top of this file. Added in
  /// schema v25 (issue #898), which also converted
  /// `ChoreographerRepository.delete` from a hard delete to a tombstone.
  DateTimeColumn get updatedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get existenceAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Ordered dance <-> choreographer join. `position` gives an unambiguous
/// authorship order (never inferred from row order).
@DataClassName('DanceAuthorRow')
class DanceAuthors extends Table {
  TextColumn get danceId =>
      text().references(Dances, #id, onDelete: KeyAction.cascade)();
  TextColumn get choreographerId =>
      text().references(Choreographers, #id, onDelete: KeyAction.cascade)();
  IntColumn get position => integer()();

  @override
  Set<Column> get primaryKey => {danceId, choreographerId};

  @override
  List<Set<Column>> get uniqueKeys => [
    {danceId, position},
  ];
}

/// Ordered dance <-> choreographer join for the people who *interpreted* a
/// dance (`Dance.interpreterIds`), shaped exactly like [DanceAuthors]: the
/// same people list, `position` giving the credit order. Added in schema v42
/// (ADR-006 §9.2).
@DataClassName('DanceInterpreterRow')
class DanceInterpreters extends Table {
  TextColumn get danceId =>
      text().references(Dances, #id, onDelete: KeyAction.cascade)();
  TextColumn get choreographerId =>
      text().references(Choreographers, #id, onDelete: KeyAction.cascade)();
  IntColumn get position => integer()();

  @override
  Set<Column> get primaryKey => {danceId, choreographerId};

  @override
  List<Set<Column>> get uniqueKeys => [
    {danceId, position},
  ];
}

/// Derived, one row per figure, rebuilt from `dances.figures_json` on every
/// dance write, and, for the dances using one of the user's own figures
/// (#1023), from that figure's live definition in `user_glossary_entries`
/// whenever it is written. Enables indexed structural search without a full
/// scan (ContraDB's unqueryable-JSON-blob pitfall).
@DataClassName('DanceFigureRow')
class DanceFigures extends Table {
  TextColumn get danceId =>
      text().references(Dances, #id, onDelete: KeyAction.cascade)();
  IntColumn get idx => integer()();

  /// Correlation group: all rows flattened from one **top-level** figure share
  /// this value, and it is monotonic across a dance's top-level figures — except
  /// that each child of a top-level `sequence` container, being danced in
  /// order, takes a group of its own. Unlike
  /// [idx] (unique per row, as the `{danceId, idx}` PK requires), [groupIdx] is
  /// deliberately **not** unique — the concurrent sides of a `meanwhile`
  /// container (flattened per side, #590) all carry the container's single
  /// [groupIdx]. The `Then` sequence operator pairs a row with the rows of the
  /// next group after its own (wrapping from the last), so two concurrent
  /// sides, sharing a group, are never treated as one-after-the-other (#748). Added in schema v22; existing
  /// rows default to 0 and are repopulated by the derived-index rebuild.
  IntColumn get groupIdx => integer().withDefault(const Constant(0))();
  TextColumn get move => text()();
  IntColumn get beats => integer().withDefault(const Constant(0))();
  BoolColumn get progression => boolean().withDefault(const Constant(false))();

  /// Figure `params` as JSON (queried via SQLite JSON1, `params_json ->> ...`).
  /// A use of a figure of your own (#1023) keeps its reference here only
  /// while it renders live from its figure.
  TextColumn get paramsJson => text().withDefault(const Constant('{}'))();

  /// Rendered canonical text (dialect-free); feeds `dance_fts.figures_text`.
  TextColumn get canonicalText => text().withDefault(const Constant(''))();

  /// Derived phrase label (`A1`, `B2`, …) of the phrase in which this figure
  /// *starts* ([SectionedFigure.label]); nullable to stay forward-compatible
  /// with structureless forms. Added in schema v2 for section-aware search.
  TextColumn get section => text().nullable()();

  @override
  Set<Column> get primaryKey => {danceId, idx};
}

/// Programs (event set lists).
@DataClassName('ProgramRow')
class Programs extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  DateTimeColumn get eventDate => dateTime().nullable()();
  TextColumn get venue => text().nullable()();

  /// Optional reference to a first-class [Venues] row (`venues.id`), added in
  /// schema v14. A deliberately un-constrained soft reference (no drift
  /// `.references()`/FK): the free-text [venue] label and this entity link
  /// coexist non-destructively. Referential integrity is enforced at the app
  /// layer instead of by a DB constraint — `ProgramRepository`'s live-venue
  /// guard rejects an *interactive* `create`/`update` whose non-null `venueId`
  /// newly names a venue that does not exist (checked inside the write
  /// transaction; a save that leaves an already-dangling `venueId` unchanged is
  /// tolerated), and `VenueRepository.delete`'s guard atomically refuses to
  /// remove a venue any *live* program still references.
  ///
  /// That live-only guard is exactly why this column can end up dangling by
  /// the ordinary path: soft-delete a program, then delete the venue it named
  /// — the tombstoned program keeps its `venueId`, and nothing stops the venue
  /// from going. Device Sync's inbound write paths
  /// (`ProgramRepository.writeFromSync` and its two-phase siblings) can also
  /// persist a dangling `venueId`, but by design rather than by gap: they skip
  /// the guard entirely and write a peer's body verbatim, because nulling a
  /// dangling reference there would change the peer's serialised content
  /// without advancing its `updatedAt` (sync-spec.md §6.5, §6.7). The archive
  /// restorer's import paths are not a third dangling-producing path — they
  /// resolve-or-null a dangling `venueId` before persisting, so a restored
  /// program never carries one.
  TextColumn get venueId => text().nullable()();
  TextColumn get band => text().nullable()();
  TextColumn get caller => text().nullable()();
  TextColumn get dancerLevel => text().nullable()();
  TextColumn get notes => text().withDefault(const Constant(''))();
  TextColumn get status =>
      text().map(const EnumNameConverter(ProgramStatus.values))();
  BoolColumn get hideAlternates =>
      boolean().withDefault(const Constant(false))();

  /// Name of the dialect Perform uses for this program (schema v37). `null`
  /// (the default, and every program before v37) means Perform follows the
  /// application dialect. A soft reference by **name** — dialects are
  /// identified only by name (`Dialect.resolveByName`) — and deliberately not
  /// validated at write time: a name that no longer resolves (the dialect was
  /// deleted, or has not synced to this device yet) falls back to the
  /// application dialect when Perform resolves it, so a dialect delete never
  /// writes to programs. A dialect rename is carried to the programs that name
  /// it by `ProgramRepository.renameDialect`.
  TextColumn get dialectName => text().nullable()();

  /// What the caller is paid for this program, in the currency's minor units
  /// (schema v38). `null` (every program before v38) means no pay is recorded.
  /// Set together with [payCurrency] or not at all; never negative.
  IntColumn get payMinorUnits => integer().nullable()();

  /// ISO 4217 code for [payMinorUnits] (three uppercase letters); `null`
  /// exactly when [payMinorUnits] is.
  TextColumn get payCurrency => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  /// Existence-transition stamp; see the sync-triple note at the top of this
  /// file. Added in schema v25 (issue #898); `programs` already carried the
  /// other two.
  DateTimeColumn get existenceAt => dateTime().nullable()();

  /// When the caller archived the program (schema v42); `null` (every program
  /// before v42) means it is not archived. Hides the program from the Programs
  /// list and the Add to program sheet, nothing more: calling history still
  /// counts it. Declared last because `ALTER TABLE ADD COLUMN` appends it there
  /// on a migrated database, so a fresh one gets the same column order.
  DateTimeColumn get archivedAt => dateTime().nullable()();

  /// The calendar event the program was imported from (#2352, schema v42): a
  /// SHA-256 hex digest of the event's `UID` and recurrence id, never the
  /// `UID`. `null` for every program not imported from a calendar. Declared
  /// last for the same column-order reason as [archivedAt].
  TextColumn get calendarEventKey => text().nullable()();

  /// When the dance starts, as minutes after midnight (`0`–`1439`), a
  /// wall-clock time at the hall with no time zone (schema v42, #2350).
  /// `null` (every program before v42) means not recorded. Like the three
  /// times after it, declared after [calendarEventKey] so a migrated database and a
  /// fresh one get the same column order.
  IntColumn get startMinute => integer().nullable()();

  /// When the dance ends, as minutes after midnight; earlier than
  /// [startMinute] means the next day.
  IntColumn get endMinute => integer().nullable()();

  /// When the beginner lesson starts, as minutes after midnight.
  IntColumn get lessonMinute => integer().nullable()();

  /// When the caller needs to be at the hall, as minutes after midnight.
  IntColumn get arrivalMinute => integer().nullable()();

  /// What the calendar import last wrote from the event (#2354, schema v42):
  /// a per-field hash of its title, date, venue label (the stored venue),
  /// and start and end times.
  TextColumn get calendarEventFingerprint => text().nullable()();

  /// The `updated_at` the calendar import last wrote (#2354, schema v42).
  DateTimeColumn get calendarWrittenAt => dateTime().nullable()();

  /// Why the calendar flags the program (#2354, schema v42): `cancelled`,
  /// `missing`, or NULL. Free text, read leniently.
  TextColumn get calendarFlag => text().nullable()();

  /// The event rules applied to this program (#2340, schema v42), as a JSON
  /// array of `event_rules.id` strings in the order the caller added them;
  /// `'[]'` (every program before v42) means none. A soft reference: an id
  /// whose rule was deleted is kept and ignored, so a rule's Undo applies it
  /// again. No rule is ever added automatically: creating, duplicating or
  /// importing a program leaves it empty. Declared last for the same
  /// column-order reason as [archivedAt].
  TextColumn get eventRuleIds =>
      text().named('event_rule_ids').withDefault(const Constant('[]'))();

  /// Which calendar the program was imported from (pre-release audit finding
  /// E1-01, schema v42): a salted digest of the calendar's address, never the
  /// address. A calendar import compares the program only with a calendar
  /// whose address matches it. `null` for every program not imported from a
  /// calendar, or imported before it was recorded: such a program is never
  /// labelled cancelled or missing. Declared last for the same column-order
  /// reason as [archivedAt].
  TextColumn get calendarFeedDigest => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// One slot in a program. `danceId` is nullable and `SET NULL` on delete —
/// soft-deleted dances are never hard-deleted in normal operation, but a
/// hard purge must not leave a dangling FK; the slot's `text` (if any)
/// survives as a tombstone caption.
@DataClassName('ProgramSlotRow')
class ProgramSlots extends Table {
  TextColumn get id => text()();
  TextColumn get programId =>
      text().references(Programs, #id, onDelete: KeyAction.cascade)();
  IntColumn get position => integer()();
  TextColumn get danceId =>
      text().nullable().references(Dances, #id, onDelete: KeyAction.setNull)();
  TextColumn get text_ => text().nullable().named('text')();
  BoolColumn get isPurgedDance => boolean().nullable()();
  BoolColumn get isAlt => boolean().withDefault(const Constant(false))();
  TextColumn get guestCaller => text().nullable()();
  IntColumn get walkthroughMinutes => integer().nullable()();
  IntColumn get danceMinutes => integer().nullable()();
  DateTimeColumn get performedAt => dateTime().nullable()();

  /// The saved search (#2325) an unfilled placeholder slot is to be filled
  /// from (#2338, schema v42): the id of a `saved_search:<id>` settings value.
  /// A soft reference, not a foreign key, since saved searches live in
  /// settings; the search may be gone, and **Fill** then says so. `NULL` on
  /// every other slot, and on every slot before v42. It joined v42 while v42
  /// was unreleased.
  TextColumn get placeholderSearchId => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Definitions of user-created custom fields.
@DataClassName('CustomFieldDefRow')
class CustomFieldDefs extends Table {
  TextColumn get id => text()();
  TextColumn get key => text().unique()();
  TextColumn get label => text()();
  TextColumn get type =>
      text().map(const EnumNameConverter(CustomFieldType.values))();

  /// JSON array of choice strings; only meaningful for `choice` fields.
  TextColumn get choicesJson => text().nullable()();
  BoolColumn get showInList => boolean().withDefault(const Constant(false))();
  BoolColumn get searchable => boolean().withDefault(const Constant(true))();

  /// Whether this field's values may travel in a shared archive (file export,
  /// share sheet, future sync). Defaults to `true` — all new fields are
  /// shareable unless the user opts out. Set to `false` to exclude the field
  /// definition and every value for it from archive serialisation. Added in
  /// schema v23 (issue #780).
  BoolColumn get shareable => boolean().withDefault(const Constant(true))();

  /// Sync timestamp triple; see the note at the top of this file. Added in
  /// schema v25 (issue #898), which also converted
  /// `CustomFieldDefRepository.delete` from a hard delete to a tombstone.
  DateTimeColumn get updatedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get existenceAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Custom field values attached to a dance. Booleans are stored as 0/1 in
/// `valueNum` (see [CustomFieldValue.matchesType] for the source-of-truth
/// typing, enforced by the repository layer before a row is written).
@DataClassName('CustomFieldValueRow')
class CustomFieldValues extends Table {
  TextColumn get danceId =>
      text().references(Dances, #id, onDelete: KeyAction.cascade)();
  TextColumn get fieldId =>
      text().references(CustomFieldDefs, #id, onDelete: KeyAction.cascade)();
  TextColumn get valueText => text().nullable()();
  RealColumn get valueNum => real().nullable()();

  @override
  Set<Column> get primaryKey => {danceId, fieldId};
}

/// Flat user tags.
@DataClassName('TagRow')
class Tags extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().unique()();
  IntColumn get color => integer().nullable()();

  /// Sync timestamp triple; see the note at the top of this file. Added in
  /// schema v25 (issue #898), which also converted `TagRepository.delete` from
  /// a hard delete to a tombstone. Its *tombstoning* path is the one converted
  /// kind's delete with **no** referential guard, so this is the one whose
  /// `dance_tags` rows outlive the delete by ordinary use — every read that
  /// joins through `tags` filters on `deleted_at IS NULL` for that reason. Its
  /// `permanent: true` path is guarded like every sibling as of issue #1357:
  /// that one erases, and `dance_tags` is `ON DELETE CASCADE`, so an unguarded
  /// erase stripped the tag from live dances too.
  DateTimeColumn get updatedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get existenceAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Dance <-> tag join.
@DataClassName('DanceTagRow')
class DanceTags extends Table {
  TextColumn get danceId =>
      text().references(Dances, #id, onDelete: KeyAction.cascade)();
  TextColumn get tagId =>
      text().references(Tags, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column> get primaryKey => {danceId, tagId};
}

/// A link attached to a dance: source citation, video, related dance, other.
@DataClassName('DanceLinkRow')
class DanceLinks extends Table {
  TextColumn get id => text()();
  TextColumn get danceId =>
      text().references(Dances, #id, onDelete: KeyAction.cascade)();
  TextColumn get kind => text().map(const EnumNameConverter(LinkKind.values))();
  TextColumn get url => text().nullable()();
  @ReferenceName('relatedDanceLinks')
  TextColumn get targetDanceId =>
      text().nullable().references(Dances, #id, onDelete: KeyAction.setNull)();
  TextColumn get label => text().nullable()();

  /// Whether this related-dance link participates in a transitive group.
  /// Defaults to false so existing links retain pairwise behavior. Added in
  /// schema v31 (issue #1130).
  BoolColumn get transitive => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// A reusable published source (book, collection, magazine, website) that
/// dances cite. A first-class entity (like [Choreographers]/[Tags]); the
/// per-dance page/number lives on the [DanceSources] join. Added in schema v8.
@DataClassName('PublishedSourceRow')
class PublishedSources extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get author => text().nullable()();
  IntColumn get year => integer().nullable()();
  TextColumn get url => text().nullable()();
  TextColumn get notes => text().nullable()();

  /// Sync timestamp triple; see the note at the top of this file. Added in
  /// schema v25 (issue #898), which also converted
  /// `PublishedSourceRepository.delete` from a hard delete to a tombstone.
  DateTimeColumn get updatedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get existenceAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Ordered dance <-> published-source join carrying the citation detail
/// (freeform `page`/`number`). `position` gives an unambiguous citation order
/// (never inferred from row order); mirrors [DanceAuthors]. Added in schema v8.
@DataClassName('DanceSourceRow')
class DanceSources extends Table {
  TextColumn get danceId =>
      text().references(Dances, #id, onDelete: KeyAction.cascade)();
  TextColumn get sourceId =>
      text().references(PublishedSources, #id, onDelete: KeyAction.cascade)();
  TextColumn get page => text().nullable()();
  TextColumn get number => text().nullable()();
  IntColumn get position => integer()();

  @override
  Set<Column> get primaryKey => {danceId, sourceId};

  @override
  List<Set<Column>> get uniqueKeys => [
    {danceId, position},
  ];
}

/// A reusable venue (hall, church, grange, festival site) that programs are
/// held at. A first-class entity (like [PublishedSources]/[Choreographers]);
/// a program links to it by [Programs.venueId] while the free-text
/// [Programs.venue] label persists independently. Added in schema v14.
///
/// Faithful to Caller's Companion's `Venue` table minus its FileMaker plumbing
/// (`VenueDisplay_c`, `zc_*`/`zi_*`, `zk_Constant`, `SiteID`): CC's stored
/// display column is reimplemented as the computed `Venue.displayName` getter,
/// not persisted here. All columns are `.nullable()` except [id] and [name].
@DataClassName('VenueRow')
class Venues extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get address1 => text().nullable()();
  TextColumn get address2 => text().nullable()();
  TextColumn get city => text().nullable()();
  TextColumn get stateProv => text().nullable()();
  TextColumn get country => text().nullable()();
  TextColumn get postalCode => text().nullable()();
  TextColumn get plus4 => text().nullable()();
  TextColumn get website => text().nullable()();
  TextColumn get sponsor => text().nullable()();
  TextColumn get eventName => text().nullable()();
  TextColumn get time => text().nullable()();
  TextColumn get genericSchedule => text().nullable()();
  TextColumn get price => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get contact1Name => text().nullable()();
  TextColumn get contact1Phone => text().nullable()();
  TextColumn get contact1Email => text().nullable()();
  TextColumn get contact2Name => text().nullable()();
  TextColumn get contact2Phone => text().nullable()();
  TextColumn get contact2Email => text().nullable()();

  /// Sync timestamp triple; see the note at the top of this file. Added in
  /// schema v25 (issue #898), which also converted `VenueRepository.delete`
  /// from a hard delete to a tombstone. [VenueRepository.hardDelete] still
  /// erases, because it exists solely to roll back a just-committed import and
  /// a rollback should leave no trace to publish — but only for a venue that
  /// was never published and that no surviving program still names. A
  /// published venue is tombstoned instead (sync-spec.md §3.1 forfeiture),
  /// **unless** a surviving program row still names it, in which case it is
  /// left live: retention outranks forfeiture, because a tombstoned venue is
  /// invisible to every venue read and orphans a live program's `venue_id`
  /// exactly as an erasure would (issue #1357). Only a program restored from
  /// Recently deleted brings a tombstoned venue back.
  DateTimeColumn get updatedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get existenceAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Import provenance, one row per venue (at most). Mirrors [Provenance] (the
/// dance provenance table) and [ProgramProvenance]; added in schema v26
/// (issue #899) so re-importing the same bundle recognises a venue that was
/// previously imported from the same source. Provenance-based dedupe is exact
/// (`(source, external_id)` pair), which means it can operate on shared bundles
/// where the postal address has been redacted and the content-fingerprint path
/// ([venueFingerprint]) produces no key.
@DataClassName('VenueProvenanceRow')
class VenueProvenance extends Table {
  TextColumn get venueId =>
      text().references(Venues, #id, onDelete: KeyAction.cascade)();
  TextColumn get source =>
      text().map(const EnumNameConverter(ProvenanceSource.values))();
  TextColumn get externalId => text().nullable()();
  DateTimeColumn get importedAt => dateTime()();
  TextColumn get permission => text().nullable()();
  TextColumn get license => text().nullable()();
  TextColumn get sourceVersion => text().nullable()();

  @override
  Set<Column> get primaryKey => {venueId};

  @override
  List<Set<Column>> get uniqueKeys => [
    {source, externalId},
  ];
}

/// Import provenance, one row per dance (at most).
///
/// Carried a `raw_payload` column (the verbatim imported source record) until
/// schema v21, when it was dropped: nothing ever read it, and for an HTML
/// import it stored the whole source page — kilobytes per dance that
/// round-tripped through every backup (#781).
@DataClassName('ProvenanceRow')
class Provenance extends Table {
  TextColumn get danceId =>
      text().references(Dances, #id, onDelete: KeyAction.cascade)();
  TextColumn get source =>
      text().map(const EnumNameConverter(ProvenanceSource.values))();
  TextColumn get externalId => text().nullable()();
  DateTimeColumn get importedAt => dateTime()();
  TextColumn get permission => text().nullable()();
  TextColumn get license => text().nullable()();
  TextColumn get sourceVersion => text().nullable()();

  @override
  Set<Column> get primaryKey => {danceId};
}

/// Import provenance, one row per program (at most). Mirrors [Provenance]
/// (the dance provenance table); added in schema v10 so re-importing a
/// Caller's Companion `.USR` dedupes Sets onto the same program (keyed on
/// `(source, externalId)`) instead of creating duplicates. `null`-provenance
/// (user-created) programs simply have no row here and never dedupe.
///
/// Carried a `raw_payload` column until schema v21, when it was dropped
/// alongside [Provenance]'s. On this table it was doubly redundant: no import
/// path ever wrote it, so it was null for every row in existence (#781).
@DataClassName('ProgramProvenanceRow')
class ProgramProvenance extends Table {
  TextColumn get programId =>
      text().references(Programs, #id, onDelete: KeyAction.cascade)();
  TextColumn get source =>
      text().map(const EnumNameConverter(ProvenanceSource.values))();
  TextColumn get externalId => text().nullable()();
  DateTimeColumn get importedAt => dateTime()();
  TextColumn get permission => text().nullable()();
  TextColumn get license => text().nullable()();
  TextColumn get sourceVersion => text().nullable()();

  @override
  Set<Column> get primaryKey => {programId};
}

/// One idempotent row per published collection version imported on this device.
///
/// The digest is retained so the app can display which immutable archive was
/// imported without deriving that fact from the surviving dances.
@DataClassName('CollectionImportEventRow')
class CollectionImportEvents extends Table {
  TextColumn get collectionId => text()();
  TextColumn get version => text()();
  TextColumn get archiveDigest => text()();
  DateTimeColumn get importedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {collectionId, version};
}

/// Free-form app settings (dialect choice, prefs, source URLs), keyed by a
/// stable string key; `valueJson` holds an arbitrary JSON-encoded value.
@DataClassName('SettingRow')
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get valueJson => text()();

  /// Sync timestamp triple; see the note at the top of this file. Added in
  /// schema v25 (issue #898), which also converted `SettingsRepository.remove`
  /// from a hard delete to a tombstone — without one, a removed setting cannot
  /// be expressed on the wire and a peer would resurrect it.
  ///
  /// Note the internal control markers this table also holds
  /// ([derivedRebuildRequiredKey] and friends). Those are cleared by a raw
  /// `DELETE` in `CompendiumRepositories`, deliberately *not* tombstoned: they
  /// are migration bookkeeping, not user data, and a tombstoned marker read
  /// back as present would re-run or skip a one-time repair.
  DateTimeColumn get updatedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get existenceAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {key};
}

/// Durable addresses of rows the normalization pass could not yet rewrite:
/// a unique natural-key value whose transformed form another row occupies, a
/// settings value whose object keys transform to the same string, or a JSON
/// column whose stored value cannot be transformed at all.
@DataClassName('NormalisationSkipRow')
class NormalisationSkips extends Table {
  TextColumn get tableNameValue => text().named('table_name')();
  TextColumn get columnNameValue => text().named('column_name')();
  TextColumn get recordId => text()();

  @override
  Set<Column> get primaryKey => {tableNameValue, columnNameValue, recordId};
}

/// The persisted epoch for the sync baseline. The fixed key is enforced in
/// SQLite so an empty baseline cannot have ambiguous metadata.
@DataClassName('BaselineStateRow')
class BaselineState extends Table {
  IntColumn get id => integer().customConstraint('NOT NULL CHECK (id = 1)')();
  TextColumn get epoch => text()();

  /// SHA-256 of the manifest this device last published in [epoch], encoded
  /// with its `writtenAt` fixed, so it names exactly the device id, epoch and
  /// records the server holds for this device (sync-spec §6.3 step 8). Null
  /// until a publication succeeds, and cleared before every manifest `PUT`, so
  /// a `PUT` whose outcome is unknown is never mistaken for one that landed.
  TextColumn get publishedManifestHash => text().nullable()();

  /// When the store last confirmed every blob that manifest names, as
  /// milliseconds since the Unix epoch, UTC. Set with
  /// [publishedManifestHash]; a pass older than the refresh interval checks
  /// every blob again and republishes even an unchanged manifest.
  IntColumn get publishedVerifiedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Last-agreed hashes for each syncable record in the current baseline.
@DataClassName('BaselineEntryRow')
class BaselineEntries extends Table {
  TextColumn get kind =>
      text().map(const EnumNameConverter(SyncRecordKind.values))();
  TextColumn get recordId => text()();
  TextColumn get wireHash => text()();
  TextColumn get bodyHash => text().nullable()();

  @override
  Set<Column> get primaryKey => {kind, recordId};
}

/// Durable aliases produced by collision reconciliation.
@DataClassName('IdAliasRow')
class IdAliases extends Table {
  TextColumn get kind =>
      text().map(const EnumNameConverter(SyncRecordKind.values))();
  TextColumn get losingId => text().named('losing_id')();
  TextColumn get survivingId => text().named('surviving_id')();

  @override
  Set<Column> get primaryKey => {kind, losingId};
}

/// Tombstones that still need to be carried by a local record.
@DataClassName('PendingDeletionRow')
class PendingDeletions extends Table {
  TextColumn get kind =>
      text().map(const EnumNameConverter(SyncRecordKind.values))();
  TextColumn get recordId => text()();
  DateTimeColumn get tombstonedAt => dateTime().named('tombstoned_at')();
  TextColumn get tombstoneHash => text().named('tombstone_hash')();
  TextColumn get tombstoneBlob => text().named('tombstone_blob')();

  @override
  Set<Column> get primaryKey => {kind, recordId};
}

/// What this device keeps of a synced record for a newer version of the app
/// (spec §6.7): the parts of a peer's body it does not sync, put back verbatim
/// whenever it shares the record again, so the newer field survives this
/// device's own edits.
///
/// [payload] is canonical JSON. For an ordinary record it is the kept-parts
/// tree from `partitionInboundRecordBody`; for a [wholeRecord] — a setting
/// whose key this build does not sync — it is the peer's encoded blob itself,
/// republished as it came.
@DataClassName('RetainedSyncFieldsRow')
class RetainedSyncFields extends Table {
  TextColumn get kind =>
      text().map(const EnumNameConverter(SyncRecordKind.values))();
  TextColumn get recordId => text()();
  BoolColumn get wholeRecord =>
      boolean().named('whole_record').withDefault(const Constant(false))();
  TextColumn get payload => text()();

  @override
  Set<Column> get primaryKey => {kind, recordId};
}

/// Immutable candidates awaiting a user's conflict decision.
@DataClassName('ReviewQueueRow')
class ReviewQueue extends Table {
  TextColumn get kind =>
      text().map(const EnumNameConverter(SyncRecordKind.values))();
  TextColumn get recordId => text()();
  TextColumn get counterpartId => text().named('counterpart_id')();
  TextColumn get reason => text()();
  TextColumn get candidateBlob => text().named('candidate_blob')();
  TextColumn get candidateHash => text().named('candidate_hash')();
  TextColumn get localHash => text().named('local_hash').nullable()();
  DateTimeColumn get queuedAt => dateTime().named('queued_at')();

  @override
  Set<Column> get primaryKey => {kind, recordId, counterpartId};
}

/// Monotonic record-publication history used by hard-delete forfeiture.
@DataClassName('PublishedRecordRow')
class PublishedRecords extends Table {
  TextColumn get kind =>
      text().map(const EnumNameConverter(SyncRecordKind.values))();
  TextColumn get recordId => text()();

  @override
  Set<Column> get primaryKey => {kind, recordId};
}

// A `snapshots` table lived here until schema v21. It recorded the
// last-imported snapshot per external source so the app could offer "update
// available" prompts for a hosted CallersBox archive — a feature that was
// then cut (ROADMAP 6.2/6.3, and `docs/design/callersbox-snapshot.md`, which
// is marked superseded: the app imports directly from the source instead).
// The table, its repository and its test were dropped in #782; nothing ever
// wrote a row.

/// The last verified manifest fetched from each peer, kept so the first pass
/// after a restart can send `If-None-Match` and be answered `304` instead of
/// downloading every peer's manifest again (sync-spec §5.2). A cache: any row
/// can be dropped at any time and the next pass fetches that manifest in full.
@DataClassName('PeerManifestRow')
class PeerManifests extends Table {
  /// The peer's per-attachment device id, as the store lists it.
  TextColumn get peerId => text()();

  /// The store epoch the manifest was fetched in. A row from another epoch is
  /// never used.
  TextColumn get epoch => text()();

  /// The strong validator the server sent with the manifest, verbatim.
  TextColumn get etag => text()();

  /// The manifest as this device verified and decoded it, re-encoded
  /// canonically.
  TextColumn get body => text()();

  @override
  Set<Column> get primaryKey => {peerId};
}

/// The user's own glossary entries (#709, and #1023 after it): one table for
/// every kind, so a single name check, search source, privacy classification
/// and sync kind serve them all (approved by the maintainer on #695,
/// https://github.com/ibanner56/CallersCompendium/issues/695#issuecomment-6177759097).
///
/// `kind` decides the payload: `compound` (a `CompoundDefinition`),
/// `customFigure` (a `UserFigureDefinition`) or `term` (its dance form,
/// `glossaryTermPayload`). Names are not unique: an entry arriving
/// by sync or restore may share a name, and is kept and flagged for rename
/// rather than refused (#709 consolidated spec, decision 6). Text columns hold canonical
/// role tokens. Added in schema v40.
@DataClassName('UserGlossaryEntryRow')
class UserGlossaryEntries extends Table {
  TextColumn get id => text()();
  TextColumn get kind => text()();
  TextColumn get name => text()();
  TextColumn get definition => text()();
  TextColumn get description => text()();

  /// A JSON array of strings.
  TextColumn get keywordsJson =>
      text().named('keywords_json').withDefault(const Constant('[]'))();
  TextColumn get notes => text().nullable()();

  /// The kind-specific payload as JSON, or null for a kind with none.
  TextColumn get payloadJson => text().named('payload_json').nullable()();

  /// When the entry was first created; never moved by an edit.
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get existenceAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// The user's notes on shipped figures (#709), one row per shipped move or
/// alias id. A separate table from [UserGlossaryEntries] because a note
/// annotates a figure rather than defining one (decided on #695). A note whose
/// id the taxonomy no longer has is kept and not shown. Text holds canonical
/// role tokens. Added in schema v40.
@DataClassName('FigureNoteRow')
class FigureNotes extends Table {
  TextColumn get figureId => text().named('figure_id')();
  TextColumn get notes => text()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get existenceAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {figureId};
}

/// The caller's event rules (#2340): "at most 1 dance matching *Petronella*
/// in the whole program". Which dances a rule means is a saved search,
/// referenced by id (`saved_search:<id>` in settings, #2325); a rule applies
/// to a program only when the program lists it (`programs.event_rule_ids`).
/// Added in schema v42, while v42 was unreleased.
///
/// [quantifier] and [scope] hold the names of `EventRuleQuantifier` and
/// `EventRuleScope` as plain text rather than an enum converter, so a value a
/// newer build wrote reads as a rule this build cannot check rather than
/// failing the row. Carries the sync timestamp triple; a delete is a
/// tombstone.
@DataClassName('EventRuleRow')
class EventRules extends Table {
  TextColumn get id => text()();
  TextColumn get savedSearchId => text().named('saved_search_id')();
  TextColumn get quantifier => text()();
  IntColumn get count => integer().withDefault(const Constant(0))();
  TextColumn get scope => text()();

  /// The rule's nickname (#2341), or NULL to show its sentence only. Joined
  /// v42 while it was unreleased, after the table; added by
  /// `_ensureV42EventRules` to a file stamped 42 without it.
  TextColumn get nickname => text().nullable()();

  /// Where the rule sits in the caller's list (**Manage rules**, and the
  /// picker's **My order**).
  IntColumn get position => integer().withDefault(const Constant(0))();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get existenceAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
