import '../model/dance.dart';
import '../model/figure_source.dart';
import '../model/provenance.dart';
import '../storage/repositories/repositories.dart';

/// [existing] with only its choreography — figures, formation, progression
/// and the form they are written in — taken from [incoming], and an empty
/// meter or key, or the standard phrase structure, filled from it (below).
///
/// This is the whole of what a re-import changes, from every source: the
/// detail screen's **Re-import choreography** and the import review's
/// **Re-import onto** row alike (maintainer decisions, 2026-10-29 and
/// 2026-10-30, INTAKE-7: "Your own ratings, tags and notes are never
/// overwritten by a re-import"). Title, authors, notes, walkthrough, status,
/// rating, tags, links, tunes, custom fields, citations and every other field
/// stay as [existing] has them. [provenance], when given, replaces the
/// existing provenance; otherwise it is kept.
///
/// [alsoTitleAndCredit] also takes [incoming]'s title and authors (its
/// `authorIds`, which the caller has already resolved to this library's
/// choreographers). The import review offers it per re-import row, off by
/// default (maintainer decision, 2026-10-30: "Ask per import"). An incoming
/// empty credit keeps the existing one: a source that sent no credit must not
/// erase the dance's. (A [Dance] title is never blank.)
///
/// An incoming transcription that is unreadable, or decoded to no figures,
/// keeps the existing one whole, an unreadable one included: a source that
/// sent no usable figures (The Caller's Box withholds them below its `full`
/// permission tier) must not erase the dance's transcription.
///
/// Figures and formation are expressed in their dance form's taxonomy (a
/// contra move or an ECD figure, a contra shape or an ECD shape), so the
/// form travels with them: when [incoming]'s figures are taken, its form is
/// too, and a dance re-imported as English from a file first imported as
/// contra becomes English. When they are not taken and the forms differ, the
/// existing formation is kept as well, so a dance never pairs one form's
/// shape with the other form's figures. (ADR-006 W6, part 3.)
///
/// An English dance's figures are counted in bars of its meter where it
/// states no beats per bar, so when the incoming figures are taken and the
/// existing dance has no meter (or no key), the incoming one fills it: a dance imported as contra keeps its
/// Music only as a note, and re-imported as English it would otherwise count
/// its bars at two beats where the source counted three. A meter or key the
/// existing dance already has is the person's and stays.
///
/// The phrases those figures are counted against travel with them the same
/// way: when the incoming figures are taken and the existing dance has the
/// standard phrase structure (stored as `''`) and states no beats per bar
/// (`Dance.beatsPerBar`, #2970), the incoming structure replaces it, with the
/// incoming dance's count, so a dance in 3/2 counts its phrases in 3-beat bars
/// (`4*8*3`) as a fresh import of it would. The structure and the count
/// travel together, since the count sets the structure's beats per bar: a
/// dance with a structure of its own (one the person set, or an earlier
/// import's), or a count of its own, keeps both of its own. A form change
/// away from English drops the count, as the [Dance] constructor clears it.
Dance withReimportedChoreography(
  Dance existing,
  Dance incoming, {
  required DateTime updatedAt,
  Provenance? provenance,
  bool alsoTitleAndCredit = false,
}) {
  final incomingFigures = switch (incoming.figuresSource) {
    // Headings and comments alone are no transcription to replace one with.
    DecodedFigures(:final figures, :final steps) when steps.isNotEmpty =>
      figures,
    _ => null,
  };
  final keepsForm = incomingFigures == null && incoming.form != existing.form;
  // The incoming phrase structure and stated beats per bar travel together
  // (#2970): taken only onto the standard structure of a dance that states no
  // count, so a count is never left over a structure it did not set.
  final takesStructure =
      incomingFigures != null &&
      existing.phraseStructure.raw.isEmpty &&
      existing.beatsPerBar == null;
  return existing.copyWith(
    // `null` keeps the existing value.
    title: alsoTitleAndCredit ? incoming.title : null,
    authorIds: alsoTitleAndCredit && incoming.authorIds.isNotEmpty
        ? incoming.authorIds
        : null,
    // `null` keeps the existing `figuresSource`, whatever it holds.
    figures: incomingFigures,
    form: incomingFigures == null ? null : incoming.form,
    meter: incomingFigures != null && existing.meter.isEmpty
        ? incoming.meter
        : null,
    musicalKey: incomingFigures != null && existing.musicalKey.isEmpty
        ? incoming.musicalKey
        : null,
    phraseStructure: takesStructure ? incoming.phraseStructure.raw : null,
    beatsPerBar: takesStructure ? incoming.beatsPerBar : null,
    formation: keepsForm
        ? null
        : incoming.form == existing.form
        ? incoming.formation.keepingFieldsOf(existing.formation)
        : incoming.formation,
    progression: incoming.progression,
    provenance: provenance ?? existing.provenance,
    updatedAt: updatedAt,
  );
}

/// The outcome of [replaceDanceChoreography].
enum DanceReimportResult { replaced, targetMissing, targetChanged }

/// The safe, deliberately narrow update used by the detail-screen re-import.
///
/// Replaces only the choreography of [targetDanceId] (see
/// [withReimportedChoreography]), and only if it is still the version the user
/// previewed: a dance deleted or edited since then is reported, not written.
Future<DanceReimportResult> replaceDanceChoreography(
  CompendiumRepositories repos, {
  required String targetDanceId,
  required Dance incoming,
  required DateTime expectedUpdatedAt,
  DateTime? now,
}) async {
  return repos.db.transaction(() async {
    final existing = await repos.dances.getById(targetDanceId);
    if (existing == null) return DanceReimportResult.targetMissing;
    if (existing.updatedAt != expectedUpdatedAt) {
      return DanceReimportResult.targetChanged;
    }
    // Deliberately no `localUserEdit`, even though the user asked for this.
    // sync-spec §6.8 gates a held tombstone's cancellation on the write's
    // provenance, and provenance is about where the *content* comes from, not
    // about who pressed the button: the fields written here are the source's
    // choreography, not anything the user authored. Cancelling a peer's
    // deletion on the strength of imported content is the asymmetry ADR-004
    // ranks worst. Editing the dance afterwards still cancels the hold,
    // because that write is authored.
    await repos.dances.update(
      withReimportedChoreography(
        existing,
        incoming,
        updatedAt: now ?? DateTime.now().toUtc(),
      ),
    );
    return DanceReimportResult.replaced;
  });
}
