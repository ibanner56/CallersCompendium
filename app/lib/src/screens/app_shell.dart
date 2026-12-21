import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/callersbox_online.dart';
import '../data/collection_filter_scope.dart';
import '../data/contradb_online.dart';
import '../data/horizontal_top_nav_scope.dart';
import '../data/import_io.dart';
import '../data/online_search.dart';
import '../data/repositories_scope.dart';
import '../data/show_glossary_scope.dart';
import '../install/install_location_banner.dart';
import 'dance_reimport_flow.dart';
import '../screens/dance_detail_screen.dart';
import '../screens/program_summary_screen.dart';
import '../theme/app_spacing.dart';
import '../update/retirement_banner.dart';
import '../update/update_banner.dart';
import '../widgets/brand_mark.dart';
import '../widgets/awaitable_pop_scope.dart';
import '../widgets/command_palette.dart';
import '../widgets/hardware_keyboard_presence.dart';
import 'app_shell_search_scope.dart';
import 'collection_shell.dart';
import 'glossary/glossary_screen.dart';
import 'programs_shell.dart';
import 'settings_screen.dart';
import 'user_guide/user_guide_screen.dart';
import '../theme/app_shapes.dart';
import '../theme/app_breakpoints.dart';

/// Top-level navigation between Collection, Programs, the Glossary, Settings,
/// and the User Guide (`docs/design/ux.md` information architecture).
///
/// The Glossary destination (issue #695) appears only while the
/// "Show glossary" setting is on ([ShowGlossaryScope]).
///
/// - **Narrow (below [AppBreakpoints.rail], 720 px):** bottom [NavigationBar].
/// - **Wide (from 720 px):** left [NavigationRail], or, on a desktop with the
///   "Horizontal navigation bar" Appearance setting on
///   ([HorizontalTopNavScope]), a bar across the top sized by
///   [TopNavSizeScope]. Each destination decides for itself, at
///   [AppBreakpoints.split], whether to show one pane or two.
///
/// All destinations are kept alive in an [IndexedStack] so switching preserves
/// each screen's state (selection, scroll, in-progress edits). Settings and the
/// User Guide are first-class destinations alongside Collection and Programs
/// rather than pushed routes, so the persistent shell chrome (rail or top-bar
/// search / bottom bar) stays visible while they're open.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    this.callersBoxOnline,
    this.contraDbOnline,
    this.reimportPicker,
  });

  final OnlineSearchService? callersBoxOnline;
  final OnlineSearchService? contraDbOnline;
  final ImportPicker? reimportPicker;

  @override
  State<AppShell> createState() => AppShellState();
}

/// The shell's destinations, in [IndexedStack] page order.
///
/// Selection is tracked by destination rather than by position because the
/// visible set changes: the Glossary comes and goes with its setting, which
/// would otherwise shift Settings and the Guide to a different index.
enum _Destination { collection, programs, glossary, settings, guide }

class AppShellState extends State<AppShell> {
  _Destination _current = _Destination.collection;

  /// Whether the Glossary destination is shown ([ShowGlossaryScope]).
  bool _showGlossary = false;
  late DanceReimportCoordinator _reimport;
  CompendiumRepositories? _reimportRepos;

  /// Authorizes tag navigation before the coordinator publishes to the list.
  CollectionFilterController? _filterController;

  @override
  void initState() {
    super.initState();
    HardwareKeyboardPresence.ensureListening();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _showGlossary = ShowGlossaryScope.of(context);
    // Turning the setting off while the Glossary is open falls back to the
    // Collection rather than leaving nothing selected.
    if (!_showGlossary && _current == _Destination.glossary) {
      _current = _Destination.collection;
    }
    final repos = RepositoriesScope.of(context);
    if (!identical(repos, _reimportRepos)) {
      _reimportRepos = repos;
      _reimport = DanceReimportCoordinator(
        repos: repos,
        callersBox: widget.callersBoxOnline ?? CallersBoxOnline(),
        contraDb: widget.contraDbOnline ?? ContraDbOnline(),
        picker: widget.reimportPicker ?? pickImportFile,
      );
    }
    final controller = CollectionFilterScope.maybeOf(context);
    if (!identical(controller, _filterController)) {
      _filterController?.setNavigationGuard(null);
      _filterController = controller;
      _filterController?.setNavigationGuard(_authorizeTagNavigation);
    }
  }

  @override
  void dispose() {
    _filterController?.setNavigationGuard(null);
    super.dispose();
  }

  /// Unwinds pages using their Back decisions before changing the destination
  /// or publishing a tag. Discard continues the original action; Keep editing
  /// cancels it. Modals and guards without an awaitable decision stop it.
  Future<bool> _authorizeTagNavigation() async {
    final controller = _filterController;
    final navigator = Navigator.of(context);
    while (mounted && identical(controller, _filterController)) {
      Route<dynamic>? top;
      navigator.popUntil((route) {
        top = route;
        return true;
      });
      final route = top;
      if (route is! PageRoute) return false;
      if (route.isFirst) break;
      if (route.popDisposition == RoutePopDisposition.doNotPop) {
        final decision = AwaitablePopScope.requestPop(route);
        if (decision == null) {
          unawaited(navigator.maybePop());
          return false;
        }
        if (!await decision) return false;
      } else {
        if (!await navigator.maybePop() || route.isActive) return false;
      }
    }
    if (!mounted || !identical(controller, _filterController)) return false;
    setState(() => _current = _Destination.collection);
    return true;
  }

  /// The destinations the rail or the top bar (wide) and the bottom bar
  /// (narrow) list, in order. The User Guide is deliberately *not* here: it is
  /// the bottom-of-rail Help affordance beside the rail, and a trailing tab on
  /// the top bar and the bottom bar.
  List<_Destination> get _navDestinations => [
    _Destination.collection,
    _Destination.programs,
    if (_showGlossary) _Destination.glossary,
    _Destination.settings,
  ];

  static ({IconData icon, IconData selectedIcon}) _icons(_Destination d) =>
      switch (d) {
        _Destination.collection => (
          icon: Icons.style_outlined,
          selectedIcon: Icons.style,
        ),
        _Destination.programs => (
          icon: Icons.event_note_outlined,
          selectedIcon: Icons.event_note,
        ),
        _Destination.glossary => (
          icon: Icons.menu_book_outlined,
          selectedIcon: Icons.menu_book,
        ),
        _Destination.settings => (
          icon: Icons.settings_outlined,
          selectedIcon: Icons.settings,
        ),
        _Destination.guide => (
          icon: Icons.help_outline,
          selectedIcon: Icons.help,
        ),
      };

  /// The navigation icon for [d]. Collection's card stack is flipped
  /// vertically so it reads differently from the Glossary's book at a glance.
  static Widget _navIcon(_Destination d, {bool selected = false}) {
    final icons = _icons(d);
    final icon = Icon(selected ? icons.selectedIcon : icons.icon);
    return d == _Destination.collection
        ? Transform.flip(flipY: true, child: icon)
        : icon;
  }

  /// The localized navigation label for [d], from [AppLocalizations].
  static String _destinationLabel(AppLocalizations l10n, _Destination d) =>
      switch (d) {
        _Destination.collection => l10n.navCollection,
        _Destination.programs => l10n.navPrograms,
        _Destination.glossary => l10n.navGlossary,
        _Destination.settings => l10n.navSettings,
        _Destination.guide => l10n.navGuide,
      };

  /// Whether the User Guide is the current destination.
  bool get _guideSelected => _current == _Destination.guide;

  /// Selects the destination at [index] in the visible list: [_navDestinations]
  /// on the rail, and the same list followed by the Guide on the top bar and
  /// the bottom bar.
  void _onSelect(int index) {
    final visible = _navDestinations;
    setState(
      () => _current = index < visible.length
          ? visible[index]
          : _Destination.guide,
    );
  }

  /// Reaches the Collection's own commands (New dance, Import, search).
  final _collectionCommands = CollectionCommands();

  /// Reaches the Glossary's own commands (search).
  final _glossaryCommands = GlossaryCommands();

  /// Reaches Settings' own commands (the settings search).
  final _settingsCommands = SettingsCommands();

  /// Reaches the Guide's own commands (Find).
  final _guideCommands = GuideCommands();

  /// Guards against a second palette while one is open (a held Ctrl-K repeats).
  bool _paletteOpen = false;

  /// Opens the global search palette and, if the user picks a result, switches
  /// to the matching section and opens that item's route. Called by the root
  /// `MaterialApp`'s Ctrl/Cmd-K action through the app's
  /// `GlobalKey<AppShellState>` (so it works from pushed routes too) and by the
  /// persistent rail and top-bar search affordances (`ux-modernization.md`
  /// §6).
  ///
  /// Both kinds land on a **read view** — [DanceDetailScreen] and
  /// [ProgramSummaryScreen] — rather than an editor. Search is a way to reach
  /// something, not a request to change it, and the builder stays one tap away
  /// behind the summary's "Edit program".
  ///
  /// With [programsOnly] the palette lists programs alone: the narrow Programs
  /// list's app-bar search ([_searchPrograms]).
  Future<void> openSearch({bool programsOnly = false}) async {
    if (_paletteOpen) return;
    _paletteOpen = true;
    final result = await showCommandPalette(
      context,
      programsOnly: programsOnly,
    ).whenComplete(() => _paletteOpen = false);
    if (result == null || !mounted) return;
    final (destination, route) = switch (result.kind) {
      CommandResultKind.dance => (
        _Destination.collection,
        MaterialPageRoute<void>(
          builder: (_) => DanceDetailScreen(
            danceId: result.id,
            onReimport: (detail) => _reimport.open(context, detail),
            // The Collection names a save its search or filters leave out.
            onSaved: _collectionCommands.revealDance,
          ),
        ),
      ),
      CommandResultKind.program => (
        _Destination.programs,
        MaterialPageRoute<void>(
          builder: (_) => ProgramSummaryScreen(
            programId: result.id,
            callersBoxOnline: widget.callersBoxOnline,
            contraDbOnline: widget.contraDbOnline,
            reimportPicker: widget.reimportPicker,
          ),
        ),
      ),
    };
    setState(() => _current = destination);
    await Navigator.of(context).push(route);
  }

  /// The narrow Programs list's app-bar search: programs only. A method, not
  /// a closure, so [AppShellSearchScope] sees the same callback every build.
  Future<void> _searchPrograms() => openSearch(programsOnly: true);

  /// Runs Ctrl/Cmd-N and the menu bar's New Dance: the new-dance editor opens
  /// over the Collection (PLAT-7, PLAT-8).
  void newDance() => _returnToShellThen(() {
    setState(() => _current = _Destination.collection);
    _collectionCommands.newDance();
  });

  /// Runs the menu bar's Import Dances…: the Collection's import view opens.
  void importDances() => _returnToShellThen(() {
    setState(() => _current = _Destination.collection);
    _collectionCommands.importDances();
  });

  /// Runs Ctrl/Cmd-, and the menu bar's Settings…
  void showSettings() => _returnToShellThen(
    () => setState(() => _current = _Destination.settings),
  );

  /// Runs the menu bar's User Guide.
  void showGuide() =>
      _returnToShellThen(() => setState(() => _current = _Destination.guide));

  /// Runs Ctrl/Cmd-F: focuses the search box of the destination that is
  /// showing, and opens global search everywhere else (the Programs list, a
  /// pushed page).
  ///
  /// Each destination owns its own search, and the same key means the same
  /// thing on each tab: the Collection's dance search, the Glossary's move
  /// search, Settings' search over setting names, and the Guide's Find in the
  /// open guide (#3086). Programs deliberately falls through to global search,
  /// whose palette finds programs, and so does a Guide that could not load. A
  /// Settings section opened as its own page (the
  /// narrow layout) comes back to the tab's search rather than the palette; a
  /// page a section pushed (Manage venues, a tag manager) gets the palette like
  /// any other pushed page, since closing it could lose its own search. A
  /// pushed page with a search of its own (a Settings opened from the
  /// Collection or a dance, the guide its About opens) handles the key itself
  /// in a `PageSearchScope`; only a key it passes on (a guide that has not
  /// loaded) reaches here.
  void focusSearch() {
    final onTop = ModalRoute.of(context)?.isCurrent ?? false;
    if (onTop) {
      final handled = switch (_current) {
        _Destination.collection => _collectionCommands.focusSearch(),
        _Destination.glossary => _glossaryCommands.focusSearch(),
        _Destination.settings => _settingsCommands.focusSearch(),
        _Destination.guide => _guideCommands.openFind(),
        _Destination.programs => false,
      };
      if (handled) return;
    } else if (_current == _Destination.settings &&
        _settingsCommands.sectionPageOnTop) {
      // On the narrow layout a section opens as its own page. Settings search
      // covers every section, so the key means the same thing there: step back
      // to the Settings tab and focus its box. A page that section pushed in
      // turn (Manage venues, a tag manager) is not this case: it may hold a
      // search of its own, and leaving it would drop what was typed there.
      _returnToShellThen(() => _settingsCommands.focusSearch());
      return;
    }
    openSearch();
  }

  /// Leaves every page pushed over the shell, then runs [then], for a command
  /// that names a place in the shell (New dance, Import, Settings, Guide).
  ///
  /// It never skips a page's own guard, and never closes something mid-task:
  /// - With a dialog, sheet or menu open, it does nothing. The dialog may be
  ///   asking a question or showing progress, and closing it would answer for
  ///   the caller.
  /// - It stops at a page that would ask before it closes (an editor with
  ///   unsaved changes, or Perform), and asks it, as the back button does. A
  ///   page that closes without asking on back closes here too: an import
  ///   being reviewed, before it is committed, is left as back leaves it.
  ///   [then] does not run, so the caller repeats the command once they have
  ///   answered.
  ///
  /// [Navigator.popUntil] alone would skip that question: it closes a page
  /// without consulting its `PopScope`.
  void _returnToShellThen(VoidCallback then) {
    final navigator = Navigator.of(context);
    Route<dynamic>? top;
    navigator.popUntil((route) {
      top = route;
      return true;
    });
    if (top is! PageRoute) return;
    var guarded = false;
    navigator.popUntil((route) {
      if (route.isFirst) return true;
      guarded = route.popDisposition == RoutePopDisposition.doNotPop;
      return guarded;
    });
    if (guarded) {
      unawaited(navigator.maybePop());
      return;
    }
    then();
  }

  /// Selects the offline in-app User Guide destination. Wired to the
  /// bottom-of-rail Help affordance beside the rail, and to Settings ▸ About ▸
  /// User guide. The top bar's and the bottom bar's Guide tabs select it
  /// through [_onSelect].
  ///
  /// First pops back to the shell so the guide is revealed even when reached
  /// from a pushed route (e.g. the narrow Settings ▸ About detail page); a
  /// no-op when nothing is pushed (the wide inline layout).
  void _openGuide() {
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() => _current = _Destination.guide);
  }

  /// Keeps every destination's State when this shell changes layout: the
  /// rail, the top bar and the bottom bar put the pages at different tree
  /// positions, so without it a rotation across [AppBreakpoints.rail] (most
  /// phones turned to landscape), or turning the "Horizontal navigation bar"
  /// setting on or off, rebuilds each page from scratch, losing the
  /// Collection's search, filters and scroll, the open Settings section, and
  /// the Perform place the Programs shell holds for each open program
  /// (GIG-14).
  final _bodyKey = GlobalKey();

  /// Keeps the Glossary's State, with the form the user picked there, across
  /// the same swaps.
  final _glossaryKey = GlobalKey();

  /// One page per [_Destination], in enum order.
  List<Widget> _buildPages() => [
    for (final d in _Destination.values)
      switch (d) {
        _Destination.collection => CollectionShell(
          commands: _collectionCommands,
          isActive: _current == _Destination.collection,
        ),
        _Destination.programs => ProgramsShell(
          isActive: _current == _Destination.programs,
        ),
        // Built only while shown, so a hidden Glossary costs nothing.
        _Destination.glossary =>
          _showGlossary
              ? GlossaryScreen(
                  key: _glossaryKey,
                  isActive: _current == _Destination.glossary,
                  commands: _glossaryCommands,
                )
              : const SizedBox.shrink(),
        _Destination.settings => SettingsScreen(
          onOpenGuide: _openGuide,
          isActive: _current == _Destination.settings,
          commands: _settingsCommands,
        ),
        // Kept alive alongside the other destinations;
        // [UserGuideScreen.isActive] lets the offscreen guide avoid
        // intercepting system back.
        _Destination.guide => UserGuideScreen(
          isActive: _guideSelected,
          commands: _guideCommands,
        ),
      },
  ];

  @override
  Widget build(BuildContext context) {
    // skipTraversal: this Focus only receives shortcut keys; as a Tab stop it
    // covers the whole window and shows no focus ring.
    return Focus(
      autofocus: true,
      skipTraversal: true,
      child: _buildScaffold(context),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        // The shell fills the window, so its constraints are the window's.
        final wide = constraints.maxWidth >= AppBreakpoints.rail;
        // The horizontal top bar is a desktop-window choice: a narrow layout
        // already has its bar across the screen, and the setting is not
        // offered on a phone or tablet, so one restored from a desktop's
        // backup, or synced from a desktop, must not take effect there.
        // Reading the scopes registers the rebuilds that turn the bar on and
        // off, and resize it, live.
        final topNav =
            wide &&
            isDesktopNavPlatform(Theme.of(context).platform) &&
            HorizontalTopNavScope.of(context);
        // [AppWindowWidth] hands the destinations this width, the window's,
        // so they split at [AppBreakpoints.split] of window width whatever the
        // rail beside them takes.
        //
        // The app-wide update banners sit above the active tab's content so a
        // newer version — or an announced end of support for this one —
        // surfaces on any destination (Collection, Programs, Glossary,
        // Settings, Guide).
        // The macOS not-installed notice (issue #1725) sits with them. Each
        // renders nothing unless it has something to say, so they add no
        // chrome in the common case.
        final nav = _navDestinations;
        final body = AppWindowWidth(
          key: _bodyKey,
          width: constraints.maxWidth,
          child: Column(
            children: [
              const InstallLocationBanner(),
              const RetirementBanner(),
              const UpdateBanner(),
              Expanded(
                child: IndexedStack(
                  index: _current.index,
                  children: _buildPages(),
                ),
              ),
            ],
          ),
        );

        if (topNav) {
          return Scaffold(
            body: Column(
              children: [
                _TopNavBar(
                  size: TopNavSizeScope.of(context),
                  // The top bar lists [_navDestinations] followed by the
                  // Guide, so an index past the list selects the Guide.
                  selectedIndex: _guideSelected
                      ? nav.length
                      : nav.indexOf(_current),
                  onDestinationSelected: _onSelect,
                  destinations: [
                    for (final d in [...nav, _Destination.guide])
                      (
                        icon: _navIcon(d),
                        selectedIcon: _navIcon(d, selected: true),
                        label: _destinationLabel(l10n, d),
                      ),
                  ],
                  onSearch: openSearch,
                  brandLabel: l10n.appTitle,
                ),
                const Divider(height: 1, thickness: 1),
                Expanded(child: body),
              ],
            ),
          );
        }

        if (wide) {
          // A phone on its side (Android or iOS, window under
          // [AppBreakpoints.shortHeight] tall) has no room to pin Guide below
          // the scrolling rail without hiding destinations, and shows no
          // scrollbar to say the rail scrolls. There Guide is the last item in
          // the scrolling content (#3159). Desktops, tablets and taller
          // windows keep it pinned (#1919).
          final platform = Theme.of(context).platform;
          final guideScrolls =
              AppBreakpoints.isShort(context) &&
              (platform == TargetPlatform.android ||
                  platform == TargetPlatform.iOS);
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  // The rail hosts [_navDestinations]; the guide is selected
                  // via the trailing Help button, so deselect the rail when
                  // the guide is showing.
                  selectedIndex: _guideSelected ? null : nav.indexOf(_current),
                  onDestinationSelected: _onSelect,
                  labelType: NavigationRailLabelType.all,
                  // On a short window (a landscape phone, or a desktop window
                  // near its minimum height) the rail's contents are taller
                  // than the screen. Scroll the brand, search and destinations
                  // together, and keep Guide pinned to the bottom (except on a
                  // short phone, see [guideScrolls]), rather than overflowing
                  // and clipping it.
                  scrollable: true,
                  leadingAtTop: false,
                  trailingAtBottom: !guideScrolls,
                  leading: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Full-color app tile (petrol + amber) so the mark stays
                        // legible on every theme surface, including high-contrast
                        // ones where a bare glyph could fall below contrast.
                        // Decorative + labeled (Semantics image, not focusable),
                        // so keyboard focus order is unchanged.
                        BrandMark(
                          size: 32,
                          showTile: true,
                          semanticLabel: l10n.appTitle,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _RailSearchButton(onPressed: openSearch),
                      ],
                    ),
                  ),
                  destinations: [
                    for (final d in nav)
                      NavigationRailDestination(
                        icon: _navIcon(d),
                        selectedIcon: _navIcon(d, selected: true),
                        label: Text(_destinationLabel(l10n, d)),
                      ),
                  ],
                  // Help affordance: the natural home for the "User guide"
                  // destination on wide layouts, pinned to the bottom (the
                  // last scrolling item on a short phone, [guideScrolls]). It
                  // reads as selected while the guide is showing.
                  trailing: Padding(
                    padding: const EdgeInsets.only(
                      top: AppSpacing.xs,
                      bottom: AppSpacing.sm,
                    ),
                    child: _RailHelpButton(
                      onPressed: _openGuide,
                      selected: _guideSelected,
                      label: _destinationLabel(l10n, _Destination.guide),
                      tooltip: l10n.navGuideTooltip,
                    ),
                  ),
                ),
                const VerticalDivider(width: 1, thickness: 1),
                Expanded(child: body),
              ],
            ),
          );
        }

        // Narrow: there is no rail search. The Collection's own search field
        // is its search, and the Programs list gets a programs-only search in
        // its app bar through [AppShellSearchScope]. Nothing on a phone
        // searches dances and programs together; Ctrl/Cmd-K still does, with
        // a keyboard.
        return AppShellSearchScope(
          searchPrograms: _searchPrograms,
          child: Scaffold(
            body: body,
            bottomNavigationBar: NavigationBar(
              selectedIndex: _guideSelected
                  ? nav.length
                  : nav.indexOf(_current),
              onDestinationSelected: _onSelect,
              destinations: [
                for (final d in nav)
                  NavigationDestination(
                    icon: _navIcon(d),
                    selectedIcon: _navIcon(d, selected: true),
                    label: _destinationLabel(l10n, d),
                  ),
                // The guide is a persistent last destination on narrow
                // layouts (parity with the wide rail's Help affordance), so
                // viewing it keeps the bottom bar visible.
                NavigationDestination(
                  key: const ValueKey('user-guide-destination'),
                  icon: _navIcon(_Destination.guide),
                  selectedIcon: _navIcon(_Destination.guide, selected: true),
                  label: _destinationLabel(l10n, _Destination.guide),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The nav-rail global-search affordance, also the full-size top bar's
/// ([_TopNavSearchButton]). Unlike a bare icon button it carries
/// a visible "Search" label and, when a hardware keyboard is likely present
/// ([HardwareKeyboardPresence]), the platform's keyboard hint (⌘K on Apple
/// platforms, Ctrl K elsewhere), so the feature and its Ctrl/Cmd-K shortcut
/// are discoverable rather than hidden behind a glyph
/// (`docs/design/ux-modernization.md` §6). An iPad with no keyboard gets no
/// hint, since there is no key to press.
///
/// Drawn as a [_RailActionButton], the same pill as the rail's destinations.
/// Search is an action, not a place, so it is never shown selected.
class _RailSearchButton extends StatelessWidget {
  const _RailSearchButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hint = _searchShortcutHint(Theme.of(context).platform);
    return HardwareKeyboardPresence.builder(
      builder: (context, keyboard) => _RailActionButton(
        key: const ValueKey('global-search-button'),
        onPressed: onPressed,
        icon: const Icon(Icons.search),
        label: l10n.navSearch,
        tooltip: keyboard ? l10n.navSearchTooltip(hint) : l10n.navSearch,
        // The hint's room is kept while it is hidden, so the rail below
        // does not jump down when the first key arrives.
        footer: Visibility(
          visible: keyboard,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: _ShortcutHint(hint),
        ),
      ),
    );
  }
}

/// The platform's label for the global-search shortcut: the Command-K glyph on
/// Apple platforms, `Ctrl K` elsewhere.
String _searchShortcutHint(TargetPlatform platform) =>
    platform == TargetPlatform.macOS || platform == TargetPlatform.iOS
    ? '⌘K'
    : 'Ctrl K';

/// The nav-rail Help affordance: the "User guide" entry at the bottom of the
/// rail (the last item of its scrolling content on a short phone), which
/// selects the offline in-app User Guide destination.
///
/// Drawn as a [_RailActionButton], the same pill as the rail's destinations,
/// filled while the guide is the current destination; the help/help_outline
/// glyph swaps with it, so selection is never shown by colour alone.
class _RailHelpButton extends StatelessWidget {
  const _RailHelpButton({
    required this.onPressed,
    required this.label,
    required this.tooltip,
    this.selected = false,
  });

  final VoidCallback onPressed;

  /// Localized navigation label (mirrors the narrow layout's guide label).
  final String label;

  /// Localized tooltip shown on hover/long-press.
  final String tooltip;

  /// Whether the guide is the current destination.
  final bool selected;

  @override
  Widget build(BuildContext context) => _RailActionButton(
    key: const ValueKey('user-guide-button'),
    onPressed: onPressed,
    icon: Icon(selected ? Icons.help : Icons.help_outline),
    label: label,
    tooltip: tooltip,
    selected: selected,
    selectable: true,
  );
}

/// A nav-rail button outside the rail's destination list (Search, Guide), and
/// every tab of the full-size top bar ([_TopNavBar]), drawn as a rail
/// destination is: the icon in a [NavigationRail] indicator pill
/// (the rail theme's shape and colour) with the label under it. The pill is
/// filled only while [selected], and hover, focus and press tint the pill, not
/// the whole tile. Icon and label colours follow Material 3's rail: the
/// selected icon on the indicator colour's foreground, otherwise
/// `onSurfaceVariant`, unless the rail theme sets its icon colours.
///
/// The pill is the focusable control, so keyboard focus is drawn on it as on a
/// destination; the whole tile, label included, answers a tap. One merged semantics
/// node announces the label as a button, selected or not.
class _RailActionButton extends StatelessWidget {
  const _RailActionButton({
    super.key,
    required this.onPressed,
    required this.icon,
    required this.label,
    required this.tooltip,
    this.selected = false,
    this.selectable = false,
    this.footer,
  });

  final VoidCallback onPressed;
  final Widget icon;
  final String label;
  final String tooltip;
  final bool selected;

  /// Whether the button is a place that can be selected (Guide, or a top-bar
  /// destination), so screen readers announce its selected state. Search is an action and has none.
  final bool selectable;

  /// Shown under the label (the search shortcut hint), if any.
  final Widget? footer;

  /// The Material 3 rail indicator's size.
  static const Size _indicatorSize = Size(56, 32);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final railTheme = NavigationRailTheme.of(context);
    final indicatorShape = railTheme.indicatorShape ?? const StadiumBorder();
    final indicatorColor =
        railTheme.indicatorColor ?? scheme.secondaryContainer;
    final selectedIcon = railTheme.selectedIconTheme?.color;
    final unselectedIcon = railTheme.unselectedIconTheme?.color;
    return MergeSemantics(
      child: Tooltip(
        message: tooltip,
        // A tooltip that only repeats the label would be read twice.
        excludeFromSemantics: tooltip == label,
        child: Semantics(
          button: true,
          selected: selectable ? selected : null,
          // The whole tile answers a tap, as a destination does; the pill's
          // own InkWell wins on the pill and draws the ink and focus there.
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: onPressed,
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.xxs,
                  horizontal: AppSpacing.xs,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Material(
                      key: const ValueKey('rail-action-indicator'),
                      color: selected ? indicatorColor : Colors.transparent,
                      shape: indicatorShape,
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: onPressed,
                        customBorder: indicatorShape,
                        child: SizedBox.fromSize(
                          size: _indicatorSize,
                          child: Center(
                            child: IconTheme.merge(
                              data: IconThemeData(
                                size: 24,
                                color: selected
                                    ? selectedIcon ??
                                          scheme.onSecondaryContainer
                                    : unselectedIcon ?? scheme.onSurfaceVariant,
                              ),
                              child: icon,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: selected
                            ? scheme.onSurface
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                    if (footer case final footer?) ...[
                      const SizedBox(height: 2),
                      footer,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One destination on the [_TopNavBar]: its icons and its localized label.
typedef _TopNavDestination = ({Widget icon, Widget selectedIcon, String label});

/// The wide-layout alternative to the left [NavigationRail]: the same
/// destinations, then the User Guide, in a bar across the top. Shown on a
/// desktop when the "Horizontal navigation bar" Appearance setting is on
/// ([HorizontalTopNavScope]).
///
/// This is a desktop toolbar, not the narrow layout's [NavigationBar]: the
/// destinations are gathered on the left beside the brand, with search at the
/// far right, rather than spread evenly across the window. [size]
/// ([TopNavSizeScope]) picks how they are drawn: at [TopNavSize.full] each is
/// drawn as the rail draws a destination, an icon pill with its label
/// underneath; at [TopNavSize.medium] and [TopNavSize.compact] the icon sits
/// beside its label, full-size or small. The tabs scroll sideways when large
/// system text makes them wider than the window.
class _TopNavBar extends StatelessWidget {
  const _TopNavBar({
    required this.size,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
    required this.onSearch,
    required this.brandLabel,
  });

  final TopNavSize size;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<_TopNavDestination> destinations;
  final VoidCallback onSearch;

  /// Localized app title for the decorative brand tile's semantic label.
  final String brandLabel;

  /// The bar's least height at each [size]. A minimum, not a fixed height: at
  /// large system text sizes the labels grow and the bar grows with them
  /// instead of clipping the tabs.
  static double _minHeight(TopNavSize size) => switch (size) {
    TopNavSize.compact => 56,
    TopNavSize.medium => 64,
    TopNavSize.full => 72,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      key: const ValueKey('horizontal-top-nav'),
      color: theme.colorScheme.surface,
      child: SafeArea(
        bottom: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: _minHeight(size)),
          child: Row(
            children: [
              const SizedBox(width: AppSpacing.sm),
              // Same full-color tile as the rail's header, so the mark stays
              // legible on every theme surface including high-contrast ones.
              BrandMark(size: 32, showTile: true, semanticLabel: brandLabel),
              const SizedBox(width: AppSpacing.sm),
              const SizedBox(
                height: 32,
                child: VerticalDivider(width: 1, thickness: 1),
              ),
              const SizedBox(width: AppSpacing.xs),
              // The tabs take the room between the brand and search, and
              // scroll sideways rather than overflow the bar when large
              // system text makes them wider than the window.
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: size == TopNavSize.full ? 0 : AppSpacing.xxxs,
                    children: [
                      for (final (i, d) in destinations.indexed)
                        _tab(i, d, selected: i == selectedIndex),
                    ],
                  ),
                ),
              ),
              _TopNavSearchButton(size: size, onPressed: onSearch),
              const SizedBox(width: AppSpacing.sm),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tab(int i, _TopNavDestination d, {required bool selected}) {
    final key = ValueKey('top-nav-$i');
    void onTap() => onDestinationSelected(i);
    return switch (size) {
      // The rail's own destination drawing, so the full-size bar matches the
      // rail's scale exactly.
      TopNavSize.full => _RailActionButton(
        key: key,
        onPressed: onTap,
        icon: selected ? d.selectedIcon : d.icon,
        label: d.label,
        tooltip: d.label,
        selected: selected,
        selectable: true,
      ),
      TopNavSize.medium || TopNavSize.compact => _TopNavTab(
        key: key,
        compact: size == TopNavSize.compact,
        icon: selected ? d.selectedIcon : d.icon,
        label: d.label,
        selected: selected,
        onTap: onTap,
      ),
    };
  }
}

/// One [_TopNavBar] destination at [TopNavSize.medium] or
/// [TopNavSize.compact]: the icon beside its label in a rounded pill, filled
/// while selected, when the filled icon and a heavier label also mark it, so
/// selection is never shown by colour alone.
class _TopNavTab extends StatelessWidget {
  const _TopNavTab({
    super.key,
    required this.compact,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  /// Whether to draw the small icon and label ([TopNavSize.compact]) rather
  /// than the full-size icon ([TopNavSize.medium]).
  final bool compact;
  final Widget icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final foreground = selected
        ? scheme.onSecondaryContainer
        : scheme.onSurfaceVariant;
    final labelStyle = compact
        ? theme.textTheme.labelMedium
        : theme.textTheme.labelLarge;
    // One merged node: the InkWell's tap and focus, the label, and this
    // button role and selected state, so the node keyboard focus lands on is
    // the one that announces the selection, and no tab is read twice.
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        child: Tooltip(
          message: label,
          // The tooltip only repeats the visible label.
          excludeFromSemantics: true,
          child: Material(
            color: selected ? scheme.secondaryContainer : Colors.transparent,
            borderRadius: AppShapes.borderRadiusLarge,
            child: InkWell(
              onTap: onTap,
              borderRadius: AppShapes.borderRadiusLarge,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? AppSpacing.xs : AppSpacing.sm,
                  vertical: compact ? AppSpacing.sm : AppSpacing.xs,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: compact ? AppSpacing.xxs : AppSpacing.xs,
                  children: [
                    IconTheme.merge(
                      data: IconThemeData(
                        color: foreground,
                        size: compact ? 18 : 24,
                      ),
                      child: icon,
                    ),
                    Text(
                      label,
                      style: labelStyle?.copyWith(
                        color: foreground,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The top bar's global-search affordance. At [TopNavSize.full] it is the
/// rail's own [_RailSearchButton]; smaller, an icon and a visible "Search"
/// label in a line, followed, when a hardware keyboard is likely present
/// ([HardwareKeyboardPresence]), by the platform's keyboard hint. Either way
/// search stays discoverable wherever the destinations are.
class _TopNavSearchButton extends StatelessWidget {
  const _TopNavSearchButton({required this.size, required this.onPressed});

  final TopNavSize size;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (size == TopNavSize.full) return _RailSearchButton(onPressed: onPressed);
    final l10n = AppLocalizations.of(context);
    final hint = _searchShortcutHint(Theme.of(context).platform);
    final compact = size == TopNavSize.compact;
    return HardwareKeyboardPresence.builder(
      builder: (context, keyboard) => Tooltip(
        message: keyboard ? l10n.navSearchTooltip(hint) : l10n.navSearch,
        excludeFromSemantics: !keyboard,
        child: TextButton.icon(
          key: const ValueKey('global-search-button'),
          onPressed: onPressed,
          style: TextButton.styleFrom(iconSize: compact ? 18 : 24),
          icon: const Icon(Icons.search),
          label: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.xs,
            children: [Text(l10n.navSearch), if (keyboard) _ShortcutHint(hint)],
          ),
        ),
      ),
    );
  }
}

/// A small keyboard-key style chip showing a shortcut hint (e.g. "⌘K").
class _ShortcutHint extends StatelessWidget {
  const _ShortcutHint(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      key: const ValueKey('global-search-shortcut-hint'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xxxs,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: AppShapes.borderRadiusSmall,
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
