import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/active_dialect_scope.dart';
import '../data/walkthrough_snippet_library_scope.dart';
import '../glossary/figure_titles.dart';
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';
import '../utils/confirm_delete.dart';
import '../utils/undo_snack_bar.dart';
import '../widgets/dirty_dialog_guard.dart';
import '../widgets/empty_state.dart';

/// Manager for the user's personal walkthrough snippet library (#411), reached
/// from Settings › Defaults. Lists each saved per-figure snippet (a readable
/// figure label + its step text) with edit / delete actions. Editing updates
/// the GLOBAL default used wherever that figure appears; deleting removes the
/// default (dances keep any walkthrough text already written).
///
/// All snippet text is user-authored free text: it is rendered plainly (no
/// markup) and soft-clamped by the core [WalkthroughSnippetLibrary].
class WalkthroughSnippetsScreen extends StatelessWidget {
  const WalkthroughSnippetsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = WalkthroughSnippetLibraryScope.of(context);
    final dialects = ActiveDialectScope.of(context);
    // Each snippet is shown in the dialect of its figure's form (ADR-006 W5).
    Dialect dialectOf(String signature) =>
        dialects.forForm(walkthroughSnippetForm(signature));
    final renderer = FigureRenderer(shippedTaxonomies.anyForm);
    final l10n = AppLocalizations.of(context);

    // Precompute each snippet's display label ONCE (describeFigureSignature
    // parses + renders), then sort — instead of recomputing labels inside the
    // O(n log n) comparator, which is expensive with up to 2000 entries.
    final entries =
        controller.library.snippets.entries
            .map(
              (e) => (
                signature: e.key,
                text: e.value,
                label: describeFigureSignature(
                  e.key,
                  shippedTaxonomies.anyForm,
                  renderer,
                  dialectOf(e.key),
                ),
              ),
            )
            .toList()
          ..sort(
            (a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()),
          );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsWalkthroughSnippetsHeader)),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: Text(
              l10n.settingsWalkthroughSnippetsDescription,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          if (entries.isEmpty)
            EmptyState(
              key: const ValueKey('walkthrough-snippets-empty'),
              inline: true,
              icon: EmptyState.glyph(context, Icons.notes_outlined),
              title: l10n.settingsWalkthroughSnippetsEmptyTitle,
              body: l10n.settingsWalkthroughSnippetsEmptyBody,
            )
          else
            for (final entry in entries)
              _SnippetRow(
                key: ValueKey('walkthrough-snippet-${entry.signature}'),
                label: entry.label,
                text: renderer.renderFreeText(
                  entry.text,
                  dialectOf(entry.signature),
                ),
                onEdit: () => _edit(context, entry.signature, entry.text),
                onDelete: () => _delete(context, entry.signature, entry.label),
              ),
        ],
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    String signature,
    String current,
  ) async {
    final controller = WalkthroughSnippetLibraryScope.controllerOf(context);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => _EditSnippetDialog(initial: current),
      animationStyle: AppMotion.styleFor(context),
    );
    if (result == null) return;
    await controller.setSnippet(signature, result);
  }

  /// Deletes the snippet at once and offers Undo, asking first only when
  /// "Confirm before delete" is on (see `confirm_delete.dart`). Undo puts back
  /// the stored text, read from the library at the moment of the delete.
  Future<void> _delete(
    BuildContext context,
    String signature,
    String label,
  ) async {
    final controller = WalkthroughSnippetLibraryScope.controllerOf(context);
    if (!await confirmDeleteIfEnabled(context, itemLabel: label)) return;
    if (!context.mounted) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final accessibleNavigation = MediaQuery.accessibleNavigationOf(context);
    // Read after the confirmation, so Undo puts back what was removed; a
    // snippet already gone (removed elsewhere meanwhile) offers no Undo.
    final stored = controller.library.snippets[signature];
    if (stored == null) return;
    await controller.removeSnippet(signature);
    if (messenger == null) return;
    showUndoSnackBar(
      messenger,
      actionKey: const ValueKey('walkthrough-snippet-delete-undo'),
      // Nothing else brings it back: a later prompt carries this Undo.
      onlyWayBack: true,
      message: l10n.commonDeletedSnack(label),
      undoLabel: l10n.commonUndo,
      undoFailedMessage: l10n.commonUndoFailed,
      accessibleNavigation: accessibleNavigation,
      onUndo: () => controller.restoreSnippet(signature, stored),
    );
  }
}

class _SnippetRow extends StatelessWidget {
  const _SnippetRow({
    super.key,
    required this.label,
    required this.text,
    required this.onEdit,
    required this.onDelete,
  });

  final String label;
  final String text;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(label),
      subtitle: Text(text, maxLines: 3, overflow: TextOverflow.ellipsis),
      onTap: onEdit,
      trailing: IconButton(
        key: ValueKey('walkthrough-snippet-delete-$label'),
        icon: const Icon(Icons.delete_outline),
        onPressed: onDelete,
        tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
      ),
    );
  }
}

class _EditSnippetDialog extends StatefulWidget {
  const _EditSnippetDialog({required this.initial});

  final String initial;

  @override
  State<_EditSnippetDialog> createState() => _EditSnippetDialogState();
}

class _EditSnippetDialogState extends State<_EditSnippetDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initial);
  }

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
      isDirty: () => _controller.text != widget.initial,
      child: AlertDialog(
        title: Text(l10n.settingsWalkthroughSnippetEditTitle),
        content: TextField(
          key: const ValueKey('walkthrough-snippet-edit-field'),
          controller: _controller,
          autofocus: true,
          minLines: 2,
          maxLines: 6,
          maxLength: kMaxWalkthroughSnippetLength,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            key: const ValueKey('walkthrough-snippet-edit-save'),
            onPressed: () => Navigator.of(context).pop(_controller.text),
            child: Text(MaterialLocalizations.of(context).saveButtonLabel),
          ),
        ],
      ),
    );
  }
}
