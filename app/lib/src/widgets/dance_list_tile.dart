import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/collection_tile_fields_scope.dart';
import '../data/active_dialect_scope.dart';
import '../data/canonical_discouraged_terms_scope.dart';
import '../data/require_event_date_for_history_scope.dart';
import '../data/require_performed_for_history_scope.dart';
import '../data/track_history_for_all_callers_scope.dart';
import '../data/formation_colors_scope.dart';
import '../models/dance_list_entry.dart';
import '../search/facet_labels.dart';
import '../theme/app_spacing.dart';
import '../theme/selected_row.dart';
import '../theme/state_fills.dart';
import '../theme/wcag.dart';
import 'dance_form_avatar.dart';
import 'dance_row_chip_line.dart';
import 'calling_history_explanation.dart';
import 'program_status_chip.dart';
import 'right_click_menu.dart';
import 'tag_chip.dart';

export 'dance_row_chip_line.dart' show DanceRowExpansion;

/// One Collection result row, laid out to compare at a glance (#3095): a title
/// line (the title, the status chip and the "can't be read" warning), one
/// line of the details you only read as plain text (authors, formation,
/// level, mixed level, mixer, rating), and one line of the chips you act on
/// (×N, tags, `showInList` custom fields) that folds what does not fit into
/// "+N more". Each value follows its [visibleFields] group.
///
/// A tap on a chip that is a button does that chip's job; a tap anywhere else
/// on the row does [onTap] (#3101, maintainer decision). The caller decides
/// what that is: the Collection pushes the detail route, the program picker
/// adds the dance, selection mode toggles the row. ×N is such a button
/// wherever the row is not in [selectionMode]: it opens "About calling
/// history".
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
    this.expansion,
  }) : assert(
         !selectionMode || selected == selectedForBatch,
         'In selection mode the row highlight (selected) must match the '
         'checkbox state (selectedForBatch) so the state is never ambiguous.',
       );

  final DanceListEntry entry;

  /// What tapping the row does, anywhere but on a button chip. Required: the
  /// tile never opens the dance itself.
  final VoidCallback onTap;

  /// Optional long-press handler (e.g. to enter batch-selection mode). When
  /// set, a long press on the dance-form circle or the ×N chip reaches it too:
  /// neither shows its tooltip instead (#3101).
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

  /// Which rows have their chip line opened past "+N more", kept by the
  /// screen so it follows the dance through scrolling, re-sorting and
  /// filtering. Null lets the row keep it itself, still by dance ID, for as
  /// long as the row is built.
  final DanceRowExpansion? expansion;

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
    final performedOnly = RequirePerformedForHistoryScope.of(context);
    final requireEventDate = RequireEventDateForHistoryScope.of(context);
    final trackAllCallers = TrackHistoryForAllCallersScope.of(context);
    final calledCount = entry.callCounts.countFor(
      performedOnly,
      requireEventDate: requireEventDate,
    );
    // Which fields the user wants shown on this row (issue #767).
    // Null means show everything — the call site didn't opt in.
    final effectiveFields = visibleFields ?? CollectionTileField.all;
    // Per-formation label colour (issue #367), only when the user explicitly
    // overrode this shape (override-only) and only while the row writes the
    // formation, so colour is never the only cue: [_formationColourCue]
    // decides where the row shows it.
    final formationCue = _formationColourCue(
      theme,
      effectiveFields.contains(CollectionTileField.formation)
          ? FormationColorsScope.of(context)?.overrideFor(dance.formation.shape)
          : null,
    );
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
    final unreadable =
        dance.figuresSource is UnreadableFigures ||
        dance.tunesSource is UnreadableTunes;
    final showStatus =
        effectiveFields.contains(CollectionTileField.status) &&
        dance.status != DanceStatus.active;

    // Title line: the title, then the chips that say something is unusual
    // about the dance as a whole. A long title wraps; the chips follow it.
    final titleLine = Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xxs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        // The explicit style carries its own colour, which would hide
        // ListTile's selected colour, so the selected title is set to it here.
        Text(
          dance.title,
          style: theme.textTheme.titleMedium?.copyWith(
            color: selected ? theme.colorScheme.primary : null,
          ),
        ),
        if (showStatus) DanceStatusChip(status: dance.status),
        // Shown regardless of the visible-field configuration: a row whose
        // stored figures or tunes could not be decoded looks exactly like a
        // dance that simply has none, and that is the confusion this whole
        // change exists to remove (#1347). Not a status — the dance is
        // fine, its stored text is what cannot be read.
        if (unreadable)
          Chip(
            key: ValueKey('unreadable-${dance.id}'),
            avatar: Icon(
              Icons.report_problem_outlined,
              size: 16,
              color: theme.colorScheme.error,
            ),
            label: Text(l10n.danceListUnreadableBadge),
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
      ],
    );

    // Detail line: what you only read, as one line of text (#3095).
    final level =
        entry.difficultyLevel ??
        DifficultyLevel.knownForId(dance.difficultyLevelId);
    final details = <_Detail>[
      if (effectiveFields.contains(CollectionTileField.authors) &&
          entry.authorNames.isNotEmpty)
        _detail(joinPersonNames(entry.authorNames)),
      if (effectiveFields.contains(CollectionTileField.formation))
        _detail(
          formationDisplayLabel(
            l10n,
            dance.shownFormation,
            renderer,
            dialect,
            canonicalizeDiscouragedTerms: canonicalDiscouragedTerms,
          ),
          lead: formationCue.beforeFormation,
        ),
      if (effectiveFields.contains(CollectionTileField.level) && level != null)
        _detail(danceLevelLabel(l10n, level)),
      if (effectiveFields.contains(CollectionTileField.level) &&
          dance.mixedLevel)
        _detail(l10n.commonMixedLevel),
      if (effectiveFields.contains(CollectionTileField.level) && dance.mixer)
        _detail(l10n.commonMixer),
      if (effectiveFields.contains(CollectionTileField.rating) &&
          dance.rating != null)
        _detail(
          '${dance.rating}',
          spoken: l10n.collectionRatingSemantic(dance.rating!),
          star: true,
        ),
    ];

    // Chip line: what you act on, each its own target (#3095). The ×N chip
    // leads it, then the tags, then the list-enabled custom fields.
    final chips = <DanceRowChip>[
      if (effectiveFields.contains(CollectionTileField.calledCount) &&
          calledCount > 0)
        DanceRowChip(
          label: l10n.collectionCalledBadge(calledCount),
          spoken: l10n.collectionCalledBadgeSemantic(calledCount),
          hasAvatar: true,
          chip: _calledChip(
            l10n,
            count: calledCount,
            explanation: l10n.callingHistoryBadgeExplanation(
              l10n.collectionCalledBadgeSemantic(calledCount),
              callingHistoryPolicyLabel(
                context,
                performedOnly: performedOnly,
                requireEventDate: requireEventDate,
                trackAllCallers: trackAllCallers,
              ),
            ),
            onPressed: selectionMode
                ? null
                : () => showCallingHistoryExplanation(
                    context,
                    performedOnly: performedOnly,
                    requireEventDate: requireEventDate,
                    trackAllCallers: trackAllCallers,
                  ),
          ),
        ),
      if (effectiveFields.contains(CollectionTileField.tags))
        for (final tag in entry.tags)
          DanceRowChip(
            label: tag.name,
            spoken: tag.name,
            hasAvatar: true,
            chip: onTagTap != null && !selectionMode
                ? TagChip(
                    key: ValueKey('tag-filter-chip-${tag.id}'),
                    name: tag.name,
                    color: tag.color,
                    tooltip: l10n.commonShowDancesTaggedTooltip(tag.name),
                    dense: true,
                    onPressed: () => onTagTap!(tag.id),
                  )
                : TagChip(
                    key: ValueKey('tag-chip-${tag.id}'),
                    name: tag.name,
                    color: tag.color,
                    dense: true,
                  ),
          ),
      if (effectiveFields.contains(CollectionTileField.customFields))
        for (final field in entry.listCustomFields)
          () {
            final text = _renderCustomField(
              field,
              renderer: renderer,
              dialect: dialect,
              canonicalizeDiscouragedTerms: canonicalDiscouragedTerms,
            );
            return DanceRowChip(
              label: text,
              spoken: text,
              hasAvatar: false,
              chip: Chip(
                label: Text(text),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            );
          }(),
    ];

    final lines = <Widget>[
      if (details.isNotEmpty) _detailLine(theme, l10n, details),
      if (chips.isNotEmpty)
        Padding(
          padding: EdgeInsets.only(top: details.isEmpty ? 0 : AppSpacing.xxs),
          child: DanceRowChipLine(
            danceId: dance.id,
            danceTitle: dance.title,
            chips: chips,
            expansion: expansion,
          ),
        ),
    ];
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
              // A long press here belongs to the row when it has a use for it
              // (#3101, maintainer decision); hovering still names the form.
              triggerMode: onLongPress == null
                  ? null
                  : TooltipTriggerMode.manual,
              child: DanceFormAvatar(
                form: dance.form,
                fill: formationCue.avatarFill,
                ringKey: ValueKey('formation-ring-${dance.id}'),
              ),
            ),
      title: titleLine,
      subtitle: lines.isEmpty && reasonLine == null && ruleMarker == null
          ? null
          : _withReasonLine(
              theme,
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xxs),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: lines,
                ),
              ),
            ),
      isThreeLine: false,
      trailing: selectionMode ? null : _buildTrailing(context, l10n),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
    );
    // A right-click on the row opens the ⋮ menu ([_actionsMenu]).
    return RightClickMenu(menuKey: _actionsMenuKey, child: tile);
  }

  /// The ×N chip. A button that opens "About calling history" when
  /// [onPressed] is given, at the tag chips' size; a plain chip otherwise.
  ///
  /// [explanation] is its hover tooltip. As a button it never shows that on a
  /// long press, which belongs to what is around it: multi-select in the
  /// Collection, the preview hold in a picker that has one. A plain chip has no other way to show it to
  /// touch, so there a long press does, unless the row wants it. A screen
  /// reader hears only the count, once: the rule is in the dialog.
  Widget _calledChip(
    AppLocalizations l10n, {
    required int count,
    required String explanation,
    required VoidCallback? onPressed,
  }) {
    final key = ValueKey('called-count-${entry.dance.id}');
    const avatar = Icon(Icons.campaign_outlined, size: 16);
    final label = Text(
      l10n.collectionCalledBadge(count),
      semanticsLabel: l10n.collectionCalledBadgeSemantic(count),
    );
    return Tooltip(
      excludeFromSemantics: true,
      message: explanation,
      triggerMode: onPressed == null && onLongPress == null
          ? null
          : TooltipTriggerMode.manual,
      child: onPressed == null
          ? Chip(
              key: key,
              avatar: avatar,
              label: label,
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            )
          : ActionChip(
              key: key,
              avatar: avatar,
              // The hint joins the chip's own node, so it is still one stop.
              label: Semantics(hint: l10n.callingHistoryAbout, child: label),
              onPressed: onPressed,
            ),
    );
  }

  static _Detail _detail(
    String text, {
    String? spoken,
    InlineSpan? lead,
    bool star = false,
  }) => (text: text, spoken: spoken ?? text, lead: lead, star: star);

  /// The detail line's colour: the theme's secondary text colour where it
  /// reads at 4.5:1 on every background a row sits on (a screen, a surface,
  /// a modal sheet), plain or under the keyboard-focus fill; otherwise
  /// the primary text colour. Every bundled theme reads there
  /// (`state_fills_contrast_test.dart`); a custom theme's secondary text may
  /// not, even at rest.
  static Color _detailColor(ThemeData theme) {
    final scheme = theme.colorScheme;
    final secondary = scheme.onSurfaceVariant;
    for (final ground in [
      theme.scaffoldBackgroundColor,
      scheme.surface,
      scheme.surfaceContainerLow,
    ]) {
      for (final background in [
        ground,
        Color.alphaBlend(theme.focusColor, ground),
      ]) {
        if (Wcag.contrastRatio(secondary, background) < Wcag.aaText) {
          return scheme.onSurface;
        }
      }
    }
    return secondary;
  }

  /// Where and how the row shows a formation colour the user chose (#367),
  /// or nothing when [override] is null (#3095, maintainer decision). On a
  /// normal row the leading dance-form circle fills with it
  /// ([DanceFormAvatar] draws the fill, glyph and ring). In batch selection
  /// the circle is a checkbox, so a small dot before the formation's name
  /// carries it instead. The
  /// formation is always written in the line's own colour, so contrast is
  /// unchanged and the colour is never the only cue. The tile reads the
  /// override nowhere else.
  _FormationCue _formationColourCue(ThemeData theme, Color? override) {
    if (override == null) {
      return (beforeFormation: null, avatarFill: null);
    }
    if (!selectionMode) {
      return (beforeFormation: null, avatarFill: override);
    }
    return (
      beforeFormation: WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(end: AppSpacing.xxs),
          child: Container(
            key: ValueKey('formation-swatch-${entry.dance.id}'),
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: override,
              shape: BoxShape.circle,
              // The edge [DanceFormAvatar]'s ring has, for the same reason:
              // it reads at 3:1 on every row background in every theme.
              border: Border.all(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        ),
      ),
      avatarFill: null,
    );
  }

  /// The details you only read, joined by " · " on one line that wraps at
  /// word breaks and is never cut short. A screen reader hears them as a list,
  /// the rating spelled out. A value may be led by a span (a formation
  /// colour's cue, [_formationColourCue]); the text keeps the line's colour.
  Widget _detailLine(
    ThemeData theme,
    AppLocalizations l10n,
    List<_Detail> details,
  ) {
    final style = theme.textTheme.bodyMedium?.copyWith(
      color: _detailColor(theme),
    );
    final spans = <InlineSpan>[];
    for (final (i, d) in details.indexed) {
      if (i > 0) spans.add(const TextSpan(text: _detailSeparator));
      if (d.lead case final lead?) spans.add(lead);
      if (d.star) {
        // The bundled fonts have no ★, so the star is the icon the rating
        // has always shown, scaled with the text.
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSpacing.xxxs),
              child: Icon(
                Icons.star,
                key: ValueKey('rating-star-${entry.dance.id}'),
                size: style?.fontSize ?? 14,
                applyTextScaling: true,
                color: style?.color,
              ),
            ),
          ),
        );
      }
      spans.add(TextSpan(text: d.text));
    }
    return Text.rich(
      TextSpan(children: spans),
      key: ValueKey('dance-row-details-${entry.dance.id}'),
      style: style,
      semanticsLabel: [
        for (final d in details) d.spoken,
      ].join(l10n.commonListSeparator),
    );
  }

  static const _detailSeparator = ' · ';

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
  Widget? _buildTrailing(BuildContext context, AppLocalizations l10n) {
    final hasActions =
        onDelete != null ||
        onDuplicate != null ||
        onAddToProgram != null ||
        onAddTags != null;
    if (!hasActions) {
      return showChevron ? const Icon(Icons.chevron_right) : null;
    }
    if (!showChevron) return _actionsMenu(context, l10n);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [_actionsMenu(context, l10n), const Icon(Icons.chevron_right)],
    );
  }

  /// A keyboard- and screen-reader-reachable "⋮" menu exposing the row actions
  /// without a swipe. Each item is a first-class [PopupMenuItem] with an
  /// icon+text [ListTile] so its label is announced by assistive tech; the
  /// button itself is labelled by its [PopupMenuButton.tooltip].
  Widget _actionsMenu(BuildContext context, AppLocalizations l10n) {
    final dance = entry.dance;
    return PopupMenuButton<_DanceRowAction>(
      style: menuButtonStyle(context),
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

/// One value on the detail line: its text, what a screen reader hears for
/// it, a span that leads it (a formation colour's cue), and whether a star
/// leads it (the rating).
typedef _Detail = ({String text, String spoken, InlineSpan? lead, bool star});

/// How the row shows a formation colour ([DanceListTile._formationColourCue]):
/// a span before the formation's name (batch selection), or the leading
/// circle's fill (a normal row; [DanceFormAvatar] picks the glyph colour).
/// Each is null where the row shows no colour.
typedef _FormationCue = ({InlineSpan? beforeFormation, Color? avatarFill});

/// Row actions exposed by [DanceListTile]'s trailing overflow (⋮) menu.
enum _DanceRowAction { duplicate, addToProgram, addTags, delete }
