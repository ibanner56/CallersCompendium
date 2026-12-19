import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart';

import '../search/dance_detail_data.dart';
import 'dance_reimport.dart';
import 'import_io.dart'
    show CallersBoxPhraseQuery, UrlFetchException, UrlFetchFailureReason;

/// Which online search source a query/result/preview belongs to.
///
/// Both online sources (The Caller's Box and ContraDB) are exposed through the
/// same source-neutral seam ([OnlineSearchService]); this enum is the single
/// place that carries their per-source differences — the selector [label] and
/// the [supportsByPhrase] capability that gates the by-phrase panel (ContraDB
/// has no by-phrase support) and the [supportsAdvanced] capability that gates
/// the Advanced panel (The Caller's Box has no query language to carry it).
/// The user-facing per-source attribution line is
/// localized separately by `onlineSourceAttribution` in `online_search_labels`.
enum OnlineSource {
  callersBox(
    label: "Caller's Box",
    supportsByPhrase: true,
    supportsAdvanced: false,
    supportsAdvancedTags: false,
  ),
  contraDb(
    label: 'ContraDB',
    supportsByPhrase: false,
    supportsAdvanced: true,
    supportsAdvancedTags: false,
  );

  const OnlineSource({
    required this.label,
    required this.supportsByPhrase,
    required this.supportsAdvanced,
    required this.supportsAdvancedTags,
  });

  /// Short name for the source selector (e.g. the SegmentedButton segment).
  final String label;

  /// Whether this source accepts by-phrase figure criteria. The Caller's Box
  /// maps by-phrase onto its own "search by phrase" fields; ContraDB has no
  /// by-phrase search API, so its by-phrase panel is hidden.
  final bool supportsByPhrase;

  /// Whether this source accepts the Advanced builder's boolean figure query.
  /// ContraDB's search API takes a filter expression, so the builder is
  /// translated onto it (`translateDanceFilterToContraDb`); The Caller's Box
  /// has only fixed form fields, so its Advanced panel stays greyed out.
  final bool supportsAdvanced;

  /// Whether this source's Advanced search can carry a "has tag" condition.
  /// Tags are this app's own: ContraDB has none, so a tag cannot be translated
  /// and the builder greys the control out and drops tag rows. Moot for The
  /// Caller's Box, whose Advanced panel is off altogether.
  final bool supportsAdvancedTags;

  /// Whether the Advanced builder must not offer or keep tag rows while this
  /// source is the one searched: it takes the Advanced query but not tags.
  bool get hidesAdvancedTags => supportsAdvanced && !supportsAdvancedTags;
}

/// A source-neutral online search result row.
///
/// The pure per-source parsers (`parseCallersBoxSearchResults` /
/// `parseContraDbSearchResults`) still produce their own value types; each
/// [OnlineSearchService] maps them onto this shared shape so the widget layer
/// (`OnlineResultTile`) and the screen state are source-agnostic. The [id]
/// bridges search → import (the source's per-dance URL is built from it).
class OnlineSearchResultRow {
  const OnlineSearchResultRow({
    required this.source,
    required this.id,
    required this.name,
    required this.author,
    required this.formation,
    this.figuresAvailable = true,
    this.mayHaveMore = false,
    this.totalMatching,
    this.advancedPartlyApplied = false,
  });

  /// Which source this row came from (drives the attribution line).
  final OnlineSource source;

  /// The source's dance id (numeric string); bridges to the import URL.
  final String id;

  /// Dance title.
  final String name;

  /// Choreographer / author; may be empty.
  final String author;

  /// Formation / start type; may be empty.
  final String formation;

  /// Whether the source will actually serve this dance's figures.
  ///
  /// Defaults to `true`: sources without a permission model (ContraDB) always
  /// serve figures, so they never set it. The Caller's Box does have one — a
  /// non-`full` permission tier means the dance imports as a metadata-only
  /// stub — and its results page publishes the tier per row, so
  /// [CallersBoxOnline] carries it here (issue #845).
  final bool figuresAvailable;

  /// Whether the search that produced this row got a **full page** from a
  /// source that returns a limited one, so more dances may have matched than
  /// are listed. Set on every row of such a search, and `false` for a source
  /// that is not paged (The Caller's Box) or a page that was not full.
  ///
  /// It is the source's own signal, not a guess from how many rows came back:
  /// ContraDB merges the ASCII and curly spellings of an apostrophe query, so
  /// the merged count can pass a page size that no single response reached.
  final bool mayHaveMore;

  /// How many dances the source says matched this search in all, when it says
  /// so (ContraDB's `numberMatching`), set on every row of the search. It can
  /// exceed the rows shown, because the source returns one page; `null` when
  /// the source did not say, or when several responses were merged and their
  /// counts cannot be added without double-counting.
  final int? totalMatching;

  /// Whether the Advanced query behind this row's search had figure
  /// parameters ContraDB has no counterpart for, which were left out of the
  /// ContraDB filter. The figures are still searched by their other
  /// parameters, so the results can differ from what the Advanced panel says
  /// (usually broader, narrower under None of).
  /// Set on every row of such a search.
  final bool advancedPartlyApplied;

  @override
  bool operator ==(Object other) =>
      other is OnlineSearchResultRow &&
      other.source == source &&
      other.id == id &&
      other.name == name &&
      other.author == author &&
      other.formation == formation &&
      other.figuresAvailable == figuresAvailable &&
      other.mayHaveMore == mayHaveMore &&
      other.totalMatching == totalMatching &&
      other.advancedPartlyApplied == advancedPartlyApplied;

  @override
  int get hashCode => Object.hash(
    source,
    id,
    name,
    author,
    formation,
    figuresAvailable,
    mayHaveMore,
    totalMatching,
    advancedPartlyApplied,
  );

  @override
  String toString() =>
      'OnlineSearchResultRow(source: $source, id: $id, name: $name, '
      'author: $author, formation: $formation, '
      'figuresAvailable: $figuresAvailable, mayHaveMore: $mayHaveMore, '
      'totalMatching: $totalMatching, '
      'advancedPartlyApplied: $advancedPartlyApplied)';
}

/// A source-neutral online search request.
///
/// At most one of [title], [author], and [figure] is normally non-empty.
/// Caller's Box may also run with [phrases] alone. [phrases] carries by-phrase
/// figure criteria for sources that support them ([OnlineSource.supportsByPhrase]);
/// sources without by-phrase support ignore it.
///
/// [advanced] carries the Advanced builder's filter for sources that support it
/// ([OnlineSource.supportsAdvanced]); it combines with a text criterion (both
/// must hold) and may run alone. Sources without Advanced support ignore it.
class OnlineSearchQuery {
  const OnlineSearchQuery({
    this.title = '',
    this.author = '',
    this.figure = '',
    this.phrases,
    this.advanced,
    this.requireFigures = true,
    this.offset = 0,
  });

  /// A query for [text] typed under the **Search in** choice [scope], as the
  /// Collection and the program picker both send it (FIND-7). **All fields**
  /// searches titles, as `onlineFullTextScope` maps it; [text] is trimmed.
  factory OnlineSearchQuery.forScope(
    String text,
    FullTextScope scope, {
    CallersBoxPhraseQuery? phrases,
    DanceFilter? advanced,
  }) {
    final trimmed = text.trim();
    return switch (scope) {
      FullTextScope.omni || FullTextScope.title => OnlineSearchQuery(
        title: trimmed,
        phrases: phrases,
        advanced: advanced,
      ),
      FullTextScope.author => OnlineSearchQuery(
        author: trimmed,
        phrases: phrases,
        advanced: advanced,
      ),
      FullTextScope.figure => OnlineSearchQuery(
        figure: trimmed,
        phrases: phrases,
        advanced: advanced,
      ),
    };
  }

  /// Whether the query asks for nothing: no text in any field and no phrases.
  /// A source is never searched for an empty query.
  bool get isEmpty =>
      title.isEmpty &&
      author.isEmpty &&
      figure.isEmpty &&
      phrases == null &&
      advanced == null;

  final String title;
  final String author;
  final String figure;
  final CallersBoxPhraseQuery? phrases;

  /// The Advanced builder's filter (`BuilderGroup.toFilter`), or `null` when
  /// it has no complete condition.
  final DanceFilter? advanced;

  /// Whether results are limited to dances whose figures the source will
  /// actually serve (issue #845).
  ///
  /// Named for the policy rather than for any one caller, so that it reads as
  /// a search requirement and its default can be flipped in one line.
  ///
  /// Defaulting to `true` is the point of #845: a dance the source will only
  /// hand over as a figureless stub is not a useful answer to a dance search,
  /// least of all to a by-phrase one. Sources without a permission model
  /// (ContraDB) always serve figures, so this filters nothing for them.
  ///
  /// No app caller sets it to `false` today. The unattended program-line
  /// resolver once did, to keep its pre-#845 result set; it now keeps the
  /// default, as the Collection title-list import does, so a program cannot
  /// import a dance with no figures (INTAKE-13, 2026-10 behaviour audit).
  /// `false` remains for a caller that genuinely wants figure-hidden rows.
  final bool requireFigures;

  /// How many matches to skip, for a source that pages (ContraDB): `0` is the
  /// first page. A source that does not page ignores it.
  final int offset;

  /// This query, asking for the page that starts at [offset].
  OnlineSearchQuery withOffset(int offset) => OnlineSearchQuery(
    title: title,
    author: author,
    figure: figure,
    phrases: phrases,
    advanced: advanced,
    requireFigures: requireFigures,
    offset: offset,
  );
}

/// What a direct online import ended up doing (drives the result snackbar).
enum OnlineImportKind {
  /// A dance was written to the collection: a new one, or, when the user chose
  /// an existing dance to replace (a #797 link or a #1907 possible match),
  /// that dance under its own id.
  created,

  /// The exact online dance was already imported before; nothing written.
  alreadyInCollection,

  /// A confident title+author match exists in the collection with differing
  /// figures; nothing was written. The caller must show a resolution dialog
  /// and retry [OnlineSearchService.import] with [ambiguousResolution] set
  /// (issue #797). [OnlineImportResult.danceId] holds the existing dance's id
  /// so the dialog can display its title.
  needsConfirmation,

  /// A confident title+author match exists in the collection with **canonically
  /// identical** figures (same moves and order; beats and notes may differ)
  /// that came from a **different source**, or that the user **entered by
  /// hand** (no provenance source, INTAKE-5); nothing was written. The caller must show a resolution dialog and
  /// retry [OnlineSearchService.import] with [ambiguousResolution] set (issue
  /// #811). [OnlineImportResult.danceId] holds the existing dance's id so the
  /// dialog can display its title. Distinct from [needsConfirmation] (differing
  /// figures) so callers can show appropriately different dialog text without
  /// inspecting figure state themselves.
  needsConfirmationIdentical,

  /// No confident match, but the collection has dances that are **possibly**
  /// this one under a differently written title
  /// ([DedupeVerdict.possibleMatchIds], issue #1907); nothing was written. The
  /// caller must let the user choose one of [OnlineImportResult.possibleMatchIds]
  /// (or none) and retry [OnlineSearchService.import] with
  /// [ambiguousResolution] set. Never returned once a resolution is supplied,
  /// so the unattended program imports, which always pass one, never see it.
  needsPossibleMatchChoice,

  /// Two or more dances in the collection are confident title+author matches
  /// (#3135), so there is no one dance to compare the incoming one with;
  /// nothing was written. The caller must let the user choose one of
  /// [OnlineImportResult.confidentMatchIds] (or none), compare against the
  /// chosen one ([compareWithOnlineTarget]) and retry
  /// [OnlineSearchService.import] with [ambiguousResolution] set. Like
  /// [needsPossibleMatchChoice], never returned once a resolution is supplied.
  needsConfidentMatchChoice,
}

/// Outcome of [OnlineSearchService.import].
class OnlineImportResult {
  const OnlineImportResult({
    required this.kind,
    required this.title,
    this.danceId,
    this.danceCount = 1,
    this.possibleMatchIds = const [],
    this.confidentMatchIds = const [],
    this.session,
  });

  final OnlineImportKind kind;
  final String title;

  /// For [OnlineImportKind.needsPossibleMatchChoice]: the existing dances the
  /// user may choose between, in collection order. Empty otherwise.
  final List<String> possibleMatchIds;

  /// For [OnlineImportKind.needsConfidentMatchChoice]: the existing dances
  /// that are confident matches, in the verdict's candidate order. Empty
  /// otherwise.
  final List<String> confidentMatchIds;

  /// Id of the written dance for [OnlineImportKind.created] (the replaced
  /// dance's own id when the user chose one to replace), or the id of the
  /// existing matching dance for [OnlineImportKind.alreadyInCollection] when it
  /// can be resolved, or the **existing** dance's id for
  /// [OnlineImportKind.needsConfirmation] /
  /// [OnlineImportKind.needsConfirmationIdentical] — a dance the user already
  /// has that is a confident match. Under either `needsConfirmation` kind
  /// nothing has been written; the id identifies what to resolve *against*, not
  /// what was imported. `null` when no dance id is available.
  final String? danceId;

  /// Number of dances this import created or matched. Always `1` for the
  /// single-dance online-preview flow; the UI auto-opens the imported dance
  /// ONLY when this is exactly `1`.
  final int danceCount;

  /// The committed batch behind an [OnlineImportKind.created] result, so a
  /// caller that imports on the user's behalf can take the dance back out
  /// with [ImportPipeline.undo] — a program import does, on Undo or when the
  /// user backs out. Null for every kind that wrote nothing.
  final ImportSession? session;
}

/// An online dance loaded for preview in the detail pane, plus the planned
/// import decision so the Import button can commit it without re-fetching.
class OnlinePreview {
  const OnlinePreview({
    required this.result,
    required this.detail,
    required this.plan,
  });

  final OnlineSearchResultRow result;

  /// Detail data for the (non-persisted) online dance, ready for
  /// `DanceDetailScreen.preview`.
  final DanceDetailData detail;

  /// The dedup-aware plan (draft + verdict) for this dance.
  final ImportRecordPlan plan;

  /// Whether the exact online dance is already in the local collection (an
  /// exact `(source, externalId)` re-import match).
  bool get alreadyInCollection => plan.verdict.kind == DedupeKind.reimport;
}

/// Source-neutral contract for an online search + direct-import source.
///
/// Both `CallersBoxOnline` and `ContraDbOnline` implement this so the screen /
/// shell can drive either interchangeably: run a [search], [loadPreview] a
/// tapped row, then [import] the previewed plan.
abstract interface class OnlineSearchService {
  /// Which source this service talks to.
  OnlineSource get source;

  /// Searches the source and returns source-neutral result rows. Throws a
  /// `UrlFetchException` (message safe to show) on any fetch failure or when
  /// there is nothing to search.
  ///
  /// An implementation may return **fewer** rows than the source matched: rows
  /// the user could not act on are the implementation's to exclude, and
  /// [OnlineSearchResultRow.figuresAvailable] is the one such reason so far
  /// (see `CallersBoxOnline.search`, issue #845). Callers must therefore not
  /// treat an empty or short result as proof the source holds nothing.
  Future<List<OnlineSearchResultRow>> search(OnlineSearchQuery query);

  /// Fetches the tapped [result]'s full record and builds an [OnlinePreview]
  /// (detail data + dedupe plan). Throws a `UrlFetchException` on a fetch
  /// failure or when the dance can't be parsed.
  ///
  /// [index] is an optional pre-built `DedupeIndex` snapshot to plan against.
  /// The single-dance flows omit it and let `ImportPipeline.plan` build one, but
  /// a **batch** caller (the title-list import, issue #823) passes one snapshot
  /// for the whole run — otherwise each title would trigger its own
  /// `buildDedupeIndex`, which loads the entire dance and choreographer
  /// collections, making an N-title paste cost 2N full collection reads. Sharing
  /// one snapshot across a batch is also what `ImportPipeline.plan` already does
  /// for every multi-record source, so this changes no semantics — nothing is
  /// written during planning, so a mid-batch snapshot could not differ anyway.
  Future<OnlinePreview> loadPreview(
    CompendiumRepositories repos,
    OnlineSearchResultRow result, {
    DateTime? now,
    DedupeIndex? index,
  });

  /// Commits [plan] into the local collection (dedup-aware, single dance).
  ///
  /// Returns [OnlineImportKind.needsConfirmation] without writing anything
  /// when a confident title+author match already exists with differing figures
  /// and no [ambiguousResolution] has been supplied. The caller must show a
  /// resolution dialog and retry with [ambiguousResolution] set (issue #797).
  /// The other outcomes that write nothing are listed at
  /// [commitPreviewedOnlinePlan], including the choice between several
  /// confident matches (#3135).
  Future<OnlineImportResult> import(
    CompendiumRepositories repos,
    ImportRecordPlan plan, {
    DateTime? now,
    DedupeResolution? ambiguousResolution,
    List<String> defaultTagIds = const [],
  });
}

/// How an online [ImportRecordPlan]'s dance compares with an existing dance it
/// confidently matches, which decides the question a single-dance online
/// import asks (#797, #811, #3135).
enum OnlineTargetComparison {
  /// The figures differ, or either side's cannot be read (#1347): the user
  /// chooses between a variation and replacing the dance (#797).
  differs,

  /// Canonically identical figures (same moves and order; beats and notes may
  /// differ), and the existing dance came from another source or was entered
  /// by hand (INTAKE-5): the user is asked before a second copy is made
  /// (#811).
  identical,

  /// Canonically identical figures from the same source: a re-import whose
  /// id has drifted. Imported without asking when it is the only confident
  /// match.
  identicalSameSource,
}

/// Compares [plan]'s dance with existing dance [targetId], or returns null
/// when that dance is gone. Used for the one confident candidate, and for the
/// one the user chose among several (#3135), so the question asked is always
/// about the dance it acts on.
Future<OnlineTargetComparison?> compareWithOnlineTarget(
  CompendiumRepositories repos,
  ImportRecordPlan plan,
  String targetId,
) async {
  final existing = await repos.dances.getById(targetId);
  if (existing == null) return null;
  if (!_figuresComparablyIdentical(existing, plan.draft.dance)) {
    return OnlineTargetComparison.differs;
  }
  // Canonically identical figures from a different source (issue #811), or
  // matching a dance the user entered by hand (null provenance, INTAKE-5):
  // prompt the user instead of silently creating a second copy. The dialog's
  // wording names no source, so it is true of both.
  return existing.provenance?.source == null ||
          plan.draft.raw.source != existing.provenance!.source
      ? OnlineTargetComparison.identical
      : OnlineTargetComparison.identicalSameSource;
}

/// The single-dance commit flow shared by every [OnlineSearchService]
/// ([OnlineSearchService.import] for The Caller's Box and ContraDB): decides
/// between "already in collection", "needs confirmation", "identical from
/// another source" and a single-record [ImportPipeline] commit. Both services'
/// `import` methods delegate here, passing only their failure reason and debug
/// label, so the policy cannot drift between sources.
///
/// - an exact re-import verdict returns [OnlineImportKind.alreadyInCollection]
///   with the existing dance's id (the shell opens that dance);
/// - an ambiguous verdict with a confident title+author candidate and no
///   [ambiguousResolution] yet returns [OnlineImportKind.needsConfirmation]
///   (figures differ or cannot be compared) or
///   [OnlineImportKind.needsConfirmationIdentical] (canonically identical
///   figures from a different source, or matching a hand-entered dance),
///   writing nothing (issues #797, #811; INTAKE-5); with two or more
///   confident candidates it returns
///   [OnlineImportKind.needsConfidentMatchChoice] instead, writing nothing,
///   so the user chooses which dance to compare with (#3135);
/// - otherwise, with no [ambiguousResolution] and a non-empty
///   [DedupeVerdict.possibleMatchIds], returns
///   [OnlineImportKind.needsPossibleMatchChoice], writing nothing (#1907);
/// - anything else commits the one previewed [plan], honouring a `link` or
///   `variation` resolution even on an `isNew` verdict (the user's pick from
///   the possible matches).
///
/// A plan that brought no figures (see [draftHasNoFigures]) is never offered a
/// possible match, and a `link` resolution for it throws
/// [DanceReimportFiguresUnavailableException] before anything is written: the
/// link would replace the existing dance's figures with an empty list.
///
/// An undecodable transcription on either side never compares as identical
/// (#1347): "cannot read it" must not become "it is empty", so that case
/// always returns [OnlineImportKind.needsConfirmation] and the user decides.
///
/// [importFailedReason] is the localized failure the UI shows when the commit
/// fails; [debugLabel] prefixes the debug-only log of the raw commit error.
Future<OnlineImportResult> commitPreviewedOnlinePlan(
  CompendiumRepositories repos,
  ImportRecordPlan plan, {
  required DateTime? now,
  required DedupeResolution? ambiguousResolution,
  required List<String> defaultTagIds,
  required UrlFetchFailureReason importFailedReason,
  required String debugLabel,
}) async {
  final title = plan.draft.dance.title;
  if (plan.verdict.kind == DedupeKind.reimport) {
    return OnlineImportResult(
      kind: OnlineImportKind.alreadyInCollection,
      title: title,
      // The exact re-import verdict carries the existing dance's id so the UI
      // can open it in the detail pane instead of leaving the user to hunt.
      danceId: plan.verdict.targetDanceId,
      danceCount: 1,
    );
  }

  // Linking writes the incoming record over an existing dance, figures
  // included. A record with none would erase the transcription, so the link is
  // refused here however the caller got to it; the dialogs do not offer it
  // (`resolveAndImportOnline`).
  final figureless = draftHasNoFigures(plan.draft);
  if (figureless && ambiguousResolution?.kind == DedupeResolutionKind.link) {
    throw const DanceReimportFiguresUnavailableException();
  }

  // When the verdict is ambiguous and a confident candidate exists, check
  // whether the figures differ. If they do and no resolution has been
  // supplied yet, return needsConfirmation so the caller can prompt the user
  // before writing anything (issue #797). For one confident candidate this
  // mirrors the detection in
  // program_import_online_resolver.dart:resolveConfidentOnlineDanceId.
  // With several confident candidates there is no one dance to compare with,
  // so the user chooses first (#3135) and the comparison is made against the
  // chosen one ([compareWithOnlineTarget]).
  if (ambiguousResolution == null &&
      plan.verdict.kind == DedupeKind.ambiguous &&
      plan.verdict.hasConfidentMatch) {
    final confidentIds = [
      ...{
        for (final c in plan.verdict.candidates)
          if (c.confident) c.danceId,
      },
    ];
    if (confidentIds.length > 1) {
      return OnlineImportResult(
        kind: OnlineImportKind.needsConfidentMatchChoice,
        title: title,
        danceCount: 1,
        confidentMatchIds: confidentIds,
      );
    }
    final candidateId = confidentIds.single;
    final comparison = await compareWithOnlineTarget(repos, plan, candidateId);
    final kind = switch (comparison) {
      OnlineTargetComparison.differs => OnlineImportKind.needsConfirmation,
      OnlineTargetComparison.identical =>
        OnlineImportKind.needsConfirmationIdentical,
      // Only a same-source re-import with a drifted externalId stays silent
      // (DedupeResolution.duplicate() below).
      OnlineTargetComparison.identicalSameSource || null => null,
    };
    if (kind != null) {
      return OnlineImportResult(
        kind: kind,
        title: title,
        danceId: candidateId,
        danceCount: 1,
      );
    }
  }

  // A lower-tier possible match is offered, never applied (#1907): only a
  // caller with a user present gets here without a resolution. The offer is
  // only ever to replace a dance, so a figureless record, which may not, is
  // simply a new dance.
  if (ambiguousResolution == null &&
      !figureless &&
      !plan.verdict.hasConfidentMatch &&
      plan.verdict.possibleMatchIds.isNotEmpty) {
    return OnlineImportResult(
      kind: OnlineImportKind.needsPossibleMatchChoice,
      title: title,
      danceCount: 1,
      possibleMatchIds: plan.verdict.possibleMatchIds,
    );
  }

  // A possible match chosen by the user arrives as a link (or variation) on a
  // plan whose verdict is still `isNew`, and the pipeline only reads a
  // resolution on an ambiguous verdict, so the choice would otherwise be
  // dropped and a new dance created. A `duplicate` on an `isNew` plan is left
  // as a plain create.
  final targetsExisting =
      ambiguousResolution?.kind == DedupeResolutionKind.link ||
      ambiguousResolution?.kind == DedupeResolutionKind.variation;
  final committed = plan.verdict.kind == DedupeKind.isNew && targetsExisting
      ? ImportRecordPlan(
          draft: plan.draft,
          verdict: DedupeVerdict.ambiguous(const []),
        )
      : plan;

  final resolutions = committed.verdict.kind == DedupeKind.ambiguous
      ? {0: ambiguousResolution ?? DedupeResolution.duplicate()}
      : const <int, DedupeResolution>{};

  final pipeline = ImportPipeline(
    repos.dances,
    repos.choreographers,
    difficultyLevels: repos.difficultyLevels,
  );
  final session = await pipeline.commit(
    ImportBatchResult(records: [committed]),
    now: now ?? DateTime.now().toUtc(),
    newId: uuidV4,
    resolutions: resolutions,
    defaultTagIds: defaultTagIds,
  );

  // A single-record batch: surface a failed/skipped commit as a user-safe
  // error instead of letting `firstWhere` throw an opaque StateError.
  final record = session.records.first;
  if (!record.succeeded || record.danceId == null) {
    // Keep the raw commit error for debug logging only; the UI gets a generic
    // localized message so no lower-layer detail leaks (CWE-209).
    if (kDebugMode && record.error != null) {
      debugPrint('$debugLabel import commit failed: ${record.error}');
    }
    throw UrlFetchException(importFailedReason);
  }
  return OnlineImportResult(
    kind: OnlineImportKind.created,
    title: title,
    danceId: record.danceId,
    // Committed exactly this one previewed dance (single-record batch).
    danceCount: session.committedCount,
    session: session,
  );
}

/// Whether [existing] and [incoming] have canonically identical figures (same
/// moves and order; beats and notes may differ).
///
/// An undecodable transcription on either side is never identical (#1347).
/// Mapping it to an empty list was wrong: when the incoming dance legitimately
/// has no figures, both sides would compare as empty and be called identical on
/// the strength of a comparison that was never possible. "Cannot read it" must
/// never become "it is empty".
bool _figuresComparablyIdentical(Dance existing, Dance incoming) {
  final oldFigures = switch (existing.figuresSource) {
    DecodedFigures(:final figures) => figures,
    UnreadableFigures() => null,
  };
  final newFigures = switch (incoming.figuresSource) {
    DecodedFigures(:final figures) => figures,
    UnreadableFigures() => null,
  };
  return oldFigures != null &&
      newFigures != null &&
      figuresCanonicallyIdentical(
        oldFigures: oldFigures,
        newFigures: newFigures,
        taxonomy: shippedTaxonomies.anyForm,
      );
}

/// The id of a dance [plan] confidently matches whose figures are canonically
/// identical to its own, or `null` when there is no such dance. Every confident
/// candidate is checked, in verdict order.
///
/// For an unattended import that must not prompt but must not duplicate either
/// (the #685 rule): the ContraDB program import links its slot to this dance
/// instead of importing a second copy (INTAKE-3). Only an ambiguous verdict
/// with a confident title+author candidate qualifies; an exact re-import is the
/// caller's [OnlineImportKind.alreadyInCollection] path. A candidate that
/// cannot be loaded, or whose figures cannot be read on either side, is not a
/// match, so the caller falls back to whatever it did before.
Future<String?> confidentIdenticalMatchId(
  CompendiumRepositories repos,
  ImportRecordPlan plan,
) async {
  if (plan.verdict.kind != DedupeKind.ambiguous ||
      !plan.verdict.hasConfidentMatch) {
    return null;
  }
  // Every confident candidate, not just the first: two dances with the same
  // title and author tie on score and keep collection order, so the identical
  // one can sort behind a variation that kept the title.
  for (final candidate in plan.verdict.candidates.where((c) => c.confident)) {
    final existing = await repos.dances.getById(candidate.danceId);
    if (existing != null &&
        _figuresComparablyIdentical(existing, plan.draft.dance)) {
      return candidate.danceId;
    }
  }
  return null;
}
