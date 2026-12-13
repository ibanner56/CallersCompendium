import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/user_figures_scope.dart';
import '../search/collection_query_labels.dart';
import '../search/facet_labels.dart';
import '../theme/app_spacing.dart';
import 'app_dropdown_field.dart';
import 'move_autocomplete.dart';
import 'user_figure_search_labels.dart';

/// The "Advanced" boolean-tree query builder (`docs/design/search.md`
/// "Query-builder UX"). Edits the mutable [BuilderGroup] [root] in place and
/// calls [onChanged] after every edit so the parent recompiles and re-runs the
/// search. Uses plain language ("All of / Any of / None of", "Has figure",
/// "Has tag", "then") rather than raw AST names.
class AdvancedQueryBuilder extends StatelessWidget {
  const AdvancedQueryBuilder({
    super.key,
    required this.root,
    required this.taxonomy,
    required this.dialect,
    this.dialects,
    required this.sectionLabels,
    required this.tags,
    required this.onChanged,
    this.tagsUnavailableFor,
    this.allTagNames = const {},
  });

  final BuilderGroup root;
  final Taxonomy taxonomy;

  /// Active dialect, so figure-param choices are labelled with the user's
  /// role terminology exactly as the dance editor labels them (issue #741).
  /// Threaded explicitly rather than read from `ActiveDialectScope` so this
  /// widget has no hidden inherited dependency.
  final Dialect dialect;

  /// The dialect of each dance form, to name a figure of your own in its own
  /// form's (#2294). Null names every figure in [dialect]. Threaded explicitly,
  /// like [dialect], for the same reason.
  final DialectsByForm? dialects;
  final List<String> sectionLabels;

  /// The tags a "Has tag" row can pick from — the same set the Tag facet
  /// offers (tags carried by at least one live dance). With none, the Add menu
  /// does not offer "Has tag" at all.
  final List<Tag> tags;

  /// Every tag's name by id, to name a "Has tag" row's tag that no live dance
  /// carries (so it is not among [tags]), or that is gone.
  final Map<String, String> allTagNames;
  final VoidCallback onChanged;

  /// The name of the source being searched when that source cannot carry a tag
  /// condition (ContraDB has no tags), or `null` when tags are available. The
  /// "Has tag" entry is then shown greyed out, saying why, and the screen has
  /// already removed any tag rows.
  final String? tagsUnavailableFor;

  @override
  Widget build(BuildContext context) {
    return _GroupView(
      group: root,
      taxonomy: taxonomy,
      dialect: dialect,
      dialects: dialects,
      sectionLabels: sectionLabels,
      tags: tags,
      allTagNames: allTagNames,
      tagsUnavailableFor: tagsUnavailableFor,
      onChanged: onChanged,
      onRemove: null,
      depth: 0,
    );
  }
}

class _GroupView extends StatelessWidget {
  const _GroupView({
    required this.group,
    required this.taxonomy,
    required this.dialect,
    this.dialects,
    required this.sectionLabels,
    required this.tags,
    required this.allTagNames,
    required this.tagsUnavailableFor,
    required this.onChanged,
    required this.onRemove,
    required this.depth,
  });

  final BuilderGroup group;
  final Taxonomy taxonomy;
  final Dialect dialect;

  /// The dialect of each dance form, to name a figure of your own in its own
  /// form's (#2294); null names every figure in [dialect].
  final DialectsByForm? dialects;
  final List<String> sectionLabels;
  final List<Tag> tags;
  final Map<String, String> allTagNames;
  final String? tagsUnavailableFor;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;
  final int depth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      color: theme.colorScheme.surfaceContainerHighest.withValues(
        alpha: depth.isEven ? 0.3 : 0.15,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // The label and the match dropdown wrap onto a second line when
            // they do not fit beside the remove button (large text, phones).
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Semantics(
                        label: l10n.collectionQueryMatchLabel,
                        child: AppDropdownField<GroupKind>(
                          key: ValueKey('group-kind-${group.id}'),
                          compact: true,
                          fillWidth: false,
                          value: group.kind,
                          onChanged: (kind) {
                            group.kind = kind;
                            onChanged();
                          },
                          entries: [
                            for (final kind in GroupKind.values)
                              AppDropdownEntry(
                                value: kind,
                                label: groupKindLabel(l10n, kind),
                              ),
                          ],
                        ),
                      ),
                      Text(
                        l10n.collectionQueryTheseConditions,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (onRemove != null)
                  IconButton(
                    key: ValueKey('remove-${group.id}'),
                    tooltip: l10n.collectionQueryRemoveGroup,
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: () {
                      onRemove!();
                      onChanged();
                    },
                  ),
              ],
            ),
            if (group.children.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.xs,
                  horizontal: AppSpacing.xxs,
                ),
                child: Text(
                  l10n.collectionQueryEmptyGroup,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            for (final child in group.children) _childView(child),
            Align(
              alignment: Alignment.centerLeft,
              child: _AddMenu(
                id: group.id,
                offerTag: tags.isNotEmpty,
                tagsUnavailableFor: tagsUnavailableFor,
                onAdd: (node) {
                  group.children.add(node);
                  onChanged();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _childView(BuilderNode child) {
    void remove() => group.children.remove(child);
    switch (child) {
      case BuilderGroup():
        return _GroupView(
          group: child,
          taxonomy: taxonomy,
          dialect: dialect,
          dialects: dialects,
          sectionLabels: sectionLabels,
          tags: tags,
          allTagNames: allTagNames,
          tagsUnavailableFor: tagsUnavailableFor,
          onChanged: onChanged,
          onRemove: remove,
          depth: depth + 1,
        );
      case BuilderFigure():
        return _FigureRow(
          figure: child,
          taxonomy: taxonomy,
          dialect: dialect,
          dialects: dialects,
          sectionLabels: sectionLabels,
          onChanged: onChanged,
          onRemove: () {
            remove();
            onChanged();
          },
        );
      case BuilderTag():
        return _TagRow(
          node: child,
          tags: tags,
          allTagNames: allTagNames,
          onChanged: onChanged,
          onRemove: () {
            remove();
            onChanged();
          },
        );
      case BuilderThen():
        return _ThenRow(
          node: child,
          taxonomy: taxonomy,
          dialect: dialect,
          dialects: dialects,
          sectionLabels: sectionLabels,
          onChanged: onChanged,
          onRemove: () {
            remove();
            onChanged();
          },
        );
    }
  }
}

class _AddMenu extends StatelessWidget {
  const _AddMenu({
    required this.id,
    required this.offerTag,
    required this.tagsUnavailableFor,
    required this.onAdd,
  });

  final String id;

  /// Non-null when the searched source cannot carry a tag: "Has tag" is then
  /// shown but disabled, naming that source, instead of being omitted.
  final String? tagsUnavailableFor;

  /// Whether "Has tag" is offered. False when there is no tag to pick, so the
  /// menu never adds a row that cannot be filled in (mirrors the Tag facet,
  /// which is hidden when the collection has no tags).
  final bool offerTag;
  final ValueChanged<BuilderNode> onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<String>(
      key: ValueKey('add-menu-$id'),
      tooltip: l10n.collectionQueryAddCondition,
      onSelected: (value) => onAdd(switch (value) {
        'figure' => BuilderFigure(),
        'tag' => BuilderTag(),
        'then' => BuilderThen(),
        _ => BuilderGroup(),
      }),
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'figure',
          child: Text(l10n.collectionQueryHasFigure),
        ),
        if (tagsUnavailableFor case final source?)
          PopupMenuItem(
            key: ValueKey('add-tag-unavailable-$id'),
            value: 'tag',
            enabled: false,
            child: Text(l10n.collectionQueryHasTagUnavailable(source)),
          )
        else if (offerTag)
          PopupMenuItem(value: 'tag', child: Text(l10n.collectionQueryHasTag)),
        PopupMenuItem(
          value: 'then',
          child: Text(l10n.collectionQuerySequenceThen),
        ),
        PopupMenuItem(
          value: 'group',
          child: Text(l10n.collectionQueryConditionGroup),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.xs,
          horizontal: AppSpacing.xxs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.add, size: 18),
            const SizedBox(width: 4),
            Text(l10n.collectionQueryAddButton),
          ],
        ),
      ),
    );
  }
}

class _FigureRow extends StatelessWidget {
  const _FigureRow({
    required this.figure,
    required this.taxonomy,
    required this.dialect,
    this.dialects,
    required this.sectionLabels,
    required this.onChanged,
    required this.onRemove,
  });

  final BuilderFigure figure;
  final Taxonomy taxonomy;
  final Dialect dialect;

  /// The dialect of each dance form, to name a figure of your own in its own
  /// form's (#2294); null names every figure in [dialect].
  final DialectsByForm? dialects;
  final List<String> sectionLabels;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  /// Below this width the "Has figure" label sits above the editor. Beside it
  /// at a large text size, the label took nearly the whole line of a phone and
  /// left the editor a few dp.
  static const double _stackBelow = 480;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final editor = _FigureEditor(
      figure: figure,
      taxonomy: taxonomy,
      dialect: dialect,
      dialects: dialects,
      sectionLabels: sectionLabels,
      onChanged: onChanged,
    );
    final remove = IconButton(
      key: ValueKey('remove-${figure.id}'),
      tooltip: l10n.collectionQueryRemoveFigure,
      icon: const Icon(Icons.remove_circle_outline),
      onPressed: onRemove,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < _stackBelow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(
                    top: AppSpacing.xxs,
                    bottom: AppSpacing.xxs,
                  ),
                  child: Text(l10n.collectionQueryHasFigure),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: editor),
                    remove,
                  ],
                ),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.sm,
                  right: AppSpacing.xs,
                ),
                child: Text(l10n.collectionQueryHasFigure),
              ),
              Expanded(child: editor),
              remove,
            ],
          );
        },
      ),
    );
  }
}

/// A "Has tag" row: a dropdown over [tags] that sets [BuilderTag.tagId].
class _TagRow extends StatelessWidget {
  const _TagRow({
    required this.node,
    required this.tags,
    required this.allTagNames,
    required this.onChanged,
    required this.onRemove,
  });

  final BuilderTag node;
  final List<Tag> tags;
  final Map<String, String> allTagNames;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final stored = node.tagId;
    // [tags] is the set of tags carried by a LIVE dance, so the row's tag can
    // be outside it: its last dance was deleted or untagged while the row was
    // open, or a panel state (a saved search) came in asking for a tag nobody
    // carries yet. The row KEEPS that tag and shows it, named from every tag
    // or as "Not in your library" when it is gone, as one more entry: the
    // search goes on asking for it, the user can see that, and removes the
    // row or picks another tag to change it. Clearing it instead (as this did
    // before saved searches could be opened) would widen the search with no
    // sign, a broader search than the one the saved-search resolver hands
    // every other feature (the same hazard `_ParamDropdown` closes for
    // params).
    final unoffered = stored != null && !tags.any((t) => t.id == stored)
        ? stored
        : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.xs),
            child: Text(l10n.collectionQueryHasTag),
          ),
          Expanded(
            child: Semantics(
              label: l10n.collectionQueryTagLabel,
              child: AppDropdownField<String?>(
                key: ValueKey('tag-${node.id}'),
                value: stored,
                // The user's own tags: a list that grows.
                filterable: true,
                decoration: InputDecoration(
                  hintText: l10n.collectionQueryTagHint,
                ),
                onChanged: (id) {
                  if (id != null && id != node.tagId) {
                    node.tagId = id;
                    onChanged();
                  }
                },
                entries: [
                  for (final tag in tags)
                    AppDropdownEntry<String?>(value: tag.id, label: tag.name),
                  if (unoffered != null)
                    AppDropdownEntry<String?>(
                      value: unoffered,
                      label:
                          allTagNames[unoffered] ??
                          l10n.collectionFacetMissingValue,
                    ),
                ],
              ),
            ),
          ),
          IconButton(
            key: ValueKey('remove-${node.id}'),
            tooltip: l10n.collectionQueryRemoveTag,
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}

class _ThenRow extends StatelessWidget {
  const _ThenRow({
    required this.node,
    required this.taxonomy,
    required this.dialect,
    this.dialects,
    required this.sectionLabels,
    required this.onChanged,
    required this.onRemove,
  });

  final BuilderThen node;
  final Taxonomy taxonomy;
  final Dialect dialect;

  /// The dialect of each dance form, to name a figure of your own in its own
  /// form's (#2294); null names every figure in [dialect].
  final DialectsByForm? dialects;
  final List<String> sectionLabels;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.collectionQueryThenFirst,
                  style: theme.textTheme.labelSmall,
                ),
                _FigureOperandEditor(
                  node: node.before,
                  onReplace: (r) {
                    node.before = r;
                    onChanged();
                  },
                  taxonomy: taxonomy,
                  dialect: dialect,
                  dialects: dialects,
                  sectionLabels: sectionLabels,
                  onChanged: onChanged,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
                  child: Text(
                    l10n.collectionQueryThenConnector,
                    style: theme.textTheme.labelMedium,
                  ),
                ),
                Text(
                  l10n.collectionQueryThenNext,
                  style: theme.textTheme.labelSmall,
                ),
                _FigureOperandEditor(
                  node: node.after,
                  onReplace: (r) {
                    node.after = r;
                    onChanged();
                  },
                  taxonomy: taxonomy,
                  dialect: dialect,
                  dialects: dialects,
                  sectionLabels: sectionLabels,
                  onChanged: onChanged,
                ),
              ],
            ),
          ),
          IconButton(
            key: ValueKey('remove-${node.id}'),
            tooltip: l10n.collectionQueryRemoveSequence,
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}

/// Renders one operand of a [BuilderThen]: either a single [BuilderFigure]
/// leaf with a "Group figures" affordance, or a [BuilderFigureGroup] editor
/// with a "Single figure" affordance to collapse back.
///
/// [onReplace] is invoked when the operand type switches between a single
/// figure (leaf) and a group; the caller swaps in the new node and is
/// responsible for triggering a rebuild (it calls [onChanged]).
class _FigureOperandEditor extends StatelessWidget {
  const _FigureOperandEditor({
    required this.node,
    required this.onReplace,
    required this.taxonomy,
    required this.dialect,
    this.dialects,
    required this.sectionLabels,
    required this.onChanged,
  });

  final BuilderFigureNode node;

  /// Called when the user wants to replace this operand with a different
  /// [BuilderFigureNode] (e.g. wrapping a leaf in a group, or flattening a
  /// single-child group back to a leaf). The caller swaps in the replacement
  /// and then calls [onChanged] to rebuild/re-run the search.
  final ValueChanged<BuilderFigureNode> onReplace;

  final Taxonomy taxonomy;
  final Dialect dialect;

  /// The dialect of each dance form, to name a figure of your own in its own
  /// form's (#2294); null names every figure in [dialect].
  final DialectsByForm? dialects;
  final List<String> sectionLabels;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => switch (node) {
    final BuilderFigure figure => _buildLeaf(context, figure),
    final BuilderFigureGroup group => _buildGroup(context, group),
  };

  Widget _buildLeaf(BuildContext context, BuilderFigure figure) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FigureEditor(
          figure: figure,
          taxonomy: taxonomy,
          dialect: dialect,
          dialects: dialects,
          sectionLabels: sectionLabels,
          onChanged: onChanged,
        ),
        TextButton.icon(
          key: ValueKey('group-${figure.id}'),
          onPressed: () => onReplace(BuilderFigureGroup(children: [figure])),
          icon: const Icon(Icons.account_tree_outlined, size: 16),
          label: Text(l10n.collectionQueryGroupFigures),
        ),
      ],
    );
  }

  Widget _buildGroup(BuildContext context, BuilderFigureGroup group) {
    // Offer a "Single figure" flatten only when the group has exactly one
    // leaf child — collapsing a multi-child or nested group is lossy.
    final canFlatten =
        group.children.length == 1 && group.children.single is BuilderFigure;
    return _FigureGroupEditor(
      group: group,
      taxonomy: taxonomy,
      dialect: dialect,
      dialects: dialects,
      sectionLabels: sectionLabels,
      onChanged: onChanged,
      onFlatten: canFlatten
          ? () => onReplace(group.children.single as BuilderFigure)
          : null,
    );
  }
}

/// Edits a [BuilderFigureGroup]: kind picker, per-child figure rows, and an
/// "Add figure" button. Recursive: nested [BuilderFigureGroup] children are
/// rendered via the same widget (model supports arbitrary depth; UI exposes
/// at least one level of nesting).
class _FigureGroupEditor extends StatelessWidget {
  const _FigureGroupEditor({
    required this.group,
    required this.taxonomy,
    required this.dialect,
    this.dialects,
    required this.sectionLabels,
    required this.onChanged,
    this.onFlatten,
  });

  final BuilderFigureGroup group;
  final Taxonomy taxonomy;
  final Dialect dialect;

  /// The dialect of each dance form, to name a figure of your own in its own
  /// form's (#2294); null names every figure in [dialect].
  final DialectsByForm? dialects;
  final List<String> sectionLabels;
  final VoidCallback onChanged;

  /// When non-null, a "Single figure" button is shown to collapse a
  /// single-leaf group back to a plain [BuilderFigure].
  final VoidCallback? onFlatten;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Wraps rather than squeezing: the dropdown, the label and the
        // "Single figure" button cannot all share one line at large text.
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Semantics(
              label: l10n.collectionQueryFigureGroupMatch,
              child: AppDropdownField<GroupKind>(
                key: ValueKey('fig-group-kind-${group.id}'),
                compact: true,
                fillWidth: false,
                value: group.kind,
                onChanged: (kind) {
                  group.kind = kind;
                  onChanged();
                },
                entries: [
                  for (final kind in GroupKind.values)
                    AppDropdownEntry(
                      value: kind,
                      label: groupKindLabel(l10n, kind),
                    ),
                ],
              ),
            ),
            Text(
              l10n.collectionQueryOfTheseFigures,
              style: theme.textTheme.bodySmall,
            ),
            if (onFlatten != null)
              TextButton(
                key: ValueKey('flatten-${group.id}'),
                onPressed: onFlatten,
                child: Text(l10n.collectionQuerySingleFigure),
              ),
          ],
        ),
        for (final child in group.children) _buildChildRow(l10n, child),
        TextButton.icon(
          key: ValueKey('add-fig-${group.id}'),
          onPressed: () {
            group.children.add(BuilderFigure());
            onChanged();
          },
          icon: const Icon(Icons.add, size: 16),
          label: Text(l10n.collectionQueryAddFigure),
        ),
      ],
    );
  }

  Widget _buildChildRow(AppLocalizations l10n, BuilderFigureNode child) {
    switch (child) {
      case BuilderFigure():
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _FigureEditor(
                  figure: child,
                  taxonomy: taxonomy,
                  dialect: dialect,
                  dialects: dialects,
                  sectionLabels: sectionLabels,
                  onChanged: onChanged,
                ),
              ),
              IconButton(
                key: ValueKey('remove-fig-${child.id}'),
                tooltip: l10n.collectionQueryRemoveFigure,
                icon: const Icon(Icons.close),
                onPressed: () {
                  group.children.remove(child);
                  onChanged();
                },
              ),
            ],
          ),
        );
      case BuilderFigureGroup():
        // Nested group — rendered recursively. No flatten affordance for
        // nested groups (they're added programmatically, not via the UI).
        return Padding(
          padding: const EdgeInsets.only(
            left: AppSpacing.xs,
            top: AppSpacing.xxs,
            bottom: AppSpacing.xxs,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _FigureGroupEditor(
                  group: child,
                  taxonomy: taxonomy,
                  dialect: dialect,
                  dialects: dialects,
                  sectionLabels: sectionLabels,
                  onChanged: onChanged,
                ),
              ),
              IconButton(
                key: ValueKey('remove-fig-group-${child.id}'),
                tooltip: l10n.collectionQueryRemoveFigureGroup,
                icon: const Icon(Icons.close),
                onPressed: () {
                  group.children.remove(child);
                  onChanged();
                },
              ),
            ],
          ),
        );
    }
  }
}

/// The reusable move + section + params editor for a single [BuilderFigure].
class _FigureEditor extends StatelessWidget {
  const _FigureEditor({
    required this.figure,
    required this.taxonomy,
    required this.dialect,
    this.dialects,
    required this.sectionLabels,
    required this.onChanged,
  });

  final BuilderFigure figure;
  final Taxonomy taxonomy;
  final Dialect dialect;

  /// The dialect of each dance form, to name a figure of your own in its own
  /// form's (#2294); null names every figure in [dialect].
  final DialectsByForm? dialects;
  final List<String> sectionLabels;
  final VoidCallback onChanged;

  MoveDef? get _move =>
      figure.move == null ? null : taxonomy.resolve(figure.move!);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final move = _move;
    final paramSpecs = {
      for (final MapEntry(:key, :value)
          in (move?.params ?? const <String, ParamSpec>{}).entries)
        if (!(figure.move != null &&
            _paramSaidById(taxonomy, figure.move!, key)))
          key: value,
    };
    final any = figure.isAnyFigure;
    // A stored param with no dropdown at all (a param the move does not
    // declare, one its id already says, or one with no closed vocabulary and
    // that is not a flag, which has a yes/no dropdown of its own) is
    // kept and shown, as a value out of a dropdown's domain is
    // ([_ParamDropdown]). The saved-search resolver (`_figure` in core's
    // `saved_search_resolver.dart`) reports such a param, and a value the
    // dropdown does not offer ([advancedFigureParamChoices]), as needing
    // attention by the same rule; a test holds the two to it.
    final undeclared = [
      for (final MapEntry(:key, :value) in figure.params.entries)
        if (value != null &&
            key != userFigureRefKey &&
            !userFigureReferenceKeys.contains(key) &&
            (paramSpecs[key] == null ||
                (figureParamChoices(paramSpecs[key]!) == null &&
                    paramSpecs[key]!.kind != ParamKind.flag)))
          key,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            // "Any figure" has no move, section or parameters to choose.
            if (!any) ...[
              SizedBox(
                width: 200,
                child: _MoveField(
                  key: ValueKey('move-${figure.id}'),
                  figure: figure,
                  taxonomy: taxonomy,
                  dialect: dialect,
                  dialects: dialects,
                  onChanged: onChanged,
                ),
              ),
              _SectionDropdown(
                figure: figure,
                sectionLabels: sectionLabels,
                onChanged: onChanged,
              ),
            ],
            FilterChip(
              key: ValueKey('any-figure-${figure.id}'),
              label: Text(l10n.collectionQueryAnyFigure),
              selected: any,
              onSelected: (selected) {
                figure.isAnyFigure = selected;
                if (selected) {
                  figure.move = null;
                  figure.section = null;
                  figure.params.clear();
                }
                onChanged();
              },
            ),
          ],
        ),
        if (paramSpecs.isNotEmpty || undeclared.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final entry in paramSpecs.entries)
                  if (advancedFigureParamChoices(
                        taxonomy,
                        figure.move!,
                        entry.key,
                      )
                      case final choices?)
                    _ParamDropdown(
                      figure: figure,
                      paramKey: entry.key,
                      spec: entry.value,
                      choices: choices,
                      dialect: dialect,
                      onChanged: onChanged,
                    )
                  else if (advancedFigureFlagOffered(
                    taxonomy,
                    figure.move!,
                    entry.key,
                  ))
                    _FlagParamDropdown(
                      figure: figure,
                      paramKey: entry.key,
                      spec: entry.value,
                      dialect: dialect,
                      onChanged: onChanged,
                    ),
                for (final key in undeclared)
                  _ParamNotice(
                    figure: figure,
                    paramKey: key,
                    spec: paramSpecs[key],
                    dialect: dialect,
                    onChanged: onChanged,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _MoveField extends StatelessWidget {
  const _MoveField({
    super.key,
    required this.figure,
    required this.taxonomy,
    required this.dialect,
    this.dialects,
    required this.onChanged,
  });

  final BuilderFigure figure;
  final Taxonomy taxonomy;
  final Dialect dialect;

  /// The dialect of each dance form, to name a figure of your own in its own
  /// form's (#2294); null names every figure in [dialect].
  final DialectsByForm? dialects;
  final VoidCallback onChanged;

  /// The id of the figure of your own this row asks for (#1023), if any.
  String? get _userFigureId {
    if (figure.move != customMove) return null;
    final id = figure.params[userFigureRefKey];
    return id is String ? id : null;
  }

  @override
  Widget build(BuildContext context) {
    final renderer = UserFiguresScope.rendererOf(context);
    final userFigureId = _userFigureId;
    // A row asking for one of your figures names it, from every figure you
    // have, so it still reads if Custom Figures is turned off after picking.
    final userFigure = userFigureId == null
        ? null
        : UserFiguresScope.catalogOf(context)[userFigureId];
    // As the option that set it reads: the figure is named in its own form's
    // dialect, and told apart from another form's figure named alike (#2294).
    // A figure the picker no longer offers reads as it would alone.
    final userFigureLabel = userFigure == null
        ? null
        : userFigureSearchLabels(
                [
                  for (final view in UserFiguresScope.shownCatalogOf(
                    context,
                  ).figures)
                    if (view.definition != null) view,
                ],
                l10n: AppLocalizations.of(context),
                renderer: renderer,
                dialect: dialect,
                dialects: dialects,
              )[userFigure.id] ??
              userFigureSearchLabels(
                [userFigure],
                l10n: AppLocalizations.of(context),
                renderer: renderer,
                dialect: dialect,
                dialects: dialects,
              )[userFigure.id];
    final current = switch (figure.move) {
      null => '',
      _ when userFigureLabel != null => userFigureLabel,
      // In the active dialect, as the suggestion that set it read, its form
      // named when another form's figure is named alike ("circle · English
      // (ECD)").
      final move =>
        taxonomy.resolve(move) == null
            ? move
            : moveLabelWithForm(
                context,
                taxonomy,
                move,
                FigureRenderer(taxonomy).displayMoveName(move, dialect),
              ),
    };
    return MoveTypeAheadField(
      initialText: current,
      taxonomy: taxonomy,
      // New capability (this call site had no ValueKeys before, so there's
      // no existing test dependency to preserve — see PR body): lets the
      // narrow-layout sheet's field/options be found by key like every
      // other picker, and gives assistive tech a stable identity per figure.
      fieldKey: 'has-figure-${figure.id}',
      userFigures: UserFiguresScope.shownCatalogOf(context),
      dialect: dialect,
      dialects: dialects,
      onSelected: (id) {
        if (figure.move != id || _userFigureId != null) {
          figure.move = id;
          figure.params.clear();
          onChanged();
        }
      },
      // One of your figures is asked for as the index stores a use of it: a
      // free-text figure carrying its id (#1023).
      onUserFigureSelected: (view) {
        if (_userFigureId != view.id) {
          figure.move = customMove;
          figure.params
            ..clear()
            ..[userFigureRefKey] = view.id;
          onChanged();
        }
      },
      onCleared: () {
        if (figure.move != null) {
          figure.move = null;
          figure.params.clear();
          onChanged();
        }
      },
    );
  }
}

/// A reusable move type-ahead over the [Taxonomy]'s moves: the dance editor's
/// [MoveAutocomplete] (display name, the [dialect]'s own name for the move, id
/// or search keywords), so search and the editor suggest alike. Shared by the
/// Advanced builder's "has figure" rows and the By-Phrase panel so both search
/// moves identically.
///
/// [onSelected] fires with the id of the move the user picks, or of an alias
/// listed as a move ([MoveAlias.listedAsMove]: `long_lines`), which is
/// searched under its own id; [onCleared] (optional) fires
/// when the field is emptied. Multi-select callers (e.g. the By-Phrase panel)
/// show chosen moves as chips and remount this field with a fresh [initialText]
/// after each pick so the input is ready for the next entry.
class MoveTypeAheadField extends StatelessWidget {
  const MoveTypeAheadField({
    super.key,
    required this.taxonomy,
    required this.onSelected,
    this.initialText = '',
    this.onCleared,
    this.labelText,
    this.hintText,
    this.fieldKey,
    this.userFigures = UserFigureCatalog.empty,
    this.dialect,
    this.dialects,
    this.onUserFigureSelected,
  });

  final Taxonomy taxonomy;
  final ValueChanged<String> onSelected;

  /// The user's own figures to offer before the moves (#1023), each found by
  /// its name in [dialect], or in its own form's dialect when [dialects] is
  /// given, and marked as theirs. Offered only with
  /// [onUserFigureSelected]; a figure that no longer decodes is never offered,
  /// since no use of it is searchable.
  final UserFigureCatalog userFigures;

  /// The dialect [userFigures]' names are shown and matched in; canonical
  /// when null.
  final Dialect? dialect;

  /// The dialect of each dance form. With it, each of [userFigures] is shown
  /// and matched in the dialect of the form it was made for, and told apart
  /// from another form's figure named alike ([userFigureSearchLabels], #2294);
  /// without it, every one is in [dialect].
  final DialectsByForm? dialects;

  /// Fires when the user picks one of [userFigures].
  final ValueChanged<UserFigureView>? onUserFigureSelected;
  final String initialText;
  final VoidCallback? onCleared;
  final String? labelText;
  final String? hintText;

  /// Optional key stem for the inner [TextField] (`<fieldKey>-input`) and
  /// each option row (`<fieldKey>-option-<moveId>`).
  ///
  /// This call site previously had NO `ValueKey`s at all (it used
  /// [Autocomplete]'s default overlay, un-keyed) and no test targets them —
  /// so threading this through is a new capability the migration to
  /// [ResponsiveAutocomplete] adds, not a rename of anything pre-existing.
  final String? fieldKey;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Looked up only when figures are offered, so a field that offers none
    // (the By-Phrase panel's) does not rebuild when the catalog changes.
    final renderer = onUserFigureSelected == null
        ? null
        : UserFiguresScope.rendererOf(context);
    final mine = {
      if (renderer != null)
        for (final view in userFigures.figures)
          if (view.definition != null) view.id: view,
    };
    final labels = renderer == null
        ? const <String, String>{}
        : userFigureSearchLabels(
            mine.values,
            l10n: l10n,
            renderer: renderer,
            dialect: dialect ?? Dialect.canonical,
            dialects: dialects,
          );
    // The dance editor's own picker does the matching and ranking, so a
    // dialect's move names, exact-name-first order and the cap are the
    // editor's, not a second copy of them. Aliases are not offered: a figure
    // leaf compiles to `move = ?` on the stored id, and the search bar reads
    // an alias's name as text instead. An alias listed as a move is
    // (`long_lines`, [MoveAlias.listedAsMove]): its figures are stored under
    // its own id, and it was a move until taxonomy v39.
    return MoveAutocomplete(
      taxonomy: taxonomy,
      dialect: dialect,
      initialText: initialText,
      fieldKey: fieldKey,
      labelText: labelText ?? l10n.collectionQueryMoveLabel,
      hintText: hintText ?? l10n.collectionQueryMoveHint,
      includeAliases: false,
      compoundMarkerLabel: l10n.glossaryCustomMarker,
      compoundOptions: [
        for (final view in mine.values)
          MoveOption(
            id: view.id,
            kind: MoveOptionKind.userFigure,
            displayName: labels[view.id]!,
          ),
      ],
      onCleared: onCleared,
      onSelected: (option) {
        if (option.kind == MoveOptionKind.userFigure) {
          final view = mine[option.id];
          if (view != null) onUserFigureSelected?.call(view);
          return;
        }
        // A move, or an alias listed as a move: the only aliases offered.
        if (taxonomy.resolve(option.id) != null) onSelected(option.id);
      },
    );
  }
}

class _SectionDropdown extends StatelessWidget {
  const _SectionDropdown({
    required this.figure,
    required this.sectionLabels,
    required this.onChanged,
  });

  final BuilderFigure figure;
  final List<String> sectionLabels;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      label: l10n.collectionQuerySectionLabel,
      // As wide as its longest entry, so a value is shown whole (the closed
      // field cannot ellipsize); the enclosing Wrap bounds it by the line, so
      // on a narrow screen it takes the line instead of widening the row.
      child: AppDropdownField<String?>(
        key: ValueKey('section-${figure.id}'),
        compact: true,
        fillWidth: false,
        value: figure.section,
        onChanged: (value) {
          figure.section = value;
          onChanged();
        },
        entries: [
          AppDropdownEntry(value: null, label: l10n.collectionQueryAnySection),
          for (final label in sectionLabels)
            AppDropdownEntry(value: label, label: label),
          // A phrase no dance has any more, or one a saved search came in
          // with, is still shown as the row's phrase rather than as a blank
          // field while it narrows the search.
          if (figure.section case final section?
              when !sectionLabels.contains(section))
            AppDropdownEntry(value: section, label: section),
        ],
      ),
    );
  }
}

class _ParamDropdown extends StatelessWidget {
  const _ParamDropdown({
    required this.figure,
    required this.paramKey,
    required this.spec,
    required this.choices,
    required this.dialect,
    required this.onChanged,
  });

  final BuilderFigure figure;
  final String paramKey;

  /// The parameter's spec. Needed to label its values the way the dance editor
  /// labels them: dancer kinds route through the dialect, everything else is
  /// humanized.
  final ParamSpec spec;

  /// The values [advancedFigureParamChoices] lists: the parameter's DOMAIN as
  /// [figureParamChoices] reports it, less any value stored under an alias
  /// listed as a move — which may still include [ParamVocab.unspecified]. Not
  /// the same thing as the list the user may pick from; see [build].
  final List<String> choices;
  final Dialect dialect;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // The `unspecified` sentinel is never offered here (issue #741). It reads
    // as a synonym of "Any <param>" sitting directly above it, but means the
    // opposite: "Any" declines to filter, while the sentinel filters FOR
    // figures whose source stated nothing — a near-inverse result set, with
    // nothing in the UI to signal that the user just narrowed rather than
    // broadened. "Any <param>" already covers the only intent a caller has
    // here, so the sentinel is dropped from the ITEMS only: `figureParamChoices`
    // and `ParamSpec.validate` still report and accept the full domain, because
    // they and the editor are three consumers of one contract (#726 / #746) and
    // must not disagree about what a param can hold.
    final selectable = figureParamSelectableChoices(choices);
    final raw = figure.params[paramKey];
    final stored = raw is String ? raw : null;
    // A stored value the dropdown does not offer — the `unspecified`
    // sentinel, or a value outside this param's domain — came in with a
    // panel state (a saved search, or another caller's), since this dropdown
    // is the only writer and offers neither. It is KEPT, and shown with a
    // notice the user can remove, rather than coerced to "Any <param>":
    // `_cleanParams` forwards every non-null param into the compiled
    // `FigureLeaf`, so a value shown as "Any" would still narrow the search,
    // a filter the user could neither see nor clear. Removing it silently
    // instead (as this did before saved searches could be opened) would run
    // a broader search than the one the saved-search resolver hands every
    // other feature, which reports such a value as unresolvable by the same
    // rule ([figureParamSelectableChoices]).
    if (raw != null && (stored == null || !selectable.contains(stored))) {
      return _ParamNotice(
        figure: figure,
        paramKey: paramKey,
        spec: spec,
        dialect: dialect,
        onChanged: onChanged,
      );
    }
    // With nothing left to pick, "Any" alone is not a filter — offering a
    // one-item dropdown that cannot constrain anything is just noise.
    if (selectable.isEmpty) return const SizedBox.shrink();
    final label = figureParamKeyLabel(
      l10n,
      paramKey,
      moveId: figure.move,
      params: figure.params,
    );
    return Semantics(
      label: label,
      // Sized like the section dropdown, and bounded by the line the same way.
      child: AppDropdownField<String?>(
        key: ValueKey('param-${figure.id}-$paramKey'),
        compact: true,
        fillWidth: false,
        value: stored,
        onChanged: (v) {
          v == null
              ? figure.params.remove(paramKey)
              : figure.params[paramKey] = v;
          onChanged();
        },
        entries: [
          AppDropdownEntry(
            value: null,
            label: l10n.collectionQueryAnyParam(label),
          ),
          for (final choice in selectable)
            AppDropdownEntry(
              value: choice,
              label: figureParamChoiceLabel(l10n, spec, dialect, choice),
            ),
        ],
      ),
    );
  }
}

/// The yes/no dropdown for a figure's flag ([ParamKind.flag]): "Any <param>",
/// "Yes" or "No", stored as a bool.
///
/// A search for a flag matches a figure that leaves it out the way its line
/// reads it (`unsetFlagReading` in core): a roll away that states no
/// `halfSashay` is found by "Yes", its default (#2736).
class _FlagParamDropdown extends StatelessWidget {
  const _FlagParamDropdown({
    required this.figure,
    required this.paramKey,
    required this.spec,
    required this.dialect,
    required this.onChanged,
  });

  final BuilderFigure figure;
  final String paramKey;
  final ParamSpec spec;
  final Dialect dialect;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final raw = figure.params[paramKey];
    // A stored value that is not a bool came in with a panel state (a saved
    // search, or another caller's): kept and shown with a notice, for the
    // reason [_ParamDropdown] gives.
    if (raw != null && raw is! bool) {
      return _ParamNotice(
        figure: figure,
        paramKey: paramKey,
        spec: spec,
        dialect: dialect,
        onChanged: onChanged,
      );
    }
    final label = figureParamKeyLabel(
      l10n,
      paramKey,
      moveId: figure.move,
      params: figure.params,
    );
    return Semantics(
      label: label,
      child: AppDropdownField<bool?>(
        key: ValueKey('param-${figure.id}-$paramKey'),
        compact: true,
        fillWidth: false,
        value: raw as bool?,
        onChanged: (v) {
          v == null
              ? figure.params.remove(paramKey)
              : figure.params[paramKey] = v;
          onChanged();
        },
        entries: [
          AppDropdownEntry(
            value: null,
            label: l10n.collectionQueryAnyParam(label),
          ),
          AppDropdownEntry(value: true, label: l10n.commonYes),
          AppDropdownEntry(value: false, label: l10n.commonNo),
        ],
      ),
    );
  }
}

/// A stored figure param that no dropdown offers, kept and shown with a
/// notice, removable ([_ParamDropdown] says when and why).
class _ParamNotice extends StatelessWidget {
  const _ParamNotice({
    required this.figure,
    required this.paramKey,
    required this.spec,
    required this.dialect,
    required this.onChanged,
  });

  final BuilderFigure figure;
  final String paramKey;

  /// The param's spec, when the move declares it.
  final ParamSpec? spec;
  final Dialect dialect;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final stored = '${figure.params[paramKey]}';
    final spec = this.spec;
    final label = l10n.collectionQueryParamNotOffered(
      figureParamKeyLabel(
        l10n,
        paramKey,
        moveId: figure.move,
        params: figure.params,
      ),
      spec == null
          ? stored
          : figureParamChoiceLabel(l10n, spec, dialect, stored),
    );
    return InputChip(
      key: ValueKey('param-notice-${figure.id}-$paramKey'),
      avatar: const Icon(Icons.info_outline, size: 18),
      label: Text(label),
      deleteIcon: const Icon(Icons.close, size: 18),
      onDeleted: () {
        figure.params.remove(paramKey);
        onChanged();
      },
      deleteButtonTooltipMessage: l10n.commonRemove,
    );
  }
}

/// The values the Advanced panel's dropdown for [param] of a figure of
/// [moveId] lists, before [figureParamSelectableChoices] drops the
/// `unspecified` sentinel; `null` when the panel shows no dropdown for it: the
/// move or param is unknown, the id already says the param
/// ([_paramSaidById]), or its values are not a closed list (a yes/no flag has
/// its own dropdown instead: [advancedFigureFlagOffered]). A value stored
/// under an alias listed as a move is left out ([_storedAsListedAlias]), and
/// so is one the taxonomy never stores ([Taxonomy.neverStoresParamValue]).
///
/// The saved-search resolver in core keeps the same rule privately: a stored
/// value outside `figureParamSelectableChoices` of this list, other than a
/// bool for an offered flag, needs attention there.
/// `advanced_query_builder_resolver_parity_test.dart` holds the two to it over
/// the shipped taxonomy.
@visibleForTesting
List<String>? advancedFigureParamChoices(
  Taxonomy taxonomy,
  String moveId,
  String param,
) {
  final move = taxonomy.resolve(moveId);
  final spec = move?.params[param];
  if (move == null || spec == null || _paramSaidById(taxonomy, moveId, param)) {
    return null;
  }
  final choices = figureParamChoices(spec);
  if (choices == null) return null;
  return [
    for (final choice in choices)
      if (!_storedAsListedAlias(taxonomy, move.id, param, choice) &&
          !taxonomy.neverStoresParamValue(move.id, param, choice))
        choice,
  ];
}

/// Whether the Advanced panel offers a yes/no dropdown for [param] of a figure
/// of [moveId]: a [ParamKind.flag] the move declares and its id does not
/// already say ([_paramSaidById]). The saved-search resolver in core keeps
/// the same rule (a stored flag must be a bool there), held to it by
/// `advanced_query_builder_resolver_parity_test.dart`.
@visibleForTesting
bool advancedFigureFlagOffered(Taxonomy taxonomy, String moveId, String param) {
  final spec = taxonomy.resolve(moveId)?.params[param];
  return spec != null &&
      spec.kind == ParamKind.flag &&
      !_paramSaidById(taxonomy, moveId, param);
}

/// Whether a figure of [moveId] already says [param] by its id, so the panel
/// does not offer it to narrow: a param an alias pins (`long lines` is forward
/// and back in long lines), or one [Taxonomy.isParamNamedById] names.
bool _paramSaidById(Taxonomy taxonomy, String moveId, String param) =>
    (taxonomy.aliases[moveId]?.pinnedParams.containsKey(param) ?? false) ||
    taxonomy.isParamNamedById(moveId, param);

/// Whether a figure of [moveId] whose [param] is [value] is stored under an
/// alias listed as a move ([MoveAlias.listedAsMove]) instead: a forward and
/// back in long lines is stored as `long_lines` (taxonomy v39), so a leaf for
/// `forward_and_back` in long lines, which compiles to the stored id, could
/// never match. That value is searched by picking the alias.
bool _storedAsListedAlias(
  Taxonomy taxonomy,
  String moveId,
  String param,
  String value,
) => taxonomy.aliases.values.any(
  (alias) =>
      alias.listedAsMove &&
      alias.targetMove == moveId &&
      alias.pinnedParams.length == 1 &&
      alias.pinnedParams[param] == value,
);
