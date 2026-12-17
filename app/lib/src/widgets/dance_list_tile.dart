import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/collection_tile_fields_scope.dart';
import '../data/active_dialect_scope.dart';
import '../data/canonical_discouraged_terms_scope.dart';
import '../data/require_event_date_for_history_scope.dart';
import '../data/require_performed_for_history_scope.dart';
import '../data/formation_colors_scope.dart';
import '../models/dance_list_entry.dart';
import '../search/facet_labels.dart';
import '../theme/app_spacing.dart';
import '../theme/selected_row.dart';
import '../theme/set_list_accents.dart';
import 'dance_form_icon.dart';
import 'calling_history_explanation.dart';
import 'program_status_chip.dart';
import 'right_click_menu.dart';
import 'tag_chip.dart';

/// One Collection result row: title, authors, formation chip, status/tag chips
/// and `showInList` custom fields (Phase 3.1 rendering). The tile is
/// navigation-agnostic: the caller's [onTap] decides what a tap does (the
/// Collection pushes the detail route, the program picker adds the dance,
/// selection mode toggles the row).
///
/// When [selectionMode] is true (Collection batch-tag multi-select,
/// `docs/design/ux.md` §1) the leading avatar is replaced by a [Checkbox]
/// reflecting [selectedForBatch]; the row is also marked
/// [selected] so the state is conveyed by a checkmark **and** the selected-row
/// bar (never color alone), and the trailing chevron is hidden. Tapping
/// the row (via [onTap]) toggles selection; [onLongPress] lets a caller enter
/// selection mode from a normal (non-selection) row.
class DanceListTile extends StatelessWidget {
  const DanceListTile({
    super.key,
    required this.entry,
    required this.onTap,
    this.onLongPress,
    this.selected = false,
    this.selectionMode = false,
    this.showChevron = true,
    this.selectedForBatch = false,
    this.onDelete,
    this.onDuplicate,
    this.onAddToProgram,
    this.onAddTags,
    this.onTagTap,
    this.visibleFields,
    this.reasonLine,
    this.ruleMarker,
  }) : assert(
         !selectionMode || selected == selectedForBatch,
         'In selection mode the row highlight (selected) must match the '
         'checkbox state (selectedForBatch) so the state is never ambiguous.',
       );

  final DanceListEntry entry;

  /// What tapping the row does. Required: the tile owns no navigation.
  final VoidCallback onTap;

  /// Optional long-press handler (e.g. to enter batch-selection mode).
  final VoidCallback? onLongPress;

  /// Whether this tile is the currently selected row (e.g. in split-pane mode,
  /// or the selected-for-batch row while [selectionMode] is active). A
  /// selected row has a primary bar down its left edge ([selectedRowShape])
  /// and a primary title (issue #2156).
  final bool selected;

  /// Whether the list is in batch multi-select mode. When true the leading
  /// widget is a [Checkbox] and the trailing chevron is hidden.
  final bool selectionMode;

  /// Whether to show the normal drill-in chevron. Defaults to true, so callers
  /// keep the drill-in affordance unless they opt out.
  final bool showChevron;

  /// Whether this row is currently checked in batch multi-select mode.
  final bool selectedForBatch;

  /// Soft-deletes this dance (same flow as swipe-to-delete, incl. the undo
  /// snackbar). When non-null and the row is not in [selectionMode], the
  /// trailing overflow (⋮) menu exposes a "Delete" action.
  final VoidCallback? onDelete;

  /// Duplicates this dance. When non-null (and not in [selectionMode]) the ⋮
  /// menu exposes a "Duplicate" action.
  final VoidCallback? onDuplicate;

  /// Opens the add-to-program flow for this dance. When non-null (and not in
  /// [selectionMode]) the ⋮ menu exposes an "Add to program" action.
  final VoidCallback? onAddToProgram;

  /// Opens the add-tags flow for this dance alone. When non-null (and not in
  /// [selectionMode]) the ⋮ menu exposes an "Add tags" action.
  final VoidCallback? onAddTags;

  /// Called with a tag's id when its chip is tapped, to add that tag to the
  /// Collection's Tags filter (issue #414, FIND-14). When null (e.g. the Programs dance picker) the
  /// tag chips stay non-interactive. Ignored while in [selectionMode], where
  /// the whole row drives batch selection.
  final void Function(String tagId)? onTagTap;

  /// Which data chips to render on this row. When null every chip is shown,
  /// preserving the existing behaviour at all call sites that don't opt in.
  /// The collection screen and the program picker pass
  /// [CollectionTileFieldsScope.of(context)] here.
  final Set<CollectionTileField>? visibleFields;

  /// A short line under the row's chips saying why the row is where it is:
  /// the program picker's Suggested order passes its top reasons (#2343).
  /// Null shows no line.
  final String? reasonLine;

  /// Shown above [reasonLine]: the program picker's marker on a suggested
  /// dance that would break the program's applied event rules
  /// (`SuggestionRuleMarker`, #2345). Null shows none.
  final Widget? ruleMarker;

  @override
  Widget build(BuildContext context) {
    final dance = entry.dance;
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    // Mirror the dance-detail calling history: when "Require mark-performed"
    // is on the count reflects performed-only occurrences, otherwise every
    // occurrence, and "Require an event date" leaves out undated programs —
    // so the card and the detail history never disagree. Reading the scopes
    // here (rather than at load time) keeps the chip live as either setting
    // toggles, without reloading the list.
    final calledCount = entry.callCounts.countFor(
      RequirePerformedForHistoryScope.of(context),
      requireEventDate: RequireEventDateForHistoryScope.of(context),
    );
    final calledExplanation = l10n.callingHistoryBadgeExplanation(
      l10n.collectionCalledBadgeSemantic(calledCount),
      callingHistoryPolicyLabel(
        context,
        performedOnly: RequirePerformedForHistoryScope.of(context),
        requireEventDate: RequireEventDateForHistoryScope.of(context),
      ),
    );
    // Which fields the user wants shown on this row (issue #767).
    // Null means show everything — the call site didn't opt in.
    final effectiveFields = visibleFields ?? CollectionTileField.all;
    // Per-formation label colour (issue #367): highlight the formation chip
    // only when the user explicitly overrode this shape (override-only). The
    // label text + icon stay, so colour remains a redundant cue.
    final formationColor = FormationColorsScope.of(
      context,
    )?.overrideFor(dance.formation.shape);
    final formationFg = formationColor == null
        ? null
        : readableForegroundOn(formationColor);
    final canonicalDiscouragedTerms = CanonicalDiscouragedTermsScope.of(
      context,
    );
    // Lark and robin when the dance's choreographer asked for them.
    final dialect = dialectForDance(
      (ActiveDialectScope.maybeOf(context) ?? DialectsByForm.defaults).forDance(
        dance,
      ),
      title: dance.title,
      authorNames: entry.authorNames,
    );
    final renderer = FigureRenderer(shippedTaxonomies.anyForm);
    final tile = ListTile(
      selected: selected,
      shape: selectedRowShape(context, selected: selected),
      onLongPress: onLongPress,
      leading: selectionMode
          ? Checkbox(
              key: ValueKey('batch-checkbox-${dance.id}'),
              value: selectedForBatch,
              // Toggled by tapping the row (ListTile.onTap); the checkbox
              // mirrors that so pointer taps on the box itself also work.
              onChanged: (_) => onTap(),
              semanticLabel: l10n.collectionSelectDanceLabel(dance.title),
            )
          : Tooltip(
              message: danceFormLabel(l10n, dance.form),
              child: CircleAvatar(
                radius: 20,
                backgroundColor: theme.colorScheme.secondaryContainer,
                foregroundColor: theme.colorScheme.onSecondaryContainer,
                child: DanceFormIcon(dance.form, size: 20),
              ),
            ),
      // The explicit style carries its own colour, which would hide
      // ListTile's selected colour, so the selected title is set to it here.
      title: Text(
        dance.title,
        style: theme.textTheme.titleMedium?.copyWith(
          color: selected ? theme.colorScheme.primary : null,
        ),
      ),
      subtitle: _withReasonLine(
        theme,
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xxs),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (effectiveFields.contains(CollectionTileField.authors) &&
                  entry.authorNames.isNotEmpty)
                Text(
                  joinPersonNames(entry.authorNames),
                  style: theme.textTheme.bodyMedium,
                ),
              if (effectiveFields.contains(CollectionTileField.calledCount) &&
                  calledCount > 0)
                Tooltip(
                  excludeFromSemantics: true,
                  message: calledExplanation,
                  triggerMode: onLongPress == null
                      ? null
                      : TooltipTriggerMode.manual,
                  child: Chip(
                    key: ValueKey('called-count-${dance.id}'),
                    avatar: const Icon(Icons.campaign_outlined, size: 16),
                    label: Text(
                      l10n.collectionCalledBadge(calledCount),
                      semanticsLabel: calledExplanation,
                    ),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              if (effectiveFields.contains(CollectionTileField.formation))
                Chip(
                  avatar: _formationAvatar(dance.formation, formationFg),
                  label: Text(
                    formationDisplayLabel(
                      l10n,
                      dance.formation,
                      FigureRenderer(shippedTaxonomies.anyForm),
                      dialect,
                      canonicalizeDiscouragedTerms:
                          CanonicalDiscouragedTermsScope.of(context),
                    ),
                    style: formationFg == null
                        ? null
                        : TextStyle(color: formationFg),
                  ),
                  backgroundColor: formationColor,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              if (effectiveFields.contains(CollectionTileField.status) &&
                  dance.status != DanceStatus.active)
                DanceStatusChip(status: dance.status),
              // Shown regardless of the visible-field configuration: a row whose
              // stored figures or tunes could not be decoded looks exactly like a
              // dance that simply has none, and that is the confusion this whole
              // change exists to remove (#1347). Not a status — the dance is
              // fine, its stored text is what cannot be read.
              if (dance.figuresSource is UnreadableFigures ||
                  dance.tunesSource is UnreadableTunes)
                Chip(
                  avatar: Icon(
                    Icons.report_problem_outlined,
                    size: 16,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  label: Text(l10n.danceListUnreadableBadge),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              if (effectiveFields.contains(CollectionTileField.level) &&
                  (entry.difficultyLevel ??
                          DifficultyLevel.knownForId(
                            dance.difficultyLevelId,
                          )) !=
                      null)
                Chip(
                  avatar: const Icon(
                    Icons.signal_cellular_alt_outlined,
                    size: 16,
                  ),
                  label: Text(
                    danceLevelLabel(
                      l10n,
                      entry.difficultyLevel ??
                          DifficultyLevel.knownForId(dance.difficultyLevelId)!,
                    ),
                  ),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              if (effectiveFields.contains(CollectionTileField.level) &&
                  dance.mixedLevel)
                Chip(
                  avatar: const Icon(Icons.swap_vert_outlined, size: 16),
                  label: Text(l10n.commonMixedLevel),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              if (effectiveFields.contains(CollectionTileField.level) &&
                  dance.mixer)
                Chip(
                  key: const ValueKey('mixer-chip'),
                  avatar: const Icon(Icons.sync_alt_outlined, size: 16),
                  label: Text(l10n.commonMixer),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              if (effectiveFields.contains(CollectionTileField.rating) &&
                  dance.rating != null)
                Chip(
                  key: const ValueKey('rating-indicator'),
                  avatar: const Icon(Icons.star_outline, size: 16),
                  label: Text(
                    '${dance.rating}',
                    semanticsLabel: l10n.collectionRatingSemantic(
                      dance.rating!,
                    ),
                  ),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              if (effectiveFields.contains(CollectionTileField.tags))
                for (final tag in entry.tags)
                  if (onTagTap != null && !selectionMode)
                    TagChip(
                      key: ValueKey('tag-filter-chip-${tag.id}'),
                      name: tag.name,
                      color: tag.color,
                      tooltip: l10n.commonShowDancesTaggedTooltip(tag.name),
                      dense: true,
                      onPressed: () => onTagTap!(tag.id),
                    )
                  else
                    TagChip(name: tag.name, color: tag.color, dense: true),
              if (effectiveFields.contains(CollectionTileField.customFields))
                for (final field in entry.listCustomFields)
                  Chip(
                    label: Text(
                      _renderCustomField(
                        field,
                        renderer: renderer,
                        dialect: dialect,
                        canonicalizeDiscouragedTerms: canonicalDiscouragedTerms,
                      ),
                    ),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
            ],
          ),
        ),
      ),
      isThreeLine: false,
      trailing: selectionMode ? null : _buildTrailing(l10n),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
    );
    // A right-click on the row opens the ⋮ menu ([_actionsMenu]).
    return RightClickMenu(menuKey: _actionsMenuKey, child: tile);
  }

  /// [chips] with [ruleMarker] and [reasonLine] under it, when there are.
  Widget _withReasonLine(ThemeData theme, Widget chips) {
    final reason = reasonLine;
    final marker = ruleMarker;
    if (reason == null && marker == null) return chips;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        chips,
        if (marker != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: marker,
          ),
        if (reason != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: Row(
              key: ValueKey('suggestion-reason-${entry.dance.id}'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ExcludeSemantics(
                  child: Icon(Icons.lightbulb_outline, size: 16),
                ),
                const SizedBox(width: AppSpacing.xxs),
                Expanded(child: Text(reason, style: theme.textTheme.bodySmall)),
              ],
            ),
          ),
      ],
    );
  }

  Key get _actionsMenuKey => ValueKey('dance-actions-${entry.dance.id}');

  /// The formation chip's glyph. A Becket's glyph is turned a quarter turn
  /// clockwise so a Becket chip reads differently from the other formations;
  /// every other formation keeps the canonical [formationIcon] upright.
  Widget _formationAvatar(Formation formation, Color? foreground) {
    final icon = Icon(formationIcon, size: 16, color: foreground);
    return _isBecketLabelled(formation)
        ? RotatedBox(quarterTurns: 1, child: icon)
        : icon;
  }

  /// Whether the formation chip's text reads Becket: a Becket shape, or a
  /// detail that names one (the chip shows the detail after the shape, so a
  /// longways dance detailed "Becket" reads Becket too).
  static bool _isBecketLabelled(Formation formation) {
    if (formation.shape == FormationShape.becketCw ||
        formation.shape == FormationShape.becketCcw) {
      return true;
    }
    final detail = formation.detail?.trim().toLowerCase() ?? '';
    return detail.contains('becket');
  }

  String _renderCustomField(
    ({String label, String value}) field, {
    required FigureRenderer renderer,
    required Dialect dialect,
    required bool canonicalizeDiscouragedTerms,
  }) {
    final value = canonicalizeDiscouragedTerms
        ? renderer.renderFreeTextWithCanonicalDiscouragedTerms(
            field.value,
            dialect,
          )
        : field.value;
    return '${field.label}: $value';
  }

  /// Trailing content for a normal (non-selection) row: the row action overflow
  /// (⋮) menu when any action callback is wired, followed by the optional
  /// drill-in chevron. Returns null when neither is needed.
  Widget? _buildTrailing(AppLocalizations l10n) {
    final hasActions =
        onDelete != null ||
        onDuplicate != null ||
        onAddToProgram != null ||
        onAddTags != null;
    if (!hasActions) {
      return showChevron ? const Icon(Icons.chevron_right) : null;
    }
    if (!showChevron) return _actionsMenu(l10n);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [_actionsMenu(l10n), const Icon(Icons.chevron_right)],
    );
  }

  /// A keyboard- and screen-reader-reachable "⋮" menu exposing the row actions
  /// without a swipe. Each item is a first-class [PopupMenuItem] with an
  /// icon+text [ListTile] so its label is announced by assistive tech; the
  /// button itself is labelled by its [PopupMenuButton.tooltip].
  Widget _actionsMenu(AppLocalizations l10n) {
    final dance = entry.dance;
    return PopupMenuButton<_DanceRowAction>(
      key: _actionsMenuKey,
      tooltip: l10n.collectionRowActionsSemantic(dance.title),
      icon: const Icon(Icons.more_vert),
      onSelected: (action) {
        switch (action) {
          case _DanceRowAction.duplicate:
            onDuplicate?.call();
          case _DanceRowAction.addToProgram:
            onAddToProgram?.call();
          case _DanceRowAction.addTags:
            onAddTags?.call();
          case _DanceRowAction.delete:
            onDelete?.call();
        }
      },
      itemBuilder: (context) => [
        if (onDuplicate != null)
          PopupMenuItem<_DanceRowAction>(
            key: const ValueKey('dance-action-duplicate'),
            value: _DanceRowAction.duplicate,
            child: ListTile(
              leading: const Icon(Icons.copy_all_outlined),
              title: Text(l10n.commonDuplicate),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        if (onAddToProgram != null)
          PopupMenuItem<_DanceRowAction>(
            key: const ValueKey('dance-action-add-to-program'),
            value: _DanceRowAction.addToProgram,
            child: ListTile(
              leading: const Icon(Icons.playlist_add),
              title: Text(l10n.commonAddToProgram),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        if (onAddTags != null)
          PopupMenuItem<_DanceRowAction>(
            key: const ValueKey('dance-action-add-tags'),
            value: _DanceRowAction.addTags,
            child: ListTile(
              leading: const Icon(Icons.label_outline),
              title: Text(l10n.collectionAddTags),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        if (onDelete != null) ...[
          if (onDuplicate != null ||
              onAddToProgram != null ||
              onAddTags != null)
            const PopupMenuDivider(),
          PopupMenuItem<_DanceRowAction>(
            key: const ValueKey('dance-action-delete'),
            value: _DanceRowAction.delete,
            child: ListTile(
              leading: const Icon(Icons.delete_outline),
              title: Text(l10n.commonDelete),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ],
      ],
    );
  }
}

/// Row actions exposed by [DanceListTile]'s trailing overflow (⋮) menu.
enum _DanceRowAction { duplicate, addToProgram, addTags, delete }
