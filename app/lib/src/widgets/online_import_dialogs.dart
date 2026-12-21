import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/dance_reimport.dart';
import '../data/default_import_tags.dart';
import '../data/import_target_facts.dart';
import '../data/online_search.dart';
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';

/// Shows the resolution dialog for a confident title+author match with
/// differing figures (issue #797). Returns the chosen [DedupeResolution], or
/// `null` if the user cancelled.
///
/// [allowLink] is `false` for a record that brought no figures: "Same dance"
/// would replace the existing dance's figures with nothing, so it is not
/// offered and a note says why.
///
/// [existingDetails] is what told the existing dance apart where the user
/// chose it among same-title dances ([showOnlineImportConfidentMatchDialog]),
/// shown under the body so the question names that one ([_chosenDanceDetails]).
///
/// Shared by every interactive online-import surface ([DanceListScreen],
/// [CollectionShell], [CollectionPicker] and the incoming-dance flow in
/// `main.dart`) via [resolveAndImportOnline], so all use identical wording.
/// Add a new online-import surface? Route through [resolveAndImportOnline].
Future<DedupeResolution?> showOnlineImportVariationDialog(
  BuildContext context,
  AppLocalizations l10n, {
  required String existingTitle,
  required String existingId,
  bool allowLink = true,
  String? existingDetails,
}) => showDialog<DedupeResolution>(
  context: context,
  builder: (ctx) => AlertDialog(
    key: const ValueKey('online-import-variation-dialog'),
    title: Text(l10n.importReviewVariationTitle(existingTitle)),
    // Dance titles come from online archives — unbounded external input.
    // SingleChildScrollView prevents overflow at large text scale or
    // with unusually long titles (mirrors published_source_details_dialog.dart).
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.onlineImportVariationDialogBody(existingTitle)),
          ?_chosenDanceDetails(ctx, l10n, existingDetails),
          const SizedBox(height: 8),
          Text(
            allowLink
                ? l10n.onlineImportVariationDialogLinkWarning(existingTitle)
                : l10n.importFigurelessCannotReplace,
            key: allowLink
                ? null
                : const ValueKey('online-import-no-figures-note'),
            style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
              color: Theme.of(ctx).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        key: const ValueKey('online-import-variation-cancel'),
        onPressed: () => Navigator.of(ctx).pop(),
        child: Text(l10n.commonCancel),
      ),
      TextButton(
        key: const ValueKey('online-import-variation-as-variation'),
        onPressed: () =>
            Navigator.of(ctx).pop(DedupeResolution.variation(existingId)),
        child: Text(l10n.onlineImportVariationDialogActionVariation),
      ),
      if (allowLink)
        FilledButton(
          key: const ValueKey('online-import-variation-same-dance'),
          onPressed: () =>
              Navigator.of(ctx).pop(DedupeResolution.link(existingId)),
          child: Text(l10n.onlineImportVariationDialogActionLink),
        ),
    ],
  ),
  animationStyle: AppMotion.styleFor(context),
);

/// Shows a resolution dialog when a confident title+author match with
/// **canonically identical** figures is found during a single-dance online
/// import, and the existing collection entry came from a **different source**
/// (issue #811) or was **entered by hand** (INTAKE-5). Its body names no
/// source, so it is true of both.
///
/// Three options:
/// - **Cancel** (FilledButton, primary/safe): nothing is imported.
/// - **Same dance** (TextButton): links the existing dance to the incoming
///   online record via [DedupeResolution.link], updating its provenance.
///   **Destructive** — replaces the existing dance's title, figures, notes and
///   tags; its rating (unless the record carries one, which an online record
///   does not), its custom fields (#1890), its place in programs and its
///   calling history survive, the last two because the dance id is preserved.
/// - **Import a second copy** (TextButton): creates a new dance via
///   [DedupeResolution.duplicate] alongside the existing one.
///
/// "Import as a variation" is not offered: the figures are canonically
/// identical (same moves and order; beats and notes may differ), so a variation
/// would be indistinguishable in its figures from the original — the original
/// problem wearing a button. The user who wants both provenance records in the
/// collection can use "Import a second copy" instead.
///
/// Shared by every interactive online-import surface ([DanceListScreen],
/// [CollectionShell], [CollectionPicker] and the incoming-dance flow in
/// `main.dart`) via [resolveAndImportOnline], so all use identical wording.
/// Add a new online-import surface? Route through [resolveAndImportOnline].
///
/// [allowLink] is `false` for a record that brought no figures (both sides then
/// compare as having none): "Same dance" is not offered, as in
/// [showOnlineImportVariationDialog]. [existingDetails] is shown as there.
///
/// Returns the chosen [DedupeResolution], or `null` if the user cancelled.
Future<DedupeResolution?> showOnlineImportCrossSourceDuplicateDialog(
  BuildContext context,
  AppLocalizations l10n, {
  required String existingTitle,
  required String existingId,
  bool allowLink = true,
  String? existingDetails,
}) => showDialog<DedupeResolution>(
  context: context,
  builder: (ctx) => AlertDialog(
    key: const ValueKey('online-import-cross-source-duplicate-dialog'),
    title: Text(l10n.onlineImportCrossSourceDuplicateDialogTitle),
    // Dance titles come from online archives — unbounded external input.
    // SingleChildScrollView prevents overflow at large text scale or
    // with unusually long titles (mirrors published_source_details_dialog.dart).
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.onlineImportCrossSourceDuplicateDialogBody(existingTitle)),
          ?_chosenDanceDetails(ctx, l10n, existingDetails),
          const SizedBox(height: 8),
          Text(
            allowLink
                ? l10n.onlineImportVariationDialogLinkWarning(existingTitle)
                : l10n.importFigurelessCannotReplace,
            key: allowLink
                ? null
                : const ValueKey('online-import-no-figures-note'),
            style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
              color: Theme.of(ctx).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        key: const ValueKey('online-import-cross-source-duplicate-import-copy'),
        onPressed: () => Navigator.of(ctx).pop(DedupeResolution.duplicate()),
        child: Text(l10n.onlineImportCrossSourceDuplicateDialogActionDuplicate),
      ),
      if (allowLink)
        TextButton(
          key: const ValueKey(
            'online-import-cross-source-duplicate-same-dance',
          ),
          onPressed: () =>
              Navigator.of(ctx).pop(DedupeResolution.link(existingId)),
          child: Text(l10n.onlineImportVariationDialogActionLink),
        ),
      FilledButton(
        key: const ValueKey('online-import-cross-source-duplicate-cancel'),
        onPressed: () => Navigator.of(ctx).pop(),
        child: Text(l10n.commonCancel),
      ),
    ],
  ),
  animationStyle: AppMotion.styleFor(context),
);

/// Shows the existing dances that may be the incoming one under a differently
/// written title (issue #1907) and lets the user pick one to replace, import a
/// new dance instead, or cancel. Nothing is preselected: a possible match is
/// only ever applied by the user's tap.
///
/// [existing] pairs each candidate's id with its title, in collection order.
/// Returns [DedupeResolution.link] for a picked dance,
/// [DedupeResolution.duplicate] for a new dance, or `null` on cancel.
Future<DedupeResolution?> showOnlineImportPossibleMatchDialog(
  BuildContext context,
  AppLocalizations l10n, {
  required String incomingTitle,
  required List<({String id, String title})> existing,
}) => showDialog<DedupeResolution>(
  context: context,
  builder: (ctx) => AlertDialog(
    key: const ValueKey('online-import-possible-match-dialog'),
    title: Text(l10n.onlineImportPossibleMatchDialogTitle),
    // Titles on both sides are unbounded input; scroll rather than overflow.
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.onlineImportPossibleMatchDialogBody(incomingTitle)),
          const SizedBox(height: 8),
          for (final dance in existing)
            ListTile(
              key: ValueKey('online-import-possible-match-${dance.id}'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.swap_horiz),
              title: Text(l10n.importReviewOptionPossibleTitle(dance.title)),
              onTap: () =>
                  Navigator.of(ctx).pop(DedupeResolution.link(dance.id)),
            ),
          const SizedBox(height: 8),
          Text(
            l10n.onlineImportPossibleMatchDialogLinkWarning,
            style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
              color: Theme.of(ctx).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        key: const ValueKey('online-import-possible-match-cancel'),
        onPressed: () => Navigator.of(ctx).pop(),
        child: Text(l10n.commonCancel),
      ),
      FilledButton(
        key: const ValueKey('online-import-possible-match-new'),
        onPressed: () => Navigator.of(ctx).pop(DedupeResolution.duplicate()),
        child: Text(l10n.onlineImportPossibleMatchDialogActionNew),
      ),
    ],
  ),
  animationStyle: AppMotion.styleFor(context),
);

/// The line under a follow-up question's body that says which of several
/// same-title dances the user chose: "The one you chose: By … · N figures ·
/// From …", in the chooser's subtitle style. Null when there is nothing to
/// say.
Widget? _chosenDanceDetails(
  BuildContext context,
  AppLocalizations l10n,
  String? details,
) {
  if (details == null) return null;
  final theme = Theme.of(context);
  return Padding(
    padding: const EdgeInsets.only(top: AppSpacing.xs),
    child: Text(
      l10n.onlineImportChosenDanceDetails(details),
      key: const ValueKey('online-import-chosen-dance-details'),
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

/// The caller's answer to [showOnlineImportConfidentMatchDialog]: the dance
/// chosen to compare the incoming one with, or, when [danceId] is null, a new
/// dance.
typedef OnlineConfidentMatchChoice = ({String? danceId});

/// Shows the dances in the collection that all have the incoming dance's title
/// and author (issue #3135) and lets the user choose the one to compare it
/// with, import it as a new dance, or cancel. Nothing is preselected and
/// nothing is written: the chosen dance then gets the usual question
/// ([showOnlineImportVariationDialog] or
/// [showOnlineImportCrossSourceDuplicateDialog]), asked about that dance.
///
/// [offered] pairs each choosable dance's id with its title and, when another
/// offered dance shares its title, what tells it apart ([importTargetDetails],
/// #3119). [someWithheld] adds a note that dances which look exactly alike
/// were left out ([indistinguishableImportTargets]). When they all were,
/// [offered] is empty and the body says that none can be chosen instead of
/// asking for a choice.
///
/// Built like [showOnlineImportPossibleMatchDialog] (a list of tappable dances
/// above Cancel and **Import as a new dance**), with a trailing chevron instead
/// of its replace icon, since choosing here leads to a further question.
Future<OnlineConfidentMatchChoice?> showOnlineImportConfidentMatchDialog(
  BuildContext context,
  AppLocalizations l10n, {
  required String incomingTitle,
  required List<({String id, String title, String? details})> offered,
  required bool someWithheld,
}) => showDialog<OnlineConfidentMatchChoice>(
  context: context,
  builder: (ctx) => AlertDialog(
    key: const ValueKey('online-import-confident-match-dialog'),
    title: Text(l10n.onlineImportConfidentMatchDialogTitle),
    // Titles and credits are unbounded input; scroll rather than overflow.
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            offered.isEmpty
                ? l10n.onlineImportConfidentMatchNoneOffered(incomingTitle)
                : l10n.onlineImportConfidentMatchDialogBody(incomingTitle),
            key: offered.isEmpty
                ? const ValueKey('online-import-confident-match-none-offered')
                : null,
          ),
          const SizedBox(height: 8),
          for (final dance in offered)
            ListTile(
              key: ValueKey('online-import-confident-match-${dance.id}'),
              contentPadding: EdgeInsets.zero,
              title: Text(dance.title),
              subtitle: dance.details == null ? null : Text(dance.details!),
              // Decorative: choosing opens the next question.
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(ctx).pop((danceId: dance.id)),
            ),
          if (someWithheld && offered.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              l10n.onlineImportConfidentMatchWithheld,
              key: const ValueKey('online-import-confident-match-withheld'),
              style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                color: Theme.of(ctx).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        key: const ValueKey('online-import-confident-match-cancel'),
        onPressed: () => Navigator.of(ctx).pop(),
        child: Text(l10n.commonCancel),
      ),
      FilledButton(
        key: const ValueKey('online-import-confident-match-new'),
        onPressed: () => Navigator.of(ctx).pop((danceId: null)),
        child: Text(l10n.onlineImportPossibleMatchDialogActionNew),
      ),
    ],
  ),
  animationStyle: AppMotion.styleFor(context),
);

/// Commits [preview] through [service] and resolves the confirmation outcomes
/// interactively: [OnlineImportKind.needsConfirmation] shows
/// [showOnlineImportVariationDialog] (#797),
/// [OnlineImportKind.needsConfirmationIdentical] shows
/// [showOnlineImportCrossSourceDuplicateDialog] (#811), and
/// [OnlineImportKind.needsPossibleMatchChoice] shows
/// [showOnlineImportPossibleMatchDialog] (#1907), and
/// [OnlineImportKind.needsConfidentMatchChoice] shows
/// [showOnlineImportConfidentMatchDialog] (#3135) and then the #797 or #811
/// dialog for the chosen dance, compared with that dance
/// ([compareWithOnlineTarget]); the import is then retried with the chosen
/// [DedupeResolution], which acts on that dance's id. Every interactive online-import
/// surface calls this, so a change to the resolution policy is made once.
///
/// Returns the final [OnlineImportResult] of the import that committed, or
/// `null` when no further import was made: the user cancelled a dialog,
/// [context] was unmounted before a dialog could be shown or while it was open,
/// or the service broke its contract and returned a confirmation outcome with
/// no candidate id (asserted in debug). A result is returned even if [context]
/// unmounted while that import was in flight: the write has happened, so the
/// caller must still see its outcome (the picker relies on this).
///
/// Liveness is [BuildContext.mounted], checked before the context is handed to
/// a dialog and after the dialog closes. It is only as live as the context the
/// caller passes: a State's own context goes away with the State, while a
/// NavigatorState's context outlives a widget removed from a live route (the
/// picker passes the navigator's for that reason). A caller that also needs its
/// own staleness test (the picker's search generation) keeps it around the call.
///
/// The helper deliberately catches nothing: each caller has its own error sink
/// (snackbar, detail-pane messenger, inline picker error) and its own
/// `check_caught_error_logged` obligations. It does not touch
/// `ScaffoldMessenger` or `Navigator` either.
///
/// Every commit adds the user's default import tags (#1476), resolved
/// immediately before it.
///
/// A [preview] that brought no figures ([draftHasNoFigures]) is never offered
/// the choice to replace a dance: [commitPreviewedOnlinePlan] skips the
/// possible-match question, and the confirmation dialogs here drop "Same dance".
Future<OnlineImportResult?> resolveAndImportOnline(
  BuildContext context, {
  required OnlineSearchService service,
  required CompendiumRepositories repos,
  required OnlinePreview preview,
  required AppLocalizations l10n,
}) async {
  Future<OnlineImportResult> commit([DedupeResolution? resolution]) async =>
      service.import(
        repos,
        preview.plan,
        ambiguousResolution: resolution,
        defaultTagIds: await resolveDefaultImportTagIds(repos),
      );

  final first = await commit();
  if (first.kind == OnlineImportKind.needsPossibleMatchChoice) {
    final existing = [
      for (final id in first.possibleMatchIds)
        if ((await repos.dances.getById(id))?.title case final title?)
          (id: id, title: title),
    ];
    // Every candidate was deleted since the preview was planned: nothing is
    // left to choose between, so this is a new dance like any other.
    if (existing.isEmpty) return commit(DedupeResolution.duplicate());
    if (!context.mounted) return null;
    final resolution = await showOnlineImportPossibleMatchDialog(
      context,
      l10n,
      incomingTitle: first.title,
      existing: existing,
    );
    if (resolution == null || !context.mounted) return null;
    return commit(resolution);
  }
  final allowLink = !draftHasNoFigures(preview.plan.draft);

  // Asks the #797 (figures differ) or #811 (identical) question about
  // existing dance [existingId], then commits the answer.
  Future<OnlineImportResult?> askAbout(
    String existingId, {
    required bool identical,
    String? details,
  }) async {
    final existingTitle =
        (await repos.dances.getById(existingId))?.title ?? first.title;
    if (!context.mounted) return null;
    final resolution = identical
        ? await showOnlineImportCrossSourceDuplicateDialog(
            context,
            l10n,
            existingTitle: existingTitle,
            existingId: existingId,
            allowLink: allowLink,
            existingDetails: details,
          )
        : await showOnlineImportVariationDialog(
            context,
            l10n,
            existingTitle: existingTitle,
            existingId: existingId,
            allowLink: allowLink,
            existingDetails: details,
          );
    if (resolution == null || !context.mounted) return null;
    return commit(resolution);
  }

  if (first.kind == OnlineImportKind.needsConfidentMatchChoice) {
    final titles = <String, String>{
      for (final id in first.confidentMatchIds)
        id: ?(await repos.dances.getById(id))?.title,
    };
    // Every candidate was deleted since the preview was planned: a new dance.
    if (titles.isEmpty) return commit(DedupeResolution.duplicate());
    final String targetId;
    // What told the chosen dance apart in the chooser, for the question that
    // follows to say which one was chosen. None without a chooser.
    String? targetDetails;
    if (titles.length == 1) {
      // Deletions left one: ask about it as the single-match flow would.
      targetId = titles.keys.single;
    } else {
      // #3119's rule: what tells same-title dances apart is shown, and dances
      // that look exactly alike are not offered, since choosing between them
      // would be a guess about which one is replaced.
      final authorNames = <String, String?>{};
      final facts = <String, ImportTargetFacts?>{
        for (final id in sameTitleImportTargets(
          titles.keys,
          (id) => titles[id]!,
        ))
          id: await loadImportTargetFacts(repos, id, authorNames: authorNames),
      };
      final withheld = indistinguishableImportTargets(
        titles.keys,
        titleOf: (id) => titles[id]!,
        factsOf: (id) => facts[id],
      );
      if (!context.mounted) return null;
      final choice = await showOnlineImportConfidentMatchDialog(
        context,
        l10n,
        incomingTitle: first.title,
        offered: [
          for (final MapEntry(key: id, value: title) in titles.entries)
            if (!withheld.contains(id))
              (
                id: id,
                title: title,
                details: importTargetDetails(l10n, facts[id]),
              ),
        ],
        someWithheld: withheld.isNotEmpty,
      );
      if (choice == null || !context.mounted) return null;
      final chosen = choice.danceId;
      if (chosen == null) return commit(DedupeResolution.duplicate());
      targetId = chosen;
      targetDetails = importTargetDetails(l10n, facts[chosen]);
    }
    final comparison = await compareWithOnlineTarget(
      repos,
      preview.plan,
      targetId,
    );
    if (!context.mounted) return null;
    // The chosen dance was deleted while the dialog was open: ask again about
    // the dances that are left (none left imports a new dance). Each round
    // follows a deletion, so it ends.
    if (comparison == null) {
      return resolveAndImportOnline(
        context,
        service: service,
        repos: repos,
        preview: preview,
        l10n: l10n,
      );
    }
    return switch (comparison) {
      OnlineTargetComparison.differs => askAbout(
        targetId,
        identical: false,
        details: targetDetails,
      ),
      OnlineTargetComparison.identical => askAbout(
        targetId,
        identical: true,
        details: targetDetails,
      ),
      // The only match left is a same-source re-import whose id drifted:
      // imported without asking, as with a single match.
      OnlineTargetComparison.identicalSameSource when titles.length == 1 =>
        commit(DedupeResolution.duplicate()),
      // Chosen by the user among several: they are asked, as about any other
      // identical copy, before a second one is made.
      OnlineTargetComparison.identicalSameSource => askAbout(
        targetId,
        identical: true,
        details: targetDetails,
      ),
    };
  }

  final isVariation = first.kind == OnlineImportKind.needsConfirmation;
  final isIdentical = first.kind == OnlineImportKind.needsConfirmationIdentical;
  if (!isVariation && !isIdentical) return first;

  final existingId = first.danceId;
  // A confirmation outcome requires a candidate id; null is a service bug.
  // Assert in debug, silently cancel in release (better than crashing).
  assert(
    existingId != null,
    '${first.kind.name} must carry an existing dance id',
  );
  if (existingId == null || !context.mounted) return null;
  return askAbout(existingId, identical: isIdentical);
}
