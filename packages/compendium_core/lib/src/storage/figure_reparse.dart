import 'package:meta/meta.dart';

import '../model/enums.dart';
import '../model/figure.dart';
import '../model/formation.dart';
import '../model/phrase_structure.dart';
import '../taxonomy/taxonomy.dart';

/// The result of re-parsing a figure list: the (possibly rewritten) [figures]
/// and how many import-gap customs were [upgradedCount] to structured moves.
///
/// Lives in `storage/` rather than beside `reparseImportGapFigures` in
/// `imports/` so [DanceRepository]'s reparse methods can name their parameter
/// type ([FigureReparser]) without the storage layer importing the imports
/// layer; the imports layer depends on storage, not the reverse.
@immutable
class FigureReparseOutcome {
  const FigureReparseOutcome({
    required this.figures,
    required this.upgradedCount,
    this.lessonIds = const {},
  });

  /// The figure list after re-parsing. When [upgradedCount] is 0 this is the
  /// input list, unchanged (identity preserved so callers can skip writes).
  final List<Figure> figures;

  /// Number of figures that were import-gap customs at input and are now read,
  /// each counted once however many figures it became.
  final int upgradedCount;

  /// The caller's lessons that read some of those (ADR-015).
  final Set<String> lessonIds;

  bool get changed => upgradedCount > 0;
}

/// A line of a dance's own list that Re-check offers to make a heading: its
/// place in the list as re-read, where one line can have become several figures,
/// and the line as the scan found it, by which it is known again when the offer
/// is taken.
typedef HeadingOffer = ({int index, Figure line});

/// A re-parse of a figure list, supplied by the caller of the repository's
/// reparse methods (`reparseImportGapFigures` from the imports layer in the
/// app). Injected so `storage/` does not import `imports/`. [meter],
/// [phraseStructure] and [beatsPerBar] (its stated count, #2970) are the
/// dance's own, which an English line's bar range is counted by. [source] is the dance's provenance, which says how a star
/// promenade line's subject reads (#2891), and [externalId] its id there; null when
/// the dance records none.
/// [formation] is the dance's shape, which says what a trail buddy is in a
/// Caller's Box dance (#2907).
typedef FigureReparser =
    FigureReparseOutcome Function(
      List<Figure> figures, {
      Taxonomy? taxonomy,
      String? meter,
      PhraseStructure? phraseStructure,
      int? beatsPerBar,
      ProvenanceSource? source,
      String? externalId,
      FormationShape? formation,
    });
