import 'package:compendium_core/compendium_core.dart';

import '../../l10n/app_localizations.dart';
import '../search/facet_labels.dart';
import 'dance_source_lines.dart';
import 'program_pdf.dart';

/// The display strings a dance's card prints (issue #1434): the names given,
/// the formation, level and status labels, and the source lines.
///
/// Shared by the program exports (the figure appendix, the text card and
/// calling cards) and the Collection's batch calling cards, so the paths
/// cannot drift on how a label is derived. [authorNames] and
/// [interpreterNames] are resolved names only, never a [Choreographer] record.
/// [difficultyLevel] is the dance's level record when the caller has it;
/// otherwise a built-in level is looked up by id. [dialect] is the dance's
/// form's dialect: the formation takes the dialect its figures take.
DanceCardLabels resolveDanceCardLabels(
  AppLocalizations l10n,
  Dance dance, {
  required List<String> authorNames,
  required List<String> interpreterNames,
  required DifficultyLevel? difficultyLevel,
  required Dialect dialect,
  required FigureRenderer renderer,
  required bool canonicalizeDiscouragedTerms,
  required PublishedSource? Function(String sourceId) sourceFor,
}) {
  final String? levelLabel;
  final level =
      difficultyLevel ?? DifficultyLevel.knownForId(dance.difficultyLevelId);
  if (level != null) {
    final base = danceLevelLabel(l10n, level);
    levelLabel = dance.mixedLevel ? l10n.exportLevelWithMixed(base) : base;
  } else {
    levelLabel = dance.mixedLevel ? l10n.exportLevelMixedOnly : null;
  }
  return (
    authorNames: authorNames,
    interpreterNames: interpreterNames,
    formationLabel: formationDisplayLabel(
      l10n,
      dance.shownFormation,
      renderer,
      // The card's figures and notes take the same dialect, in
      // `DanceCardContent.build`.
      dialectForDance(dialect, title: dance.title, authorNames: authorNames),
      canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
    ),
    levelLabel: levelLabel,
    statusLabel: danceStatusLabel(l10n, dance.status),
    sourceLines: danceSourceLines(l10n, dance, sourceFor),
  );
}
