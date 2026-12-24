import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/responsive_autocomplete.dart';
import '../../widgets/synced_text_limit.dart';
import 'link_draft.dart';
import '../../widgets/app_dropdown_field.dart';
import 'name_picker.dart';

class LinksEditor extends StatelessWidget {
  const LinksEditor({
    super.key,
    required this.links,
    required this.onAdd,
    required this.onRemove,
    required this.onChanged,
  });

  final List<LinkDraft> links;

  final VoidCallback onAdd;
  final ValueChanged<LinkDraft> onRemove;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Related dances have their own dedicated subsection; the generic links
    // list handles only URL-bearing kinds (source/video/other).
    final urlLinks = [
      for (final draft in links)
        if (draft.kind != LinkKind.relatedDance) draft,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final draft in urlLinks)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppDropdownField<LinkKind>(
                  key: ValueKey('link-kind-${draft.id}'),
                  value: draft.kind,
                  // As wide as its longest kind, at any text size and in any
                  // language, so the chosen kind is never cut off; the
                  // address takes the rest of the row. Dense, as it was.
                  fillWidth: false,
                  decoration: const InputDecoration(isDense: true),
                  entries: [
                    AppDropdownEntry(
                      value: LinkKind.source,
                      label: l10n.danceEditorLinkKindSource,
                    ),
                    AppDropdownEntry(
                      value: LinkKind.video,
                      label: l10n.danceEditorLinkKindVideo,
                    ),
                    AppDropdownEntry(
                      value: LinkKind.other,
                      label: l10n.danceEditorLinkKindOther,
                    ),
                  ],
                  onChanged: (value) {
                    draft.kind = value;
                    onChanged();
                  },
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Column(
                    children: [
                      TextField(
                        key: ValueKey('link-url-${draft.id}'),
                        controller: draft.urlController,
                        inputFormatters: kLinkLimit,
                        decoration: InputDecoration(
                          labelText: l10n.danceEditorUrlLabel,
                          isDense: true,
                        ),
                        onChanged: (_) => onChanged(),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      TextField(
                        key: ValueKey('link-label-${draft.id}'),
                        controller: draft.labelController,
                        inputFormatters: kShortTextLimit,
                        decoration: InputDecoration(
                          labelText: l10n.danceEditorLabelOptional,
                          isDense: true,
                        ),
                        onChanged: (_) => onChanged(),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: ValueKey('link-remove-${draft.id}'),
                  tooltip: l10n.danceEditorRemoveLinkTooltip,
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: () => onRemove(draft),
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('link-add'),
            onPressed: onAdd,
            icon: const Icon(Icons.add),
            label: Text(l10n.danceEditorAddLink),
          ),
        ),
      ],
    );
  }
}

/// Callers-Companion-style "Related dances" subsection. Distinct from the
/// generic [LinksEditor]: it lets the user pick another dance from the
/// collection and attach an optional free-text note.
///
/// Operates on the dance editor controller's shared [links] draft list (passed
/// in whole), filtered to [LinkKind.relatedDance] drafts, so save/load/undo
/// wiring is unchanged. The note reuses [DanceLink.label] — no schema change is
/// required.
class RelatedDancesEditor extends StatelessWidget {
  const RelatedDancesEditor({
    super.key,
    required this.links,
    required this.danceOptions,
    required this.danceNamesById,
    required this.onAdd,
    required this.onRemove,
    required this.onChanged,
  });

  final List<LinkDraft> links;

  /// Non-deleted dances eligible for selection (self excluded).
  final List<NameOption> danceOptions;

  /// Title lookup for resolving a [LinkDraft.targetDanceId] to its display
  /// name. A missing entry means the target dance was deleted/purged.
  final Map<String, String> danceNamesById;

  final VoidCallback onAdd;
  final ValueChanged<LinkDraft> onRemove;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final relatedDrafts = [
      for (final draft in links)
        if (draft.kind == LinkKind.relatedDance) draft,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final draft in relatedDrafts)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      _RelatedDancePicker(
                        // Keyed by row alone, so typing that clears the
                        // row's dance keeps the field, and its focus; a dance
                        // changed from outside (undo, redo) is taken up in
                        // didUpdateWidget.
                        key: ValueKey('related-dance-picker-${draft.id}'),
                        draft: draft,
                        titleFor: (id) =>
                            danceNamesById[id] ?? l10n.danceEditorMissingDance,
                        danceOptions: danceOptions,
                        onChanged: onChanged,
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      TextField(
                        key: ValueKey('related-dance-note-${draft.id}'),
                        controller: draft.labelController,
                        inputFormatters: kShortTextLimit,
                        decoration: InputDecoration(
                          labelText: l10n.danceEditorNoteOptionalLabel,
                          isDense: true,
                        ),
                        onChanged: (_) => onChanged(),
                      ),
                      CheckboxListTile(
                        key: ValueKey('related-dance-transitive-${draft.id}'),
                        value: draft.transitive,
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(l10n.danceEditorTransitiveGroup),
                        subtitle: Text(l10n.danceEditorTransitiveGroupHint),
                        onChanged: (value) {
                          draft.transitive = value ?? false;
                          onChanged();
                        },
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: ValueKey('related-dance-remove-${draft.id}'),
                  tooltip: l10n.danceEditorRemoveRelatedDanceTooltip,
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: () => onRemove(draft),
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('related-dance-add'),
            onPressed: onAdd,
            icon: const Icon(Icons.add),
            label: Text(l10n.danceEditorAddRelatedDance),
          ),
        ),
      ],
    );
  }
}

/// Dance type-ahead for selecting a related dance in a link row.
///
/// Enter picks the first suggestion, in the inline list and in the phone's
/// picker sheet, as the other pickers do. Editing the text clears the dance
/// it named, so a row never shows one dance's title while saving another, or
/// saving one that is no longer in the field (#3120, F24). A field holding
/// text with no dance picked is refused at Save by its validator.
class _RelatedDancePicker extends StatefulWidget {
  const _RelatedDancePicker({
    super.key,
    required this.draft,
    required this.titleFor,
    required this.danceOptions,
    required this.onChanged,
  });

  final LinkDraft draft;

  /// The title shown for a picked dance id.
  final String Function(String id) titleFor;
  final List<NameOption> danceOptions;
  final VoidCallback onChanged;

  @override
  State<_RelatedDancePicker> createState() => _RelatedDancePickerState();
}

class _RelatedDancePickerState extends State<_RelatedDancePicker> {
  late final TextEditingController _controller;

  /// The dance this field last showed, to tell a dance changed from outside
  /// (undo, redo) from one this field picked or cleared.
  String? _shownTarget;

  /// Set while this field writes its own text, so the write is not read as
  /// typing.
  bool _writing = false;

  String _titleOf(String? id) =>
      id == null || id.isEmpty ? '' : widget.titleFor(id);

  @override
  void initState() {
    super.initState();
    _shownTarget = widget.draft.targetDanceId;
    final text = _shownTarget == null
        ? widget.draft.targetText
        : _titleOf(_shownTarget);
    _controller = TextEditingController(text: text);
    widget.draft.targetText = text;
    _controller.addListener(_onText);
  }

  @override
  void didUpdateWidget(_RelatedDancePicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = widget.draft.targetDanceId;
    if (target != _shownTarget) {
      // Undo or redo put another dance (or none) on this row. The field
      // shows it from the next frame: writing its text now, mid-build, would
      // rebuild the form around it.
      _shownTarget = target;
      final text = _titleOf(target);
      widget.draft.targetText = text;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _shownTarget == target) _write(text);
      });
    } else if (!identical(oldWidget.draft, widget.draft)) {
      // The same row rebuilt from a snapshot: it keeps what is typed.
      widget.draft.targetText = _controller.text;
    }
  }

  void _write(String text) {
    widget.draft.targetText = text;
    if (_controller.text == text) return;
    _writing = true;
    try {
      _controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    } finally {
      _writing = false;
    }
  }

  void _onText() {
    if (_writing) return;
    final draft = widget.draft;
    final text = _controller.text;
    if (text == draft.targetText) return;
    draft.targetText = text;
    // Text that no longer names the picked dance un-picks it.
    if (draft.targetDanceId != null && text != _titleOf(draft.targetDanceId)) {
      draft.targetDanceId = null;
      _shownTarget = null;
    }
    widget.onChanged();
  }

  void _select(NameOption choice) {
    final draft = widget.draft;
    draft.targetDanceId = choice.id;
    _shownTarget = choice.id;
    draft.targetText = _controller.text;
    widget.onChanged();
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onText)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final draft = widget.draft;
    return ResponsiveAutocomplete<NameOption>(
      textEditingController: _controller,
      sheetSemanticLabel: l10n.danceEditorRelatedDanceLabel,
      selectFirstOnSheetSubmit: true,
      displayStringForOption: (opt) => opt.name,
      optionsBuilder: (value) {
        final q = value.text.trim().toLowerCase();
        if (q.isEmpty) return const Iterable<NameOption>.empty();
        return widget.danceOptions.where(
          (o) => o.name.toLowerCase().contains(q),
        );
      },
      onSelected: _select,
      fieldViewBuilder: (context, controller, focusNode, onSubmit, _) {
        return TextFormField(
          key: ValueKey('related-dance-target-${draft.id}'),
          controller: controller,
          inputFormatters: kShortTextLimit,
          focusNode: focusNode,
          // Once Save has refused the row, it re-checks itself as it is
          // edited, so the message goes as soon as a dance is picked.
          autovalidateMode: draft.unresolvedShown
              ? AutovalidateMode.always
              : AutovalidateMode.disabled,
          validator: (_) {
            if (!draft.unresolved) return null;
            draft.unresolvedShown = true;
            return l10n.danceEditorRelatedDanceUnresolved;
          },
          decoration: InputDecoration(
            labelText: l10n.danceEditorRelatedDanceLabel,
            hintText: l10n.danceEditorTypeToSearchHint,
            isDense: true,
          ),
          onFieldSubmitted: (_) => onSubmit(),
        );
      },
      optionTileBuilder: (context, choice, onSelected) {
        return ListTile(
          key: ValueKey('link-dance-option-${choice.id}'),
          dense: true,
          leading: const Icon(Icons.link, size: 18),
          title: Text(choice.name),
          onTap: onSelected,
        );
      },
    );
  }
}
