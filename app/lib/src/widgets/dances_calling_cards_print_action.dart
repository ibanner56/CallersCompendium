import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/active_dialect_scope.dart';
import '../data/calling_card_settings_scope.dart';
import '../data/canonical_discouraged_terms_scope.dart';
import '../data/dance_share_fields_scope.dart';
import '../data/numbered_part_headings_scope.dart';
import '../data/repositories_scope.dart';
import '../data/user_figures_scope.dart';
import '../export/calling_card_pdf.dart';
import '../export/dance_card_labels.dart';
import '../utils/safe_name.dart';
import 'calling_card_print.dart';
import 'calling_card_sheets_prompt_dialog.dart';
import 'dance_export_actions.dart' show PdfLayouter;
import 'export_guard.dart';

/// Prints one calling card for each of [danceIds], as the Collection's
/// selection holds them (dances the current search hides included).
///
/// First asks whether to tile the cards several to a page or print one per
/// page ([CallingCardSheetsPromptDialog]); cancelling prints nothing. The
/// cards are in title order, as **Export as CSV** sorts its rows, and carry no
/// number: a selection has no set-list order. A dance deleted since it was
/// selected is left out; with none left nothing prints, and a snack bar says
/// so. While one run is under way, from the prompt until the print dialog
/// closes, another call returns at once.
///
/// Author and interpreter names are those of the people in the collection; a
/// person in Recently deleted is left out, as the dance's own screen and the
/// CSV export leave them out.
///
/// Everything read from [context] is resolved after the prompt and before the
/// first load, behind a `mounted` check. [pdfLayouter] is
/// [printCallingCards]'s test seam.
Future<void> printDancesCallingCards(
  BuildContext context, {
  required Iterable<String> danceIds,
  required String source,
  PdfLayouter? pdfLayouter,
}) async {
  final ids = danceIds.toList();
  if (ids.isEmpty || _printInFlight) return;
  _printInFlight = true;
  try {
    await _printDancesCallingCards(
      context,
      ids: ids,
      source: source,
      pdfLayouter: pdfLayouter,
    );
  } finally {
    _printInFlight = false;
  }
}

/// Whether a selection's calling cards are being printed, from the prompt
/// until the print dialog closes. One runs at a time: the selection menu
/// stays usable meanwhile, and a second run would load every dance again and
/// open a second print dialog.
bool _printInFlight = false;

Future<void> _printDancesCallingCards(
  BuildContext context, {
  required List<String> ids,
  required String source,
  PdfLayouter? pdfLayouter,
}) async {
  final onSheets = await CallingCardSheetsPromptDialog.show(
    context,
    initialOnSheets: CallingCardSettingsScope.of(context).onSheets,
  );
  if (onSheets == null || !context.mounted) return;

  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  final repos = RepositoriesScope.of(context);
  final dialects =
      ActiveDialectScope.maybeOf(context) ?? DialectsByForm.defaults;
  final renderer = UserFiguresScope.rendererOf(context);
  final canonicalize = CanonicalDiscouragedTermsScope.of(context);
  final numberedPartHeadings = NumberedPartHeadingsScope.of(context);
  final fields = DanceShareFieldsScope.of(context);
  final settings = CallingCardSettingsScope.of(
    context,
  ).copyWith(onSheets: onSheets);
  final failure = l10n.collectionPrintCallingCardsError;

  await guardExport(messenger, failure, () async {
    final dances = await repos.dances.getByIds(ids);
    if (dances.isEmpty) {
      // Every selected dance was deleted since it was selected (here, or on
      // another device and synced in).
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.collectionPrintCallingCardsNoneLeft)),
      );
      return;
    }
    final people = {
      for (final c in await repos.choreographers.listAll()) c.id: c.name,
    };
    final sources = {
      for (final s in await repos.publishedSources.listAll()) s.id: s,
    };
    final levels = {
      for (final l in await repos.difficultyLevels.listAll()) l.id: l,
    };
    final entries = callingCardEntriesForDances(
      dances,
      l10n: l10n,
      peopleNames: people,
      sourcesById: sources,
      levelsById: levels,
      dialects: dialects,
      renderer: renderer,
      canonicalizeDiscouragedTerms: canonicalize,
    );
    await printCallingCards(
      messenger: messenger,
      l10n: l10n,
      jobName: entries.length == 1
          ? sanitizeExportName(entries.single.dance.title, fallback: 'dance')
          : sanitizeExportName(
              l10n.callingCardsPrintJobName,
              fallback: 'calling-cards',
            ),
      entries: entries,
      settings: settings,
      dialects: dialects,
      renderer: renderer,
      fields: fields,
      canonicalizeDiscouragedTerms: canonicalize,
      numberedPartHeadings: numberedPartHeadings,
      failureMessage: failure,
      source: source,
      pdfLayouter: pdfLayouter,
    );
  }, source: source);
}

/// One numberless calling card per dance in [dances], in title order (accents
/// folded, as the Collection and **Export as CSV** sort; ties by id).
///
/// [peopleNames] maps a person's id to their name: an author or interpreter
/// missing from it, or with an empty name, is left off the card.
/// [sourcesById] and [levelsById] resolve citations and levels, as
/// [resolveDanceCardLabels] describes.
List<CallingCardEntry> callingCardEntriesForDances(
  Iterable<Dance> dances, {
  required AppLocalizations l10n,
  required Map<String, String> peopleNames,
  required Map<String, PublishedSource> sourcesById,
  required Map<String, DifficultyLevel> levelsById,
  required DialectsByForm dialects,
  required FigureRenderer renderer,
  required bool canonicalizeDiscouragedTerms,
}) {
  List<String> names(List<String> personIds) => [
    for (final id in personIds)
      if (peopleNames[id] case final String name when name.isNotEmpty) name,
  ];
  final sorted = [...dances]
    ..sort((a, b) {
      final byTitle = foldForTitleMatch(
        a.title,
      ).compareTo(foldForTitleMatch(b.title));
      return byTitle != 0 ? byTitle : a.id.compareTo(b.id);
    });
  return [
    for (final dance in sorted)
      CallingCardEntry(
        dance: dance,
        labels: resolveDanceCardLabels(
          l10n,
          dance,
          authorNames: names(dance.authorIds),
          interpreterNames: names(dance.interpreterIds),
          difficultyLevel: levelsById[dance.difficultyLevelId],
          dialect: dialects.wordingForDance(dance),
          renderer: renderer,
          canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
          sourceFor: (id) => sourcesById[id],
        ),
      ),
  ];
}
