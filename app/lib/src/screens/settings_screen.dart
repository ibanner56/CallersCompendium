import 'dart:async';

import 'package:compendium_core/compendium_core.dart' show DanceForm;
import 'package:flutter/services.dart' show KeyDownEvent;
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/backup_io.dart';
import '../data/import_io.dart';
import '../diagnostics/crash_log_io.dart';
import '../export/csv_export.dart';
import '../diagnostics/crash_log_store.dart';
import '../theme/app_spacing.dart';
import 'settings/about_section.dart';
import 'settings/appearance_section.dart';
import 'settings/collection_section.dart';
import 'settings/defaults_section.dart';
import 'settings/device_sync_section.dart';
import 'settings/diagnostics_section.dart';
import 'settings/dialect_section.dart';
import 'settings/experimental_section.dart';
import 'settings/general_section.dart';
import 'settings/glossary_section.dart';
import 'settings/program_section.dart';
import 'settings/settings_reveal.dart';
import 'settings/settings_search.dart';
import 'settings/settings_section.dart';
import 'settings/updates_section.dart';
import '../theme/app_breakpoints.dart';
import '../widgets/app_shortcuts.dart';

/// Re-exported so existing consumers (`main.dart`, the Perform screens, tests)
/// can keep importing the persistence keys from `settings_screen.dart`.
export 'settings/settings_keys.dart';

/// Settings screen: a master–detail layout with a sidebar of sections and a
/// content pane. On wide viewports the sidebar and the selected section sit
/// side by side; on narrow viewports the sidebar is a list whose rows push the
/// section as its own page. Adding a settings page is just a new
/// [SettingsSection] value plus its content in [_SettingsScreenState._content].
///
/// Changes take effect immediately (live update via the relevant scope).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    this.backupSaver,
    this.backupPicker,
    this.importPicker,
    this.urlFetcher,
    this.onOpenGuide,
    this.crashLogStore,
    this.diagnosticsLogSaver,
    this.sensitiveTermsProvider,
    this.csvExportDelivery = const CsvExportDelivery(),
    this.isActive = true,
    this.commands,
    this.initialTarget,
    this.initialDialectForm,
  });

  /// A transient navigation target for a pushed Settings page. Reuses search
  /// result reveal once, without changing the shell's default Settings page.
  final SettingsSearchEntry? initialTarget;

  /// The dance type whose dialects the Dialect section shows first; Contra
  /// when null.
  final DanceForm? initialDialectForm;

  /// Whether Settings is the destination showing. The app shell keeps it
  /// mounted while another is selected; a section that shows data edited
  /// elsewhere (Collection's saved searches) reads it again when this turns
  /// true.
  final bool isActive;

  /// The shell's handle on this screen's commands (the settings search, which
  /// Ctrl/Cmd-F focuses), as `CollectionCommands` is for the Collection.
  ///
  /// `null` means no shell hosts this Settings (a page pushed from the
  /// Collection or a dance, or one shown alone): the screen then routes
  /// Ctrl/Cmd-F to its own search box itself (`PageSearchScope`).
  final SettingsCommands? commands;

  /// Delivers the dances CSV export from General ▸ Backup & restore (#2332);
  /// a test seam forwarded to [GeneralSection].
  final CsvExportDelivery csvExportDelivery;

  /// Test seam for delivering an exported backup file; defaults to
  /// [saveBackupToFile] (temp file + OS share sheet).
  final BackupSaver? backupSaver;

  /// Test seam for choosing a backup file to restore; defaults to
  /// [pickBackupFile] (native open-file dialog).
  final BackupPicker? backupPicker;

  /// Test seam for choosing an import file as canned text; when null the import
  /// screen opens the native open-file dialog ([pickImportAnyFile]). Injecting
  /// it skips extension-based source detection. Forwarded to
  /// [ImportReviewScreen].
  final ImportPicker? importPicker;

  /// Test seam for fetching an import URL; defaults to [fetchImportUrl] (real
  /// HTTP GET). Forwarded to [ImportReviewScreen].
  final UrlFetcher? urlFetcher;

  /// Selects the shell's User Guide destination instead of the About section
  /// pushing a full-screen guide route. Supplied by [AppShell]; when `null`
  /// (a Settings pushed as a page, or one shown alone in a test) the About
  /// tile falls back to pushing the guide.
  final VoidCallback? onOpenGuide;

  /// Test seam for the Diagnostics section's crash-log store; defaults to the
  /// app-support store (issue #458).
  final CrashLogStore? crashLogStore;

  /// Test seam for delivering an exported diagnostics log; defaults to
  /// [saveDiagnosticsLog].
  final LogSaver? diagnosticsLogSaver;

  /// Test seam for the Diagnostics scrubbed-export redaction terms; defaults to
  /// gathering them from the ambient repositories.
  final SensitiveTermsProvider? sensitiveTermsProvider;

  /// Narrowest the section sidebar gets in the side-by-side layout (logical
  /// px). Settings renders inside [AppShell], so the app's [NavigationRail]
  /// usually sits to the left of the sidebar (unless a desktop has the
  /// horizontal top bar on); this keeps the two together near the old
  /// full-screen Settings footprint.
  static const double _sidebarMinWidth = 180;

  /// Widest the section sidebar gets, so a long label (or very large text)
  /// wraps between words, or falls back to the one-pane layout, rather than
  /// squeezing the open section at the narrowest side-by-side window.
  static const double _sidebarMaxWidth = 280;

  /// What a sidebar tile spends beside its label: the Material 3 [ListTile]'s
  /// 16 px start and 24 px end padding, the 24 px icon, and the 16 px gap
  /// between icon and label.
  static const double _sidebarTileChrome = 16 + 24 + 16 + 24;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

/// The Settings screen's own commands, for callers above it: the app shell runs
/// [focusSearch] for Ctrl/Cmd-F (PLAT-7).
///
/// Returns whether a mounted Settings screen took it, as [CollectionCommands]
/// does.
class SettingsCommands {
  _SettingsScreenState? _screen;

  /// Moves the keyboard focus to the settings search box and selects its text.
  bool focusSearch() => _screen?._focusSearch() ?? false;

  /// Whether the page on top is a section Settings opened as its own page (the
  /// narrow layout), rather than a page a section pushed, such as Manage
  /// venues, which may have a search box of its own.
  bool get sectionPageOnTop => _screen?._sectionRoute?.isCurrent ?? false;
}

class _SettingsScreenState extends State<SettingsScreen> {
  /// The section the side-by-side layout shows: General, the first in the
  /// sidebar, until another is chosen.
  SettingsSection _section = SettingsSection.general;

  /// The settings-search box's state. The field is always built (wide and
  /// narrow layouts alike) so Ctrl/Cmd-F can focus it without opening anything.
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  bool _initialTargetOpened = false;

  @override
  void initState() {
    super.initState();
    widget.commands?._screen = this;
  }

  @override
  void didUpdateWidget(SettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.commands, widget.commands)) {
      if (oldWidget.commands?._screen == this) {
        oldWidget.commands?._screen = null;
      }
      widget.commands?._screen = this;
    }
  }

  @override
  void dispose() {
    if (widget.commands?._screen == this) widget.commands?._screen = null;
    _searchFocus.dispose();
    _search.dispose();
    super.dispose();
  }

  /// Moves the keyboard focus to the settings search box and selects what is
  /// already there, as the Collection's search does (Ctrl/Cmd-F).
  bool _focusSearch() {
    _searchFocus.requestFocus();
    _search.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _search.text.length,
    );
    return true;
  }

  /// Shows the section that holds a search result: in place on the wide
  /// layout, as its own page on the narrow one, and clears the query so the
  /// normal navigation comes back. Then [revealSettingsRow] opens the groups
  /// around the row and scrolls it into view.
  ///
  /// [byKeyboard] moves the keyboard focus to the row once it is in view
  /// (#3122, maintainer): a result chosen with a tap or click leaves focus
  /// where it was.
  void _openResult(
    SettingsSearchEntry entry, {
    required bool sideBySide,
    bool byKeyboard = false,
  }) {
    final label = entry.label(AppLocalizations.of(context));
    setState(() {
      _search.clear();
      _section = entry.section;
    });
    final pane = sideBySide ? _paneKey : _openSection(entry.section);
    final generation = ++_revealGeneration;
    unawaited(
      revealSettingsRow(
        pane,
        label: label,
        rowKey: entry.rowKey,
        groups: entry.groups,
        alignment: entry.revealAlignment,
        stillWanted: () => mounted && generation == _revealGeneration,
        focusRow: byKeyboard,
      ),
    );
  }

  /// The side-by-side layout's content pane, which [revealSettingsRow] scrolls.
  final _paneKey = GlobalKey(debugLabel: 'settings-pane');

  /// Counts the results chosen, so a reveal still scrolling toward an earlier
  /// one stops once the user moves on (another result, typing, the sidebar).
  int _revealGeneration = 0;

  /// Whether the latest press on the result list was a key (Enter, Space)
  /// rather than a pointer, so [_openResult] knows how a result was chosen:
  /// a tile's tap handler is called the same way for both.
  bool _resultsKeyed = false;

  /// Builds the content pane for [section]. Each section is its own widget that
  /// owns its async I/O and load-race guards; this shell only routes to them and
  /// threads the backup/import test seams into the General section.
  Widget _content(BuildContext context, SettingsSection section) {
    switch (section) {
      case SettingsSection.appearance:
        return const AppearanceSection();
      case SettingsSection.dialect:
        return DialectSection(initialForm: widget.initialDialectForm);
      case SettingsSection.general:
        return GeneralSection(
          backupSaver: widget.backupSaver,
          backupPicker: widget.backupPicker,
          importPicker: widget.importPicker,
          urlFetcher: widget.urlFetcher,
          csvExportDelivery: widget.csvExportDelivery,
        );
      case SettingsSection.collection:
        return CollectionSection(isActive: widget.isActive);
      case SettingsSection.defaults:
        return const DefaultsSection();
      case SettingsSection.deviceSync:
        return DeviceSyncSection(backupSaver: widget.backupSaver);
      case SettingsSection.program:
        return const ProgramSection();
      case SettingsSection.glossary:
        return const GlossarySection();
      case SettingsSection.updates:
        return const UpdatesSection();
      case SettingsSection.diagnostics:
        return DiagnosticsSection(
          store: widget.crashLogStore,
          logSaver: widget.diagnosticsLogSaver,
          sensitiveTermsProvider: widget.sensitiveTermsProvider,
        );
      case SettingsSection.experimental:
        return const ExperimentalSection();
      case SettingsSection.about:
        return AboutSection(onOpenGuide: widget.onOpenGuide);
    }
  }

  /// The section page [_openSection] pushed last, for
  /// [SettingsCommands.sectionPageOnTop].
  Route<void>? _sectionRoute;

  /// Pushes [section] as its own page (the narrow layout) and returns the key
  /// of its content, for [revealSettingsRow].
  GlobalKey _openSection(SettingsSection section) {
    final pane = GlobalKey(debugLabel: 'settings-section-page');
    late final MaterialPageRoute<void> route;
    route = MaterialPageRoute<void>(
      builder: (routeContext) {
        final page = Scaffold(
          appBar: AppBar(
            title: Text(settingsSectionLabel(routeContext, section)),
          ),
          body: KeyedSubtree(key: pane, child: _content(routeContext, section)),
        );
        // The shell brings Ctrl/Cmd-F on its own section page back to the
        // tab's search (`AppShellState.focusSearch`). A Settings pushed as a
        // page has no shell to do that, so its section page does it itself.
        if (widget.commands != null) return page;
        return PageSearchScope(
          onSearch: () => _searchFromSectionPage(route),
          child: page,
        );
      },
    );
    _sectionRoute = route;
    unawaited(Navigator.of(context).push(route));
    return pane;
  }

  /// Ctrl/Cmd-F on a section page of a Settings pushed as a page: goes back
  /// from [route] to this page and focuses its search box, as the shell does
  /// for its own Settings. Settings search covers every section.
  ///
  /// A section page that would ask before it closes (a `PopScope` that says
  /// it cannot pop) is asked, as the back button asks it, and stays: the key
  /// is taken, and the search box is not focused, as the shell's
  /// `_returnToShellThen` stops at such a page.
  bool _searchFromSectionPage(Route<void> route) {
    if (!route.isCurrent) return false;
    final navigator = route.navigator!;
    if (route.popDisposition == RoutePopDisposition.doNotPop) {
      unawaited(navigator.maybePop());
      return true;
    }
    navigator.pop();
    return _focusSearch();
  }

  static final _whitespace = RegExp(r'\s+');

  /// The sidebar's width: enough for its longest label on one line, in the
  /// current language and text size, within
  /// [SettingsScreen._sidebarMinWidth]..[SettingsScreen._sidebarMaxWidth].
  /// A fixed width wrapped the longer labels (once "Language & region") onto
  /// two lines.
  ///
  /// `null` when even the longest single *word* would not fit at the widest
  /// sidebar (very large text, or a long word in another language): a label
  /// may then wrap between words, but never inside one, so Settings shows its
  /// one-pane layout instead.
  double? _sidebarWidth(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    double measure(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    var widestLabel = 0.0;
    var widestWord = 0.0;
    for (final s in SettingsSection.values) {
      final label = settingsSectionLabel(context, s);
      final labelWidth = measure(label);
      if (labelWidth > widestLabel) widestLabel = labelWidth;
      for (final word in label.split(_whitespace)) {
        if (word.isEmpty) continue;
        final wordWidth = measure(word);
        if (wordWidth > widestWord) widestWord = wordWidth;
      }
    }
    const chrome = SettingsScreen._sidebarTileChrome;
    if (widestWord + chrome > SettingsScreen._sidebarMaxWidth) return null;
    return (widestLabel + chrome).ceilToDouble().clamp(
      SettingsScreen._sidebarMinWidth,
      SettingsScreen._sidebarMaxWidth,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final l10n = AppLocalizations.of(context);
        // Side by side from the split width of the *window*, as Collection and
        // Programs: between the rail and split widths every destination,
        // Settings included, shows one pane beside the rail (or under the
        // horizontal top bar).
        final sidebarWidth =
            AppBreakpoints.showsSplit(context, constraints.maxWidth)
            ? _sidebarWidth(context)
            : null;
        final sideBySide = sidebarWidth != null;
        final target = widget.initialTarget;
        if (!_initialTargetOpened && target != null) {
          _initialTargetOpened = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _openResult(target, sideBySide: sideBySide);
          });
        }
        final query = _search.text.trim();
        // A row a section shows only in some states (an update that was found,
        // Custom Figures on) is not offered when it is not on screen: the
        // result would open a section without it.
        final results = query.isEmpty
            ? const <SettingsSearchEntry>[]
            : [
                for (final entry in searchSettings(l10n, query: query))
                  if (entry.isVisible(context)) entry,
              ];
        final searchBar = _SettingsSearchBar(
          controller: _search,
          focusNode: _searchFocus,
          onChanged: (_) => setState(() => _revealGeneration++),
          onClear: () => setState(_search.clear),
        );
        // While a query is typed, the results replace the navigation — either
        // pane on the wide layout, the section list on the narrow one — because
        // a match can live in any section.
        final Widget panes = query.isNotEmpty
            ? Listener(
                onPointerDown: (_) => _resultsKeyed = false,
                child: Focus(
                  canRequestFocus: false,
                  skipTraversal: true,
                  onKeyEvent: (_, event) {
                    if (event is KeyDownEvent) _resultsKeyed = true;
                    return KeyEventResult.ignored;
                  },
                  child: _SettingsSearchResults(
                    entries: results,
                    query: query,
                    onOpen: (entry) => _openResult(
                      entry,
                      sideBySide: sideBySide,
                      byKeyboard: _resultsKeyed,
                    ),
                  ),
                ),
              )
            : sideBySide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: sidebarWidth,
                    child: _SettingsSidebar(
                      selected: _section,
                      onSelect: (s) => setState(() {
                        _revealGeneration++;
                        _section = s;
                      }),
                    ),
                  ),
                  const VerticalDivider(width: 1, thickness: 1),
                  Expanded(
                    child: KeyedSubtree(
                      key: _paneKey,
                      child: _content(context, _section),
                    ),
                  ),
                ],
              )
            : ListView(
                children: [
                  for (final s in SettingsSection.values)
                    ListTile(
                      key: ValueKey('settings-nav-${s.name}'),
                      leading: s.iconWidget(),
                      title: Text(settingsSectionLabel(context, s)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _openSection(s),
                    ),
                ],
              );

        final page = Scaffold(
          appBar: AppBar(
            title: Text(l10n.settingsTitle),
            automaticallyImplyLeading: widget.initialTarget != null,
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              searchBar,
              Expanded(child: panes),
            ],
          ),
        );
        // In the shell, the shell routes Ctrl/Cmd-F here ([commands]). A
        // Settings pushed as a page (Row display…, the calling-history
        // explanation) routes it to its own search box itself.
        if (widget.commands != null) return page;
        return PageSearchScope(onSearch: _focusSearch, child: page);
      },
    );
  }
}

/// The Settings search field, above the panes so it is present on both layouts
/// and Ctrl/Cmd-F has something to focus on every visit.
///
/// It sits at the top of the body rather than in the app bar's `bottom`: a text
/// field carries its own [Scrollable], and putting the field after the panes in
/// tree order would make it the last one, which is where test helpers (and
/// anything else scrolling "the content") look for the pane's list.
class _SettingsSearchBar extends StatelessWidget {
  const _SettingsSearchBar({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: TextField(
        key: const ValueKey('settings-search'),
        controller: controller,
        focusNode: focusNode,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          // A label, not a hint: the hint vanishes once the field has text,
          // leaving the filled box with no on-screen name and screen readers
          // nothing stable to announce (WCAG 3.3.2, 4.1.2).
          labelText: l10n.settingsSearchLabel,
          border: const OutlineInputBorder(),
          isDense: true,
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  key: const ValueKey('settings-search-clear'),
                  icon: const Icon(Icons.close),
                  tooltip: l10n.settingsSearchClear,
                  onPressed: onClear,
                ),
        ),
      ),
    );
  }
}

/// The settings whose names match the typed query, each naming the section
/// that holds it and, where another row of that section reads the same, the
/// heading it sits under ([resultSubtitle]).
class _SettingsSearchResults extends StatelessWidget {
  const _SettingsSearchResults({
    required this.entries,
    required this.query,
    required this.onOpen,
  });

  final List<SettingsSearchEntry> entries;
  final String query;
  final ValueChanged<SettingsSearchEntry> onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (entries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Text(
            l10n.settingsSearchNoMatches(query),
            key: const ValueKey('settings-search-no-matches'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: entries.length,
      itemBuilder: (context, i) {
        final entry = entries[i];
        final subtitle = resultSubtitle(
          l10n,
          entry,
          direction: Directionality.of(context),
        );
        return ListTile(
          key: ValueKey('settings-search-result-${entry.id}'),
          leading: entry.section.iconWidget(),
          title: Text(entry.label(l10n)),
          subtitle: Text(subtitle.shown, semanticsLabel: subtitle.spoken),
          onTap: () => onOpen(entry),
        );
      },
    );
  }
}

/// The sidebar list of settings sections (side-by-side layout). Selection is
/// conveyed by the highlighted tile plus its filled icon — never color alone.
class _SettingsSidebar extends StatelessWidget {
  const _SettingsSidebar({required this.selected, required this.onSelect});

  final SettingsSection selected;
  final ValueChanged<SettingsSection> onSelect;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      children: [
        for (final s in SettingsSection.values)
          ListTile(
            key: ValueKey('settings-nav-${s.name}'),
            leading: s.iconWidget(selected: s == selected),
            title: Text(settingsSectionLabel(context, s)),
            selected: s == selected,
            onTap: () => onSelect(s),
          ),
      ],
    );
  }
}
