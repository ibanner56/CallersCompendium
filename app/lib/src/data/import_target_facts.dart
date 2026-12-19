import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart';

import '../../l10n/app_localizations.dart';
import 'import_error_labels.dart' show provenanceSourceLabel;

// What tells apart two existing dances an import offers as targets under the
// same title (#3119 F26): their credit, figure count and source. Shared by the
// import review screen and the single-dance online import's resolution
// dialogs (#3135), so both say the same thing the same way and withhold the
// same targets.

/// The key under which two targets' titles would read alike on screen
/// (#3119 F26): as written, with runs of spaces folded to one and the ends
/// trimmed. Titles that read differently ("A1 Reel" and "A-1 Reel") are
/// told apart by their labels already.
String importTargetSameTitleKey(String title) =>
    title.trim().replaceAll(_spaceRunRe, ' ');

final RegExp _spaceRunRe = RegExp(r'\s+');

/// The ids among [ids] whose title ([titleOf]) another id in [ids] shares
/// ([importTargetSameTitleKey]): the targets whose facts must be loaded to
/// tell them apart. Empty in the common case of no shared title.
Set<String> sameTitleImportTargets(
  Iterable<String> ids,
  String Function(String id) titleOf,
) {
  final byTitle = <String, List<String>>{};
  for (final id in ids) {
    (byTitle[importTargetSameTitleKey(titleOf(id))] ??= []).add(id);
  }
  return {
    for (final group in byTitle.values)
      if (group.length > 1) ...group,
  };
}

/// Loads the [ImportTargetFacts] of dance [id], or null when it is gone.
/// [authorNames] caches choreographer id → name across calls.
Future<ImportTargetFacts?> loadImportTargetFacts(
  CompendiumRepositories repos,
  String id, {
  Map<String, String?>? authorNames,
}) async {
  final cache = authorNames ?? <String, String?>{};
  final dance = await repos.dances.getById(id);
  if (dance == null) return null;
  final names = <String>[];
  for (final authorId in dance.authorIds) {
    final name = cache.containsKey(authorId)
        ? cache[authorId]
        : cache[authorId] = (await repos.choreographers.getById(
            authorId,
          ))?.name;
    if (name != null && name.trim().isNotEmpty) names.add(name.trim());
  }
  return ImportTargetFacts(
    authorNames: names,
    figureCount: switch (dance.figuresSource) {
      DecodedFigures(:final figures) => figures.length,
      UnreadableFigures() => null,
    },
    source: dance.provenance?.source,
  );
}

/// What tells a target with [facts] apart from another offered under the same
/// title (#3119 F26): "By … · N figures · From …", in the order and wording
/// the import review's row details use. Null when [facts] is null (the target
/// shares its title with no other) or holds nothing to show.
String? importTargetDetails(AppLocalizations l10n, ImportTargetFacts? facts) {
  if (facts == null) return null;
  final authors = joinPersonNames(
    facts.authorNames,
    separator: l10n.commonListSeparator,
  );
  final details = [
    if (authors.isNotEmpty) l10n.importReviewMetadataAuthor(authors),
    if (facts.figureCount case final count?)
      l10n.importReviewCandidateFigures(count),
    if (facts.source case final source?)
      l10n.importReviewMetadataSource(provenanceSourceLabel(l10n, source)),
  ];
  return details.isEmpty ? null : details.join(' · ');
}

/// The targets among [ids] that cannot be told apart (#3119 F26): two or more
/// sharing a title ([importTargetSameTitleKey] of [titleOf]) and every fact
/// [importTargetDetails] shows. When the facts ([factsOf]) of any target in a
/// same-title group could not be loaded, the whole group is withheld, since
/// nothing on screen would tell its options apart. A choice between options
/// that read alike would be a guess about which dance is overwritten, so
/// callers offer none of these to replace, link to or vary.
Set<String> indistinguishableImportTargets(
  Iterable<String> ids, {
  required String Function(String id) titleOf,
  required ImportTargetFacts? Function(String id) factsOf,
}) {
  final byTitle = <String, List<String>>{};
  for (final id in ids) {
    (byTitle[importTargetSameTitleKey(titleOf(id))] ??= []).add(id);
  }
  final withheld = <String>{};
  for (final group in byTitle.values) {
    if (group.length < 2) continue;
    if (group.any((id) => factsOf(id) == null)) {
      withheld.addAll(group);
      continue;
    }
    final byIdentity = <String, List<String>>{};
    for (final id in group) {
      (byIdentity[factsOf(id)!.identity] ??= []).add(id);
    }
    for (final same in byIdentity.values) {
      if (same.length > 1) withheld.addAll(same);
    }
  }
  return withheld;
}

/// The facts an import shows to tell apart two existing dances it offers
/// under the same title (#3119 F26). [figureCount] is null when the dance's
/// figures cannot be read.
@immutable
class ImportTargetFacts {
  const ImportTargetFacts({
    required this.authorNames,
    required this.figureCount,
    required this.source,
  });

  final List<String> authorNames;
  final int? figureCount;
  final ProvenanceSource? source;

  /// Equal for two dances whose details read alike.
  String get identity => [
    ...authorNames,
    '${figureCount ?? ''}',
    source?.name ?? '',
  ].join('\u0000');
}
