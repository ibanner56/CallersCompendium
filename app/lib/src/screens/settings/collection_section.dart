// Part of the Settings screen, split by section.
import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../data/capitalize_figures_scope.dart';
import '../../data/collection_facets_scope.dart';
import '../../data/collection_tile_fields_scope.dart';
import '../../data/dance_share_fields_scope.dart';
import '../../data/figure_count_format.dart';
import '../../data/figure_count_format_labels.dart';
import '../../data/numbered_part_headings_scope.dart';
import '../../data/persisted_preference.dart';
import '../../data/repositories_scope.dart';
import '../../data/sort_ignore_articles_scope.dart';
import '../../diagnostics/error_log.dart';
import '../../theme/app_spacing.dart';
import '../../theme/keyboard_dismiss.dart';
import '../../widgets/app_dropdown_field.dart';
import '../../widgets/load_error_view.dart';
import '../../widgets/saved_search_actions.dart';
import '../../widgets/section_header.dart';
import '../../widgets/settings_dropdown_row.dart';
import '../reference_manager_screen.dart';
import '../tag_manager_screen.dart';
import 'collection_row_example.dart';
import 'settings_keys.dart';

/// The Collection settings section: the **Dances** group (moved here from
/// General: how titles sort, how figures are written, and the managers for
/// tags, authors and sources), then **Figure counts**, how each dance form
/// writes a figure's count before it (#2231), then the user's **Saved
/// searches** (#2325), each of which can be renamed or deleted (with Undo)
/// here. Last come the **Collection card fields** (with a made-up example row
/// the switches change at once, [CollectionRowExample]), **Shared dance
/// fields** and **Collection filters** groups.
///
/// A saved search is saved, loaded and updated from the Collection itself (its
/// ⋮ menu and its search field); this list is where every one of them,
/// including one this version cannot read, can be seen and removed.
class CollectionSection extends StatefulWidget {
  const CollectionSection({super.key, this.isActive = true});

  /// Whether Settings is the destination showing ([SettingsScreen.isActive]).
  /// The list is read again each time it becomes true, so a search saved,
  /// renamed or deleted in the Collection or by sync meanwhile shows.
  final bool isActive;

  @override
  State<CollectionSection> createState() => _CollectionSectionState();
}

class _CollectionSectionState extends State<CollectionSection> {
  List<StoredSavedSearch>? _saved;

  /// Whether the last read of the list failed: then the section says so, with
  /// Try again, and never that there are none.
  bool _readFailed = false;
  int _readSeq = 0;
  bool _started = false;

  /// The searchable custom-field definitions, one "Collection filters"
  /// checkbox each (issue #1419): the same set the Filters panel offers a
  /// section for. Read with the saved searches, so a field created meanwhile
  /// appears when Settings is shown again.
  List<CustomFieldDef> _filterFieldDefs = const [];
  int _filterFieldsSeq = 0;

  /// Reads the list when this section is opened, and again whenever Settings
  /// is shown again ([CollectionSection.isActive]; the app shell keeps every
  /// destination mounted), so a search saved, renamed or deleted in the
  /// Collection or by sync meanwhile is shown as it is now. Nothing streams
  /// the settings table (see `SettingsRepository`), so this, and a read after
  /// each action here, is what keeps it current.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      unawaited(_read());
      unawaited(_readFilterFields());
    }
  }

  @override
  void didUpdateWidget(CollectionSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      unawaited(_read());
      unawaited(_readFilterFields());
    }
  }

  Future<void> _read() async {
    // Undo can run after this section was left (a narrow layout pops it).
    if (!mounted) return;
    final seq = ++_readSeq;
    try {
      final saved = await RepositoriesScope.of(context).savedSearches.list();
      if (!mounted || seq != _readSeq) return;
      setState(() {
        _saved = saved;
        _readFailed = false;
      });
    } catch (error, stackTrace) {
      logCaughtError(error, stackTrace, source: 'collection_section._read');
      if (!mounted || seq != _readSeq) return;
      setState(() {
        _saved = null;
        _readFailed = true;
      });
    }
  }

  /// Reads the custom fields the Collection filters offer. A failed read is
  /// logged and keeps the list it had (none, on the first read).
  Future<void> _readFilterFields() async {
    if (!mounted) return;
    final seq = ++_filterFieldsSeq;
    try {
      final defs = await RepositoriesScope.of(
        context,
      ).customFieldDefs.listAll();
      if (!mounted || seq != _filterFieldsSeq) return;
      setState(() {
        _filterFieldDefs = [
          for (final def in defs)
            if (def.searchable) def,
        ];
      });
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'collection_section._readFilterFields',
      );
      if (!mounted || seq != _filterFieldsSeq) return;
    }
  }

  Future<void> _onSortIgnoreArticlesChanged(bool value) async {
    // Flip the live notifier so the dance list re-sorts immediately, then
    // persist in the background.
    SortIgnoreArticlesScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kSortIgnoreArticlesKey, value);
  }

  Future<void> _onCapitalizeFiguresChanged(bool value) async {
    CapitalizeFiguresScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kCapitalizeFiguresKey, value);
  }

  Future<void> _onNumberedPartHeadingsChanged(bool value) async {
    NumberedPartHeadingsScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kNumberedPartHeadingsKey, value);
  }

  Future<void> _onFigureCountFormatChanged(
    DanceForm form,
    FigureCountFormat format,
  ) async {
    FigureCountFormatScope.notifierOf(context, form).value = format;
    final repos = RepositoriesScope.of(context);
    final figureCountKey = figureCountFormatKey(form);
    await persistSetting(repos.settings, figureCountKey, format.wireName);
  }

  /// One form's figure count format: a dropdown of the formats the form
  /// offers ([figureCountFormatsFor]), each named with an example.
  Widget _figureCountRow(BuildContext context, DanceForm form) {
    final l10n = AppLocalizations.of(context);
    final id = 'collection-figure-count-${form.name}';
    return SettingsDropdownRow(
      tileKey: ValueKey(id),
      title: switch (form) {
        DanceForm.contra => l10n.commonDanceFormContra,
        DanceForm.square => l10n.commonDanceFormSquare,
        DanceForm.ecd => l10n.commonDanceFormEcd,
      },
      dropdownBuilder: (expanded, label) => AppDropdownField<FigureCountFormat>(
        key: ValueKey('$id-field'),
        compact: true,
        semanticLabel: label,
        fillWidth: expanded,
        value: FigureCountFormatScope.of(context, form),
        onChanged: (format) =>
            unawaited(_onFigureCountFormatChanged(form, format)),
        entries: [
          for (final format in figureCountFormatsFor(form))
            AppDropdownEntry(
              value: format,
              key: ValueKey('$id-${format.wireName}'),
              label: figureCountFormatLabel(l10n, format),
            ),
        ],
      ),
    );
  }

  /// Rename and delete need no panel, clock or dialect: they never read or
  /// write a search's content.
  SavedSearchActions _actions() => SavedSearchActions(
    context,
    clock: const SearchClock(),
    dialect: Dialect.larksRobins,
    enrichment: SearchEnrichment.empty,
  );

  // Each action re-reads the stored search first (SavedSearchActions), so a
  // rename keeps what is stored now and a search deleted elsewhere is not
  // brought back; then the list is read again either way.
  Future<void> _rename(SavedSearch search) async {
    await _actions().rename(search, onGone: _read);
    await _read();
  }

  Future<void> _delete(String id, String label) async {
    await _actions().delete(id, label, onUndone: _read, onGone: _read);
    await _read();
  }

  Future<void> _unreadable(String id) async {
    await _actions().showUnreadable(id, onUndone: _read);
    await _read();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final saved = _saved;
    final readable = [
      for (final s in saved ?? const <StoredSavedSearch>[]) ?s.search,
    ];
    final unreadable = [
      for (final s in saved ?? const <StoredSavedSearch>[])
        if (s.search == null) s,
    ];
    return ListView(
      keyboardDismissBehavior: textEntryKeyboardDismiss(),
      children: [
        SectionHeader(title: l10n.settingsGeneralLibraryHeader),
        SwitchListTile(
          key: const ValueKey('collection-sort-ignore-articles'),
          value: SortIgnoreArticlesScope.of(context),
          onChanged: _onSortIgnoreArticlesChanged,
          title: Text(l10n.settingsGeneralSortIgnoreArticlesTitle),
          subtitle: Text(l10n.settingsGeneralSortIgnoreArticlesSubtitle),
          isThreeLine: true,
        ),
        SwitchListTile(
          key: const ValueKey('collection-capitalize-figures'),
          value: CapitalizeFiguresScope.of(context),
          onChanged: _onCapitalizeFiguresChanged,
          title: Text(l10n.settingsGeneralCapitalizeFiguresTitle),
          subtitle: Text(l10n.settingsGeneralCapitalizeFiguresSubtitle),
          isThreeLine: true,
        ),
        SwitchListTile(
          key: const ValueKey('collection-numbered-part-headings'),
          value: NumberedPartHeadingsScope.of(context),
          onChanged: _onNumberedPartHeadingsChanged,
          title: Text(l10n.settingsGeneralNumberedHeadingsTitle),
          subtitle: Text(l10n.settingsGeneralNumberedHeadingsSubtitle),
          isThreeLine: true,
        ),
        ListTile(
          key: const ValueKey('collection-library-tags'),
          leading: const Icon(Icons.label_outline),
          title: Text(l10n.settingsGeneralLibraryTagsTitle),
          subtitle: Text(l10n.settingsGeneralLibraryTagsSubtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const TagManagerScreen()),
          ),
        ),
        ListTile(
          key: const ValueKey('collection-library-authors'),
          leading: const Icon(Icons.person_outline),
          title: Text(l10n.settingsGeneralLibraryAuthorsTitle),
          subtitle: Text(l10n.settingsGeneralLibraryAuthorsSubtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const ReferenceManagerScreen.authors(),
            ),
          ),
        ),
        ListTile(
          key: const ValueKey('collection-library-sources'),
          leading: const Icon(Icons.menu_book_outlined),
          title: Text(l10n.settingsGeneralLibrarySourcesTitle),
          subtitle: Text(l10n.settingsGeneralLibrarySourcesSubtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const ReferenceManagerScreen.sources(),
            ),
          ),
        ),
        SectionHeader(title: l10n.settingsFigureCountFormatHeader),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Text(
            l10n.settingsFigureCountFormatDescription,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        for (final form in DanceForm.values) _figureCountRow(context, form),
        SectionHeader(title: l10n.settingsSavedSearchesHeader),
        if (_readFailed)
          LoadErrorView(
            key: const ValueKey('settings-saved-searches-error'),
            message: l10n.settingsSavedSearchesLoadError,
            onRetry: () => unawaited(_read()),
          ),
        if (saved != null && saved.isEmpty)
          ListTile(
            key: const ValueKey('settings-saved-searches-none'),
            title: Text(l10n.settingsSavedSearchesEmpty),
          ),
        for (final search in readable)
          ListTile(
            key: ValueKey('settings-saved-search-${search.id}'),
            leading: const Icon(Icons.bookmark_border),
            title: Text(search.name),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  key: ValueKey('settings-saved-search-rename-${search.id}'),
                  tooltip: l10n.settingsSavedSearchRenameTooltip(search.name),
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _rename(search),
                ),
                IconButton(
                  key: ValueKey('settings-saved-search-delete-${search.id}'),
                  tooltip: l10n.settingsSavedSearchDeleteTooltip(search.name),
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _delete(search.id, search.name),
                ),
              ],
            ),
          ),
        if (unreadable.isNotEmpty) ...[
          SectionHeader(title: l10n.savedSearchNeedsAttention),
          for (final entry in unreadable)
            ListTile(
              key: ValueKey(
                'settings-saved-search-unreadable-${entry.savedSearchId}',
              ),
              leading: Icon(
                Icons.warning_amber,
                color: Theme.of(context).colorScheme.error,
              ),
              title: Text(l10n.savedSearchUnreadableItem),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _unreadable(entry.savedSearchId),
            ),
        ],
        SectionHeader(
          key: const ValueKey('collection-card-fields-header'),
          title: l10n.settingsDefaultsCollectionCardHeader,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Text(
            l10n.settingsDefaultsCollectionCardSubtitle,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        // A made-up row the switches below change as they change real ones
        // (#3098), through the same scope.
        const CollectionRowExample(),
        // Scope-backed: reads from CollectionTileFieldsScope (app root) and
        // writes to both the notifier (live rebuild) and settings (persistence).
        Builder(
          builder: (context) {
            final visibleFields = CollectionTileFieldsScope.of(context);
            Future<void> toggle(CollectionTileField field, bool checked) async {
              // Capture context-dependent objects before the await so
              // use_build_context_synchronously is satisfied.
              final notifier = CollectionTileFieldsScope.notifierOf(context);
              final settings = RepositoriesScope.of(context).settings;
              // Read from notifier.value (current live state) rather than the
              // build-time snapshot so rapid successive taps don't lose earlier
              // toggles before a rebuild has propagated them.
              final updated = Set.of(notifier.value);
              if (checked) {
                updated.add(field);
              } else {
                updated.remove(field);
              }
              notifier.value = updated;
              await persistSetting(
                settings,
                kCollectionTileVisibleFieldsKey,
                updated.map((f) => f.toJson()).toList(),
              );
            }

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CheckboxListTile(
                  key: const ValueKey('collection-tile-field-authors'),
                  value: visibleFields.contains(CollectionTileField.authors),
                  onChanged: (v) =>
                      toggle(CollectionTileField.authors, v ?? true),
                  title: Text(l10n.settingsDefaultsCollectionCardAuthors),
                ),
                CheckboxListTile(
                  key: const ValueKey('collection-tile-field-calledCount'),
                  value: visibleFields.contains(
                    CollectionTileField.calledCount,
                  ),
                  onChanged: (v) =>
                      toggle(CollectionTileField.calledCount, v ?? true),
                  title: Text(l10n.settingsDefaultsCollectionCardCalledCount),
                ),
                CheckboxListTile(
                  key: const ValueKey('collection-tile-field-formation'),
                  value: visibleFields.contains(CollectionTileField.formation),
                  onChanged: (v) =>
                      toggle(CollectionTileField.formation, v ?? true),
                  title: Text(l10n.settingsDefaultsCollectionCardFormation),
                ),
                CheckboxListTile(
                  key: const ValueKey('collection-tile-field-status'),
                  value: visibleFields.contains(CollectionTileField.status),
                  onChanged: (v) =>
                      toggle(CollectionTileField.status, v ?? true),
                  title: Text(l10n.settingsDefaultsCollectionCardStatus),
                ),
                CheckboxListTile(
                  key: const ValueKey('collection-tile-field-level'),
                  value: visibleFields.contains(CollectionTileField.level),
                  onChanged: (v) =>
                      toggle(CollectionTileField.level, v ?? true),
                  title: Text(l10n.settingsDefaultsCollectionCardLevel),
                ),
                CheckboxListTile(
                  key: const ValueKey('collection-tile-field-rating'),
                  value: visibleFields.contains(CollectionTileField.rating),
                  onChanged: (v) =>
                      toggle(CollectionTileField.rating, v ?? true),
                  title: Text(l10n.settingsDefaultsCollectionCardRating),
                ),
                CheckboxListTile(
                  key: const ValueKey('collection-tile-field-tags'),
                  value: visibleFields.contains(CollectionTileField.tags),
                  onChanged: (v) => toggle(CollectionTileField.tags, v ?? true),
                  title: Text(l10n.settingsDefaultsCollectionCardTags),
                ),
                CheckboxListTile(
                  key: const ValueKey('collection-tile-field-customFields'),
                  value: visibleFields.contains(
                    CollectionTileField.customFields,
                  ),
                  onChanged: (v) =>
                      toggle(CollectionTileField.customFields, v ?? true),
                  title: Text(l10n.settingsDefaultsCollectionCardCustomFields),
                ),
              ],
            );
          },
        ),
        SectionHeader(
          key: const ValueKey('collection-share-fields-header'),
          title: l10n.settingsDefaultsShareFieldsHeader,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Text(
            l10n.settingsDefaultsShareFieldsSubtitle,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        // Scope-backed: reads from DanceShareFieldsScope (app root) and
        // writes to both the notifier (live rebuild) and settings
        // (persistence) — same pattern as the collection-card fields above
        // (issue #1434).
        Builder(
          builder: (context) {
            final shareFields = DanceShareFieldsScope.of(context);
            Future<void> toggleShareField(
              DanceShareField field,
              bool checked,
            ) async {
              final notifier = DanceShareFieldsScope.notifierOf(context);
              final settings = RepositoriesScope.of(context).settings;
              final updated = Set.of(notifier.value);
              if (checked) {
                updated.add(field);
              } else {
                updated.remove(field);
              }
              notifier.value = updated;
              await persistSetting(
                settings,
                kProgramDanceShareFieldsKey,
                updated.map((f) => f.toJson()).toList(),
              );
            }

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CheckboxListTile(
                  key: const ValueKey('collection-share-field-authors'),
                  value: shareFields.contains(DanceShareField.authors),
                  onChanged: (v) =>
                      toggleShareField(DanceShareField.authors, v ?? true),
                  title: Text(l10n.settingsDefaultsShareFieldsAuthors),
                ),
                CheckboxListTile(
                  key: const ValueKey('collection-share-field-formation'),
                  value: shareFields.contains(DanceShareField.formation),
                  onChanged: (v) =>
                      toggleShareField(DanceShareField.formation, v ?? true),
                  title: Text(l10n.settingsDefaultsShareFieldsFormation),
                ),
                CheckboxListTile(
                  key: const ValueKey('collection-share-field-level'),
                  value: shareFields.contains(DanceShareField.level),
                  onChanged: (v) =>
                      toggleShareField(DanceShareField.level, v ?? true),
                  title: Text(l10n.settingsDefaultsShareFieldsLevel),
                ),
                CheckboxListTile(
                  key: const ValueKey('collection-share-field-mixer'),
                  value: shareFields.contains(DanceShareField.mixer),
                  onChanged: (v) =>
                      toggleShareField(DanceShareField.mixer, v ?? true),
                  title: Text(l10n.settingsDefaultsShareFieldsMixer),
                ),
                CheckboxListTile(
                  key: const ValueKey('collection-share-field-status'),
                  value: shareFields.contains(DanceShareField.status),
                  onChanged: (v) =>
                      toggleShareField(DanceShareField.status, v ?? true),
                  title: Text(l10n.settingsDefaultsShareFieldsStatus),
                ),
                CheckboxListTile(
                  key: const ValueKey('collection-share-field-phraseStructure'),
                  value: shareFields.contains(DanceShareField.phraseStructure),
                  onChanged: (v) => toggleShareField(
                    DanceShareField.phraseStructure,
                    v ?? true,
                  ),
                  title: Text(l10n.settingsDefaultsShareFieldsPhraseStructure),
                ),
                CheckboxListTile(
                  key: const ValueKey('collection-share-field-callingNotes'),
                  value: shareFields.contains(DanceShareField.callingNotes),
                  onChanged: (v) =>
                      toggleShareField(DanceShareField.callingNotes, v ?? true),
                  title: Text(l10n.settingsDefaultsShareFieldsCallingNotes),
                ),
                CheckboxListTile(
                  key: const ValueKey('collection-share-field-walkthrough'),
                  value: shareFields.contains(DanceShareField.walkthrough),
                  onChanged: (v) =>
                      toggleShareField(DanceShareField.walkthrough, v ?? true),
                  title: Text(l10n.settingsDefaultsShareFieldsWalkthrough),
                ),
                CheckboxListTile(
                  key: const ValueKey('collection-share-field-tunes'),
                  value: shareFields.contains(DanceShareField.tunes),
                  onChanged: (v) =>
                      toggleShareField(DanceShareField.tunes, v ?? false),
                  title: Text(l10n.settingsDefaultsShareFieldsTunes),
                ),
                CheckboxListTile(
                  key: const ValueKey('collection-share-field-hook'),
                  value: shareFields.contains(DanceShareField.hook),
                  onChanged: (v) =>
                      toggleShareField(DanceShareField.hook, v ?? false),
                  title: Text(l10n.settingsDefaultsShareFieldsHook),
                ),
                CheckboxListTile(
                  key: const ValueKey('collection-share-field-sources'),
                  value: shareFields.contains(DanceShareField.sources),
                  onChanged: (v) =>
                      toggleShareField(DanceShareField.sources, v ?? false),
                  title: Text(l10n.settingsDefaultsShareFieldsSources),
                ),
                CheckboxListTile(
                  key: const ValueKey('collection-share-field-music'),
                  value: shareFields.contains(DanceShareField.music),
                  onChanged: (v) =>
                      toggleShareField(DanceShareField.music, v ?? true),
                  title: Text(l10n.settingsDefaultsShareFieldsMusic),
                ),
              ],
            );
          },
        ),
        SectionHeader(
          key: const ValueKey('collection-filters-header'),
          title: l10n.settingsDefaultsCollectionFiltersHeader,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Text(
            l10n.settingsDefaultsCollectionFiltersSubtitle,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        // Scope-backed like the card fields above, but the stored set is the
        // *hidden* ids: a ticked box means the filter is shown.
        Builder(
          builder: (context) {
            final hidden = CollectionFacetsScope.of(context);
            Future<void> toggle(String id, bool shown) async {
              final notifier = CollectionFacetsScope.notifierOf(context);
              final settings = RepositoriesScope.of(context).settings;
              // Read notifier.value, not the build-time snapshot, so rapid
              // successive taps don't lose earlier toggles.
              final updated = Set.of(notifier.value);
              shown ? updated.remove(id) : updated.add(id);
              notifier.value = updated;
              await persistSetting(
                settings,
                kCollectionHiddenFacetsKey,
                CollectionFacetsScope.encode(updated),
              );
            }

            final builtIns = <(String, String)>[
              (CollectionFacetIds.form, l10n.collectionFacetType),
              (CollectionFacetIds.formation, l10n.collectionFacetFormation),
              (CollectionFacetIds.ecdSet, l10n.danceEditorSetTitle),
              (CollectionFacetIds.progression, l10n.commonProgression),
              (CollectionFacetIds.status, l10n.collectionFacetStatus),
              (CollectionFacetIds.level, l10n.collectionFacetLevel),
              (CollectionFacetIds.mixedLevel, l10n.commonMixedLevel),
              (CollectionFacetIds.mixer, l10n.commonMixer),
              (CollectionFacetIds.minRating, l10n.collectionFacetMinRating),
              (CollectionFacetIds.callStatus, l10n.collectionFacetCallStatus),
              (CollectionFacetIds.author, l10n.collectionFacetAuthor),
              (CollectionFacetIds.tunes, l10n.collectionFacetTunes),
              (CollectionFacetIds.meter, l10n.collectionFacetMeter),
              (CollectionFacetIds.musicalKey, l10n.collectionFacetMusicalKey),
              (CollectionFacetIds.tempo, l10n.collectionFacetTempo),
              (CollectionFacetIds.tags, l10n.collectionFacetTags),
              (CollectionFacetIds.source, l10n.collectionFacetSource),
            ];
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (id, label) in builtIns)
                  CheckboxListTile(
                    key: ValueKey('collection-facet-$id'),
                    value: !hidden.contains(id),
                    onChanged: (v) => toggle(id, v ?? true),
                    title: Text(label),
                  ),
                for (final def in _filterFieldDefs)
                  CheckboxListTile(
                    key: ValueKey('collection-facet-cf-${def.id}'),
                    value: !hidden.contains(customFieldFacetId(def.id)),
                    onChanged: (v) =>
                        toggle(customFieldFacetId(def.id), v ?? true),
                    title: Text(def.label),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
