import 'dart:async';

import '../theme/state_fills.dart';
import '../widgets/reorder_move_buttons.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/repositories_scope.dart';
import '../diagnostics/error_log.dart';
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';
import '../utils/confirm_delete.dart';
import '../utils/undo_snack_bar.dart';
import '../widgets/confirm_discard_changes.dart';
import '../widgets/empty_state.dart';
import '../widgets/load_error_view.dart';
import '../widgets/app_dropdown_field.dart';
import '../widgets/synced_text_limit.dart';
import 'settings/settings_keys.dart';
import '../widgets/adaptive_fab.dart';

/// Localized label for a [CustomFieldType]. Mirrors the app-side enum-label
/// helper pattern (see `search/facet_labels.dart`): the enum lives in the
/// Flutter-free `compendium_core` package (ADR-001) so it cannot carry an
/// `AppLocalizations`-aware label itself.
String customFieldTypeLabel(AppLocalizations l10n, CustomFieldType type) =>
    switch (type) {
      CustomFieldType.text => l10n.customFieldsTypeText,
      CustomFieldType.number => l10n.customFieldsTypeNumber,
      CustomFieldType.boolean => l10n.customFieldsTypeBoolean,
      CustomFieldType.choice => l10n.customFieldsTypeChoice,
    };

/// Shows the one-time notice that custom fields travel with the collection,
/// unless it has been shown before: when the user creates their first custom
/// field here, or when an import creates one (pre-release audit PRIV-04). The
/// latch is set before the dialog is awaited, so a crash during the dialog
/// never shows it again at the next launch.
Future<void> showCustomFieldSharingNoticeOnce(
  BuildContext context,
  SettingsRepository settings,
) async {
  if (await settings.contains(kCustomFieldSharingDisclosureKey)) return;
  await settings.set(kCustomFieldSharingDisclosureKey, true);
  if (!context.mounted) return;
  final l10n = AppLocalizations.of(context);
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.customFieldsSharingNoticeTitle),
      content: Text(l10n.customFieldsSharingNoticeBody),
      actions: [
        FilledButton(
          key: const ValueKey('sharing-disclosure-ok'),
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(l10n.customFieldsSharingNoticeOk),
        ),
      ],
    ),
    animationStyle: AppMotion.styleFor(context),
  );
}

/// Manages the user-defined custom field schema (`docs/design/ux.md` §4).
///
/// Lists all [CustomFieldDef]s and lets the user create, edit, and delete them.
/// Reached from the Collection screen's app-bar "Manage custom fields" action.
///
/// **Mutability guards (flagged product decisions, implemented as defaults):**
/// - Type is immutable once a field has values on any dance (changing type would
///   strand/mis-decode stored values — no value-migration in v1).
/// - Key is editable only while the field is unused (it is the stable
///   storage/search key).
/// - Label, showInList, searchable, and shareable are always editable.
/// - For choice fields: adding choices is always fine; removing a choice that
///   is currently in use on any dance is blocked with a clear message.
class CustomFieldsScreen extends StatefulWidget {
  const CustomFieldsScreen({super.key, this.onClose});

  /// Dismisses an embedded detail-pane instance rather than popping a route.
  final VoidCallback? onClose;

  @override
  State<CustomFieldsScreen> createState() => _CustomFieldsScreenState();
}

class _CustomFieldsScreenState extends State<CustomFieldsScreen> {
  late CompendiumRepositories _repos;
  bool _started = false;

  List<CustomFieldDef> _defs = [];
  bool _loading = true;
  Object? _loadError;

  /// The live custom-field definitions (issue #768).
  ///
  /// Watches `custom_field_defs` only. `isInUse` and `listUsedChoiceValues`
  /// read `custom_field_values` and are deliberately outside this stream — see
  /// `CustomFieldDefRepository.watchAll`. They are asked on demand, at the
  /// moment the form opens, which is when their answer is used.
  StreamSubscription<List<CustomFieldDef>>? _defsSub;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _repos = RepositoriesScope.of(context);
    _subscribe();
  }

  void _subscribe() {
    _defsSub = _repos.customFieldDefs.watchAll().listen(
      (defs) {
        if (!mounted) return;
        setState(() {
          _defs = defs;
          _loading = false;
          _loadError = null;
        });
      },
      onError: (Object e, StackTrace stackTrace) {
        logCaughtError(
          e,
          stackTrace,
          source: 'custom_fields_screen._subscribe',
        );
        if (!mounted) return;
        setState(() {
          _loadError = e;
          _loading = false;
        });
      },
    );
  }

  /// Retry after a load error: the stream may have terminated with it, so a
  /// fresh subscription is opened rather than waiting for an emit that a closed
  /// source will never produce.
  void _retry() {
    unawaited(_defsSub?.cancel());
    _defsSub = null;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    _subscribe();
  }

  @override
  void dispose() {
    unawaited(_defsSub?.cancel());
    super.dispose();
  }

  Future<void> _openForm({CustomFieldDef? existing}) async {
    // For edit mode, check usage directly on the customFieldValues table
    // (avoids loading the entire dance collection just for an in-use flag).
    Set<String> usedChoiceValues = {};
    bool inUse = false;
    if (existing != null) {
      inUse = await _repos.customFieldDefs.isInUse(existing.id);
      if (existing.type == CustomFieldType.choice && inUse) {
        usedChoiceValues = await _repos.customFieldDefs.listUsedChoiceValues(
          existing.id,
        );
      }
    }

    if (!mounted) return;
    final result = await showModalBottomSheet<CustomFieldDef>(
      context: context,
      isScrollControlled: true,
      // A swipe would close the form without asking about unsaved changes: it
      // pops the route directly, past the form's [DiscardChangesGuard].
      enableDrag: false,
      builder: (_) => _CustomFieldForm(
        existing: existing,
        inUse: inUse,
        usedChoiceValues: usedChoiceValues,
      ),
      sheetAnimationStyle: AppMotion.styleFor(context),
    );
    if (result != null) {
      final isNew = existing == null;
      // Safe discard: `result` may carry a freshly minted UUID, and upsert
      // returns the id the row actually occupies, which differs when a
      // tombstoned CustomFieldDef already held this UNIQUE key and was adopted.
      // The returned id is not needed because `result` is never referenced
      // again and the list is re-read from the database rather than patched
      // locally, so displayed state carries the adopted id either way.
      //
      // That re-read used to be an explicit `_load()` below, and this comment
      // used to say the discard became a bug if it were removed (issue #768).
      // It has been removed — the screen now subscribes to
      // `customFieldDefs.watchAll()`, and the upsert writes the table the
      // stream watches, so the re-read still happens. The invalidating
      // condition is therefore no longer "`_load()` is removed" but **"this
      // screen stops re-reading definitions from the database"**, which is the
      // property the discard actually depends on. Patching `_defs` locally from
      // `result` would reintroduce the bug the original comment warned about,
      // because `result` carries the pre-adoption id.
      try {
        // ignore: unused_result
        await _repos.customFieldDefs.upsert(result, localUserEdit: true);
      } on DuplicateNaturalKeyError catch (error, stackTrace) {
        // The key belongs to another definition, so nothing was written.
        // Before #1348 the repository kept the old key and raised nothing: the
        // screen's re-read then showed the un-renamed field with no
        // explanation of why the rename had not taken.
        //
        // A **creation** onto a live key used to escape this catch entirely:
        // the repository reached the insert and SQLite refused it with a raw
        // `SqliteException`, so there was no snackbar, no diagnostic entry, and
        // no field — the key validator checks format only, so nothing upstream
        // stopped it either. The repository now refuses it with this same typed
        // error.
        logCaughtError(
          error,
          stackTrace,
          source: 'custom_fields_screen._openForm',
        );
        if (!mounted) return;
        final l10n = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            key: const ValueKey('field-key-duplicate-snackbar'),
            // Two outcomes, two sentences. The rename copy says the key was not
            // changed, which on a creation would describe a field that does not
            // exist; the creation copy says nothing was created. Neither may
            // read better than what happened — the incumbent is untouched in
            // both cases.
            content: Text(
              isNew
                  ? l10n.customFieldsKeyDuplicateNew(result.key)
                  : l10n.customFieldsKeyDuplicate(result.key),
            ),
          ),
        );
        return;
      }
      // Show the one-time sharing disclosure when the user creates their very
      // first custom field.
      if (isNew && mounted) {
        await showCustomFieldSharingNoticeOnce(context, _repos.settings);
      }
      // No reload: the upsert writes `custom_field_defs`, which this screen
      // watches.
    }
  }

  /// Deletes [def] at once and offers Undo, asking first only when "Confirm
  /// before delete" is on (see `confirm_delete.dart`). A field still holding a
  /// value on a live dance is not deleted: the repository refuses, and the
  /// snackbar says why instead.
  Future<void> _delete(CustomFieldDef def) async {
    if (!await confirmDeleteIfEnabled(context, itemLabel: def.label)) return;
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final accessibleNavigation = MediaQuery.accessibleNavigationOf(context);
    final repos = _repos;
    try {
      await repos.customFieldDefs.delete(def.id);
      // No reload: the delete tombstones the row and the stream re-emits;
      // Undo's restore clears the tombstone and it re-emits again.
      showUndoSnackBar(
        messenger,
        key: const ValueKey('delete-success-snackbar'),
        actionKey: const ValueKey('custom-field-delete-undo'),
        // Nothing else brings it back: a later prompt carries this Undo.
        onlyWayBack: true,
        message: l10n.commonDeletedSnack(def.label),
        undoLabel: l10n.commonUndo,
        undoFailedMessage: l10n.commonUndoFailed,
        accessibleNavigation: accessibleNavigation,
        // A new field given the same key since takes over this row (the key
        // is unique, and creating adopts the tombstone), so a live row here
        // is that new field: the restore refuses, in its own transaction,
        // rather than report an Undo that brought nothing back.
        onUndo: () => repos.customFieldDefs.restore(
          def.id,
          at: DateTime.now().toUtc(),
          onlyIfDeleted: true,
        ),
      );
    } on CustomFieldInUseException catch (e, st) {
      logCaughtError(e, st, source: 'custom_fields_screen._delete');
      if (!mounted) return;
      // The repo throws CustomFieldInUseException when values still exist on
      // dances. Log the raw error for diagnostics only (CWE-209: never surface
      // it in the UI); the typed count pluralizes the clean message.
      if (kDebugMode) {
        debugPrint('custom field delete blocked: $e\n$st');
      }
      final message = l10n.customFieldsDeleteInUse(def.label, e.danceCount);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: const ValueKey('delete-in-use-snackbar'),
          content: Text(message),
        ),
      );
    } catch (e, st) {
      // Any other failure used to escape unreported, so the row simply stayed
      // and the caller had no idea why. Logged for diagnostics; the snackbar
      // names the field and says to try again, never the raw error (CWE-209).
      logCaughtError(e, st, source: 'custom_fields_screen._delete');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: const ValueKey('delete-failed-snackbar'),
          content: Text(l10n.customFieldsDeleteFailed(def.label)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.customFieldsTitle),
        leading: widget.onClose == null
            ? null
            : IconButton(
                key: const ValueKey('custom-fields-close'),
                tooltip: l10n.commonClose,
                icon: const Icon(Icons.close),
                onPressed: widget.onClose,
              ),
      ),
      body: _buildBody(),
      // The floating New is for a list: the empty message carries its own
      // New field button, so it waits until there is a field.
      floatingActionButton: _loading || _loadError != null || _defs.isEmpty
          ? null
          : adaptiveExtendedFab(
              context,
              key: const ValueKey('add-field'),
              heroTag: 'add-field',
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add),
              label: l10n.customFieldsNewField,
            ),
    );
  }

  Widget _buildBody() {
    final l10n = AppLocalizations.of(context);
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadError != null) {
      return LoadErrorView(
        icon: LoadErrorView.errorGlyph(context),
        message: l10n.customFieldsLoadError,
        onRetry: _retry,
      );
    }
    if (_defs.isEmpty) {
      return EmptyState(
        key: const ValueKey('custom-fields-empty'),
        icon: EmptyState.glyph(context, Icons.tune_outlined),
        title: l10n.customFieldsEmptyTitle,
        body: l10n.customFieldsEmptyBody,
        actions: [
          FilledButton.icon(
            key: const ValueKey('custom-fields-empty-add'),
            onPressed: () => _openForm(),
            icon: const Icon(Icons.add),
            label: Text(l10n.customFieldsNewField),
          ),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.only(bottom: AppSpacing.fabClearance),
      itemCount: _defs.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final def = _defs[index];
        return _FieldTile(
          def: def,
          onEdit: () => _openForm(existing: def),
          onDelete: () => _delete(def),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Field list tile
// ---------------------------------------------------------------------------

class _FieldTile extends StatelessWidget {
  const _FieldTile({
    required this.def,
    required this.onEdit,
    required this.onDelete,
  });

  final CustomFieldDef def;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final flags = <String>[];
    if (def.showInList) flags.add(l10n.customFieldsFlagInList);
    if (def.searchable) flags.add(l10n.customFieldsSearchable);
    final subtitle = [
      customFieldTypeLabel(l10n, def.type),
      ...flags,
    ].join(' · ');

    return ListTile(
      key: ValueKey('field-tile-${def.id}'),
      title: Text(def.label),
      subtitle: Text(subtitle),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: ValueKey('edit-field-${def.id}'),
            tooltip: l10n.commonEdit,
            icon: const Icon(Icons.edit_outlined),
            onPressed: onEdit,
          ),
          IconButton(
            key: ValueKey('delete-field-${def.id}'),
            tooltip: l10n.commonDelete,
            icon: const Icon(Icons.delete_outline),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Create / edit form (modal bottom sheet)
// ---------------------------------------------------------------------------

/// Closing the form with unsaved changes (Back, or a tap above it) asks first
/// ([DiscardChangesGuard]); its Cancel button closes it without asking.

class _CustomFieldForm extends StatefulWidget {
  const _CustomFieldForm({
    this.existing,
    required this.inUse,
    required this.usedChoiceValues,
  });

  /// `null` when creating a new field.
  final CustomFieldDef? existing;

  /// True when at least one dance has a value for this field.
  final bool inUse;

  /// The set of choice strings currently stored on some dance. Only meaningful
  /// for choice-type fields; empty for all other types.
  final Set<String> usedChoiceValues;

  @override
  State<_CustomFieldForm> createState() => _CustomFieldFormState();
}

class _CustomFieldFormState extends State<_CustomFieldForm> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _labelController;
  late final TextEditingController _keyController;
  late CustomFieldType _type;
  final List<String> _choices = [];
  bool _showInList = false;
  bool _searchable = true;
  bool _shareable = true;

  // Inline error for the choices list (not a form field).
  String? _choicesError;

  @override
  void initState() {
    super.initState();
    final def = widget.existing;
    _labelController = TextEditingController(text: def?.label ?? '');
    _keyController = TextEditingController(text: def?.key ?? '');
    _type = def?.type ?? CustomFieldType.text;
    if (def?.choices != null) _choices.addAll(def!.choices!);
    _showInList = def?.showInList ?? false;
    _searchable = def?.searchable ?? true;
    _shareable = def?.shareable ?? true;
    _initialChoices = List.of(_choices);
    _textFields = Listenable.merge([_labelController, _keyController]);
  }

  /// The choices as the form opened, for [_dirty]. The other values compare
  /// against [widget.existing] or the new-field defaults set above.
  late final List<String> _initialChoices;

  /// Notifies on an edit to the label or key, so the back guard is rebuilt;
  /// every other value changes through `setState`.
  late final Listenable _textFields;

  /// Whether closing now would lose a change to any value Save keeps.
  bool get _dirty {
    final def = widget.existing;
    return _labelController.text.trim() != (def?.label ?? '') ||
        _keyController.text.trim() != (def?.key ?? '') ||
        _type != (def?.type ?? CustomFieldType.text) ||
        // Save keeps choices only on a choice field; a type change is caught
        // by the line above.
        (_type == CustomFieldType.choice &&
            !listEquals(_choices, _initialChoices)) ||
        _showInList != (def?.showInList ?? false) ||
        _searchable != (def?.searchable ?? true) ||
        _shareable != (def?.shareable ?? true);
  }

  @override
  void dispose() {
    _labelController.dispose();
    _keyController.dispose();
    super.dispose();
  }

  bool get _isNew => widget.existing == null;
  bool get _typeEditable => _isNew || !widget.inUse;
  bool get _keyEditable => _isNew || !widget.inUse;

  void _save() {
    final l10n = AppLocalizations.of(context);
    // Validate choices list before calling form.validate (it's not a FormField).
    setState(() {
      _choicesError = (_type == CustomFieldType.choice && _choices.isEmpty)
          ? l10n.customFieldsValidatorMinChoice
          : null;
    });
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_choicesError != null) return;

    final id = widget.existing?.id ?? uuidV4();
    try {
      final def = CustomFieldDef(
        id: id,
        key: _keyController.text.trim(),
        label: _labelController.text.trim(),
        type: _type,
        choices: _type == CustomFieldType.choice
            ? List.unmodifiable(_choices)
            : null,
        showInList: _showInList,
        searchable: _searchable,
        shareable: _shareable,
      );
      Navigator.of(context).pop(def);
    } on ArgumentError catch (e, stackTrace) {
      logCaughtError(e, stackTrace, source: 'custom_fields_screen._save');
      if (!mounted) return;
      // The model's message is developer English. The form validators catch
      // an empty key and an empty choice list first, so this is the
      // backstop: show the field's own localized error, or a generic one.
      if (e.name == 'choices') {
        setState(() => _choicesError = l10n.customFieldsValidatorMinChoice);
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.customFieldsSaveFailed)));
      }
    }
  }

  void _addChoice(String value) {
    final l10n = AppLocalizations.of(context);
    // Soft-clamp to the shared bound (OWASP): trim + cap length; empty is a
    // no-op. Duplicate (against the clamped value) surfaces an inline error so
    // the user understands why nothing was added.
    final normalized = normalizeChoiceOption(value);
    if (normalized == null) return;
    if (_choices.contains(normalized)) {
      setState(() => _choicesError = l10n.customFieldsChoiceDuplicate);
      return;
    }
    setState(() {
      _choices.add(normalized);
      _choicesError = null;
    });
  }

  void _removeChoice(String value) {
    if (widget.usedChoiceValues.contains(value)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: const ValueKey('choice-in-use-snackbar'),
          content: Text(
            AppLocalizations.of(context).customFieldsRemoveValueError(value),
          ),
        ),
      );
      return;
    }
    setState(() => _choices.remove(value));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final insets = MediaQuery.viewInsetsOf(context);
    return ListenableBuilder(
      listenable: _textFields,
      builder: (context, child) =>
          DiscardChangesGuard(dirty: _dirty, child: child!),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg + insets.bottom,
        ),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _isNew
                      ? l10n.customFieldsEditorNewTitle
                      : l10n.customFieldsEditorEditTitle,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const ValueKey('cf-label'),
                  controller: _labelController,
                  inputFormatters: kShortTextLimit,
                  decoration: InputDecoration(
                    labelText: l10n.customFieldsLabelLabel,
                    border: const OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? l10n.customFieldsLabelRequired
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const ValueKey('cf-key'),
                  controller: _keyController,
                  inputFormatters: kShortTextLimit,
                  enabled: _keyEditable,
                  decoration: InputDecoration(
                    labelText: l10n.customFieldsKeyLabel,
                    helperText: _keyEditable
                        ? l10n.customFieldsKeyHelper
                        : l10n.customFieldsKeyLocked,
                    border: const OutlineInputBorder(),
                  ),
                  validator: (v) {
                    final trimmed = v?.trim() ?? '';
                    if (trimmed.isEmpty) return l10n.customFieldsKeyRequired;
                    if (!isValidCustomFieldKey(trimmed)) {
                      return l10n.customFieldsKeyInvalid;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                AppDropdownField<CustomFieldType>(
                  key: const ValueKey('cf-type'),
                  value: _type,
                  decoration: InputDecoration(
                    labelText: l10n.customFieldsTypeFieldLabel,
                    border: const OutlineInputBorder(),
                    helperText: _typeEditable
                        ? null
                        : l10n.customFieldsTypeLocked,
                  ),
                  entries: [
                    for (final t in CustomFieldType.values)
                      AppDropdownEntry(
                        value: t,
                        label: customFieldTypeLabel(l10n, t),
                      ),
                  ],
                  onChanged: _typeEditable
                      ? (v) => setState(() => _type = v)
                      : null,
                ),
                if (_type == CustomFieldType.choice) ...[
                  const SizedBox(height: 12),
                  _ChoicesEditor(
                    choices: _choices,
                    usedChoices: widget.usedChoiceValues,
                    error: _choicesError,
                    onAdd: _addChoice,
                    onRemove: _removeChoice,
                    onReorder: (oldIndex, newIndex) {
                      setState(() {
                        final item = _choices.removeAt(oldIndex);
                        _choices.insert(newIndex, item);
                      });
                    },
                  ),
                ],
                const SizedBox(height: 12),
                SwitchListTile(
                  key: const ValueKey('cf-show-in-list'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.customFieldsShowInList),
                  subtitle: Text(l10n.customFieldsShowInListSubtitle),
                  value: _showInList,
                  onChanged: (v) => setState(() => _showInList = v),
                ),
                SwitchListTile(
                  key: const ValueKey('cf-searchable'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.customFieldsSearchable),
                  // A yes/no value is never text-indexed
                  // (`customFieldIndexesValueText`), so its subtitle does not
                  // promise the search bar.
                  subtitle: Text(
                    _type == CustomFieldType.boolean
                        ? l10n.customFieldsSearchableSubtitleYesNo
                        : l10n.customFieldsSearchableSubtitle,
                  ),
                  value: _searchable,
                  onChanged: (v) => setState(() => _searchable = v),
                ),
                SwitchListTile(
                  key: const ValueKey('cf-shareable'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.customFieldsShareable),
                  subtitle: Text(l10n.customFieldsShareableSubtitle),
                  value: _shareable,
                  onChanged: (v) => setState(() => _shareable = v),
                ),
                const SizedBox(height: 16),
                // An OverflowBar, not a Row: at large text a translated
                // Cancel/Save pair is wider than the sheet, and stacks instead.
                OverflowBar(
                  alignment: MainAxisAlignment.end,
                  spacing: 8,
                  overflowSpacing: 8,
                  overflowAlignment: OverflowBarAlignment.end,
                  children: [
                    TextButton(
                      key: const ValueKey('cf-form-cancel'),
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(l10n.commonCancel),
                    ),
                    FilledButton(
                      key: const ValueKey('cf-form-save'),
                      onPressed: _save,
                      child: Text(l10n.commonSave),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Choices editor sub-widget
// ---------------------------------------------------------------------------

class _ChoicesEditor extends StatefulWidget {
  const _ChoicesEditor({
    required this.choices,
    required this.usedChoices,
    required this.error,
    required this.onAdd,
    required this.onRemove,
    required this.onReorder,
  });

  final List<String> choices;
  final Set<String> usedChoices;
  final String? error;
  final ValueChanged<String> onAdd;
  final ValueChanged<String> onRemove;
  final void Function(int oldIndex, int newIndex) onReorder;

  @override
  State<_ChoicesEditor> createState() => _ChoicesEditorState();
}

class _ChoicesEditorState extends State<_ChoicesEditor> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.customFieldsChoicesLabel,
          style: Theme.of(context).textTheme.labelLarge,
        ),
        if (widget.error != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: Text(
              widget.error!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ),
        const SizedBox(height: 4),
        if (widget.choices.isNotEmpty)
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderItem: (oldIndex, newIndex) {
              widget.onReorder(oldIndex, newIndex);
            },
            itemCount: widget.choices.length,
            itemBuilder: (context, index) {
              final choice = widget.choices[index];
              final inUse = widget.usedChoices.contains(choice);
              return ListTile(
                key: ValueKey('choice-$choice'),
                dense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xxs,
                ),
                leading: ReorderableDragStartListener(
                  index: index,
                  child: const Icon(Icons.drag_handle),
                ),
                title: Text(choice),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (inUse)
                      Tooltip(
                        message: l10n.customFieldsChoiceInUseTooltip,
                        child: Icon(
                          Icons.lock_outline,
                          size: 16,
                          color: Theme.of(context).colorScheme.secondary,
                        ),
                      ),
                    ReorderMoveButtons(
                      keyPrefix: 'choice-$choice',
                      name: choice,
                      onMoveUp: index == 0
                          ? null
                          : () {
                              widget.onReorder(index, index - 1);
                              announceMoved(
                                context,
                                name: choice,
                                position: index,
                                count: widget.choices.length,
                              );
                            },
                      onMoveDown: index == widget.choices.length - 1
                          ? null
                          : () {
                              widget.onReorder(index, index + 1);
                              announceMoved(
                                context,
                                name: choice,
                                position: index + 2,
                                count: widget.choices.length,
                              );
                            },
                    ),
                    IconButton(
                      key: ValueKey('remove-choice-$choice'),
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () => widget.onRemove(choice),
                      tooltip: inUse
                          ? l10n.customFieldsChoiceInUseTooltip
                          : l10n.commonRemove,
                    ),
                  ],
                ),
              );
            },
          ),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('choice-input'),
                controller: _controller,
                maxLength: kMaxCustomFieldChoiceLength,
                decoration: InputDecoration(
                  hintText: l10n.customFieldsNewChoiceHint,
                  isDense: true,
                  border: const OutlineInputBorder(),
                  counterText: '',
                ),
                onSubmitted: (value) {
                  widget.onAdd(value);
                  _controller.clear();
                },
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              key: const ValueKey('add-choice'),
              style: ButtonStyle(
                overlayColor: StateFills.onPrimary(
                  Theme.of(context).colorScheme,
                ).overlay,
              ),
              onPressed: () {
                widget.onAdd(_controller.text);
                _controller.clear();
              },
              icon: const Icon(Icons.add),
              tooltip: l10n.customFieldsAddChoiceTooltip,
            ),
          ],
        ),
      ],
    );
  }
}
