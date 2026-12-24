// The program-matrix column editor (issue #935, Phase 3). Lives inside the
// Program settings pane and lets the caller reorder, rename, and remove/restore
// the matrix's built-in columns (including the `customMove` bucket — decision
// D5), plus two reset controls (decision D4). It edits a [MatrixColumnConfig]
// and reports every change up via [onConfigChanged]; the parent persists it
// through the live scope + settings so an open matrix rebuilds immediately.
//
// Parameterized and compound columns are created here; both custom kinds
// share the ordered list, rename, hide, and cleanup behavior.
import '../../widgets/reorder_move_buttons.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../search/facet_labels.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/destructive_button_style.dart';
import '../../utils/confirm_delete.dart';
import '../../utils/undo_snack_bar.dart';
import '../../widgets/app_dropdown_field.dart';
import '../../widgets/section_header.dart';
import '../../widgets/dirty_dialog_guard.dart';
import '../../widgets/figure_param_editors.dart';
import '../../widgets/synced_text_limit.dart';

/// Editor surface for the program matrix's built-in (and custom-bucket) columns.
///
/// Pure presentation over [config]: it computes the effective column order,
/// labels each column via [matrixColumnLabel] under [dialect], and calls
/// [onConfigChanged] with a new [MatrixColumnConfig] for every edit. The parent
/// owns persistence (the live scope + the settings key).
class MatrixColumnEditor extends StatelessWidget {
  const MatrixColumnEditor({
    super.key,
    required this.config,
    required this.dialect,
    required this.onConfigChanged,
    this.currentConfig,
    this.taxonomy,
    this.userFigures = UserFigureCatalog.empty,
  });

  /// The active column configuration to edit.
  final MatrixColumnConfig config;

  /// Active dialect, for dialect-aware default column labels.
  final Dialect dialect;

  /// Reports a new configuration after an edit. The parent persists it.
  final ValueChanged<MatrixColumnConfig> onConfigChanged;

  /// The live configuration, read when an Undo runs, which may be after this
  /// editor has gone. Without it Undo works from the configuration the delete
  /// left.
  final ValueGetter<MatrixColumnConfig>? currentConfig;

  /// The taxonomy whose columns are listed. Defaults to [contraTaxonomy] — the
  /// same taxonomy the matrix builds from.
  final Taxonomy? taxonomy;

  Taxonomy get _taxonomy => taxonomy ?? contraTaxonomy;

  /// The user's own figures (#1023), each listed as a column of its own
  /// after the built-in moves. Empty while Custom Figures is off.
  final UserFigureCatalog userFigures;

  /// The built-in catalog with a column per figure of your own placed before
  /// its trailing custom bucket, where [buildProgramMatrix] puts them.
  List<MatrixColumn> _catalog() {
    final builtIn = builtInColumnCatalog(_taxonomy);
    final mine = userFigureColumnCatalog(userFigures);
    if (mine.isEmpty) return builtIn;
    final customAt = builtIn.indexWhere((c) => c.isCustom);
    return customAt < 0
        ? [...builtIn, ...mine]
        : [
            ...builtIn.sublist(0, customAt),
            ...mine,
            ...builtIn.sublist(customAt),
          ];
  }

  /// Every editable column — the built-in catalog plus any custom
  /// (parameterized/compound) columns declared in [config] — in the config's
  /// effective display order. Mirrors the matrix's stable partition (ids listed
  /// in [MatrixColumnConfig.order] first, the rest keeping catalog order after),
  /// but unlike the matrix it does **not** drop hidden columns: hidden rows stay
  /// visible here so the user can restore them.
  List<MatrixColumn> _orderedColumns() {
    final universe = <MatrixColumn>[
      ..._catalog(),
      for (final p in config.parameterized)
        MatrixColumn(moveId: p.id, kind: MatrixColumnKind.parameterized),
      for (final c in config.compound)
        MatrixColumn(moveId: c.id, kind: MatrixColumnKind.compound),
    ];
    if (config.order.isEmpty) return universe;

    final orderIndex = <String, int>{};
    for (var i = 0; i < config.order.length; i++) {
      orderIndex.putIfAbsent(config.order[i], () => i);
    }

    final listed = <MatrixColumn>[];
    final unlisted = <MatrixColumn>[];
    for (final c in universe) {
      (orderIndex.containsKey(c.moveId) ? listed : unlisted).add(c);
    }
    listed.sort(
      (a, b) => orderIndex[a.moveId]!.compareTo(orderIndex[b.moveId]!),
    );
    return [...listed, ...unlisted];
  }

  /// The effective (rename-applied) header a column currently shows.
  String _effectiveLabel(MatrixColumn column) =>
      matrixColumnLabel(column, _taxonomy, dialect, config: config);

  /// The dialect-aware default header, ignoring any rename — shown as the rename
  /// field's placeholder so the user sees what clearing the override restores.
  String _defaultLabel(MatrixColumn column) =>
      matrixColumnLabel(column, _taxonomy, dialect);

  void _reorder(int oldIndex, int newIndex) {
    final ids = [for (final c in _orderedColumns()) c.moveId];
    final shown = ids.toSet();
    final moved = ids.removeAt(oldIndex);
    ids.insert(newIndex, moved);
    // A column not listed here (a figure of your own's, while Custom Figures
    // is off, #1023) keeps its place: it goes back right after the column it
    // followed in the old order, or first when it followed none.
    String? previous;
    for (final id in config.order) {
      if (!shown.contains(id)) {
        ids.insert(previous == null ? 0 : ids.indexOf(previous) + 1, id);
      }
      previous = id;
    }
    onConfigChanged(config.copyWith(order: ids));
  }

  void _toggleHidden(String id) {
    final hidden = Set<String>.of(config.hidden);
    if (!hidden.add(id)) hidden.remove(id);
    onConfigChanged(config.copyWith(hidden: hidden));
  }

  void _applyRename(String id, String? label) {
    final renames = Map<String, String>.of(config.renames);
    if (label == null || label.isEmpty) {
      renames.remove(id);
    } else {
      renames[id] = label;
    }
    onConfigChanged(config.copyWith(renames: renames));
  }

  /// D4: restore removed defaults — un-hide every column (a figure of your
  /// own's too, even one not listed while Custom Figures is off), reset the
  /// listed built-in and figure columns to catalog order, keep renames and all
  /// custom columns, appending customs after the built-ins sorted by displayed
  /// label.
  void _restoreRemovedDefaults() {
    final catalogOrder = [for (final c in _catalog()) c.moveId];
    final customs = <CustomColumnLabel>[
      for (final p in config.parameterized)
        (
          id: p.id,
          label: _effectiveLabel(
            MatrixColumn(moveId: p.id, kind: MatrixColumnKind.parameterized),
          ),
        ),
      for (final c in config.compound)
        (
          id: c.id,
          label: _effectiveLabel(
            MatrixColumn(moveId: c.id, kind: MatrixColumnKind.compound),
          ),
        ),
    ];
    onConfigChanged(
      config.copyWith(
        order: restoreRemovedDefaultsOrder(
          catalogOrder: catalogOrder,
          customs: customs,
        ),
        hidden: const <String>{},
      ),
    );
  }

  /// D4: restore all defaults — replace the whole config with the empty
  /// (today's) config. Destructive, so the caller gates it behind a confirm.
  void _restoreTrueDefaults() => onConfigChanged(MatrixColumnConfig.empty);

  Future<void> _promptRename(BuildContext context, MatrixColumn column) async {
    final id = column.moveId;
    final result = await showDialog<String?>(
      context: context,
      builder: (context) => _RenameDialog(
        initialValue: config.renames[id] ?? '',
        defaultLabel: _defaultLabel(column),
      ),
      animationStyle: AppMotion.styleFor(context),
    );
    // A dismissed dialog (null) leaves the rename unchanged; an explicit empty
    // string clears the override.
    if (result != null) _applyRename(id, result.trim());
  }

  Future<void> _addParameterized(BuildContext context) async {
    final draft = await showDialog<_ParameterizedColumnDraft>(
      context: context,
      builder: (context) =>
          _ParameterizedColumnDialog(taxonomy: _taxonomy, dialect: dialect),
      animationStyle: AppMotion.styleFor(context),
    );
    if (draft == null) return;
    final id = '$parameterizedColumnIdPrefix${uuidV4()}';
    final parameterized = [
      ...config.parameterized,
      ParameterizedColumn(
        id: id,
        baseMove: draft.baseMove,
        params: draft.params,
      ),
    ];
    final renames = Map<String, String>.of(config.renames)..[id] = draft.label;

    onConfigChanged(
      config.copyWith(parameterized: parameterized, renames: renames),
    );
  }

  Future<void> _addCompound(BuildContext context) async {
    final draft = await showDialog<_CompoundColumnDraft>(
      context: context,
      builder: (context) =>
          _CompoundColumnDialog(taxonomy: _taxonomy, dialect: dialect),
      animationStyle: AppMotion.styleFor(context),
    );
    if (draft == null) return;
    final id = '$compoundColumnIdPrefix${uuidV4()}';
    final renames = Map<String, String>.of(config.renames)..[id] = draft.label;
    onConfigChanged(
      config.copyWith(
        compound: [
          ...config.compound,
          CompoundColumn(id: id, steps: draft.steps),
        ],
        renames: renames,
      ),
    );
  }

  Future<void> _editCompound(
    BuildContext context,
    CompoundColumn column,
  ) async {
    final draft = await showDialog<_CompoundColumnDraft>(
      context: context,
      builder: (context) => _CompoundColumnDialog(
        taxonomy: _taxonomy,
        dialect: dialect,
        initial: column,
        initialLabel: config.renames[column.id] ?? '',
      ),
      animationStyle: AppMotion.styleFor(context),
    );
    if (draft == null) return;
    final compounds = [
      for (final current in config.compound)
        current.id == column.id
            ? CompoundColumn(id: column.id, steps: draft.steps)
            : current,
    ];
    final renames = Map<String, String>.of(config.renames)
      ..[column.id] = draft.label;
    onConfigChanged(config.copyWith(compound: compounds, renames: renames));
  }

  Future<void> _editParameterized(
    BuildContext context,
    ParameterizedColumn column,
  ) async {
    final draft = await showDialog<_ParameterizedColumnDraft>(
      context: context,
      builder: (context) => _ParameterizedColumnDialog(
        taxonomy: _taxonomy,
        dialect: dialect,
        initial: column,
        initialLabel: config.renames[column.id] ?? '',
      ),
      animationStyle: AppMotion.styleFor(context),
    );
    if (draft == null) return;
    final parameterized = [
      for (final current in config.parameterized)
        current.id == column.id
            ? ParameterizedColumn(
                id: column.id,
                baseMove: draft.baseMove,
                params: draft.params,
              )
            : current,
    ];
    final renames = Map<String, String>.of(config.renames)
      ..[column.id] = draft.label;
    onConfigChanged(
      config.copyWith(parameterized: parameterized, renames: renames),
    );
  }

  /// Deletes the parameterized or compound column [id] at once and offers
  /// Undo, asking first only when "Confirm before delete" is on (see
  /// `confirm_delete.dart`). The column goes from the order, hidden set and
  /// renames as well as its own list; Undo puts each piece back into the
  /// configuration as it then stands ([restoreDeletedMatrixColumn]), so an
  /// edit made in between is kept.
  Future<void> _deleteCustomColumn(
    BuildContext context,
    String id,
    String label,
  ) async {
    if (!await confirmDeleteIfEnabled(context, itemLabel: label)) return;
    if (!context.mounted) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final accessibleNavigation = MediaQuery.accessibleNavigationOf(context);
    final before = (currentConfig ?? () => config)();
    if (!before.customColumnIds.contains(id)) return;
    final after = before.copyWith(
      parameterized: [
        for (final c in before.parameterized)
          if (c.id != id) c,
      ],
      compound: [
        for (final c in before.compound)
          if (c.id != id) c,
      ],
      order: [
        for (final o in before.order)
          if (o != id) o,
      ],
      hidden: Set<String>.of(before.hidden)..remove(id),
      renames: Map<String, String>.of(before.renames)..remove(id),
    );
    // Captured now: Undo can run after this editor has gone.
    final report = onConfigChanged;
    final current = currentConfig ?? () => after;
    report(after);
    if (messenger == null) return;
    showUndoSnackBar(
      messenger,
      actionKey: ValueKey('matrix-column-delete-undo-$id'),
      // Nothing else brings it back: a later prompt carries this Undo.
      onlyWayBack: true,
      message: l10n.commonDeletedSnack(label),
      undoLabel: l10n.commonUndo,
      undoFailedMessage: l10n.commonUndoFailed,
      accessibleNavigation: accessibleNavigation,
      onUndo: () =>
          report(restoreDeletedMatrixColumn(current(), before: before, id: id)),
    );
  }

  Future<void> _confirmRestoreTrueDefaults(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.settingsMatrixColumnsResetTrueTitle),
        content: Text(l10n.settingsMatrixColumnsResetTrueBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: destructiveFilledButtonStyle(Theme.of(context).colorScheme),
            key: const ValueKey('matrix-column-reset-true-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.settingsMatrixColumnsResetTrueConfirm),
          ),
        ],
      ),
      animationStyle: AppMotion.styleFor(context),
    );
    if (confirmed ?? false) _restoreTrueDefaults();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final columns = _orderedColumns();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: l10n.settingsMatrixColumnsHeader),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Text(
            l10n.settingsMatrixColumnsSubtitle,
            style: theme.textTheme.bodySmall,
          ),
        ),
        Expanded(
          child: ReorderableListView(
            onReorderItem: _reorder,
            buildDefaultDragHandles: false,
            children: [
              for (var i = 0; i < columns.length; i++)
                _buildColumnRow(context, columns[i], i, columns.length),
            ],
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.sm,
          ),
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              OutlinedButton.icon(
                key: const ValueKey('matrix-column-add-parameterized'),
                onPressed: () => _addParameterized(context),
                icon: const Icon(Icons.add),
                label: Text(l10n.settingsMatrixColumnsParameterizedAdd),
              ),
              OutlinedButton.icon(
                key: const ValueKey('matrix-column-add-compound'),
                onPressed: () => _addCompound(context),
                icon: const Icon(Icons.add),
                label: Text(l10n.settingsMatrixColumnsCompoundAdd),
              ),
              OutlinedButton.icon(
                key: const ValueKey('matrix-column-reset-removed'),
                onPressed: _restoreRemovedDefaults,
                icon: const Icon(Icons.restore),
                label: Text(l10n.settingsMatrixColumnsResetRemoved),
              ),
              OutlinedButton.icon(
                key: const ValueKey('matrix-column-reset-true'),
                onPressed: () => _confirmRestoreTrueDefaults(context),
                icon: const Icon(Icons.settings_backup_restore),
                label: Text(l10n.settingsMatrixColumnsResetTrue),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildColumnRow(
    BuildContext context,
    MatrixColumn column,
    int index,
    int count,
  ) {
    final l10n = AppLocalizations.of(context);
    ParameterizedColumn? parameterized;
    for (final candidate in config.parameterized) {
      if (candidate.id == column.moveId) {
        parameterized = candidate;
        break;
      }
    }
    final parameterizedColumn = parameterized;
    CompoundColumn? compound;
    for (final candidate in config.compound) {
      if (candidate.id == column.moveId) {
        compound = candidate;
        break;
      }
    }
    final compoundColumn = compound;
    return _ColumnRow(
      key: ValueKey('matrix-column-row-${column.moveId}'),
      index: index,
      label: _effectiveLabel(column),
      hidden: config.hidden.contains(column.moveId),
      renamed: config.renames.containsKey(column.moveId),
      onRename: () => _promptRename(context, column),
      onToggleHidden: () => _toggleHidden(column.moveId),
      columnId: column.moveId,
      onMoveUp: index == 0
          ? null
          : () {
              _reorder(index, index - 1);
              announceMoved(
                context,
                name: _effectiveLabel(column),
                position: index,
                count: count,
              );
            },
      onMoveDown: index == count - 1
          ? null
          : () {
              _reorder(index, index + 1);
              announceMoved(
                context,
                name: _effectiveLabel(column),
                position: index + 2,
                count: count,
              );
            },
      onEditDetails: parameterizedColumn == null
          ? compoundColumn == null
                ? null
                : () => _editCompound(context, compoundColumn)
          : () => _editParameterized(context, parameterizedColumn),
      detailsTooltip: compoundColumn == null
          ? null
          : l10n.settingsMatrixColumnsCompoundEdit,
      onDelete: parameterizedColumn == null && compoundColumn == null
          ? null
          : () => _deleteCustomColumn(
              context,
              column.moveId,
              _effectiveLabel(column),
            ),
      deleteTooltip: compoundColumn == null
          ? null
          : l10n.settingsMatrixColumnsCompoundDelete,
    );
  }
}

/// One reorderable column row: drag handle, label (struck through when hidden),
/// a rename action, and a remove/restore toggle.
class _ColumnRow extends StatelessWidget {
  const _ColumnRow({
    super.key,
    required this.index,
    required this.label,
    required this.hidden,
    required this.renamed,
    required this.onRename,
    required this.onToggleHidden,
    required this.columnId,
    required this.onMoveUp,
    required this.onMoveDown,
    this.onEditDetails,
    this.onDelete,
    this.detailsTooltip,
    this.deleteTooltip,
  });

  final int index;
  final String label;
  final bool hidden;
  final bool renamed;
  final VoidCallback onRename;
  final VoidCallback onToggleHidden;
  final String columnId;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback? onEditDetails;
  final VoidCallback? onDelete;
  final String? detailsTooltip;
  final String? deleteTooltip;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ListTile(
      dense: true,
      leading: ReorderableDragStartListener(
        index: index,
        child: Semantics(
          label: l10n.settingsMatrixColumnsDragToReorder(label),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
            child: Icon(Icons.drag_handle),
          ),
        ),
      ),
      title: Text(
        label,
        style: hidden
            ? theme.textTheme.bodyMedium?.copyWith(
                decoration: TextDecoration.lineThrough,
                color: theme.colorScheme.onSurfaceVariant,
              )
            : theme.textTheme.bodyMedium,
      ),
      // The actions sit on their own wrapping line under the label rather than
      // in a trailing slot: with the move buttons there are up to six
      // full-size targets, which do not fit beside the label on a phone.
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (renamed) Text(l10n.settingsMatrixColumnsRenamedBadge),
          Wrap(
            children: [
              ReorderMoveButtons(
                keyPrefix: 'matrix-column-$columnId',
                name: label,
                onMoveUp: onMoveUp,
                onMoveDown: onMoveDown,
              ),
              if (onEditDetails != null)
                IconButton(
                  key: ValueKey('matrix-column-edit-details-$columnId'),
                  icon: const Icon(Icons.tune),
                  tooltip:
                      detailsTooltip ??
                      l10n.settingsMatrixColumnsParameterizedEdit,
                  onPressed: onEditDetails,
                ),
              IconButton(
                key: ValueKey('matrix-column-rename-$columnId'),
                icon: const Icon(Icons.edit_outlined),
                tooltip: l10n.settingsMatrixColumnsRenameTooltip,
                onPressed: onRename,
              ),
              IconButton(
                key: ValueKey(
                  hidden
                      ? 'matrix-column-restore-$columnId'
                      : 'matrix-column-remove-$columnId',
                ),
                icon: Icon(
                  hidden
                      ? Icons.add_circle_outline
                      : Icons.remove_circle_outline,
                ),
                tooltip: hidden
                    ? l10n.settingsMatrixColumnsRestoreTooltip
                    : l10n.settingsMatrixColumnsRemoveTooltip,
                onPressed: onToggleHidden,
              ),
              if (onDelete != null)
                IconButton(
                  key: ValueKey('matrix-column-delete-$columnId'),
                  icon: const Icon(Icons.delete_outline),
                  tooltip:
                      deleteTooltip ??
                      l10n.settingsMatrixColumnsParameterizedDelete,
                  onPressed: onDelete,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The column-rename dialog. Owns its [TextEditingController] so it is disposed
/// only after the dialog's exit transition completes (disposing it eagerly in
/// the caller tears it down while the closing frame still rebuilds the field).
/// Pops the entered text on save (empty clears the rename) or `null` on cancel.
class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.initialValue, required this.defaultLabel});

  final String initialValue;
  final String defaultLabel;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DirtyDialogGuard(
      listenable: _controller,
      isDirty: () => _controller.text != widget.initialValue,
      child: AlertDialog(
        title: Text(l10n.settingsMatrixColumnsRenameTitle),
        content: TextField(
          key: const ValueKey('matrix-column-rename-field'),
          controller: _controller,
          inputFormatters: kShortTextLimit,
          autofocus: true,
          decoration: InputDecoration(
            labelText: l10n.settingsMatrixColumnsRenameLabel,
            hintText: widget.defaultLabel,
          ),
          onSubmitted: (value) => Navigator.of(context).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            key: const ValueKey('matrix-column-rename-confirm'),
            onPressed: () => Navigator.of(context).pop(_controller.text),
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
  }
}

/// A chip that adds or drops one constraint.
///
/// A [FilterChip] keeps its label to one line, which at large text on a phone
/// cuts off the words that tell two apart ("1st time", "2nd time"), so this
/// one's wraps. The chip measures its label's height before it takes its
/// padding and check mark off the width, which would cut the last line off a
/// wrapped one, so both are inside the label here, at the chip's own sizes.
class _ConstraintChip extends StatelessWidget {
  const _ConstraintChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) => FilterChip(
    padding: EdgeInsets.zero,
    labelPadding: EdgeInsets.zero,
    showCheckmark: false,
    selected: selected,
    onSelected: onSelected,
    label: Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        selected ? AppSpacing.xs : AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (selected)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
              // In the label's color, which the chip sets for its state.
              child: Builder(
                builder: (context) => Icon(
                  Icons.check,
                  size: 18,
                  color: DefaultTextStyle.of(context).style.color,
                ),
              ),
            ),
          // Over the chip's own limit of one line, and more than a label needs.
          Flexible(child: Text(label, softWrap: true, maxLines: 10)),
        ],
      ),
    ),
  );
}

class _ParameterizedColumnDraft {
  const _ParameterizedColumnDraft({
    required this.baseMove,
    required this.params,
    required this.label,
  });

  final String baseMove;
  final Map<String, Object?> params;
  final String label;
}

class _ParameterizedColumnDialog extends StatefulWidget {
  const _ParameterizedColumnDialog({
    required this.taxonomy,
    required this.dialect,
    this.initial,
    this.initialLabel = '',
  });

  final Taxonomy taxonomy;

  /// The active dialect, for the constraints' labels and dancers.
  final Dialect dialect;
  final ParameterizedColumn? initial;
  final String initialLabel;

  @override
  State<_ParameterizedColumnDialog> createState() =>
      _ParameterizedColumnDialogState();
}

class _ParameterizedColumnDialogState
    extends State<_ParameterizedColumnDialog> {
  late String _baseMove = _initialMove();
  late final TextEditingController _label = TextEditingController(
    text: widget.initialLabel,
  );
  late Map<String, Object?> _params = _initialParams();
  late Set<String> _selected = _params.keys.toSet();

  MoveDef get _move => widget.taxonomy.moves[_baseMove]!;

  /// The move and constraints the dialog opened with, to tell an edit from an
  /// untouched dialog.
  late final String _startMove;
  late final Map<String, Object?> _startParams;

  @override
  void initState() {
    super.initState();
    // Read now: a lazy initializer would first run on the first edit.
    _startMove = _baseMove;
    _startParams = Map.of(_params);
  }

  /// Whether anything was changed since the dialog opened. A dirty dialog
  /// ignores a tap outside it, Escape and Back, so a stray one cannot discard
  /// the edits; its Cancel and Save buttons still close it.
  bool _isDirty() =>
      _label.text != widget.initialLabel ||
      _baseMove != _startMove ||
      !mapEquals(_params, _startParams);

  String _initialMove() {
    final initialMove = _editableMove(
      widget.taxonomy,
      widget.initial?.baseMove,
    );
    if (initialMove != null && widget.taxonomy.moves.containsKey(initialMove)) {
      return initialMove;
    }
    return widget.taxonomy.moves.keys.first;
  }

  Map<String, Object?> _initialParams() {
    final initial = widget.initial;
    if (initial == null) return {};
    final params = _editableParams(
      widget.taxonomy,
      initial.baseMove,
      initial.params,
    );
    return {
      for (final entry in params.entries)
        if (_move.params.containsKey(entry.key))
          entry.key: _move.params[entry.key]!.validate(entry.value)
              ? entry.value
              : _move.params[entry.key]!.defaultValue,
    };
  }

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  void _changeMove(String move) {
    setState(() {
      _baseMove = move;
      _params = {};
      _selected = {};
    });
  }

  void _toggleParam(String key, bool selected) {
    setState(() {
      if (selected) {
        _selected.add(key);
        _params[key] = _move.params[key]!.defaultValue;
      } else {
        _selected.remove(key);
        _params.remove(key);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final params = _move.params.entries.toList();
    return DirtyDialogGuard(
      listenable: _label,
      isDirty: _isDirty,
      child: AlertDialog(
        title: Text(
          widget.initial == null
              ? l10n.settingsMatrixColumnsParameterizedTitle
              : l10n.settingsMatrixColumnsParameterizedEditTitle,
        ),
        content: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppDropdownField<String>(
                  key: const ValueKey('matrix-parameterized-move'),
                  value: _baseMove,
                  // Every figure in the glossary: typing one finds it.
                  filterable: true,
                  decoration: InputDecoration(
                    labelText: l10n.settingsMatrixColumnsParameterizedMove,
                  ),
                  entries: [
                    for (final move in widget.taxonomy.moves.values)
                      AppDropdownEntry(value: move.id, label: move.displayName),
                  ],
                  onChanged: _changeMove,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  l10n.settingsMatrixColumnsParameterizedConstraints,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                if (params.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Text(
                      l10n.settingsMatrixColumnsParameterizedNoParams,
                    ),
                  )
                else ...[
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final entry in params)
                        _ConstraintChip(
                          key: ValueKey(
                            'matrix-parameterized-constraint-${entry.key}',
                          ),
                          label: figureParamKeyLabel(
                            l10n,
                            entry.key,
                            moveId: _baseMove,
                            params: _params,
                            dialect: widget.dialect,
                          ),
                          selected: _selected.contains(entry.key),
                          onSelected: (selected) =>
                              _toggleParam(entry.key, selected),
                        ),
                    ],
                  ),
                  for (final entry in params)
                    if (_selected.contains(entry.key))
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: FigureParamEditor(
                          key: ValueKey(
                            'matrix-parameterized-editor-${entry.key}',
                          ),
                          keyPrefix: 'matrix-parameterized',
                          paramKey: entry.key,
                          spec: entry.value,
                          value: _params[entry.key],
                          onChanged: (value) =>
                              setState(() => _params[entry.key] = value),
                          dialect: widget.dialect,
                          moveId: _baseMove,
                          params: _params,
                        ),
                      ),
                ],
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  key: const ValueKey('matrix-parameterized-label'),
                  controller: _label,
                  inputFormatters: kShortTextLimit,
                  decoration: InputDecoration(
                    labelText: l10n.settingsMatrixColumnsParameterizedLabel,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            key: const ValueKey('matrix-parameterized-save'),
            onPressed: _label.text.trim().isEmpty
                ? null
                : () {
                    // Saved as a long lines column when it is one (v39).
                    final saved = savedMatrixConstraint(
                      _baseMove,
                      Map<String, Object?>.of(_params),
                      widget.taxonomy,
                    );
                    Navigator.of(context).pop(
                      _ParameterizedColumnDraft(
                        baseMove: saved.move,
                        params: saved.params,
                        label: _label.text.trim(),
                      ),
                    );
                  },
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
  }
}

class _CompoundColumnDraft {
  const _CompoundColumnDraft({required this.steps, required this.label});

  final List<StepMatcher> steps;
  final String label;
}

class _CompoundStepDraft {
  _CompoundStepDraft({required this.move, required Map<String, Object?> params})
    : params = params,
      selected = params.keys.toSet();

  String move;
  Map<String, Object?> params;
  Set<String> selected;
}

class _CompoundColumnDialog extends StatefulWidget {
  const _CompoundColumnDialog({
    required this.taxonomy,
    required this.dialect,
    this.initial,
    this.initialLabel = '',
  });

  final Taxonomy taxonomy;

  /// The active dialect, for the constraints' labels and dancers.
  final Dialect dialect;
  final CompoundColumn? initial;
  final String initialLabel;

  @override
  State<_CompoundColumnDialog> createState() => _CompoundColumnDialogState();
}

class _CompoundColumnDialogState extends State<_CompoundColumnDialog> {
  late final TextEditingController _label = TextEditingController(
    text: widget.initialLabel,
  );
  late final List<_CompoundStepDraft> _steps = _initialSteps();

  /// The steps the dialog opened with, to tell an edit from an untouched
  /// dialog.
  late final List<StepMatcher> _startSteps;

  @override
  void initState() {
    super.initState();
    // Read now: a lazy initializer would first run on the first edit.
    _startSteps = _snapshot();
  }

  List<StepMatcher> _snapshot() => [
    for (final step in _steps)
      StepMatcher(move: step.move, params: Map.of(step.params)),
  ];

  /// Whether anything was changed since the dialog opened. A dirty dialog
  /// ignores a tap outside it, Escape and Back, so a stray one cannot discard
  /// the edits; its Cancel and Save buttons still close it.
  bool _isDirty() {
    if (_label.text != widget.initialLabel) return true;
    final now = _snapshot();
    if (now.length != _startSteps.length) return true;
    for (var i = 0; i < now.length; i++) {
      if (now[i].move != _startSteps[i].move ||
          !mapEquals(now[i].params, _startSteps[i].params)) {
        return true;
      }
    }
    return false;
  }

  String _moveOrDefault(String? move) =>
      move != null && widget.taxonomy.moves.containsKey(move)
      ? move
      : widget.taxonomy.moves.keys.first;

  _CompoundStepDraft _draftFor(StepMatcher? initial) {
    final move = _moveOrDefault(_editableMove(widget.taxonomy, initial?.move));
    final def = widget.taxonomy.moves[move]!;
    final params = <String, Object?>{};
    final initialParams = initial == null
        ? const <String, Object?>{}
        : _editableParams(widget.taxonomy, initial.move, initial.params);
    for (final entry in initialParams.entries) {
      final spec = def.params[entry.key];
      if (spec != null) {
        params[entry.key] = spec.validate(entry.value)
            ? entry.value
            : spec.defaultValue;
      }
    }
    return _CompoundStepDraft(move: move, params: params);
  }

  List<_CompoundStepDraft> _initialSteps() {
    final initial = widget.initial?.steps ?? const <StepMatcher>[];
    final steps = [for (final step in initial) _draftFor(step)];
    return steps.isEmpty ? [_draftFor(null), _draftFor(null)] : steps;
  }

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  void _changeMove(int index, String move) {
    setState(() => _steps[index] = _draftFor(StepMatcher(move: move)));
  }

  void _toggleParam(int index, String key, bool selected) {
    final step = _steps[index];
    setState(() {
      if (selected) {
        step.selected.add(key);
        step.params[key] =
            widget.taxonomy.moves[step.move]!.params[key]!.defaultValue;
      } else {
        step.selected.remove(key);
        step.params.remove(key);
      }
    });
  }

  void _setParam(int index, String key, Object? value) {
    setState(() => _steps[index].params[key] = value);
  }

  void _addStep() {
    setState(() => _steps.add(_draftFor(null)));
  }

  void _removeStep(int index) {
    setState(() => _steps.removeAt(index));
  }

  void _moveStep(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _steps.length) return;
    setState(() {
      final moved = _steps.removeAt(index);
      _steps.insert(target, moved);
    });
  }

  bool _validStep(_CompoundStepDraft step) {
    final def = widget.taxonomy.moves[step.move];
    if (def == null) return false;
    for (final entry in step.params.entries) {
      final spec = def.params[entry.key];
      if (spec == null || !spec.validate(entry.value)) return false;
    }
    return true;
  }

  bool get _canSave =>
      _label.text.trim().isNotEmpty &&
      _steps.length >= 2 &&
      _steps.every(_validStep);

  _CompoundColumnDraft _saveDraft() => _CompoundColumnDraft(
    steps: [
      for (final step in _steps)
        if (savedMatrixConstraint(
              step.move,
              Map.of(step.params),
              widget.taxonomy,
            )
            case (:final move, :final params))
          // Saved as a long lines step when it is one (v39).
          StepMatcher(move: move, params: params),
    ],
    label: _label.text.trim(),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DirtyDialogGuard(
      listenable: _label,
      isDirty: _isDirty,
      child: AlertDialog(
        title: Text(
          widget.initial == null
              ? l10n.settingsMatrixColumnsCompoundTitle
              : l10n.settingsMatrixColumnsCompoundEditTitle,
        ),
        content: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.settingsMatrixColumnsCompoundSteps,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                for (var index = 0; index < _steps.length; index++)
                  _buildStep(context, index),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    key: const ValueKey('matrix-compound-add-step'),
                    onPressed: _addStep,
                    icon: const Icon(Icons.add),
                    label: Text(l10n.settingsMatrixColumnsCompoundAddStep),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  key: const ValueKey('matrix-compound-label'),
                  controller: _label,
                  inputFormatters: kShortTextLimit,
                  decoration: InputDecoration(
                    labelText: l10n.settingsMatrixColumnsCompoundLabel,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            key: const ValueKey('matrix-compound-save'),
            onPressed: _canSave
                ? () => Navigator.of(context).pop(_saveDraft())
                : null,
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
  }

  Widget _buildStep(BuildContext context, int index) {
    final l10n = AppLocalizations.of(context);
    final step = _steps[index];
    final move = widget.taxonomy.moves[step.move]!;
    final params = move.params.entries.toList();
    return Card(
      key: ValueKey('matrix-compound-step-$index'),
      margin: const EdgeInsets.only(top: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${index + 1}. ${l10n.settingsMatrixColumnsCompoundSteps}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                IconButton(
                  key: ValueKey('matrix-compound-step-up-$index'),
                  tooltip: l10n.settingsMatrixColumnsCompoundMoveUp,
                  onPressed: index == 0 ? null : () => _moveStep(index, -1),
                  icon: const Icon(Icons.arrow_upward),
                ),
                IconButton(
                  key: ValueKey('matrix-compound-step-down-$index'),
                  tooltip: l10n.settingsMatrixColumnsCompoundMoveDown,
                  onPressed: index == _steps.length - 1
                      ? null
                      : () => _moveStep(index, 1),
                  icon: const Icon(Icons.arrow_downward),
                ),
                IconButton(
                  key: ValueKey('matrix-compound-step-remove-$index'),
                  tooltip: l10n.settingsMatrixColumnsCompoundRemoveStep,
                  onPressed: () => _removeStep(index),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
              ],
            ),
            AppDropdownField<String>(
              key: ValueKey('matrix-compound-step-move-$index'),
              value: step.move,
              // Every figure in the glossary: typing one finds it.
              filterable: true,
              decoration: InputDecoration(
                labelText: l10n.settingsMatrixColumnsCompoundMove,
              ),
              entries: [
                for (final candidate in widget.taxonomy.moves.values)
                  AppDropdownEntry(
                    value: candidate.id,
                    label: candidate.displayName,
                  ),
              ],
              onChanged: (value) => _changeMove(index, value),
            ),
            if (params.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.settingsMatrixColumnsCompoundParameters,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final entry in params)
                    _ConstraintChip(
                      key: ValueKey(
                        'matrix-compound-step-$index-constraint-${entry.key}',
                      ),
                      label: figureParamKeyLabel(
                        l10n,
                        entry.key,
                        moveId: step.move,
                        params: step.params,
                        dialect: widget.dialect,
                      ),
                      selected: step.selected.contains(entry.key),
                      onSelected: (selected) =>
                          _toggleParam(index, entry.key, selected),
                    ),
                ],
              ),
              for (final entry in params)
                if (step.selected.contains(entry.key))
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: FigureParamEditor(
                      key: ValueKey(
                        'matrix-compound-step-$index-editor-${entry.key}',
                      ),
                      keyPrefix: 'matrix-compound-step-$index',
                      paramKey: entry.key,
                      spec: entry.value,
                      value: step.params[entry.key],
                      onChanged: (value) => _setParam(index, entry.key, value),
                      dialect: widget.dialect,
                      moveId: step.move,
                      params: step.params,
                    ),
                  ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The move a saved column's base [move] is edited as: an alias opens as its
/// target. A column names an alias only when it is an alias listed as a move:
/// saved on `long_lines` or `pass_by` while each was a move (before taxonomy
/// v39 and v40), or saved there by [savedMatrixConstraint] from its target
/// with the pin; the picker offers moves alone.
String? _editableMove(Taxonomy taxonomy, String? move) =>
    move == null ? null : taxonomy.aliases[move]?.targetMove ?? move;

/// A saved column's [params] as edited under [_editableMove]: an alias's
/// pinned params join them, so the column still matches what it did (core's
/// `columnKeyForFigure` reads an alias base move the same way).
Map<String, Object?> _editableParams(
  Taxonomy taxonomy,
  String move,
  Map<String, Object?> params,
) => {...?taxonomy.aliases[move]?.pinnedParams, ...params};

/// [current] with the custom column [id] put back as [before] had it: Undo of
/// a column delete. Each piece goes back where it was, clamped to the lists
/// as they now are: the column into its parameterized or compound list, its
/// place in the order, its hidden flag and its label. Everything else in
/// [current] (an edit made after the delete) is kept.
///
/// Throws [StateError] when [current] has a custom column [id] again, or
/// [before] never had one, rather than report an Undo that did nothing.
MatrixColumnConfig restoreDeletedMatrixColumn(
  MatrixColumnConfig current, {
  required MatrixColumnConfig before,
  required String id,
}) {
  if (current.customColumnIds.contains(id)) {
    throw StateError('column $id is already back');
  }
  List<T> putBack<T>(List<T> into, List<T> from, bool Function(T) isIt) {
    final at = from.indexWhere(isIt);
    if (at < 0) return into;
    return into.toList()..insert(at.clamp(0, into.length), from[at]);
  }

  final parameterized = putBack(
    current.parameterized,
    before.parameterized,
    (c) => c.id == id,
  );
  final compound = putBack(
    current.compound,
    before.compound,
    (c) => c.id == id,
  );
  if (identical(parameterized, current.parameterized) &&
      identical(compound, current.compound)) {
    throw StateError('column $id was not in the configuration');
  }
  final label = before.renames[id];
  return current.copyWith(
    parameterized: parameterized,
    compound: compound,
    order: current.order.contains(id)
        ? current.order
        : putBack(current.order, before.order, (o) => o == id),
    hidden: before.hidden.contains(id)
        ? (Set<String>.of(current.hidden)..add(id))
        : current.hidden,
    renames: label == null
        ? current.renames
        : (Map<String, String>.of(current.renames)..[id] = label),
  );
}
