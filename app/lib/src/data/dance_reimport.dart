import 'package:compendium_core/compendium_core.dart';

import '../search/dance_detail_data.dart';

/// Plans exactly one dance from a generic JSON payload without ever committing
/// its archive-level entities. Program-bearing archives are intentionally not a
/// valid detail re-import source. [reparse] is as in [ImportPipeline.plan].
Future<ImportRecordPlan> planSingleDanceJson(
  CompendiumRepositories repos,
  String payload, {
  FigureReparser? reparse,
}) async {
  final decoded = decodeArchive(payload);
  if (decoded.errors.any(
    (error) =>
        error.entityType == 'archive' && error.kind == ArchiveErrorKind.read,
  )) {
    throw const DanceReimportJsonException.cardinality(0);
  }
  if (decoded.archive.programs.isNotEmpty) {
    throw const DanceReimportJsonException.programArchive();
  }
  final batch =
      await ImportPipeline(
        repos.dances,
        repos.choreographers,
        difficultyLevels: repos.difficultyLevels,
      ).plan(
        GenericJsonAdapter(),
        ImportRequest(payload: payload),
        reparse: reparse,
      );
  if (batch.records.length != 1) {
    throw DanceReimportJsonException.cardinality(batch.records.length);
  }
  return batch.records.single;
}

/// Typed, presentation-safe failure for the JSON-only re-import contract.
class DanceReimportJsonException implements Exception {
  const DanceReimportJsonException.cardinality(this.count)
    : programBearing = false;
  const DanceReimportJsonException.programArchive()
    : count = 0,
      programBearing = true;

  final int count;
  final bool programBearing;
}

/// What re-importing [incoming]'s choreography over [existing] changes that
/// its preview, which shows [incoming], cannot show: the dance [form] it ends
/// as, and whether the Barnes reference, the Starts improper mark, the tempo
/// and the stated beats per bar the English dance holds are dropped (only an
/// English dance carries any of them). Null when the form stays.
///
/// Read off [withReimportedChoreography] itself, so it says exactly what the
/// commit will do. A re-import from a contra-only source onto an English dance
/// makes it contra (#2284); the maintainer chose to say so in the preview and
/// drop the two fields, not keep them (pre-release audit finding GAPC-02).
/// The tempo (#2969) and the stated beats per bar (#2970) are dropped and
/// named the same way.
typedef ReimportFormChange = ({
  DanceForm form,
  bool dropsBarnesReference,
  bool dropsImproper,
  bool dropsTempo,
  bool dropsBeatsPerBar,
});

ReimportFormChange? reimportFormChange(Dance existing, Dance incoming) {
  final after = withReimportedChoreography(
    existing,
    incoming,
    updatedAt: existing.updatedAt,
  );
  if (after.form == existing.form) return null;
  return (
    form: after.form,
    dropsBarnesReference:
        existing.barnesReference.isNotEmpty && after.barnesReference.isEmpty,
    dropsImproper: existing.formation.improper && !after.formation.improper,
    dropsTempo: existing.tempo != null && after.tempo == null,
    dropsBeatsPerBar: existing.beatsPerBar != null && after.beatsPerBar == null,
  );
}

/// Whether [draft] decoded to a figure list with nothing to dance: empty, or
/// headings, comments and diagrams alone.
///
/// Linking such a draft onto an existing dance (an import's "same dance"
/// link) would erase its transcription, so every surface that offers a link
/// asks this first. A re-import ([withReimportedChoreography]) keeps the saved
/// figures for an empty or unreadable incoming list, so for it this only
/// decides whether to tell the user the source sent no figures. An
/// *unreadable* incoming list is not figureless; an import link writes it
/// through as is (`ImportPipeline` copies the draft's `figuresSource` whole).
bool draftHasNoFigures(StructuredDraft draft) =>
    switch (draft.dance.figuresSource) {
      // Headings and comments alone are no transcription either.
      DecodedFigures(:final steps) => steps.isEmpty,
      UnreadableFigures() => false,
    };

/// Refuses an online [plan] that brought no figures.
///
/// [replaceDanceChoreography] keeps the saved figures for such a plan, so it
/// would refresh only the formation and progression and say the dance was
/// re-imported; this tells the user the source sent no figures instead, and
/// changes nothing. The common cause is The Caller's Box serving only
/// metadata for a dance without the `full` permission tier (the
/// `callersbox_search_tier` issue); a ContraDB page without a figures table
/// parses the same way. The title search hides the first case
/// (`OnlineSearchQuery.requireFigures`), but a link or id reaches any dance,
/// so every online re-import checks here. The same refusal stops an online
/// import from linking such a record onto a dance
/// (`commitPreviewedOnlinePlan`).
void rejectFigurelessReimport(ImportRecordPlan plan) {
  if (draftHasNoFigures(plan.draft)) {
    throw const DanceReimportFiguresUnavailableException();
  }
}

/// Typed, presentation-safe refusal raised by [rejectFigurelessReimport].
class DanceReimportFiguresUnavailableException implements Exception {
  const DanceReimportFiguresUnavailableException();
}

/// Builds a deliberately sparse preview for a parsed JSON dance. Its local-only
/// fields are not committed, so showing them would imply they will be replaced.
///
/// What is shown that the incoming dance does not carry is what a re-import
/// keeps: the [target]'s own authors and interpreters, and its composed and
/// interpreted dates (`withReimportedChoreography`). They are what the dance
/// reads after it, and showing the preview the way the dance page shows them
/// keeps it a preview of that page. A target with no date shows none, whatever
/// the incoming record holds. The incoming record's own credit and dates are
/// never shown, as they would read as ones the re-import applies. The names
/// also decide whether the preview is shown in larks and robins because a
/// choreographer asked for it, so that matches the dance afterwards. A dance
/// with no author is decided by its title instead, and the preview shows the
/// incoming title, so there the preview can differ from the dance afterwards.
DanceDetailData reimportPreviewData(
  Dance incoming, {
  required DanceDetailData target,
}) => DanceDetailData(
  dance: incoming,
  authorNames: const [],
  interpreterNames: const [],
  tagNames: const [],
  customFields: const [],
  relatedDanceTitles: const {},
  sourcesById: const {},
  crossRefLinker: DanceTitleLinker.build(const [], excludeId: incoming.id),
).withKeptCredit(target: target);
