import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import 'coalesce_trailing.dart';

/// A resolved custom-field row for display: the definition's [label] paired
/// with its stored [value], which the screen formats for the active language
/// with [formatCustomFieldValue].
typedef CustomFieldDisplay = ({String label, Object value});

/// Fully-hydrated data for the dance detail screen (`docs/design/ux.md` §2):
/// the [dance] plus the resolved author/tag names, custom-field values,
/// related-dance titles, cited sources, and the cross-reference
/// [DanceTitleLinker] used to link mentions of other dances.
///
/// Deliberately does NOT carry the calling history or its half-calling stats.
/// Those are program-derived, so they went stale on every program-side write
/// while everything here changes only with the dance; the detail screen's
/// `CallingHistorySection` watches them directly instead (issue #768). Loading
/// them here as well would re-run those queries on every dance-side reload for
/// a widget that ignores the result.
///
/// Extracted from `dance_detail_screen.dart`'s inline `_load()` so the load
/// logic is widget-independent and unit-testable without pumping a widget,
/// mirroring the [CollectionData] pattern in `collection_data.dart`. Behaviour
/// is identical to the previous private `_DanceDetail` + inline hydration.
class DanceDetailData {
  DanceDetailData({
    required this.dance,
    this.difficultyLevel,
    required this.authorNames,
    this.interpreterNames = const [],
    required this.tagNames,
    this.tags = const [],
    this.choreographersById = const {},
    this.tagsById = const {},
    this.customFieldsById = const {},
    required this.customFields,
    required this.relatedDanceTitles,
    this.tombstonedRelatedDanceIds = const {},
    required this.sourcesById,
    required this.crossRefLinker,
  });

  /// This data as a re-import preview of [target]: the target's authors,
  /// interpreters and composed and interpreted dates in place of its own;
  /// every other field kept. A re-import keeps all four
  /// (`withReimportedChoreography`), so they are what the dance reads after it.
  DanceDetailData withKeptCredit({required DanceDetailData target}) =>
      DanceDetailData(
        dance: dance.copyWith(
          composedOn: target.dance.composedOn,
          clearComposedOn: target.dance.composedOn == null,
          interpretedOn: target.dance.interpretedOn,
          clearInterpretedOn: target.dance.interpretedOn == null,
        ),
        difficultyLevel: difficultyLevel,
        authorNames: target.authorNames,
        interpreterNames: target.interpreterNames,
        tagNames: tagNames,
        tags: tags,
        choreographersById: choreographersById,
        tagsById: tagsById,
        customFieldsById: customFieldsById,
        customFields: customFields,
        relatedDanceTitles: relatedDanceTitles,
        tombstonedRelatedDanceIds: tombstonedRelatedDanceIds,
        sourcesById: sourcesById,
        crossRefLinker: crossRefLinker,
      );

  final Dance dance;
  final DifficultyLevel? difficultyLevel;
  final List<String> authorNames;

  /// The names of the people who interpreted the dance ([Dance.interpreterIds])
  /// that resolve, in order. Kept apart from [authorNames], which also decides
  /// whether the choreographer asked for larks and robins.
  final List<String> interpreterNames;
  final List<String> tagNames;

  /// The dance's tags as `(id, name, color)` triples, in [Dance.tagIds] order,
  /// for tags whose name resolves. Carries the id (unlike [tagNames]) so a
  /// tapped tag chip can drive the Collection's id-based tag filter
  /// (issue #414), and the user's chosen chip colour (issue #786), which is
  /// `null` for a tag with no colour assigned. Empty in the online-preview
  /// constructors (an un-imported dance has no tags to filter the local
  /// collection by).
  final List<({String id, String name, int? color})> tags;
  final Map<String, Choreographer> choreographersById;
  final Map<String, Tag> tagsById;
  final Map<String, CustomFieldDef> customFieldsById;
  final List<CustomFieldDisplay> customFields;

  /// Maps targetDanceId → title for relatedDance links whose target exists.
  /// Missing entries indicate the target row no longer exists; soft-deleted
  /// targets are listed separately in [tombstonedRelatedDanceIds].
  final Map<String, String> relatedDanceTitles;

  /// Target IDs for relatedDance links whose dances are soft-deleted.
  ///
  /// These links remain persisted so restoring the target can reveal them
  /// again, but the detail screen omits them while the target is tombstoned.
  final Set<String> tombstonedRelatedDanceIds;

  /// Maps sourceId → the cited [PublishedSource] for each of the dance's
  /// [SourceCitation]s (missing entries indicate a purged source).
  final Map<String, PublishedSource> sourcesById;

  /// Matches other dances' titles inside this dance's free text (hook /
  /// calling notes) so they can render as tappable cross-reference links.
  final DanceTitleLinker crossRefLinker;

  /// The window used to collapse a burst of writes into one reload.
  ///
  /// Measured against the burst this consumer actually faces, not chosen for a
  /// frame budget — see [CoalesceTrailing] for why a window is required at all
  /// rather than being an optimisation.
  ///
  /// The burst here is **not** a batch of edits to the dance being shown; it is
  /// a batch of edits to *other* dances. Collection batch tagging writes all
  /// affected dances in one transaction, but other multi-row operations can
  /// still produce several source-table notifications. Coalescing prevents
  /// those notifications from triggering a full [load] for each write.
  ///
  /// 24 ms remains the shared window for this reference-data stream. It is
  /// intentionally kept in one place so the editor and detail consumers use
  /// the same debounce contract.
  ///
  /// ## It is not the only thing bounding reloads, and that was measured
  ///
  /// A subscriber that maps each wake to an async load also pauses the source
  /// while that load runs, and drift collapses the updates that arrive during
  /// the pause into a single re-run on resume. So backpressure supplies a bound
  /// of its own, before this constant does anything.
  ///
  /// The figures below describe bursts on in-memory sqlite in a debug build,
  /// stated as numbers so deleting this window is a decision about a known cost
  /// rather than about a description:
  ///
  /// | burst shape | window | no window |
  /// |---|---|---|
  /// | 10 writes awaited one at a time | **1** | **2** |
  /// | 40 writes awaited one at a time | **2** | **5** |
  /// | 10 writes issued together (`Future.wait`) | 1 | 1 |
  ///
  /// The 10-write row was measured where this window was introduced; on a
  /// slower host the same burst gave 2 and 2, which is why the test first
  /// used 40. The test now runs on a fake clock, where the counts do not
  /// depend on the host (1 and 2 at 10 writes, 1 and 4 at 40); it keeps 40
  /// for the wider margin.
  /// So what this constant buys on a sequential burst is a few re-reads, not
  /// one per write: backpressure already collapses most of the burst before the
  /// window sees it.
  ///
  /// The third row is the reason the sequential rows are not stated more
  /// strongly.
  /// Concurrent writes commit close enough together that drift dispatches them
  /// as one update, so there is nothing left for a window to collapse. A window
  /// cannot beat a burst the database has already merged.
  ///
  /// `dance_detail_data_watch_test.dart` asserts the 40-write row as a strict
  /// inequality, so removing the transformer fails a test rather than quietly
  /// leaving these figures equal.
  ///
  /// Both directions of error, since an unexplained constant invites deletion:
  ///
  /// - **Too short** — it stops collapsing and the batch leaks reloads,
  ///   proportionally rather than off a cliff: a burst emits roughly
  ///   `gap / window` of its writes.
  /// - **Too long** — the tail of a burst takes longer to settle. A single
  ///   write is never delayed in either direction, because the leading edge
  ///   emits immediately; the window is only ever paid by a burst.
  ///
  /// An under-sized window costs extra loads, never correctness: every emit
  /// re-runs [load] in full, so each one carries a complete, self-consistent
  /// record.
  static const coalesceWindow = Duration(milliseconds: 24);

  /// A live [DanceDetailData] for [danceId], re-read whenever anything the
  /// dance's own record is built from changes (issue #768). Emits `null` when
  /// the dance does not exist, or has been deleted while this stream is open.
  ///
  /// ## Why this re-reads the whole record rather than streaming its parts
  ///
  /// [load] composes a fan-out across five repositories into one immutable
  /// value. Streaming each part and recombining would emit once per part per
  /// write and could render a half-updated record — an author list from before
  /// an edit beside a title from after it. Re-running the load on a single
  /// change signal keeps the value atomic and leaves [load] the only place the
  /// composition is expressed.
  ///
  /// Deliberately no query count: [load] resolves related-dance titles and
  /// cited sources with `Future.wait` over however many the dance links, and
  /// skips both entirely when it links none, so the statement count is a
  /// property of the data rather than a constant.
  ///
  /// ## What this stream deliberately does not carry
  ///
  /// Nothing program-derived. [DanceDetailData] omits calling history and its
  /// stats for that reason, and the watched set behind this stream omits
  /// `programs` and `program_slots` to match — so adding a dance to a program
  /// does not re-run this fan-out. A consumer that renders program-derived data
  /// too subscribes to it separately, at the granularity that data changes.
  ///
  /// Nothing from `settings`, either. A preference read is not part of the
  /// record, and the table is written on a debounce by an unrelated editor's
  /// autosave, so a watcher over it would wake this load twice a second while
  /// someone types elsewhere in the app.
  ///
  /// Emits an initial value immediately, so a subscriber renders without
  /// waiting for a write.
  static Stream<DanceDetailData?> watch(
    CompendiumRepositories repos,
    String danceId, {
    Duration coalesce = coalesceWindow,
  }) => repos
      .watchDanceSources()
      .transform(CoalesceTrailing<void>(coalesce))
      .asyncMap((_) => load(repos, danceId));

  /// Hydrates the detail data for the dance identified by [danceId] from
  /// [repos], returning `null` when no such dance exists.
  static Future<DanceDetailData?> load(
    CompendiumRepositories repos,
    String danceId,
  ) async {
    final dance = await repos.dances.getById(danceId);
    if (dance == null) return null;

    final choreographers = await repos.choreographers.listAll();
    final tags = await repos.tags.listAll();
    final fieldDefs = await repos.customFieldDefs.listAll();
    final difficultyLevel = dance.difficultyLevelId == null
        ? null
        : await repos.difficultyLevels.getById(dance.difficultyLevelId!);
    final choreographerNames = {for (final c in choreographers) c.id: c.name};
    final tagNames = {for (final t in tags) t.id: t.name};
    final tagsById = {for (final t in tags) t.id: t};
    final defsById = {for (final d in fieldDefs) d.id: d};

    // Resolve live titles for relatedDance links in parallel. Deduplicate via
    // a set, then materialize to a list so the id↔result association is an
    // explicit, O(1) positional index (rather than relying on set iteration
    // order and O(n) elementAt). Deleted or absent targets are classified
    // separately below without hydrating their child collections.
    final relatedDanceTitles = <String, String>{};
    final tombstonedRelatedDanceIds = <String>{};
    final targetIds = dance.links
        .where(
          (l) => l.kind == LinkKind.relatedDance && l.targetDanceId != null,
        )
        .map((l) => l.targetDanceId!)
        .toSet()
        .toList();
    if (targetIds.isNotEmpty) {
      final fetched = await Future.wait(
        targetIds.map((id) => repos.dances.getById(id)),
      );
      final unresolvedIds = <String>[];
      for (final (i, related) in fetched.indexed) {
        if (related != null) {
          relatedDanceTitles[targetIds[i]] = related.title;
        } else {
          unresolvedIds.add(targetIds[i]);
        }
      }
      final deletedStates = await Future.wait(
        unresolvedIds.map(repos.dances.isDeletedById),
      );
      for (final (i, isDeleted) in deletedStates.indexed) {
        if (isDeleted == true) {
          tombstonedRelatedDanceIds.add(unresolvedIds[i]);
        }
      }
    }

    // Resolve the cited published sources (deduplicated) for display.
    final sourcesById = <String, PublishedSource>{};
    final citedSourceIds = dance.sourceCitations.map((c) => c.sourceId).toSet();
    if (citedSourceIds.isNotEmpty) {
      final fetched = await Future.wait(
        citedSourceIds.map((id) => repos.publishedSources.getById(id)),
      );
      for (final source in fetched) {
        if (source != null) sourcesById[source.id] = source;
      }
    }

    // Candidate cross-reference targets: every other non-deleted dance's title.
    // Loaded via the lightweight id+title query (no per-dance hydration).
    final titlePairs = await repos.dances.listIdsAndTitles();
    final crossRefLinker = DanceTitleLinker.build(
      titlePairs,
      excludeId: dance.id,
    );

    return DanceDetailData(
      dance: dance,
      difficultyLevel: difficultyLevel,
      authorNames: [
        for (final id in dance.authorIds)
          if (choreographerNames[id] != null) choreographerNames[id]!,
      ],
      interpreterNames: [
        for (final id in dance.interpreterIds)
          if (choreographerNames[id] != null) choreographerNames[id]!,
      ],
      tagNames: [
        for (final id in dance.tagIds)
          if (tagNames[id] != null) tagNames[id]!,
      ],
      tags: [
        for (final id in dance.tagIds)
          if (tagsById[id] != null)
            (id: id, name: tagsById[id]!.name, color: tagsById[id]!.color),
      ],
      choreographersById: {for (final c in choreographers) c.id: c},
      tagsById: tagsById,
      customFieldsById: defsById,
      customFields: [
        for (final value in dance.customFields)
          if (defsById[value.fieldId] case final def?)
            (label: def.label, value: value.value),
      ],
      relatedDanceTitles: relatedDanceTitles,
      tombstonedRelatedDanceIds: tombstonedRelatedDanceIds,
      sourcesById: sourcesById,
      crossRefLinker: crossRefLinker,
    );
  }
}

/// The text shown for a custom field's stored [value] on the dance detail
/// screen: booleans read Yes/No in the app's language, anything else via
/// [customValueText].
String formatCustomFieldValue(AppLocalizations l10n, Object value) {
  if (value is bool) return value ? l10n.commonYes : l10n.commonNo;
  return customValueText(value);
}

/// A custom field's stored [value] as text. Numbers are stored as doubles, so a
/// whole one (3.0) reads as 3 ([customNumberText]); anything else, a
/// fractional number or one `toString` writes in exponent form (`1e+21`)
/// included, is shown by `toString()`.
/// Shared by the dance detail screen and the dance list's custom columns.
String customValueText(Object value) =>
    value is num ? customNumberText(value) : value.toString();

/// Indexes other dances' titles so they can be recognised inside this dance's
/// free text (hook / calling notes) and rendered as tappable cross-reference
/// links.
///
/// Matching is case-insensitive, on word boundaries (a title inside a larger
/// word is not matched), and longest-title-wins when several candidate titles
/// could match at the same position. Titles are treated as literal text
/// (regex-special characters are escaped).
class DanceTitleLinker {
  DanceTitleLinker._(this._pattern, this._idByNormalizedTitle);

  /// `null` when there are no candidate titles to match.
  final RegExp? _pattern;

  /// Maps a lower-cased title to the id of the dance it refers to. When two
  /// dances share a title the first (title-sorted) one wins — the input is
  /// pre-sorted by title so this is deterministic.
  final Map<String, String> _idByNormalizedTitle;

  /// Builds a linker from `(id, title)` pairs, excluding [excludeId] (never
  /// self-link) and skipping empty / whitespace-only titles.
  factory DanceTitleLinker.build(
    List<({String id, String title})> pairs, {
    required String excludeId,
  }) {
    final idByNormalized = <String, String>{};
    final titles = <String>[];
    for (final pair in pairs) {
      if (pair.id == excludeId) continue;
      final trimmed = pair.title.trim();
      if (trimmed.isEmpty) continue;
      final normalized = trimmed.toLowerCase();
      // First occurrence wins (input is title-sorted → deterministic).
      if (idByNormalized.containsKey(normalized)) continue;
      idByNormalized[normalized] = pair.id;
      titles.add(trimmed);
    }

    if (titles.isEmpty) {
      return DanceTitleLinker._(null, idByNormalized);
    }

    // Longest-first so the alternation prefers the longest match at a given
    // position (Dart's RegExp is leftmost / first-alternative-wins, not POSIX
    // longest). Escape each title so punctuation / regex metacharacters are
    // treated literally.
    titles.sort((a, b) => b.length.compareTo(a.length));
    final alternation = titles.map(RegExp.escape).join('|');
    // Alphanumeric look-arounds give word-boundary behavior that is robust to
    // titles that themselves begin or end with punctuation (plain `\b` is not).
    final pattern = RegExp(
      r'(?<![\p{L}\p{N}])(?:'
      '$alternation'
      r')(?![\p{L}\p{N}])',
      caseSensitive: false,
      unicode: true,
    );
    return DanceTitleLinker._(pattern, idByNormalized);
  }

  /// Splits [text] into inline spans, wrapping each matched dance title in a
  /// tappable link span (via [buildLink]) and leaving all other text plain
  /// (styled with [baseStyle]). Returns a single plain span when nothing
  /// matches so callers can keep rendering unchanged text as-is.
  List<InlineSpan> spansFor(
    String text, {
    required TextStyle? baseStyle,
    required InlineSpan Function(String matchedText, String danceId) buildLink,
  }) {
    final pattern = _pattern;
    if (pattern == null || text.isEmpty) {
      return [TextSpan(text: text, style: baseStyle)];
    }

    final spans = <InlineSpan>[];
    var index = 0;
    for (final match in pattern.allMatches(text)) {
      final id = _idByNormalizedTitle[match[0]!.toLowerCase()];
      if (id == null) continue;
      if (match.start > index) {
        spans.add(
          TextSpan(text: text.substring(index, match.start), style: baseStyle),
        );
      }
      spans.add(buildLink(match[0]!, id));
      index = match.end;
    }
    if (index < text.length) {
      spans.add(TextSpan(text: text.substring(index), style: baseStyle));
    }
    return spans;
  }

  /// Whether any candidate titles exist (used to short-circuit rendering).
  bool get hasTitles => _pattern != null;
}
