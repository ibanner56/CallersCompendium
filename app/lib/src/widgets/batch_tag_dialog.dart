import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';
import 'dirty_dialog_guard.dart';
import 'synced_text_limit.dart';

/// Which batch operation the dialog is picking tags for.
enum BatchTagMode { add, remove }

class BatchTagSelection {
  const BatchTagSelection({required this.tagIds, required this.stagedTags});

  final Set<String> tagIds;
  final List<Tag> stagedTags;
}

/// Shows the batch-tag picker for the Collection multi-select flow
/// (`docs/design/ux.md` §1).
///
/// - [BatchTagMode.add] lists tags referenced by live dances and offers inline
///   creation of a staged tag (minted with [uuidV4]); the returned selection is
///   committed together with the affected dances. Commit-time natural-key
///   matching reuses a hidden live row or revives a tombstone.
/// - [BatchTagMode.remove] lists only the [tags] whose ids are in
///   `presentTagIds` (the tags currently on the selected dances); the returned
///   set is subtracted from every selected dance.
///
/// Returns the chosen tag ids, or `null` if the user cancelled. Selection uses
/// [CheckboxListTile] so state is exposed to assistive tech (checkbox role +
/// checked state) and paired with a text label — never color alone.
Future<BatchTagSelection?> showBatchTagDialog(
  BuildContext context, {
  required BatchTagMode mode,
  required List<Tag> tags,
  Set<String>? presentTagIds,
}) {
  final visible = mode == BatchTagMode.remove
      ? tags.where((t) => presentTagIds?.contains(t.id) ?? false).toList()
      : List<Tag>.of(tags);
  return showDialog<BatchTagSelection>(
    context: context,
    builder: (_) => _BatchTagDialog(mode: mode, initialTags: visible),
    animationStyle: AppMotion.styleFor(context),
  );
}

class _BatchTagDialog extends StatefulWidget {
  const _BatchTagDialog({required this.mode, required this.initialTags});

  final BatchTagMode mode;
  final List<Tag> initialTags;

  @override
  State<_BatchTagDialog> createState() => _BatchTagDialogState();
}

class _BatchTagDialogState extends State<_BatchTagDialog> {
  late List<Tag> _tags = List.of(widget.initialTags)
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  final _selected = <String>{};
  final _stagedTags = <String, Tag>{};
  final _newTagController = TextEditingController();
  bool _creating = false;

  @override
  void dispose() {
    _newTagController.dispose();
    super.dispose();
  }

  Future<void> _createTag() async {
    final name = _newTagController.text.trim();
    if (name.isEmpty || _creating) return;
    // Reuse an option already visible in this picker instead of minting a
    // duplicate. Hidden live rows are reconciled at commit time.
    //
    // [naturalKeyMatchKey], the same key `TagRepository.idByName` resolves by,
    // so a canonically equivalent spelling reuses the visible tag rather than
    // showing a second chip that commit then silently merges away. Unlike the
    // author picker this was never a data-loss path — `upsertStaged` resolves
    // the live row before any write — but it is the fourth spelling of one
    // comparison, and the divergence found in review on #1410 is what those
    // produce.
    Tag? existing;
    for (final t in _tags) {
      if (naturalKeyMatchKey(t.name) == naturalKeyMatchKey(name)) {
        existing = t;
        break;
      }
    }
    if (existing != null) {
      final reused = existing;
      setState(() {
        _selected.add(reused.id);
        _newTagController.clear();
      });
      return;
    }
    setState(() => _creating = true);
    final minted = Tag(id: uuidV4(), name: name);
    _stagedTags[minted.id] = minted;
    setState(() {
      _tags = [..._tags, minted]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      _selected.add(minted.id);
      _newTagController.clear();
      _creating = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isAdd = widget.mode == BatchTagMode.add;
    final l10n = AppLocalizations.of(context);
    // Typed work: text in the new-tag field, or a tag already staged from it.
    // Ticking existing tags is a cheap pick, not typed input, so it does not
    // hold the dialog open.
    return DirtyDialogGuard(
      listenable: _newTagController,
      isDirty: () =>
          _newTagController.text.isNotEmpty || _stagedTags.isNotEmpty,
      child: AlertDialog(
        key: const ValueKey('batch-tag-dialog'),
        title: Text(isAdd ? l10n.collectionAddTags : l10n.collectionRemoveTags),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_tags.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                  child: Text(
                    isAdd
                        ? l10n.collectionBatchTagEmptyAdd
                        : l10n.collectionBatchTagEmptyRemove,
                  ),
                )
              else
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final tag in _tags)
                        CheckboxListTile(
                          key: ValueKey('batch-tag-option-${tag.id}'),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: _selected.contains(tag.id),
                          onChanged: (checked) => setState(() {
                            if (checked ?? false) {
                              _selected.add(tag.id);
                            } else {
                              _selected.remove(tag.id);
                            }
                          }),
                          secondary: const Icon(Icons.label_outline),
                          title: Text(tag.name),
                        ),
                    ],
                  ),
                ),
              if (isAdd) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('batch-new-tag-field'),
                        controller: _newTagController,
                        inputFormatters: kShortTextLimit,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          labelText: l10n.collectionCreateTagLabel,
                          isDense: true,
                          border: const OutlineInputBorder(),
                        ),
                        onSubmitted: (_) => _createTag(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      key: const ValueKey('batch-create-tag'),
                      tooltip: l10n.collectionCreateTagButton,
                      icon: const Icon(Icons.add),
                      onPressed: _creating ? null : _createTag,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('batch-tag-cancel'),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: const ValueKey('batch-tag-confirm'),
            onPressed: _selected.isEmpty
                ? null
                : () => Navigator.of(context).pop(
                    BatchTagSelection(
                      tagIds: Set<String>.of(_selected),
                      stagedTags: [
                        for (final tag in _stagedTags.values)
                          if (_selected.contains(tag.id)) tag,
                      ],
                    ),
                  ),
            child: Text(
              isAdd
                  ? l10n.collectionBatchTagAddConfirm
                  : l10n.collectionBatchTagRemoveConfirm,
            ),
          ),
        ],
      ),
    );
  }
}
