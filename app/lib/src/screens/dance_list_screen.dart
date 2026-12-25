import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart' show listEquals, mapEquals;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart'
    show RenderAbstractViewport, ScrollDirection;
import 'package:flutter/semantics.dart';
import 'package:flutter_slidable/flutter_slidable.dart';

import '../../l10n/app_localizations.dart';
import '../data/active_dialect_scope.dart';
import '../data/callersbox_online.dart';
import '../data/collection_facets_scope.dart';
import '../data/collection_filter_scope.dart';
import '../data/collection_tile_fields_scope.dart';
import '../data/default_program_caller_scope.dart';
import '../data/contradb_online.dart';
import '../data/dialect_library_scope.dart';
import '../data/display_defaults.dart';
import '../data/import_error_labels.dart';
import '../data/import_io.dart';
import '../data/related_dance_links.dart';
import '../data/online_paging.dart';
import '../data/online_search.dart';
import '../data/require_event_date_for_history_scope.dart';
import '../data/calling_card_settings_scope.dart';
import '../data/calling_history_tracking_scope.dart';
import '../data/require_performed_for_history_scope.dart';
import '../data/repositories_scope.dart';
import '../data/seed_service.dart' show kBabyRoseSeedDanceId;
import '../data/show_repertoire_scope.dart';
import '../data/sort_ignore_articles_scope.dart';
import '../data/track_history_for_all_callers_scope.dart';
import '../data/calling_history_caller_filter.dart';
import '../diagnostics/error_log.dart';
import '../models/dance_list_entry.dart';
import '../search/called_venue_choices.dart';
import '../search/collection_data.dart';
import '../search/collection_opening_sort.dart';
import '../search/collection_query_labels.dart';
import '../search/collection_selection.dart';
import '../search/dance_detail_data.dart';
import '../search/repertoire_drill_down.dart';
import '../search/saved_search_context.dart';
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';
import '../theme/destructive_button_style.dart';
import '../theme/keyboard_dismiss.dart';
import '../theme/state_fills.dart';
import '../utils/confirm_delete.dart';
import '../utils/row_focus.dart';
import '../utils/undo_snack_bar.dart';
import '../widgets/add_to_program_sheet.dart';
import '../widgets/advanced_query_builder.dart';
import '../widgets/app_shortcuts.dart';
import '../widgets/batch_custom_field_dialog.dart';
import '../widgets/batch_level_dialog.dart';
import '../widgets/batch_rating_dialog.dart';
import '../widgets/batch_status_dialog.dart';
import '../widgets/batch_tag_dialog.dart';
import '../widgets/batch_tunes_dialog.dart';
import '../widgets/brand_mark.dart';
import '../widgets/by_phrase_panel.dart';
import '../widgets/collection_search_controls.dart';
import '../widgets/dance_list_tile.dart';
import '../widgets/empty_state.dart';
import '../widgets/facet_panel.dart';
import '../widgets/load_error_view.dart';
import '../widgets/online_import_dialogs.dart';
import '../widgets/online_import_snack_bar.dart';
import '../widgets/online_more_footer.dart';
import '../widgets/online_result_count.dart';
import '../widgets/online_result_tile.dart';
import '../widgets/online_search_toggle.dart';
import '../widgets/pinned_while_room_sliver.dart';
import '../widgets/saved_search_actions.dart';
import '../widgets/saved_search_field.dart';
import '../widgets/search_panel_bar.dart';
import '../widgets/active_criteria_row.dart';
import '../search/active_criteria.dart';
import '../data/date_format_scope.dart';
import '../data/regional_formats.dart';
import '../widgets/skeleton.dart';
import '../sync/sync_scope.dart';
import '../widgets/sync_now_action.dart';
import '../screens/custom_fields_screen.dart';
import '../screens/recently_deleted_screen.dart';
import '../widgets/synced_text_limit.dart';
import 'repertoire_screen.dart';
import 'settings/settings_links.dart';
import 'dance_detail_screen.dart';
import 'dance_editor_screen.dart';
import 'dance_reimport_flow.dart';
import 'published_collection_navigation.dart';
import '../export/csv_export.dart';
import '../widgets/adaptive_fab.dart';
import '../widgets/dances_calling_cards_print_action.dart';
import '../widgets/dances_csv_export_action.dart';
import '../widgets/dance_export_actions.dart' show PdfLayouter;

/// Collection screen: browse and search the dance library
/// (`docs/design/ux.md` §1). A unified full-text search bar, a one-tap facet
/// filter panel, and an "Advanced" boolean-tree query builder all compose a
/// single [DanceFilter] that is run against the search core
/// ([DanceRepository.search], `docs/design/search.md`). Results reuse the
/// Phase 3.1 list rendering and open [DanceDetailScreen] on tap.
///
/// [onSelectDance] is an optional callback for split-pane callers (e.g.
/// [CollectionShell]). When provided, tapping a dance tile calls this instead
/// of pushing a [DanceDetailScreen] route, so the parent can display the
/// detail in a side pane. When null (default), the existing push-navigation
/// behavior is preserved.
///
/// [selectedDanceId] highlights the currently selected row in split-pane mode.
///
/// The list keeps itself current from the database (issue #768), so it takes
/// no `refreshTrigger`: a parent has nothing to request that the stream does
/// not already deliver. The parameter was removed rather than left in place,
/// because `_boot` is now idempotent — it would have accepted a parent's
/// reload request and silently done nothing.
///
/// **Caller's Box online search** (`docs/design/callersbox.md`): when the user
/// turns on the "Online search" icon beside the search tools, the search
/// text becomes a live query against The Caller's Box and [OnlineResultTile]
/// rows replace the local results. In split-pane mode the shell passes
/// [onSelectOnlineDance] so a tapped online result previews in the detail pane;
/// when null (narrow mode) the list pushes a preview route itself.
/// [selectedOnlineId] highlights the currently previewed online row.
/// [callersBoxOnline] is the (injectable) orchestration service; tests pass a
/// seam-backed instance so nothing hits the network.
class DanceListScreen extends StatefulWidget {
  const DanceListScreen({
    super.key,
    this.onSelectDance,
    this.onNewDance,
    this.selectedDanceId,
    this.onImport,
    this.onCustomFields,
    this.onRecentlyDeleted,
    this.onSelectOnlineDance,
    this.selectedOnlineId,
    this.onOnlineSearchOff,
    this.callersBoxOnline,
    this.contraDbOnline,
    this.csvExportDelivery = const CsvExportDelivery(),
    this.callingCardsPdfLayouter,
    this.clock = const SearchClock(),
    this.isActive = true,
  });

  /// Called with the tapped dance's id when the split-pane shell needs to
  /// control navigation. Null ⇒ use the standard [Navigator.push] route.
  /// Completes false when the shell kept what it was showing instead, because
  /// the user chose to stay in an open import or one is being committed.
  final Future<bool> Function(String danceId)? onSelectDance;

  /// Called with the id of a newly created dance after a successful save, so
  /// the owning shell can make it the active dance as its layout expects
  /// (selected in the split pane, or its detail page pushed). Null ⇒ the list
  /// pushes the new dance's detail page itself, as a row tap does (standalone
  /// use).
  final void Function(String danceId)? onNewDance;

  /// Id of the currently selected dance for row highlighting in split-pane
  /// mode. Has no effect when [onSelectDance] is null.
  final String? selectedDanceId;

  /// Called when the user taps the app-bar Import action. Null ⇒ the action is
  /// hidden (the list has no way to open import on its own). The owning shell
  /// (e.g. [CollectionShell]) supplies this and decides whether to embed the
  /// import view in a detail pane (wide) or push it as a route (narrow), so the
  /// list itself stays layout-agnostic (mirrors [onSelectDance]).
  final VoidCallback? onImport;

  /// Lets a split-pane owner show custom fields in its detail pane.
  final VoidCallback? onCustomFields;

  /// Lets a split-pane owner show recently deleted dances in its detail pane.
  final VoidCallback? onRecentlyDeleted;

  /// Called with a tapped online result when the split-pane shell owns the
  /// preview pane. Null ⇒ the list pushes its own preview route (narrow mode).
  final void Function(OnlineSearchResultRow result)? onSelectOnlineDance;

  /// Id of the currently previewed online result, for row highlighting in
  /// split-pane mode. Has no effect when [onSelectOnlineDance] is null.
  final String? selectedOnlineId;

  /// Called when the list leaves online search: the user turns it off, or a
  /// local-only search replaces it (a followed tag, a Repertoire number, a
  /// saved search's panel state). An owner showing an online result's preview
  /// ([onSelectOnlineDance]) can then take it away with the results it came
  /// from.
  final VoidCallback? onOnlineSearchOff;

  /// The Caller's Box online search + direct-import service. Injected in tests
  /// with a seam-backed instance; defaults to a network-backed [CallersBoxOnline].
  final CallersBoxOnline? callersBoxOnline;

  /// The ContraDB online search + direct-import service. Injected in tests with
  /// a seam-backed instance; defaults to a network-backed [ContraDbOnline].
  final ContraDbOnline? contraDbOnline;

  /// Delivers the selection's **Export as CSV** file (#2332); a test seam.
  final CsvExportDelivery csvExportDelivery;

  /// Stands in for the print dialog when the selection's **Print calling
  /// cards** runs; a test seam. Null opens the system print dialog.
  final PdfLayouter? callingCardsPdfLayouter;

  /// Where "today" comes from, for a calling-history window ("Within 3
  /// months") and for saving one as a distance: the caller's own calendar day,
  /// from one reading of the instant and the zone offset. A test seam.
  final SearchClock clock;

  /// Whether the Collection is the destination showing ([CollectionShell]
  /// passes its own `isActive`; the app shell keeps every destination
  /// mounted). When it becomes true again, the loaded saved search is read
  /// again: it may have been renamed or deleted in Settings, or by sync.
  final bool isActive;

  @override
  State<DanceListScreen> createState() => _DanceListScreenState();
}

/// Wraps the search panels, so [_SelectAllDancesAction] can tell focus there
/// from focus in the results.
class _NotTheResultList extends StatelessWidget {
  const _NotTheResultList({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// Handles [SelectAllDancesIntent] for the result list, and reports itself
/// disabled whenever Select all could not act (a pending or failed search,
/// online mode, no results), so the key then falls through to whatever else
/// is bound to it.
class _SelectAllDancesAction extends Action<SelectAllDancesIntent> {
  _SelectAllDancesAction({required this.canAct, required this.onInvoke});

  final bool Function() canAct;
  final VoidCallback onInvoke;

  /// Not while focus is on a control in the search panels (a chip, a button,
  /// a dropdown): those sit in the same scroll view as the results but are not
  /// the list.
  @override
  bool isEnabled(SelectAllDancesIntent intent) =>
      canAct() &&
      FocusManager.instance.primaryFocus?.context
              ?.findAncestorWidgetOfExactType<_NotTheResultList>() ==
          null;

  @override
  Object? invoke(SelectAllDancesIntent intent) {
    onInvoke();
    return null;
  }
}

/// Actions in the Collection multi-select "more" overflow menu (#423), holding
/// the batch-edit affordances that don't fit as top-level action-bar icons.
enum _BatchMoreAction {
  selectAll,
  setRating,
  setStatus,
  addTunes,
  clearTunes,
  editCustomField,
  printCallingCards,
  exportCsv,
  delete,
}

enum _CollectionCompactAction {
  importDances,
  batchSelect,
  manageCustomFields,
  rowDisplay,
  recentlyDeleted,
  repertoire,
  sortDirection,
  saveSearch,
  updateSavedSearch,
  renameSavedSearch,
  deleteSavedSearch,
}

/// The optional app-bar glyphs that give way to the ⋮ menu, as the bar narrows.
enum _CollectionBarGlyph { importDances, sort, sortDirection, groupBy }

class _CollectionCompactSortAction {
  const _CollectionCompactSortAction(this.value);

  final CollectionSort value;
}

class _CollectionCompactGroupAction {
  const _CollectionCompactGroupAction(this.value);

  final String value;
}

/// What [CollectionShell] can ask of a mounted dance list, for the keyboard
/// map and the macOS menu bar (PLAT-7, PLAT-8).
abstract interface class DanceListCommands {
  /// Opens the new-dance editor, as the New dance button does.
  void openNewDance();

  /// Moves the keyboard focus to the search box and selects its text. Returns
  /// false while the list is still loading and has no search box.
  bool focusSearch();

  /// Shows [state] in place of the current search: its text, **Search in**,
  /// every filter, the By phrase rows, the Advanced tree and the sort with its
  /// direction, exactly. The list takes [state]'s objects as its own and
  /// edits them from then on.
  ///
  /// The search field's saved-search dropdown loads one through this
  /// (`docs/design/search.md`, "Using saved searches"); applying any other state
  /// forgets which saved search was on screen.
  void applyPanelState(CollectionPanelState state);

  /// Scrolls [danceId]'s row into view once the list holds it, so a dance the
  /// shell has just landed in the detail pane (a new dance, or a copy made
  /// with the pane's Duplicate) is found in the list without a search. A row
  /// already in full view is left where it is.
  ///
  /// The request waits for the dance to be listed, through at most three
  /// completed searches, and is dropped instead of firing later when: the
  /// current search or filters leave the dance out, a search fails, the user
  /// taps a row or scrolls the list, or a later request replaces it. While
  /// the list shows online results there is no local row, and nothing
  /// scrolls.
  void revealDance(String danceId);
}

class _DanceListScreenState extends State<DanceListScreen>
    implements DanceListCommands {
  /// Which rows show every chip past "+N more" (#3095), by dance ID, for as
  /// long as the Collection is open: never saved.
  final DanceRowExpansion _rowExpansion = DanceRowExpansion();

  /// Active dialect for search canonicalization — read from [ActiveDialectScope]
  /// in [didChangeDependencies] and updated live when the user changes it.
  Dialect _dialect = Dialect.larksRobins;

  /// Always-on search enrichment built from the union of every saved dialect
  /// (presets + custom), so a role/move term configured in *any* saved dialect
  /// resolves regardless of which one is active (mirrors the built-in legacy
  /// synonyms). Rebuilt in [didChangeDependencies] when the library changes.
  SearchEnrichment _enrichment = SearchEnrichment.empty;

  /// The dialect list the current [_enrichment] was built from, used to detect
  /// library changes and avoid rebuilding/re-searching when nothing changed.
  List<Dialect> _enrichmentDialects = const [];

  /// Whether the title sort ignores a leading article — read from
  /// [SortIgnoreArticlesScope] in [didChangeDependencies] and updated live when
  /// the user toggles it in Settings ▸ Collection ▸ Dances.
  bool _sortIgnoreArticles = true;

  /// Whether calling history tracks all callers — read from
  /// [TrackHistoryForAllCallersScope] in [didChangeDependencies] and updated
  /// live when the user toggles the General setting (issue #583). When `false`
  /// and a default caller is configured, the per-dance ×N call count / last-called
  /// data is scoped to that caller's programs, so a change re-runs [_boot].
  bool _trackHistoryForAllCallers = false;

  /// Whether calling-history filters use performed slots only.
  bool _requirePerformedForHistory = false;
  CallingHistoryTracking _tracking = CallingHistoryTracking.defaults;

  /// Whether calling-history filters leave out programs with no event date.
  bool _requireEventDateForHistory = false;

  /// The live default caller from [DefaultProgramCallerScope], or `null` when
  /// no scope is wired (then [_boot] reads the setting). While
  /// [_trackHistoryForAllCallers] is off it scopes the per-dance counts, so a
  /// change re-runs [_boot] — after [_callerRefreshDelay], because the
  /// Settings field reports every keystroke and each re-boot is a full
  /// Collection load (PRES-4).
  String? _defaultProgramCaller;
  Timer? _callerRefreshTimer;
  static const Duration _callerRefreshDelay = Duration(milliseconds: 500);

  /// Filter sections hidden in Settings → Collection (issue #1419), mirrored
  /// from [CollectionFacetsScope] in [didChangeDependencies] so a newly hidden
  /// section's selection can be cleared (see [FacetSelections.clearFacets]).
  Set<String> _hiddenFacets = const {};

  static const Duration _debounce = Duration(milliseconds: 250);

  final _ftsController = TextEditingController();

  /// The search box's focus, for Ctrl/Cmd-F ([focusSearch]).
  final _ftsFocusNode = FocusNode(debugLabel: 'collection-search-field');
  FullTextScope _ftsScope = FullTextScope.omni;
  FullTextScope _localFtsScope = FullTextScope.omni;
  // Replaced, not edited, by [applyPanelState].
  var _facets = FacetSelections();
  var _byPhrase = ByPhraseSelections();
  var _advancedRoot = BuilderGroup();

  /// The tag last added from outside the panel ([_applyExternalTagFilter]),
  /// whose chip leads the row of active criteria while it is selected
  /// (#3087). Forgotten once it is removed, and when the search is cleared
  /// or replaced.
  String? _followedTagId;

  /// Whether the panel state last applied came from a saved search.
  bool _panelFromSavedSearch = false;

  /// The saved search on screen, if one was loaded or just saved (#2325):
  /// what the ⋮ menu's Update, Rename and Delete act on. Kept here, not in
  /// the menu, so Clear all forgets it.
  SavedSearchLoad? _loadedSearch;

  /// Whether the notice about [_loadedSearch]'s missing references was closed.
  bool _savedSearchNoticeClosed = false;

  /// Bumped after a saved search is saved, renamed or deleted here, so the
  /// search field's dropdown reads the list again.
  int _savedSearchRevision = 0;

  CollectionSort _sort = CollectionSort.title;

  /// The sort **direction**, seeded from the current sort key's historical
  /// default (`SearchSort.defaultDirection`) so the list opens exactly as
  /// before; a toggle button lets the user flip it. Reset to the new key's
  /// default whenever the sort key changes.
  SortDirection _sortDir = CollectionSort.title.searchSort.defaultDirection;

  /// Whether the user has explicitly chosen a sort this session. Once set, the
  /// saved default (ROADMAP G.6a) no longer seeds `_sort` — protecting an
  /// in-session choice from a late async read. Under a "Last used" default
  /// (issue #895) this guard's *purpose* shifts — it stops the async last-used
  /// read from clobbering a fresher in-session choice — but it does not
  /// disappear; the read is still async either way.
  bool _sortUserSet = false;

  /// Whether the saved-default sort seed has run (it runs at most once, on the
  /// first [_boot]).
  bool _defaultSortSeeded = false;

  /// The tag id the Collection is currently **grouped** by (issue #373), or
  /// `null` for no grouping (the default flat list). Session-only: this is never
  /// persisted, so relaunching the app returns to the ungrouped list. Grouping
  /// is orthogonal to [_sort] — the active sort still orders rows *within* each
  /// section. Only ids drawn from the current tag set ([CollectionData.tags])
  /// are ever honored (an allow-list; the id never reaches SQL — grouping is a
  /// pure app-layer partition of the already-sorted [_results]).
  String? _groupTagId;

  /// Sentinel value for the "No grouping" menu item. A `null`-valued
  /// [PopupMenuItem] is treated as a *cancel* by [PopupMenuButton] (its
  /// `onSelected` never fires), so the clear-grouping entry needs a non-null
  /// value; the empty string can never collide with a real (uuid) tag id.
  static const String _noGroupSentinel = '';

  late CompendiumRepositories _repos;

  /// Whether one-time setup has run. **A contract between two changes that
  /// arrived from opposite directions, and neither states it alone.**
  ///
  /// The subscription is opened exactly once per [State] — issue #768, so that
  /// a rebuild neither drops nor duplicates it. Issue #895 then gave
  /// this list a [GlobalKey] inside [CollectionShell] so this State *survives* being reparented
  /// across the 900 px split breakpoint (`collection_shell.dart`), and the
  /// app shell's body key moves the whole page across the 720 px rail
  /// breakpoint (`app_shell.dart`); together they preserve the sort, search
  /// text, filters and scroll position through a rotation.
  ///
  /// Together those mean: **a rotation must not re-open the subscription.** It
  /// does not today, because a reparented Element is moved rather than
  /// destroyed — `deactivate` then `activate`, never `dispose` — so this flag
  /// stays true and the only cancel paths ([dispose] and `_replaceSubscription`,
  /// which immediately re-opens) are unreachable from a breakpoint crossing.
  ///
  /// What would falsify it: moving the subscription to `initState` and dropping
  /// the flag (correct before #895, a leak after it), or overriding
  /// `deactivate` to cancel — which would leave this flag true with no stream,
  /// i.e. a list that silently stops updating after the first rotation. The
  /// same contract is recorded on `programs_list_screen.dart`'s `_started`.
  bool _started = false;

  /// The live Collection snapshot (issue #768).
  ///
  /// Supersedes both the imperative `_boot()` reload and the narrower
  /// per-dance-tallies subscription this screen carried before: everything
  /// [CollectionData] is built from is now watched, so a dance, tag,
  /// choreographer, custom-field or program-side write reaches this list
  /// without any mutation site remembering to broadcast.
  ///
  /// This screen subscribes to no refresh scope: either would re-run the load
  /// on top of the stream's own emit, costing two reloads per write (issue
  /// #340). The database stream is the only refresh path left.
  StreamSubscription<CollectionData>? _dataSub;

  /// The caller filter [_dataSub] was opened with. A change to the "track all
  /// callers" setting (issue #583) changes the query, so it reopens the stream;
  /// anything else must not, or an ordinary rebuild would re-subscribe.
  String? _dataCallerFilter;
  bool _dataSubscribed = false;

  /// The app-level tag-filter coordinator (issue #414). When a tag chip is
  /// tapped (here, on a dance detail, or on a list row), this list adds the
  /// tag to its Tags facet. Tracked so the listener is swapped correctly.
  CollectionFilterController? _filterController;

  /// The seq of the last tag-filter request applied, so a repeat request (even
  /// for the same tag) re-applies exactly once.
  int _lastFilterSeq = 0;

  CollectionData? _data;
  Object? _loadError;

  List<DanceListEntry> _results = const [];
  bool _searching = false;
  Object? _searchError;
  int _searchSeq = 0;

  /// Online search state. Active only while [_onlineEnabled]. Two services are
  /// held so the source selector can switch between them without re-injection;
  /// [_online] resolves the currently selected one.
  late CallersBoxOnline _callersBox;
  late ContraDbOnline _contraDb;
  OnlineSource _onlineSource = OnlineSource.callersBox;
  bool _onlineEnabled = false;
  List<OnlineSearchResultRow> _onlineResults = const [];

  // Paging through a source that pages (ContraDB). `_onlineQuery` is the
  // query behind `_onlineResults`; `_onlinePagesLoaded` how many pages of it
  // are in; `_onlinePagingSeq` the `_onlineSeq` they belong to, so a page for a
  // search that has since been replaced is dropped.
  OnlineSearchQuery? _onlineQuery;
  int _onlinePagesLoaded = 1;
  int _onlinePagingSeq = -1;
  bool _onlineHasMore = false;
  bool _onlineLoadingMore = false;
  bool _onlineMoreFailed = false;
  bool _onlineSearching = false;
  String? _onlineError;
  int _onlineSeq = 0;

  /// The online *search* service for the currently selected [_onlineSource].
  /// Importing a previewed result resolves its service with [_serviceFor].
  OnlineSearchService get _online => _serviceFor(_onlineSource);

  /// Resolves the online service for a given [source], so a tapped result / its
  /// preview is loaded and imported through the source it came from.
  OnlineSearchService _serviceFor(OnlineSource source) =>
      source == OnlineSource.contraDb ? _contraDb : _callersBox;

  /// Guards the narrow-mode direct-import commit so a rapid double-tap of the
  /// preview Import button cannot commit the same plan twice.
  bool _importing = false;

  /// Online search runs on a longer debounce than local FTS so a live query
  /// isn't fired against The Caller's Box on every keystroke.
  static const Duration _onlineDebounce = Duration(milliseconds: 500);

  /// Batch multi-select (Collection batch-tag, `docs/design/ux.md` §1).
  bool _selectionMode = false;
  final CollectionSelection _selection = CollectionSelection();

  Timer? _debounceTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Registers a dependency on whether this list's page is on top, so a
    // notice saved under another page is announced on coming back to it
    // ([_announceSavedLeftOutIfSettled]).
    if (ModalRoute.of(context)?.isCurrent ?? true) {
      _announceSavedLeftOutIfSettled();
    }
    // Read the active dialect from the scope (registers rebuild dependency so
    // didChangeDependencies fires again when the dialect changes).
    // The collection mixes forms; a query is read in contra's dialect (the
    // enrichment below adds every form's words), until search by form
    // arrives (ADR-006 plan, W7).
    final newDialect = ActiveDialectScope.of(context).forForm(DanceForm.contra);
    final dialectChanged = _started && newDialect != _dialect;
    _dialect = newDialect;

    // Build the always-on enrichment from the union of every saved dialect
    // (presets + custom) of every dance form. Registers a rebuild dependency on the library so a
    // dialect add/edit/delete re-runs the search live.
    final library = DialectLibraryScope.maybeOf(context);
    final newDialects = library?.all ?? const <Dialect>[];
    final dialectsChanged = !listEquals(newDialects, _enrichmentDialects);
    if (dialectsChanged) {
      _enrichmentDialects = newDialects;
      _enrichment = SearchEnrichment.fromDialects(newDialects);
    }
    final enrichmentChanged = _started && dialectsChanged;

    // Read the sort-ignore-articles setting (registers a rebuild dependency so
    // this fires again when the user toggles it).
    final newIgnoreArticles = SortIgnoreArticlesScope.of(context);
    final ignoreArticlesChanged =
        _started && newIgnoreArticles != _sortIgnoreArticles;
    _sortIgnoreArticles = newIgnoreArticles;

    // Read the "track calling history for all callers" setting (issue #583;
    // registers a rebuild dependency). A change alters the per-dance call
    // counts/last-called data themselves, so it needs a full [_boot] reload
    // rather than a re-filter of the already-loaded collection.
    final newTrackAllCallers = TrackHistoryForAllCallersScope.of(context);
    final trackAllCallersChanged =
        _started && newTrackAllCallers != _trackHistoryForAllCallers;
    _trackHistoryForAllCallers = newTrackAllCallers;
    final newDefaultCaller = DefaultProgramCallerScope.maybeOf(context);
    final defaultCallerChanged =
        _started && newDefaultCaller != _defaultProgramCaller;
    _defaultProgramCaller = newDefaultCaller;
    final newRequirePerformed = RequirePerformedForHistoryScope.of(context);
    final requirePerformedChanged =
        _started && newRequirePerformed != _requirePerformedForHistory;
    _requirePerformedForHistory = newRequirePerformed;
    final newRequireEventDate = RequireEventDateForHistoryScope.of(context);
    final requireEventDateChanged =
        _started && newRequireEventDate != _requireEventDateForHistory;
    _requireEventDateForHistory = newRequireEventDate;
    final newTracking = callingHistoryTrackingOf(context);
    final trackingChanged = _started && newTracking != _tracking;
    _tracking = newTracking;

    // A section hidden while it holds a selection would keep narrowing the list
    // with no control to clear it, so hiding it clears it (issue #1419). Only
    // *newly* hidden sections are cleared: one that is still visible because a
    // tag chip selected it while hidden must not be wiped by an unrelated
    // change to the hidden set.
    final newHiddenFacets = CollectionFacetsScope.of(context);
    final facetsCleared =
        _started &&
        _facets.clearFacets(newHiddenFacets.difference(_hiddenFacets));
    _hiddenFacets = newHiddenFacets;

    if (!_started) {
      _started = true;
      _repos = RepositoriesScope.of(context);
      _callersBox = widget.callersBoxOnline ?? CallersBoxOnline();
      _contraDb = widget.contraDbOnline ?? ContraDbOnline();
      _boot();
    } else if (trackAllCallersChanged) {
      _boot();
    } else {
      if (defaultCallerChanged && !_trackHistoryForAllCallers) {
        _callerRefreshTimer?.cancel();
        _callerRefreshTimer = Timer(_callerRefreshDelay, _boot);
      }
      if ((requirePerformedChanged ||
              requireEventDateChanged ||
              trackingChanged) &&
          !_onlineEnabled &&
          _data != null) {
        _runSearch();
      } else if (dialectChanged ||
          ignoreArticlesChanged ||
          enrichmentChanged ||
          facetsCleared) {
        _runSearch();
      }
    }

    // Subscribe to the app-level tag-filter coordinator (issue #414). A tag tap
    // anywhere publishes a request; this list reacts by adding the tag to its
    // filter. Registers a rebuild dependency; the controller is stable across
    // the app's lifetime, so this attaches once.
    final filter = CollectionFilterScope.maybeOf(context);
    if (!identical(filter, _filterController)) {
      _filterController?.removeListener(_onTagFilterRequested);
      _filterController = filter;
      _lastFilterSeq = 0;
      _filterController?.addListener(_onTagFilterRequested);
      // Apply any request that arrived before we subscribed (e.g. the very
      // first frame), so a tag tap on the initial screen isn't missed.
      _onTagFilterRequested();
    }
  }

  @override
  void didUpdateWidget(DanceListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      unawaited(_refreshLoadedSearch());
    }
    if (!identical(widget.callersBoxOnline, oldWidget.callersBoxOnline)) {
      // Sync when the injected service changes, including when it is removed
      // (non-null -> null) so we revert to the default network-backed instance
      // rather than keeping the stale one.
      _callersBox = widget.callersBoxOnline ?? CallersBoxOnline();
    }
    if (!identical(widget.contraDbOnline, oldWidget.contraDbOnline)) {
      _contraDb = widget.contraDbOnline ?? ContraDbOnline();
    }
    // Another dance chosen: the one the notice names is no longer the one in
    // hand.
    if (widget.selectedDanceId != oldWidget.selectedDanceId &&
        widget.selectedDanceId != _savedLeftOutId) {
      _savedLeftOutId = null;
    }
    if (widget.selectedDanceId != oldWidget.selectedDanceId &&
        widget.selectedDanceId != _savedFollowUpId) {
      _dropPendingNotice();
    }
  }

  /// Reacts to an app-level tag request (issue #414) by adding the tag to the current search ([_applyExternalTagFilter]).
  /// Handled once per request.
  void _onTagFilterRequested() {
    final request = _filterController?.pending;
    if (request == null || request.seq == _lastFilterSeq) return;
    _lastFilterSeq = request.seq;
    if (!mounted) return;
    _applyExternalTagFilter(request.tagId);
  }

  /// Adds [tagId] to the Tags facet and re-runs the search (FIND-14). The text
  /// query, every other facet, By phrase and Advanced are kept; a second tag
  /// defaults the facet to "all tags", and a later one keeps the user's choice
  /// ([FacetSelections.setTag]). Online mode is left, because tags filter only
  /// the local library.
  void _applyExternalTagFilter(String tagId) {
    _debounceTimer?.cancel();
    final wasOnline = _onlineEnabled;
    setState(() {
      _followedTagId = tagId;
      _ftsScope = _localFtsScope;
      _onlineEnabled = false;
      _syncAdvancedTagRows();
      // Invalidate any in-flight online search so a late response can't
      // repopulate _onlineResults/_onlineError after we've left online mode.
      _onlineSeq++;
      _onlineResults = const [];
      _onlineError = null;
      _onlineSearching = false;
      _facets.setTag(tagId, selected: true);
    });
    _runSearch();
    if (wasOnline) widget.onOnlineSearchOff?.call();
  }

  @override
  void dispose() {
    _rowExpansion.dispose();
    unawaited(_dataSub?.cancel());
    _filterController?.removeListener(_onTagFilterRequested);
    _debounceTimer?.cancel();
    _callerRefreshTimer?.cancel();
    _ftsController.dispose();
    _ftsFocusNode.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    _callerRefreshTimer?.cancel();
    try {
      final callerFilter = await resolveCallingHistoryCallerFilter(
        _repos.settings,
        trackAllCallers: _trackHistoryForAllCallers,
        defaultCaller: _defaultProgramCaller,
      );
      if (!mounted) return;
      _watchCollectionData(callerFilter);
    } catch (error, stackTrace) {
      logCaughtError(error, stackTrace, source: 'dance_list_screen._boot');
      if (mounted) setState(() => _loadError = error);
    }
  }

  /// Opens (or reopens) the live Collection subscription for [callerFilter].
  ///
  /// A no-op when one is already open for the same filter, so an ordinary
  /// rebuild does not tear down and re-establish the stream — that would cost a
  /// full reload per rebuild.
  void _watchCollectionData(String? callerFilter) {
    if (_dataSubscribed && callerFilter == _dataCallerFilter) return;
    _dataSubscribed = true;
    _dataCallerFilter = callerFilter;
    unawaited(_dataSub?.cancel());
    _dataSub = CollectionData.watch(_repos, callerFilter: callerFilter).listen(
      _onCollectionData,
      onError: (Object error, StackTrace stackTrace) {
        logCaughtError(
          error,
          stackTrace,
          source: 'dance_list_screen._watchCollectionData',
        );
        if (mounted) setState(() => _loadError = error);
      },
      onDone: () {
        // The source can end without ever emitting — the database closed while
        // this screen was opening. Nothing else moves the screen off its
        // loading state: [_buildBody] renders the skeleton whenever `_data` and
        // `_loadError` are both null, so without this the list spins forever
        // with no throw, no log and no error surface.
        //
        // This screen has no first-value Completer, unlike the two program
        // panes, so there is no future to complete with an error — the guard
        // has to be on the loading STATE rather than on a future. That is
        // precisely why an audit that searched for `Completer` did not find
        // this site: the hazard is "a loading state with no terminal
        // transition when the stream ends", and the Completer is only one way
        // to express it.
        if (mounted && _data == null && _loadError == null) {
          setState(
            () => _loadError = StateError(
              'collection stream closed before its first value',
            ),
          );
        }
      },
    );
  }

  /// Applies a snapshot from [_dataSub].
  ///
  /// The search is re-run only when the incoming snapshot could actually change
  /// its result set or its order. A program-side write — marking a slot
  /// performed, say — changes only the per-dance tallies, and re-running the
  /// FTS query for a badge is the thrash issue #340 records; the rows are
  /// re-derived in memory from the dances already loaded instead. The one
  /// exception is the last-called sort, whose ORDER BY is derived from the same
  /// program rows as those tallies (it runs its own query over them in
  /// `DanceRepository.search`), so a program-side write can reorder it.
  ///
  /// ## What this skip list must be complete with respect to (issue #768)
  ///
  /// Write the **completeness claim**, not just the exceptions — because the
  /// claim is what a later change invalidates, and the code that depends on it
  /// will not look any different afterwards.
  ///
  /// On `main` this optimisation lived on the per-dance-tallies subscription,
  /// where the exception list was *provably* complete: that channel could
  /// deliver only `callCounts` and `lastCalled`, and the one sort those feed
  /// was the one exception listed. Converting to [CollectionData.watch] merged
  /// six channels into one — dances, choreographers, tags, field defs, sources
  /// and tallies — and the optimisation was carried across **with its exception
  /// list intact**. The implementation travelled; the proof did not. A snapshot
  /// can now differ in ways that never previously arrived alone, and the author
  /// rename below is the case that found it.
  ///
  /// So: this list is complete with respect to the **seven tables**
  /// `watchCollectionSources` reads. Widen that set and every exception here
  /// must be re-derived, not merely reviewed.
  ///
  /// ## Why a half-refreshed view is worse than a stale one
  ///
  /// The failure mode to weigh is not "the list goes stale". A stale list looks
  /// *unchanged*, so nothing invites the user to trust it. Getting this wrong
  /// produces a list that **visibly updates while being wrongly ordered** — and
  /// the freshly-correct labels are precisely what make the wrong order
  /// credible. Partial freshness beats uniform staleness at doing damage.
  ///
  /// Hence the test to apply when converting the next screen: when a snapshot
  /// updates one thing derived from a source, does it update **everything**
  /// derived from that same source?
  void _onCollectionData(CollectionData data) {
    final previous = _data;
    // Every path that changes the offered tags also changes a dance today, so
    // `tagsDropped` is a safeguard: dropping a tag must never skip the search.
    // A tag a panel state brought is kept, not dropped (see retainTags).
    final tagsDropped = _facets.retainTags([for (final t in data.tags) t.id]);
    final searchAffected =
        previous == null ||
        tagsDropped ||
        !mapEquals(previous.dancesById, data.dancesById) ||
        !listEquals(previous.customFieldDefs, data.customFieldDefs) ||
        (_facets.callStatuses.isNotEmpty &&
            (!mapEquals(previous.callCounts, data.callCounts) ||
                previous.callerFilter != data.callerFilter)) ||
        // A venue or window decides by each program's venue and date, which
        // the tallies above do not carry: a program moved to another venue
        // changes the result and no count.
        (_facets.scopesApply && _facets.hasHistoryScope) ||
        // Both author sorting and author-scoped FTS depend on the display-name
        // map rather than the ids stored on each dance. A rename therefore
        // changes either the order or the result set while every dance row is
        // byte-identical.
        ((!_onlineEnabled &&
                    (_ftsScope == FullTextScope.omni ||
                        _ftsScope == FullTextScope.author)) ||
                _sort == CollectionSort.author) &&
            !mapEquals(previous.choreographerNames, data.choreographerNames);
    setState(() {
      _data = data;
      _loadError = null;
      // A selected dance that no longer exists (deleted here or synced away) is
      // gone, not hidden: drop it so the count only names real dances (N4-1).
      _selection.reconcile(data.dancesById.keys.toSet());
      if (!searchAffected) {
        _results = [for (final e in _results) data.entryFor(e.dance)];
      }
    });
    if (searchAffected || _sort == CollectionSort.lastCalled) {
      unawaited(_afterFirstData());
    }
  }

  /// Seeds the default sort once, then runs the search.
  Future<void> _afterFirstData() async {
    await _seedDefaultSort();
    if (mounted) await _runSearch();
  }

  /// Seeds `_sort` and `_sortDir` from the saved default Collection sort order
  /// (ROADMAP G.6a; extended to a "Last used" mode by issue #895 / ROADMAP
  /// G.6c), at most once and only if the user hasn't already chosen a sort this
  /// session. The direction comes from the last-used keys under "Last used",
  /// otherwise from the default's own direction key (issue #1841), falling back
  /// to the sort's natural direction. A `null`/invalid stored sort leaves the
  /// historical default (`title`, ascending) in place. Called before the first search so
  /// the list opens in the default sort; a no-op on subsequent [_boot]s (e.g.
  /// a refresh).
  Future<void> _seedDefaultSort() async {
    if (_defaultSortSeeded || _sortUserSet) return;
    _defaultSortSeeded = true;
    // A settings read failure must not fail the whole Collection load: the
    // reader returns null and the historical default (title, ascending) stays.
    final opening = await readCollectionOpeningSort(_repos.settings);
    if (opening == null || !mounted || _sortUserSet) return;
    final (:sort, :direction) = opening;

    // Compare the (sort, direction) PAIR, not just the sort key: a key-only
    // comparison skips this `setState` whenever the resolved sort equals the
    // initial `_sort` (title) even when the direction differs — silently
    // dropping a stored non-default direction under "Last used". Traced
    // against issue #895 as `dance_list_screen.dart:589`'s original
    // `sort != _sort` guard, harmless before this change because direction was
    // always *derived* from the key, never read independently.
    if (sort != _sort || direction != _sortDir) {
      setState(() {
        _sort = sort;
        _sortDir = direction;
      });
    }
  }

  /// Persists the Collection list's own last-used sort + direction (issue
  /// #895), read back by [_seedDefaultSort] when the configured default is
  /// "Last used". Fire-and-forget: neither write is on the UI's critical path,
  /// mirroring how every other in-place Settings write in this screen behaves.
  ///
  /// Skips [CollectionSort.relevance]: it is only meaningful for an active
  /// bare-FTS query, never a durable choice, so persisting it would silently
  /// erase whatever concrete sort the user had actually been using before the
  /// query became a bare full-text search.
  void _persistLastUsedSort() {
    if (_sort == CollectionSort.relevance) return;
    unawaited(_repos.settings.set(kLastUsedCollectionSortKey, _sort.name));
    unawaited(
      _repos.settings.set(kLastUsedCollectionSortDirectionKey, _sortDir.name),
    );
  }

  void _retryLoad() {
    setState(() {
      _data = null;
      _loadError = null;
    });
    // Force a fresh subscription: the previous one may have errored, and a
    // no-op reopen would leave the list on its failure state.
    _dataSubscribed = false;
    _boot();
  }

  /// Whether the current query is a bare full-text search (relevance sort is
  /// only meaningful then, per `docs/design/search.md` decision 6).
  bool get _isBareFullText => isBareFullText(
    ftsText: _ftsController.text,
    facets: _facets,
    scope: _ftsScope,
    byPhrase: _byPhrase,
    advancedRoot: _advancedRoot,
  );

  List<CollectionSort> get _availableSorts =>
      availableCollectionSorts(bareFullText: _isBareFullText);

  /// The caller's calendar day now, from [DanceListScreen.clock]: the one
  /// "today" a window is counted back from, here and when a search is saved.
  DateTime _today() => widget.clock.today();

  Future<void> _runSearch() async {
    final data = _data;
    if (data == null) return;

    // Relevance is only valid for a bare full-text search; fall back if the
    // query stopped being one.
    if (_sort == CollectionSort.relevance && !_isBareFullText) {
      _sort = CollectionSort.title;
      _sortDir = CollectionSort.title.searchSort.defaultDirection;
    }

    final seq = ++_searchSeq;
    setState(() {
      _searching = true;
      _searchError = null;
    });

    try {
      final filter = buildCollectionFilter(
        ftsText: _ftsController.text,
        facets: _facets,
        defs: data.customFieldDefs,
        scope: _ftsScope,
        byPhrase: _byPhrase,
        advancedRoot: _advancedRoot,
        callerFilter: data.callerFilter,
        performedOnly: _requirePerformedForHistory,
        requireEventDate: _requireEventDateForHistory,
        tracking: _tracking,
        today: _today(),
      );
      final ids = await _repos.dances.search(
        filter,
        sort: _sort.searchSort,
        direction: _sortDir,
        dialect: _dialect,
        enrichment: _enrichment,
        ignoreLeadingArticles: _sortIgnoreArticles,
        // The Last-called sort reads the same history as the count and the
        // Called filter above (FIND-2).
        callerFilter: data.callerFilter,
        performedOnly: _requirePerformedForHistory,
        requireEventDate: _requireEventDateForHistory,
        tracking: _tracking,
      );
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _results = [
          for (final id in ids)
            if (data.dancesById[id] case final dance?) data.entryFor(dance),
        ];
        _searchedData = data;
        _searching = false;
      });
      // A dance to reveal that this search knew of and left out is filtered
      // away: drop the request rather than scroll later to a stale target.
      _onSearchCompletedForReveal();
    } catch (error, stackTrace) {
      if (!mounted || seq != _searchSeq) return;
      logCaughtError(error, stackTrace, source: 'dance_list_screen._runSearch');
      setState(() {
        _searchError = error;
        // Clear stale results so the live count matches the error state rather
        // than announcing the previous (now incorrect) count.
        _results = const [];
        // No search completed, so nothing is known to be left out, nor
        // where a dance to reveal is: drop the request.
        _searchedData = null;
        _searching = false;
      });
      // Nor can a search say later whether the save it waited for is left
      // out: a notice then would be about a save long past.
      _cancelReveal();
      _dropPendingNotice();
    }
  }

  void _onFtsChanged(String _) {
    _debounceTimer?.cancel();
    if (_onlineEnabled) {
      _onlineSeq++;
      _debounceTimer = Timer(_onlineDebounce, _runOnlineSearch);
    } else {
      _searchSeq++;
      _debounceTimer = Timer(_debounce, _runSearch);
    }

    // Reflect relevance availability / clear-button immediately (before the
    // debounce fires).
    setState(() {});
  }

  void _onFtsScopeChanged(FullTextScope? scope) {
    if (scope == null || scope == _ftsScope) return;
    _debounceTimer?.cancel();
    if (_onlineEnabled) {
      _onlineSeq++;
    } else {
      _searchSeq++;
    }
    setState(() {
      _ftsScope = scope;
      if (!_onlineEnabled) {
        _localFtsScope = scope;
      }
    });
    unawaited(_onlineEnabled ? _runOnlineSearch() : _runSearch());
  }

  /// Fires the current search immediately (on keyboard "search" / enter). In
  /// online mode this skips the debounce so submitting runs the query now.
  void _onFtsSubmitted(String _) {
    _debounceTimer?.cancel();
    if (_onlineEnabled) {
      _runOnlineSearch();
    } else {
      _runSearch();
    }
  }

  void _onFacetsChanged() {
    setState(() {
      // A followed tag removed, by its chip or in Filters, is forgotten: if
      // the user picks it again, they picked it by hand.
      if (_followedTagId case final id? when !_facets.tagIds.contains(id)) {
        _followedTagId = null;
      }
    });
    _runSearch();
  }

  void _onAdvancedChanged() {
    setState(() {});
    if (_onlineEnabled) {
      // Online, the Advanced query narrows an online source that accepts it
      // (ContraDB); for one that does not, the panel is greyed out, so this
      // is only reached for a source whose search it affects.
      _debounceTimer?.cancel();
      _onlineSeq++;
      _debounceTimer = Timer(_onlineDebounce, _runOnlineSearch);
    } else {
      _runSearch();
    }
  }

  void _onByPhraseChanged() {
    setState(() {});
    if (_onlineEnabled) {
      _debounceTimer?.cancel();
      _onlineSeq++;
      _debounceTimer = Timer(_onlineDebounce, _runOnlineSearch);
    } else {
      _runSearch();
    }
  }

  /// Tag rows taken out of the Advanced query while ContraDB (which has no
  /// tags) is searched, so they can come back when it is not.
  final _removedTags = RemovedTagRows();

  /// Keeps the Advanced query's tag rows in line with the source searched: out
  /// while it cannot carry a tag (ContraDB has none; one left in would make the
  /// search fail), back in their place otherwise. Call inside `setState`,
  /// after `_onlineEnabled` or `_onlineSource` changes.
  void _syncAdvancedTagRows() {
    if (_onlineEnabled && _onlineSource.hidesAdvancedTags) {
      _removedTags.take(_advancedRoot);
    } else {
      _removedTags.restoreInto(_advancedRoot);
    }
  }

  /// Toggles online search mode. Turning it on runs an immediate search if a
  /// query is present; turning it off clears the online results and restores the
  /// local list.
  void _onOnlineToggled(bool value) {
    _debounceTimer?.cancel();
    _searchSeq++;
    _onlineSeq++;
    setState(() {
      _onlineEnabled = value;
      _syncAdvancedTagRows();
      _onlineError = null;
      if (value) {
        // A local save still waiting on a search is not settled by online
        // results, nor later by a local search long after it.
        _dropPendingNotice();
        // Selection is a local-collection feature: do not leave a local
        // selection behind online results (N4-1).
        _selectionMode = false;
        _selection.clear();
        _localFtsScope = _ftsScope;
        _ftsScope = onlineFullTextScope(_ftsScope);
      } else {
        _ftsScope = _localFtsScope;
      }
      if (!value) {
        _onlineResults = const [];
        _onlineSearching = false;
      }
    });
    if (value) {
      if (_hasOnlineCriteria) {
        _runOnlineSearch();
      }
    } else {
      _runSearch();
      widget.onOnlineSearchOff?.call();
    }
  }

  /// Switches the active online source (e.g. via the source selector). Clears
  /// the current source's results/error and re-runs the search against the new
  /// source when a query is present.
  void _onOnlineSourceChanged(OnlineSource source) {
    if (source == _onlineSource) return;
    _debounceTimer?.cancel();
    _onlineSeq++;
    setState(() {
      _onlineSource = source;
      _syncAdvancedTagRows();
      _onlineResults = const [];
      _onlineError = null;
      _onlineSearching = false;
    });
    if (_hasOnlineCriteria) {
      _runOnlineSearch();
    }
  }

  /// Resolves the current by-phrase selections into a TCB phrase query, or
  /// `null` when there's nothing to send (no data loaded yet, or no figures
  /// selected). Reused by the online search runner and the toggle.
  CallersBoxPhraseQuery? _onlinePhrases() {
    final data = _data;
    if (data == null || _byPhrase.isEmpty) return null;
    final phrases = CallersBoxPhraseQuery.fromSelections(
      _byPhrase,
      data.taxonomy,
    );
    return phrases.isEmpty ? null : phrases;
  }

  /// By-phrase criteria that actually apply to the active online source: `null`
  /// for sources without by-phrase support
  /// ([OnlineSource.supportsByPhrase] == false, e.g.
  /// ContraDB), so any residual by-phrase selection can't leak into a ContraDB
  /// query or keep an empty search "active".
  CallersBoxPhraseQuery? _effectivePhrases() =>
      _onlineSource.supportsByPhrase ? _onlinePhrases() : null;

  /// The Advanced builder's filter as it applies to the active online source:
  /// `null` for sources without Advanced support
  /// ([OnlineSource.supportsAdvanced], i.e. The Caller's Box), so a residual
  /// local Advanced query can't leak into its search or keep an empty search
  /// "active". Mirrors [_effectivePhrases].
  DanceFilter? _effectiveAdvanced() =>
      _onlineSource.supportsAdvanced ? _advancedRoot.toFilter() : null;

  /// Whether the online search has anything to search for: query text, by-phrase
  /// figures, or an Advanced query the active source accepts.
  bool get _hasOnlineCriteria =>
      _ftsController.text.trim().isNotEmpty ||
      _effectivePhrases() != null ||
      _effectiveAdvanced() != null;

  /// Fetches the next page of the current online search and appends it. Called
  /// by the list's last item once the end is near; one request at a time, and
  /// a page for a search that has since been replaced is dropped.
  Future<void> _loadMoreOnline() async {
    final base = _onlineQuery;
    if (base == null ||
        !_onlineHasMore ||
        _onlineLoadingMore ||
        _onlineMoreFailed ||
        _onlinePagingSeq != _onlineSeq) {
      return;
    }
    final seq = _onlineSeq;
    setState(() => _onlineLoadingMore = true);
    try {
      final page = await _online.search(
        base.withOffset(_onlinePagesLoaded * contraDbSearchCount),
      );
      if (!mounted || seq != _onlineSeq) return;
      final merged = appendOnlinePage(_onlineResults, page);
      setState(() {
        final grew = merged.length > _onlineResults.length;
        _onlineResults = merged;
        _onlinePagesLoaded++;
        _onlineHasMore = grew && onlineHasMore(merged, page);
        _onlineLoadingMore = false;
      });
    } on Object catch (error, stackTrace) {
      if (!mounted || seq != _onlineSeq) return;
      if (error is UrlFetchException) {
        logCaughtError(
          error,
          stackTrace,
          source: 'dance_list_screen._loadMoreOnline',
        );
      } else {
        logCaughtErrorTypeOnly(
          error,
          stackTrace,
          source: 'dance_list_screen._loadMoreOnline',
        );
      }
      setState(() {
        _onlineLoadingMore = false;
        _onlineMoreFailed = true;
      });
    }
  }

  /// Runs a live search against the active online source for the current query
  /// text and/or by-phrase figures. Guarded by a sequence number so a slow
  /// response can't overwrite a newer query.
  Future<void> _runOnlineSearch() async {
    final query = OnlineSearchQuery.forScope(
      _ftsController.text,
      _ftsScope,
      phrases: _effectivePhrases(),
      advanced: _effectiveAdvanced(),
    );
    if (query.isEmpty) {
      setState(() {
        _onlineResults = const [];
        _onlineError = null;
        _onlineSearching = false;
      });
      return;
    }
    final seq = ++_onlineSeq;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _onlineSearching = true;
      _onlineError = null;
    });
    try {
      final results = await _online.search(query);
      if (!mounted || seq != _onlineSeq) return;
      setState(() {
        _onlineResults = results;
        _onlineSearching = false;
        _onlineQuery = query;
        _onlinePagesLoaded = 1;
        _onlinePagingSeq = seq;
        _onlineHasMore = onlineHasMore(results, results);
        _onlineLoadingMore = false;
        _onlineMoreFailed = false;
      });
    } on UrlFetchException catch (error, stackTrace) {
      if (!mounted || seq != _onlineSeq) return;
      logCaughtError(
        error,
        stackTrace,
        source: 'dance_list_screen._runOnlineSearch',
      );
      setState(() {
        _onlineError = importErrorMessage(l10n, error);
        _onlineResults = const [];
        _onlineSearching = false;
      });
    } catch (error, stackTrace) {
      if (!mounted || seq != _onlineSeq) return;
      // Unlike the typed branch above, an arbitrary caught error here is not
      // known to be log-safe (it may originate from an online transport's raw
      // response), so only its shape is recorded (issue #963), mirroring the
      // same CWE-209-motivated caution as `contradb_program_import_screen`'s
      // fetch catch.
      logCaughtErrorTypeOnly(
        error,
        stackTrace,
        source: 'dance_list_screen._runOnlineSearch',
      );
      setState(() {
        _onlineError = l10n.onlineSearchFailed(_onlineSource.label);
        _onlineResults = const [];
        _onlineSearching = false;
      });
    }
  }

  /// Handles a tap on an online result. In split-pane mode the shell owns the
  /// preview pane ([onSelectOnlineDance]); in narrow mode the list fetches the
  /// dance and pushes a preview route itself.
  void _onOnlineResultTap(OnlineSearchResultRow result) {
    final onSelect = widget.onSelectOnlineDance;
    if (onSelect != null) {
      onSelect(result);
    } else {
      _pushOnlinePreview(result);
    }
  }

  /// Preview fetches that have not finished, by source and dance id.
  ///
  /// A fetch cannot be aborted, so Cancel only stops waiting for it; it keeps
  /// running until it answers or times out. Tapping the same result again in
  /// that window joins the running fetch instead of starting a second one.
  final Map<String, Future<OnlinePreview>> _previewFetches = {};

  Future<OnlinePreview> _previewFetchFor(OnlineSearchResultRow result) {
    final key = '${result.source.name}/${result.id}';
    return _previewFetches[key] ??= _online
        .loadPreview(_repos, result)
        // A block body: `remove` returns this very future, which
        // `whenComplete` would then wait on forever.
        .whenComplete(() {
          _previewFetches.remove(key);
        });
  }

  Future<void> _pushOnlinePreview(OnlineSearchResultRow result) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final l10n = AppLocalizations.of(context);
    final sourceLabel = _onlineSource.label;
    // A loader while the tapped dance's JSON is fetched + parsed. It can be
    // dismissed (Cancel, Back, or a tap outside), which abandons the fetch.
    final cancelled = Completer<void>();
    unawaited(
      showDialog<void>(
        context: context,
        builder: (dialogContext) => PopScope(
          // Fires the moment the loader is popped (Cancel, Back, barrier), not
          // after its exit animation, so the code below never pops it twice.
          onPopInvokedWithResult: (_, _) {
            if (!cancelled.isCompleted) cancelled.complete();
          },
          child: Center(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(
                      key: ValueKey('online-preview-loading'),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextButton(
                      key: const ValueKey('online-preview-cancel'),
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      child: Text(l10n.commonCancel),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        animationStyle: AppMotion.styleFor(context),
      ),
    );
    final fetch = _previewFetchFor(result);
    // `Future.any` leaves the fetch running after a cancel; it cannot be
    // aborted, so its eventual outcome is dropped (type-only log on failure).
    unawaited(
      fetch.then<void>(
        (_) {},
        onError: (Object error, StackTrace stackTrace) {
          if (!cancelled.isCompleted) return;
          logCaughtErrorTypeOnly(
            error,
            stackTrace,
            source: 'dance_list_screen._pushOnlinePreview.abandoned',
          );
        },
      ),
    );
    OnlinePreview preview;
    try {
      final raced = await Future.any<OnlinePreview?>([
        fetch,
        cancelled.future.then((_) => null),
      ]);
      if (raced == null || cancelled.isCompleted) return;
      preview = raced;
    } on UrlFetchException catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'dance_list_screen._pushOnlinePreview',
      );
      if (cancelled.isCompleted) return;
      if (mounted) navigator.pop();
      messenger.showSnackBar(
        SnackBar(content: Text(importErrorMessage(l10n, error))),
      );
      return;
    } catch (error, stackTrace) {
      // See `_runOnlineSearch` above: an arbitrary online-transport error is
      // not known log-safe, so only its shape is recorded.
      logCaughtErrorTypeOnly(
        error,
        stackTrace,
        source: 'dance_list_screen._pushOnlinePreview',
      );
      if (cancelled.isCompleted) return;
      if (mounted) navigator.pop();
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.onlineLoadError(sourceLabel))),
      );
      return;
    }

    if (!mounted) return;
    navigator.pop();
    // The preview route pops with the import result once the user taps Import
    // (see [_importOnline]); a plain back gesture pops with null.
    final imported = await navigator.push<OnlineImportResult>(
      MaterialPageRoute<OnlineImportResult>(
        builder: (_) => DanceDetailScreen.preview(
          data: preview.detail,
          onImport: () => _importOnline(preview),
        ),
      ),
    );
    if (!mounted || imported == null) return;
    // Land the user on the now-persisted dance (full collection actions) rather
    // than leaving them to hunt for it in the list. Guarded on a single-dance
    // import (always true for this online preview path) so it can never
    // auto-open for a multi-dance result; an unresolved re-import (no id) just
    // confirms with the snackbar.
    final danceId = imported.danceId;
    Route<void>? landed;
    if (imported.danceCount == 1 && danceId != null) {
      landed = MaterialPageRoute<void>(
        builder: (_) => DanceDetailScreen(
          danceId: danceId,
          onReimport: _beginReimportRoute,
          onSaved: revealDance,
        ),
      );
      navigator.push(landed);
    }
    showOnlineImportSnackBar(
      messenger,
      l10n: l10n,
      result: imported,
      repos: _repos,
      accessibleNavigation: MediaQuery.accessibleNavigationOf(context),
      // Undo took the new dance away: leave its page rather than show "not
      // found" where it was. Only while that page is on top: under another
      // route (its editor, say) removing it would strand that route over a
      // dance that no longer exists, so it is left to show "not found".
      onDanceRemoved: () {
        final route = landed;
        if (route != null && route.isCurrent) navigator.removeRoute(route);
      },
    );
  }

  Future<void> _beginReimportRoute(DanceDetailData target) async {
    await DanceReimportCoordinator(
      repos: _repos,
      callersBox: _callersBox,
      contraDb: _contraDb,
    ).open(context, target);
  }

  /// Directly imports the previewed online dance into the local collection
  /// (dedup-aware). On success it pops the preview route, returning the outcome
  /// to [_pushOnlinePreview], which lands the user on the persisted dance. An
  /// [_importing] guard blocks a rapid double-tap before the commit resolves.
  ///
  /// The confirmation outcomes (#797 variation, #811 cross-source duplicate,
  /// #1907 possible match under another title) are resolved by
  /// [resolveAndImportOnline]; a `null` result means the user
  /// cancelled or this screen went away, and nothing more happens here.
  Future<void> _importOnline(OnlinePreview preview) async {
    if (_importing) return;
    _importing = true;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final l10n = AppLocalizations.of(context);
    final service = _serviceFor(preview.result.source);
    try {
      final result = await resolveAndImportOnline(
        context,
        service: service,
        repos: _repos,
        preview: preview,
        l10n: l10n,
      );
      if (result == null) return; // cancelled, or the screen went away
      if (!mounted) return;
      if (result.kind == OnlineImportKind.created) {
        _boot();
      }
      // Hand the result back to the preview route's awaiter, which navigates to
      // the imported dance and shows the confirmation snackbar.
      if (navigator.canPop()) {
        navigator.pop(result);
      } else {
        showOnlineImportSnackBar(
          messenger,
          l10n: l10n,
          result: result,
          repos: _repos,
          accessibleNavigation: MediaQuery.accessibleNavigationOf(context),
        );
      }
    } on UrlFetchException catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'dance_list_screen._importOnline',
      );
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(importErrorMessage(l10n, error))),
      );
    } catch (error, stackTrace) {
      // See `_runOnlineSearch` above: an arbitrary online-transport/import
      // error is not known log-safe, so only its shape is recorded.
      logCaughtErrorTypeOnly(
        error,
        stackTrace,
        source: 'dance_list_screen._importOnline',
      );
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l10n.onlineImportError)));
    } finally {
      _importing = false;
    }
  }

  /// Modelled on [_clearAll], but replaces **every** part of the search,
  /// including what Clear all leaves alone: **Search in**, the sort and its
  /// direction, and the tag rows a ContraDB search took out.
  ///
  /// The sort is set directly, never through [_selectSort], which would write
  /// it over the user's last-used Collection sort; and a Best match the
  /// state's own query no longer allows falls back to Title
  /// ([CollectionPanelState.effectiveSort]). While online search is on, it is
  /// turned off first, which returns ContraDB's taken tag rows to the old
  /// tree, before those are forgotten and the tree replaced: see the
  /// picker's `_applyPanelState`, which does the same.
  @override
  void applyPanelState(CollectionPanelState state) {
    _debounceTimer?.cancel();
    _searchSeq++;
    _onlineSeq++;
    final wasOnline = _onlineEnabled;
    setState(() {
      if (_onlineEnabled) {
        _onlineEnabled = false;
        _syncAdvancedTagRows();
        _onlineResults = const [];
        _onlineError = null;
        _onlineSearching = false;
      }
      _removedTags.clear();
      _followedTagId = null;
      _ftsController.text = state.text;
      _ftsScope = state.scope;
      _localFtsScope = state.scope;
      // A tag the state names stays selected even if no dance carries it yet.
      state.facets.keepSelectedTags();
      _facets = state.facets;
      _byPhrase = state.byPhrase;
      _advancedRoot = state.advanced;
      _panelFromSavedSearch = state.fromSavedSearch;
      // Whatever was loaded is not on screen any more; the dropdown says
      // which saved search this is, once it has applied it.
      _loadedSearch = null;
      final (:sort, :direction) = state.effectiveSort;
      _sort = sort;
      _sortDir = direction;
      // A late default-sort seed must not replace the state's sort.
      _sortUserSet = true;
    });
    _runSearch();
    if (wasOnline) widget.onOnlineSearchOff?.call();
  }

  /// The search on screen, as a panel state for the ⋮ menu to save. The
  /// list's own objects, read and not kept.
  CollectionPanelState _currentPanelState() => CollectionPanelState(
    text: _ftsController.text,
    scope: _ftsScope,
    facets: _facets,
    byPhrase: _byPhrase,
    advanced: _advancedRoot,
    sort: _sort,
    sortDirection: _sortDir,
  );

  /// One context to resolve a saved search against: the live data, and the
  /// Calling history settings in force now.
  Future<SavedSearchContext> _readSavedSearchContext(
    SavedSearchTextCodec text,
  ) {
    final data = _data;
    return readSavedSearchContext(
      _repos,
      today: _today(),
      taxonomy: data?.taxonomy ?? shippedTaxonomies.anyForm,
      text: text,
      callerFilter: data?.callerFilter,
      performedOnly: _requirePerformedForHistory,
      requireEventDate: _requireEventDateForHistory,
      tracking: _tracking,
    );
  }

  /// The saved-search actions for this list: its clock, dialect and panel.
  SavedSearchActions _savedSearchActions() => SavedSearchActions(
    context,
    clock: widget.clock,
    dialect: _dialect,
    enrichment: _enrichment,
    current: _currentPanelState,
    apply: applyPanelState,
    readContext: _readSavedSearchContext,
  );

  /// The search field's dropdown chose [search]: show it and run it.
  Future<void> _loadSavedSearch(SavedSearch search) async {
    final load = await _savedSearchActions().load(search);
    if (load != null) _onSavedSearchLoaded(load);
  }

  /// ⋮ ▸ Save this search… (or Save as a new search…).
  Future<void> _saveSearch() async {
    final load = await _savedSearchActions().saveNew();
    if (load == null || !mounted) return;
    _savedSearchRevision++;
    _onSavedSearchLoaded(load);
  }

  /// ⋮ ▸ Update "…": writes the panel back into the loaded search.
  Future<void> _updateSavedSearch() async {
    final loaded = _loadedSearch;
    if (loaded == null) return;
    final load = await _savedSearchActions().update(
      loaded,
      onGone: _forgetDeletedSavedSearch,
    );
    if (load == null || !mounted) return;
    _savedSearchRevision++;
    _onSavedSearchLoaded(load);
  }

  /// ⋮ ▸ Rename "…": renames the loaded search as stored.
  Future<void> _renameSavedSearch() async {
    final loaded = _loadedSearch;
    if (loaded == null) return;
    final renamed = await _savedSearchActions().rename(
      loaded.search,
      onGone: _forgetDeletedSavedSearch,
    );
    if (renamed == null || !mounted) return;
    _savedSearchRevision++;
    _onSavedSearchLoaded(loaded.copyWith(search: renamed));
  }

  /// ⋮ ▸ Delete "…": deletes the loaded search, with Undo. The search on
  /// screen stays; it is just no longer a saved one. Undo makes it the loaded
  /// one again, if nothing else has been loaded and the panel still shows
  /// what it saved.
  Future<void> _deleteSavedSearch() async {
    final loaded = _loadedSearch;
    if (loaded == null) return;
    // A notice the user closed stays closed if Undo brings this back.
    final noticeClosed = _savedSearchNoticeClosed;
    final deleted = await _savedSearchActions().delete(
      loaded.search.id,
      loaded.search.name,
      onGone: _forgetDeletedSavedSearch,
      onUndone: () {
        if (!mounted) return;
        setState(() => _savedSearchRevision++);
        if (_loadedSearch == null && !_savedSearchActions().changed(loaded)) {
          _onSavedSearchLoaded(loaded);
          setState(() => _savedSearchNoticeClosed = noticeClosed);
        }
      },
    );
    if (!deleted || !mounted) return;
    _savedSearchRevision++;
    _onSavedSearchLoaded(null);
  }

  /// The loaded search was deleted elsewhere (Settings, or sync): the search
  /// on screen stays, but it is no longer a saved one.
  void _forgetDeletedSavedSearch() {
    if (!mounted) return;
    _savedSearchRevision++;
    _onSavedSearchLoaded(null);
  }

  /// Reads the loaded search again when the Collection is shown again
  /// ([DanceListScreen.isActive]; the app shell keeps every destination
  /// mounted): a rename in Settings, or one
  /// synced from another device, shows in the ⋮ menu, and one deleted there is
  /// forgotten. A search whose stored form changed meanwhile (a merge in
  /// Settings rewrote a tag, author or source it names, sync's reconciliation
  /// rewrote one of those or a level or custom field, or an Update synced
  /// from another device) is loaded again, unless the panel has been changed
  /// from it here or online search is on, so the panel and the list show what
  /// is stored, and a later Update does not write the old form back.
  /// Otherwise what the panel shows, and its baseline, are unchanged.
  Future<void> _refreshLoadedSearch() async {
    final loaded = _loadedSearch;
    if (loaded == null) return;
    try {
      final stored = await _repos.savedSearches.get(loaded.search.id);
      if (!mounted || !identical(_loadedSearch, loaded)) return;
      if (stored == null) {
        _forgetDeletedSavedSearch();
      } else if (!sameSavedSearchSpec(stored.spec, loaded.search.spec) &&
          !_onlineEnabled &&
          !_savedSearchActions().changed(loaded)) {
        // Asked again once the load has read what it needs: if the user has
        // changed the search, cleared it, loaded another or gone online
        // meanwhile, theirs stands.
        bool stillWanted() =>
            mounted &&
            identical(_loadedSearch, loaded) &&
            !_onlineEnabled &&
            !_savedSearchActions().changed(loaded);
        final load = await _savedSearchActions().load(
          stored,
          stillWanted: stillWanted,
        );
        if (load != null) _onSavedSearchLoaded(load);
      } else if (stored.name != loaded.search.name) {
        _onSavedSearchLoaded(loaded.copyWith(search: stored));
      }
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'dance_list_screen._refreshLoadedSearch',
      );
    }
  }

  void _onSavedSearchLoaded(SavedSearchLoad? load) {
    if (!mounted) return;
    setState(() {
      if (load?.search.id != _loadedSearch?.search.id ||
          !identical(load?.missing, _loadedSearch?.missing)) {
        _savedSearchNoticeClosed = false;
      }
      _loadedSearch = load;
    });
  }

  void _clearAll() {
    _debounceTimer?.cancel();
    _searchSeq++;
    _onlineSeq++;
    setState(() {
      _followedTagId = null;
      _ftsController.clear();
      _facets.clear();
      _byPhrase.clear();
      _advancedRoot.children.clear();
      _removedTags.clear();
      _advancedRoot.kind = GroupKind.all;
      _panelFromSavedSearch = false;
      _loadedSearch = null;
      _onlineResults = const [];
      _onlineError = null;
      _onlineSearching = false;
    });
    if (!_onlineEnabled) _runSearch();
  }

  bool get _hasActiveQuery =>
      _ftsController.text.trim().isNotEmpty ||
      !_facets.isEmpty ||
      !_byPhrase.isEmpty ||
      _advancedRoot.toFilter() != null;

  void _enterSelectionMode([String? initialId]) {
    setState(() {
      _selectionMode = true;
      if (initialId != null) _selection.add(initialId);
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selection.clear();
    });
  }

  void _toggleSelected(String danceId) {
    setState(() {
      _selection.toggle(danceId);
    });
  }

  Set<String> get _shownIds => {for (final e in _results) e.dance.id};

  /// Whether Select all can act: never on a list that a pending or failed
  /// search is about to replace or has emptied.
  bool get _canSelectAll =>
      !_onlineEnabled &&
      !_searching &&
      !(_debounceTimer?.isActive ?? false) &&
      _searchError == null &&
      _results.isNotEmpty;

  /// Selects every dance in the current results, or, when they are all selected
  /// already, deselects them. Selections the results do not show are kept either
  /// way (N4-1, N4-2).
  void _toggleSelectAll() {
    if (!_canSelectAll) return;
    final ids = [for (final e in _results) e.dance.id];
    setState(() {
      if (_selection.coversAll(ids)) {
        _selection.deselectAll(ids);
      } else {
        _selection.selectAll(ids);
      }
    });
  }

  /// Ctrl/Cmd-A: selects every dance in the current results, starting selection
  /// mode first when it is off. Unlike [_toggleSelectAll] it never deselects,
  /// so pressing it twice leaves everything selected, as in a file manager.
  void _selectAllFromKeyboard() {
    if (!_canSelectAll) return;
    final ids = [for (final e in _results) e.dance.id];
    setState(() {
      _selectionMode = true;
      _selection.selectAll(ids);
    });
  }

  void _deselectNotShown() {
    final shown = _shownIds;
    setState(() => _selection.deselectNotShown(shown));
  }

  /// Says that a batch write failed (the caller has logged it): selection mode
  /// stays open so the caller can simply try again. Shared by every batch
  /// handler, so none of them fails silently.
  void _reportBatchFailure() {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey('batch-apply-error-snackbar'),
          content: Text(AppLocalizations.of(context).collectionBatchApplyError),
        ),
      );
  }

  /// Applies a batch tag [mode] to the selected dances.
  Future<void> _batchTag(BatchTagMode mode) =>
      _applyTags(mode, _selection.snapshot());

  /// Applies a tag [mode] to [selectedIds]: the multi-select selection, or the
  /// single row whose ⋮ menu opened it (issue #1416). Opens the tag picker,
  /// then persists the new tag sets and staged tags in one transaction,
  /// announces the result to AT, and offers Undo.
  Future<void> _applyTags(BatchTagMode mode, Set<String> selectedIds) async {
    final data = _data;
    if (data == null || selectedIds.isEmpty) return;

    // Tags currently present on the selected dances (drives the Remove picker).
    final presentTagIds = <String>{
      for (final id in selectedIds)
        if (data.dancesById[id] case final dance?) ...dance.tagIds,
    };

    // Add lists tags used by live dances; Remove is narrowed by the dialog to
    // only the tags present on the selection. Inline creations remain staged
    // until the dialog is confirmed.
    final allTags = await _repos.tags.listReferencedByLiveDances();
    if (!mounted) return;
    final selection = await showBatchTagDialog(
      context,
      mode: mode,
      tags: allTags,
      presentTagIds: presentTagIds,
    );
    if (selection == null || selection.tagIds.isEmpty || !mounted) return;
    final chosen = selection.tagIds;

    // Capture prior tag sets so Undo can restore them.
    final priorTags = <String, List<String>>{};
    final newlyCreatedTagIds = <String>{};
    try {
      await _repos.transaction(() async {
        final pending = <({Dance dance, List<String> next})>[];
        // One batched read, not a `getById` per dance (N4-S4; see
        // _batchSetStatus). It is unordered, so walk the selection in order.
        final byId = {
          for (final dance in await _repos.dances.getByIds(selectedIds))
            dance.id: dance,
        };
        for (final id in selectedIds) {
          final dance = byId[id];
          if (dance == null) continue;
          final current = dance.tagIds;
          final List<String> next;
          if (mode == BatchTagMode.add) {
            next = [
              ...current,
              for (final tagId in chosen)
                if (!current.contains(tagId)) tagId,
            ];
          } else {
            next = [
              for (final tagId in current)
                if (!chosen.contains(tagId)) tagId,
            ];
          }
          if (next.length != current.length) {
            pending.add((dance: dance, next: next));
          }
        }
        if (pending.isEmpty) return;

        final tagIds = <String, String>{};
        for (final tag in selection.stagedTags) {
          final existed = await _repos.tags.idByName(
            tag.name,
            includeDeleted: true,
          );
          tagIds[tag.id] = await _repos.tags.upsertStaged(
            tag,
            localUserEdit: true,
          );
          if (existed == null) newlyCreatedTagIds.add(tagIds[tag.id]!);
        }
        for (final (:dance, :next) in pending) {
          priorTags[dance.id] = dance.tagIds.toList();
          final committedTagIds = <String>[];
          final seenTagIds = <String>{};
          for (final id in next) {
            final resolvedId = tagIds[id] ?? id;
            if (seenTagIds.add(resolvedId)) committedTagIds.add(resolvedId);
          }
          await _repos.dances.update(
            dance.copyWith(
              tagIds: committedTagIds,
              updatedAt: DateTime.now().toUtc(),
            ),
            localUserEdit: true,
          );
        }
      });
    } catch (error, stackTrace) {
      logCaughtError(error, stackTrace, source: 'dance_list_screen._applyTags');
      _reportBatchFailure();
      return;
    }

    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final count = priorTags.length;
    final message = count == 0
        ? l10n.collectionBatchNoChanges
        : mode == BatchTagMode.add
        ? l10n.collectionBatchTagged(count)
        : l10n.collectionBatchUntagged(count);
    SemanticsService.sendAnnouncement(
      View.of(context),
      message,
      Directionality.of(context),
    );

    // A row-menu tag is not in selection mode; leave any selection alone.
    if (_selectionMode) _exitSelectionMode();
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    if (count == 0) {
      messenger.showSnackBar(
        SnackBar(
          key: const ValueKey('batch-tag-snackbar'),
          content: Text(message),
        ),
      );
      return;
    }
    showUndoSnackBar(
      messenger,
      key: const ValueKey('batch-tag-snackbar'),
      message: message,
      undoLabel: l10n.commonUndo,
      undoFailedMessage: l10n.commonUndoFailed,
      accessibleNavigation: MediaQuery.accessibleNavigationOf(context),
      onUndo: () => _undoBatchTag(priorTags, newlyCreatedTagIds),
    );
  }

  /// Restores the captured [priorTags] for each affected dance (app-side undo;
  /// the repository has no batch-undo primitive). Tags created by this batch
  /// are tombstoned when Undo leaves them unreferenced; adopted rows are kept.
  Future<void> _undoBatchTag(
    Map<String, List<String>> priorTags,
    Set<String> newlyCreatedTagIds,
  ) async {
    await _repos.transaction(() async {
      for (final entry in priorTags.entries) {
        final dance = await _repos.dances.getById(entry.key);
        if (dance == null) continue;
        await _repos.dances.update(
          dance.copyWith(
            tagIds: entry.value,
            updatedAt: DateTime.now().toUtc(),
          ),
          localUserEdit: true,
        );
      }
      for (final id in newlyCreatedTagIds) {
        if (!await _repos.tags.isInUse(id)) {
          await _repos.tags.delete(id);
        }
      }
    });
  }

  /// Sets the difficulty level on the selected dances. Opens the level picker,
  /// persists the choice via the batched, single-transaction
  /// [DanceRepository.setLevelForMany], announces the result to AT, and offers
  /// Undo. Unlike batch tagging (additive), setting a level replaces it, so the
  /// picker is single-choice and includes an explicit "clear" option.
  Future<void> _batchSetLevel() async {
    final data = _data;
    if (data == null || _selection.isEmpty) return;

    final selectedIds = _selection.snapshot();
    final levels = await _repos.difficultyLevels.listAll();
    if (!mounted) return;
    final choice = await showBatchLevelDialog(context, levels: levels);
    if (choice == null || !mounted) return;

    // Capture prior levels so Undo can restore each dance individually (the
    // batch write collapses them to a single target level).
    final priorLevels = <String, String?>{};
    final int count;
    try {
      // One batched read, not a `getById` per dance (see _batchSetStatus).
      for (final dance in await _repos.dances.getByIds(selectedIds)) {
        priorLevels[dance.id] = dance.difficultyLevelId;
      }

      count = await _repos.dances.setLevelForMany(
        priorLevels.keys,
        difficultyLevelId: choice.level?.id,
        clearDifficultyLevel: choice.clear,
        now: DateTime.now().toUtc(),
      );
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'dance_list_screen._batchSetLevel',
      );
      _reportBatchFailure();
      return;
    }

    // Narrow the captured priors to only the dances that actually changed, so
    // Undo doesn't rewrite (and re-stamp) untouched dances.
    final target = choice.clear ? null : choice.level?.id;
    priorLevels.removeWhere((_, prior) => prior == target);

    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final message = count == 0
        ? l10n.collectionBatchNoChanges
        : choice.clear
        ? l10n.collectionBatchLevelCleared(count)
        : l10n.collectionBatchLevelSet(count);
    SemanticsService.sendAnnouncement(
      View.of(context),
      message,
      Directionality.of(context),
    );

    _exitSelectionMode();
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    if (count == 0) {
      messenger.showSnackBar(
        SnackBar(
          key: const ValueKey('batch-level-snackbar'),
          content: Text(message),
        ),
      );
      return;
    }
    showUndoSnackBar(
      messenger,
      key: const ValueKey('batch-level-snackbar'),
      message: message,
      undoLabel: l10n.commonUndo,
      undoFailedMessage: l10n.commonUndoFailed,
      accessibleNavigation: MediaQuery.accessibleNavigationOf(context),
      onUndo: () => _undoBatchLevel(priorLevels),
    );
  }

  /// Restores the captured [priorLevels] for each affected dance (app-side undo;
  /// the repository has no batch-undo primitive).
  Future<void> _undoBatchLevel(Map<String, String?> priorLevels) =>
      _repos.transaction(() async {
        for (final entry in priorLevels.entries) {
          final dance = await _repos.dances.getById(entry.key);
          if (dance == null) continue;
          await _repos.dances.update(
            dance.copyWith(
              difficultyLevelId: entry.value,
              clearDifficultyLevel: entry.value == null,
              updatedAt: DateTime.now().toUtc(),
            ),
            localUserEdit: true,
          );
        }
      });

  /// Shared tail of the batch handlers: announces [message] (or the longer
  /// [announcement], when given) to AT, exits
  /// selection mode, then shows either a plain "no changes" snackbar (when
  /// [count] is 0) or an Undo prompt wired to [onUndo].
  Future<void> _finishBatch({
    required int count,
    required String message,
    required ValueKey<String> snackKey,
    required FutureOr<void> Function() onUndo,
    String? announcement,
  }) async {
    if (!mounted) return;
    SemanticsService.sendAnnouncement(
      View.of(context),
      announcement ?? message,
      Directionality.of(context),
    );
    final l10n = AppLocalizations.of(context);
    final accessibleNavigation = MediaQuery.accessibleNavigationOf(context);

    _exitSelectionMode();
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    if (count == 0) {
      messenger.showSnackBar(SnackBar(key: snackKey, content: Text(message)));
      return;
    }
    showUndoSnackBar(
      messenger,
      key: snackKey,
      message: message,
      undoLabel: l10n.commonUndo,
      undoFailedMessage: l10n.commonUndoFailed,
      accessibleNavigation: accessibleNavigation,
      onUndo: onUndo,
    );
  }

  /// Moves the selected dances to Recently deleted in one transaction
  /// ([DanceRepository.softDeleteMany]), behind the same *Confirm before
  /// delete* gate as the row menu (N4-4 = a). Undo restores exactly the dances
  /// this call deleted, through [DanceRepository.restoreMany], so it revives
  /// what each restore revives.
  Future<void> _batchDelete() async {
    if (_data == null || _selection.isEmpty) return;

    final selectedIds = _selection.snapshot();
    if (!await confirmDeleteDancesIfEnabled(
          context,
          count: selectedIds.length,
          notShown: _selection.notShown(_shownIds),
        ) ||
        !mounted) {
      return;
    }

    final List<String> deleted;
    try {
      deleted = await _repos.dances.softDeleteMany(
        selectedIds,
        at: DateTime.now().toUtc(),
      );
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'dance_list_screen._batchDelete',
      );
      _reportBatchFailure();
      return;
    }

    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final count = deleted.length;
    // No reload, here or in Undo: both writes go to `dances`, which this list
    // watches, so the rows leave and come back on their own.
    await _finishBatch(
      count: count,
      message: count == 0
          ? l10n.collectionBatchNoChanges
          : l10n.collectionBatchDeleted(count),
      announcement: count == 0
          ? null
          : l10n.collectionBatchDeletedAnnouncement(count),
      snackKey: const ValueKey('batch-delete-snackbar'),
      onUndo: () =>
          _repos.dances.restoreMany(deleted, at: DateTime.now().toUtc()),
    );
  }

  /// Exports the selected dances as a CSV spreadsheet (#2332): exactly the
  /// selection, including dances the current search hides. Selection mode
  /// stays open, since nothing changed.
  Future<void> _batchExportCsv() {
    if (_selection.isEmpty) return Future.value();
    return exportDancesCsv(
      context,
      danceIds: _selection.snapshot(),
      delivery: widget.csvExportDelivery,
      source: 'dance_list_screen._batchExportCsv',
    );
  }

  /// Prints a calling card for each selected dance, shown or not, after
  /// asking whether to tile them several to a page
  /// ([printDancesCallingCards]). Selection mode stays open, since nothing
  /// changed.
  Future<void> _batchPrintCallingCards() {
    if (_selection.isEmpty) return Future.value();
    return printDancesCallingCards(
      context,
      danceIds: _selection.snapshot(),
      source: 'dance_list_screen._batchPrintCallingCards',
      pdfLayouter: widget.callingCardsPdfLayouter,
    );
  }

  /// Sets the star rating on the selected dances via the batched,
  /// single-transaction [DanceRepository.setRatingForMany] (parallel to
  /// [_batchSetLevel]). Captures prior per-dance ratings for Undo.
  Future<void> _batchSetRating() async {
    final data = _data;
    if (data == null || _selection.isEmpty) return;

    final selectedIds = _selection.snapshot();
    final choice = await showBatchRatingDialog(context);
    if (choice == null || !mounted) return;

    final priorRatings = <String, int?>{};
    final int count;
    try {
      // One batched read, not a `getById` per dance (see _batchSetStatus).
      for (final dance in await _repos.dances.getByIds(selectedIds)) {
        priorRatings[dance.id] = dance.rating;
      }

      count = await _repos.dances.setRatingForMany(
        priorRatings.keys,
        rating: choice.rating,
        clearRating: choice.clear,
        now: DateTime.now().toUtc(),
      );
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'dance_list_screen._batchSetRating',
      );
      _reportBatchFailure();
      return;
    }

    // Narrow the captured priors to only the dances that actually changed.
    final target = choice.clear ? null : choice.rating;
    priorRatings.removeWhere((_, prior) => prior == target);

    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final message = count == 0
        ? l10n.collectionBatchNoChanges
        : choice.clear
        ? l10n.collectionBatchRatingCleared(count)
        : l10n.collectionBatchRatingSet(count);
    await _finishBatch(
      count: count,
      message: message,
      snackKey: const ValueKey('batch-rating-snackbar'),
      onUndo: () => _undoBatchRating(priorRatings),
    );
  }

  /// Restores the captured [priorRatings] for each affected dance.
  Future<void> _undoBatchRating(Map<String, int?> priorRatings) =>
      _repos.transaction(() async {
        for (final entry in priorRatings.entries) {
          final dance = await _repos.dances.getById(entry.key);
          if (dance == null) continue;
          await _repos.dances.update(
            dance.copyWith(
              rating: entry.value,
              clearRating: entry.value == null,
              updatedAt: DateTime.now().toUtc(),
            ),
            localUserEdit: true,
          );
        }
      });

  /// Sets the lifecycle status on the selected dances via the batched,
  /// single-transaction [DanceRepository.setStatusForMany] (parallel to
  /// [_batchSetLevel]). Captures prior per-dance statuses for Undo.
  Future<void> _batchSetStatus() async {
    final data = _data;
    if (data == null || _selection.isEmpty) return;

    final selectedIds = _selection.snapshot();
    final target = await showBatchStatusDialog(context);
    if (target == null || !mounted) return;

    final priorStatuses = <String, DanceStatus>{};
    final int count;
    try {
      // One batched read, not a `getById` per dance: on a very large selection
      // the per-dance reads were most of the time this handler spent.
      for (final dance in await _repos.dances.getByIds(selectedIds)) {
        priorStatuses[dance.id] = dance.status;
      }

      count = await _repos.dances.setStatusForMany(
        priorStatuses.keys,
        status: target,
        now: DateTime.now().toUtc(),
      );
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'dance_list_screen._batchSetStatus',
      );
      _reportBatchFailure();
      return;
    }

    // Narrow the captured priors to only the dances that actually changed, so
    // Undo doesn't rewrite (and re-stamp) untouched dances.
    priorStatuses.removeWhere((_, prior) => prior == target);

    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final message = count == 0
        ? l10n.collectionBatchNoChanges
        : l10n.collectionBatchStatusSet(count);
    await _finishBatch(
      count: count,
      message: message,
      snackKey: const ValueKey('batch-status-snackbar'),
      onUndo: () => _undoBatchStatus(priorStatuses),
    );
  }

  /// Restores the captured [priorStatuses] for each affected dance.
  Future<void> _undoBatchStatus(Map<String, DanceStatus> priorStatuses) =>
      _repos.transaction(() async {
        for (final entry in priorStatuses.entries) {
          final dance = await _repos.dances.getById(entry.key);
          if (dance == null) continue;
          await _repos.dances.update(
            dance.copyWith(
              status: entry.value,
              updatedAt: DateTime.now().toUtc(),
            ),
            localUserEdit: true,
          );
        }
      });

  /// Merges tunes into the selected dances (additive union) via the batched,
  /// single-transaction [DanceRepository.addTunesForMany]. Captures prior
  /// per-dance tune lists for Undo.
  Future<void> _batchAddTunes() async {
    final data = _data;
    if (data == null || _selection.isEmpty) return;

    final selectedIds = _selection.snapshot();
    final chosen = await showBatchTunesDialog(context);
    if (chosen == null || chosen.isEmpty || !mounted) return;

    final priorTunes = <String, List<String>>{};
    final int count;
    try {
      // One batched read, not a `getById` per dance (see _batchSetStatus).
      for (final dance in await _repos.dances.getByIds(selectedIds)) {
        // Deliberately not captured for an undecodable list. The snapshot is a
        // `List<String>`, so it would capture `[]` and Undo would write `[]`
        // back — destroying stored text the batch itself skipped. Omitting the
        // entry means Undo never touches that dance, which matches the
        // repository skipping it.
        final priors = switch (dance.tunesSource) {
          DecodedTunes(:final tunes) => tunes.toList(),
          UnreadableTunes() => null,
        };
        if (priors == null) continue;
        priorTunes[dance.id] = priors;
      }

      count = await _repos.dances.addTunesForMany(
        priorTunes.keys,
        tunes: chosen,
        now: DateTime.now().toUtc(),
      );
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'dance_list_screen._batchAddTunes',
      );
      _reportBatchFailure();
      return;
    }

    // Keep only dances that actually gained a tune (union grew the set).
    priorTunes.removeWhere((_, prior) => chosen.every(prior.contains));

    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final message = count == 0
        ? l10n.collectionBatchNoChanges
        : l10n.collectionBatchTunesAdded(count);
    await _finishBatch(
      count: count,
      message: message,
      snackKey: const ValueKey('batch-tunes-snackbar'),
      onUndo: () => _undoBatchTunes(priorTunes),
    );
  }

  /// Removes all tunes from the selected dances via the batched,
  /// single-transaction [DanceRepository.clearTunesForMany], after a
  /// confirmation prompt (this is a destructive removal). Captures prior
  /// per-dance tune lists for Undo.
  Future<void> _batchClearTunes() async {
    final data = _data;
    if (data == null || _selection.isEmpty) return;

    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('batch-clear-tunes-confirm'),
        title: Text(l10n.collectionBatchClearTunesConfirmTitle),
        content: Text(l10n.collectionBatchClearTunesConfirmBody),
        actions: [
          TextButton(
            key: const ValueKey('batch-clear-tunes-cancel'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: destructiveFilledButtonStyle(Theme.of(ctx).colorScheme),
            key: const ValueKey('batch-clear-tunes-confirm-button'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.collectionBatchClearTunesConfirmButton),
          ),
        ],
      ),
      animationStyle: AppMotion.styleFor(context),
    );
    if (confirmed != true || !mounted) return;

    final selectedIds = _selection.snapshot();
    final priorTunes = <String, List<String>>{};
    final int count;
    try {
      // One batched read, not a `getById` per dance (see _batchSetStatus).
      for (final dance in await _repos.dances.getByIds(selectedIds)) {
        // Deliberately not captured for an undecodable list. The snapshot is a
        // `List<String>`, so it would capture `[]` and Undo would write `[]`
        // back — destroying stored text the batch itself skipped. Omitting the
        // entry means Undo never touches that dance, which matches the
        // repository skipping it.
        final priors = switch (dance.tunesSource) {
          DecodedTunes(:final tunes) => tunes.toList(),
          UnreadableTunes() => null,
        };
        if (priors == null) continue;
        priorTunes[dance.id] = priors;
      }

      count = await _repos.dances.clearTunesForMany(
        priorTunes.keys,
        now: DateTime.now().toUtc(),
      );
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'dance_list_screen._batchClearTunes',
      );
      _reportBatchFailure();
      return;
    }

    // Keep only dances that actually had tunes to clear.
    priorTunes.removeWhere((_, prior) => prior.isEmpty);

    if (!mounted) return;
    final message = count == 0
        ? l10n.collectionBatchNoChanges
        : l10n.collectionBatchTunesCleared(count);
    await _finishBatch(
      count: count,
      message: message,
      snackKey: const ValueKey('batch-tunes-snackbar'),
      onUndo: () => _undoBatchTunes(priorTunes),
    );
  }

  /// Restores the captured [priorTunes] for each affected dance.
  Future<void> _undoBatchTunes(Map<String, List<String>> priorTunes) =>
      _repos.transaction(() async {
        for (final entry in priorTunes.entries) {
          final dance = await _repos.dances.getById(entry.key);
          if (dance == null) continue;
          await _repos.dances.update(
            dance.copyWith(
              tunes: entry.value,
              updatedAt: DateTime.now().toUtc(),
            ),
            localUserEdit: true,
          );
        }
      });

  /// Sets or clears ONE custom field across the selected dances (upsert
  /// per-key) via the batched, single-transaction
  /// [DanceRepository.upsertCustomFieldForMany] /
  /// [DanceRepository.clearCustomFieldForMany]. Captures prior per-dance
  /// custom-field lists for Undo.
  Future<void> _batchCustomField() async {
    final data = _data;
    if (data == null || _selection.isEmpty) return;

    final defs = await _repos.customFieldDefs.listAll();
    if (!mounted) return;
    final choice = await showBatchCustomFieldDialog(
      context,
      defs: defs,
      repos: _repos,
    );
    if (choice == null || !mounted) return;

    final selectedIds = _selection.snapshot();
    // Only the chosen field's entries are captured: Undo puts back that one
    // field, so another field edited in the meantime (by hand, or arriving by
    // sync) is not overwritten with a stale copy of the whole list.
    final priorFields = <String, List<CustomFieldValue>>{};
    final int count;
    try {
      // One batched read, not a `getById` per dance (see _batchSetStatus).
      for (final dance in await _repos.dances.getByIds(selectedIds)) {
        priorFields[dance.id] = [
          for (final f in dance.customFields)
            if (f.fieldId == choice.def.id) f,
        ];
      }

      if (choice.clear) {
        count = await _repos.dances.clearCustomFieldForMany(
          priorFields.keys,
          fieldId: choice.def.id,
          now: DateTime.now().toUtc(),
        );
      } else {
        count = await _repos.dances.upsertCustomFieldForMany(
          priorFields.keys,
          def: choice.def,
          value: choice.value!,
          now: DateTime.now().toUtc(),
        );
      }
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'dance_list_screen._batchCustomField',
      );
      _reportBatchFailure();
      return;
    }

    // Keep only dances whose value for the chosen key actually changed.
    priorFields.removeWhere((_, prior) {
      if (choice.clear) return prior.isEmpty;
      return prior.length == 1 && prior.first.value == choice.value;
    });

    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final message = count == 0
        ? l10n.collectionBatchNoChanges
        : choice.clear
        ? l10n.collectionBatchCustomFieldCleared(count)
        : l10n.collectionBatchCustomFieldSet(count);
    await _finishBatch(
      count: count,
      message: message,
      snackKey: const ValueKey('batch-custom-field-snackbar'),
      onUndo: () => _undoBatchCustomField(choice.def.id, priorFields),
    );
  }

  /// Restores the chosen field's captured entries ([priorFields], keyed by
  /// dance id) on each affected dance, leaving every other field as it is now.
  Future<void> _undoBatchCustomField(
    String fieldId,
    Map<String, List<CustomFieldValue>> priorFields,
  ) => _repos.transaction(() async {
    for (final entry in priorFields.entries) {
      final dance = await _repos.dances.getById(entry.key);
      if (dance == null) continue;
      await _repos.dances.update(
        dance.copyWith(
          customFields: [
            for (final f in dance.customFields)
              if (f.fieldId != fieldId) f,
            ...entry.value,
          ],
          updatedAt: DateTime.now().toUtc(),
        ),
        localUserEdit: true,
      );
    }
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: _selectionMode ? _buildSelectionAppBar() : _buildDefaultAppBar(),
      body: _buildBody(),
      // The floating New is for a list. The empty state and the first-run card
      // carry their own New dance button, so it waits until they are gone.
      floatingActionButton:
          _data == null || _selectionMode || _showsStartActions(_data!)
          ? null
          : adaptiveExtendedFab(
              context,
              key: const ValueKey('new-dance'),
              heroTag: 'new-dance',
              onPressed: _openNewDance,
              icon: const Icon(Icons.add),
              label: l10n.collectionNewDance,
            ),
    );
  }

  /// Width of one app-bar action slot (an [IconButton]'s default hit target).
  static const double _actionSlotWidth = 48;

  PreferredSizeWidget _buildDefaultAppBar() {
    // The bar is sized by its pane, not the window: the wide layout hosts this
    // list in a fixed-width column, so the actions that fit are measured
    // against the width the bar is actually given.
    return PreferredSize(
      preferredSize: const Size.fromHeight(kToolbarHeight),
      child: LayoutBuilder(
        builder: (context, constraints) =>
            _buildAppBar(context, constraints.maxWidth),
      ),
    );
  }

  /// How many optional glyphs ([_CollectionBarGlyph]) fit beside the title.
  ///
  /// Sync is not counted as optional (it stays visible, as Settings is the
  /// only other way to reach it), but it does spend a slot, as does the ⋮
  /// menu, which is always present.
  Set<_CollectionBarGlyph> _glyphsThatFit(
    BuildContext context,
    AppLocalizations l10n,
    double barWidth, {
    required bool hasSync,
    required bool hasTags,
    required bool hasDances,
  }) {
    final theme = Theme.of(context);
    final titleStyle =
        AppBarTheme.of(context).titleTextStyle ?? theme.textTheme.titleLarge;
    final titleWidth = (TextPainter(
      text: TextSpan(text: l10n.collectionScreenTitle, style: titleStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout()).width;
    // NavigationToolbar's 16 dp middle spacing on each side of the title.
    var slots =
        ((barWidth - 32 - titleWidth) / _actionSlotWidth).floor() - 1; // ⋮
    if (hasSync) slots--;

    // Highest priority first: what stays on the bar as slots run out. The
    // rest moves into the ⋮ menu.
    final wanted = <_CollectionBarGlyph>[
      if (widget.onImport != null) _CollectionBarGlyph.importDances,
      // Nothing to sort in an empty Collection (online results keep the
      // source's own order), so sorting waits for a dance.
      if (hasDances) ...[
        _CollectionBarGlyph.sort,
        _CollectionBarGlyph.sortDirection,
      ],
      if (hasTags) _CollectionBarGlyph.groupBy,
    ];
    return wanted.take(slots < 0 ? 0 : slots).toSet();
  }

  Widget _buildAppBar(BuildContext context, double barWidth) {
    final l10n = AppLocalizations.of(context);
    final sync = SyncScope.maybeOf(context);
    final hasTags = _data?.tags.isNotEmpty ?? false;
    final hasDances = _data?.dancesById.isNotEmpty ?? false;
    final onBar = _glyphsThatFit(
      context,
      l10n,
      barWidth,
      hasSync: sync != null && sync.enabled && sync.paired,
      hasTags: hasTags,
      hasDances: hasDances,
    );
    return AppBar(
      title: Text(l10n.collectionScreenTitle),
      actions: [
        // No global-search action here on any width: the Collection's own
        // search field is its search, and on a phone a second magnifying
        // glass that searched something else only confused the two. On wide
        // layouts the rail's (or top bar's) Search reaches dances and programs
        // together.
        // Second entry to Settings ▸ Sync now; renders nothing unless Device
        // Sync is on and paired.
        const SyncNowAction(),
        if (_data != null) ...[
          if (onBar.contains(_CollectionBarGlyph.importDances))
            IconButton(
              key: const ValueKey('import-dances'),
              tooltip: l10n.importDances,
              icon: const Icon(Icons.file_download_outlined),
              onPressed: widget.onImport,
            ),
          if (onBar.contains(_CollectionBarGlyph.sort))
            CollectionSortMenuButton(
              sort: _sort,
              sorts: _availableSorts,
              onSelected: _selectSort,
            ),
          if (onBar.contains(_CollectionBarGlyph.groupBy))
            _buildGroupByButton(l10n),
          if (onBar.contains(_CollectionBarGlyph.sortDirection))
            SortDirectionButton(
              buttonKey: const ValueKey('collection-sort-direction'),
              direction: _sortDir,
              onPressed: _toggleSortDirection,
            ),
          _buildMoreActions(l10n, onBar, hasDances: hasDances),
        ],
      ],
    );
  }

  void _selectSort(CollectionSort value) {
    setState(() {
      _sortUserSet = true;
      _sort = value;
      _sortDir = value.searchSort.defaultDirection;
    });
    _persistLastUsedSort();
    _runSearch();
  }

  void _toggleSortDirection() {
    setState(() {
      _sortUserSet = true;
      _sortDir = _sortDir == SortDirection.ascending
          ? SortDirection.descending
          : SortDirection.ascending;
    });
    _persistLastUsedSort();
    _runSearch();
  }

  void _selectGroup(String value) {
    setState(() => _groupTagId = value == _noGroupSentinel ? null : value);
  }

  /// The ⋮ menu: always holds Select dances, Manage custom fields, Row
  /// display… (#3098) and Recently deleted, Repertoire while its Experimental
  /// switch is on (#2357), the saved-search entries ([_savedSearchMenuItems]:
  /// Save this search…, and for a loaded search Update, Save as a new
  /// search…, Rename and Delete), plus
  /// whichever of the [_CollectionBarGlyph]s did not fit on the bar ([onBar]
  /// is what did). Sorting is left out while [hasDances] is false, as on the
  /// bar.
  Widget _buildMoreActions(
    AppLocalizations l10n,
    Set<_CollectionBarGlyph> onBar, {
    required bool hasDances,
  }) {
    final tags = _data?.tags ?? const <Tag>[];
    final showRepertoire = ShowRepertoireScope.of(context);
    return Builder(
      key: const ValueKey('collection-more-actions-context'),
      builder: (barContext) => PopupMenuButton<Object>(
        style: menuButtonStyle(barContext),
        key: const ValueKey('collection-more-actions'),
        tooltip: l10n.danceMoreActions,
        icon: const Icon(Icons.more_vert),
        onSelected: (action) {
          if (action is _CollectionCompactSortAction) {
            _selectSort(action.value);
          } else if (action is _CollectionCompactGroupAction) {
            _selectGroup(action.value);
          } else if (action == _CollectionCompactAction.sortDirection) {
            _toggleSortDirection();
          } else if (action == _CollectionCompactAction.importDances) {
            widget.onImport?.call();
          } else if (action == _CollectionCompactAction.batchSelect) {
            if (_results.isNotEmpty) _enterSelectionMode();
          } else if (action == _CollectionCompactAction.manageCustomFields) {
            _openCustomFields();
          } else if (action == _CollectionCompactAction.rowDisplay) {
            unawaited(_openRowDisplay());
          } else if (action == _CollectionCompactAction.recentlyDeleted) {
            _openRecentlyDeleted();
          } else if (action == _CollectionCompactAction.repertoire) {
            _openRepertoire();
          } else if (action == _CollectionCompactAction.saveSearch) {
            unawaited(_saveSearch());
          } else if (action == _CollectionCompactAction.updateSavedSearch) {
            unawaited(_updateSavedSearch());
          } else if (action == _CollectionCompactAction.renameSavedSearch) {
            unawaited(_renameSavedSearch());
          } else if (action == _CollectionCompactAction.deleteSavedSearch) {
            unawaited(_deleteSavedSearch());
          }
        },
        itemBuilder: (context) => [
          if (widget.onImport != null &&
              !onBar.contains(_CollectionBarGlyph.importDances))
            PopupMenuItem<Object>(
              value: _CollectionCompactAction.importDances,
              child: Text(l10n.importDances),
            ),
          PopupMenuItem<Object>(
            key: const ValueKey('batch-select'),
            // Selection is a local-collection feature (N4-1): not over online
            // results.
            enabled: !_onlineEnabled && _results.isNotEmpty,
            value: _CollectionCompactAction.batchSelect,
            child: Text(l10n.collectionSelectDancesTooltip),
          ),
          PopupMenuItem<Object>(
            key: const ValueKey('manage-custom-fields'),
            value: _CollectionCompactAction.manageCustomFields,
            child: Text(l10n.collectionManageCustomFieldsTooltip),
          ),
          PopupMenuItem<Object>(
            key: const ValueKey('collection-row-display'),
            value: _CollectionCompactAction.rowDisplay,
            child: Text(l10n.collectionRowDisplayMenuItem),
          ),
          PopupMenuItem<Object>(
            key: const ValueKey('recently-deleted'),
            value: _CollectionCompactAction.recentlyDeleted,
            child: Text(l10n.collectionRecentlyDeletedTooltip),
          ),
          // Experimental (#2357): only while Settings ▸ Experimental ▸
          // Repertoire is on. A pushed page, never a navigation destination.
          if (showRepertoire)
            PopupMenuItem<Object>(
              key: const ValueKey('collection-repertoire'),
              value: _CollectionCompactAction.repertoire,
              child: Text(l10n.collectionRepertoireMenuItem),
            ),
          ..._savedSearchMenuItems(l10n),
          if (hasDances && !onBar.contains(_CollectionBarGlyph.sort)) ...[
            const PopupMenuDivider(),
            PopupMenuItem<Object>(
              enabled: false,
              child: Text(
                l10n.collectionSortByTooltip(collectionSortLabel(l10n, _sort)),
              ),
            ),
            for (final option in _availableSorts)
              PopupMenuItem<Object>(
                value: _CollectionCompactSortAction(option),
                child: Text(collectionSortLabel(l10n, option)),
              ),
          ],
          if (hasDances && !onBar.contains(_CollectionBarGlyph.sortDirection))
            PopupMenuItem<Object>(
              value: _CollectionCompactAction.sortDirection,
              child: Text(
                _sortDir == SortDirection.ascending
                    ? l10n.collectionSortAscendingTooltip
                    : l10n.collectionSortDescendingTooltip,
              ),
            ),
          if (tags.isNotEmpty &&
              !onBar.contains(_CollectionBarGlyph.groupBy)) ...[
            const PopupMenuDivider(),
            PopupMenuItem<Object>(
              enabled: false,
              child: Text(l10n.collectionGroupByHeader),
            ),
            PopupMenuItem<Object>(
              value: const _CollectionCompactGroupAction(_noGroupSentinel),
              child: Text(l10n.collectionGroupByNone),
            ),
            for (final tag in tags)
              PopupMenuItem<Object>(
                value: _CollectionCompactGroupAction(tag.id),
                child: Text(tag.name),
              ),
          ],
        ],
      ),
    );
  }

  /// The ⋮ menu's saved-search entries (#2325): **Save this search…** while
  /// nothing is loaded; for a loaded search, **Update "…"** (only once the
  /// panel differs from it), **Save as a new search…** in place of Save this
  /// search…, **Rename "…"…** and **Delete "…"**. A saved search is local
  /// only, so none applies while online search is on.
  List<PopupMenuEntry<Object>> _savedSearchMenuItems(AppLocalizations l10n) {
    final loaded = _onlineEnabled ? null : _loadedSearch;
    final changed = loaded != null && _savedSearchActions().changed(loaded);
    return [
      const PopupMenuDivider(),
      if (loaded != null)
        PopupMenuItem<Object>(
          key: const ValueKey('saved-search-update'),
          // Not for a panel with nothing set: Save refuses that, and Update
          // would write the same empty search over the stored one.
          enabled: changed && _hasActiveQuery,
          value: _CollectionCompactAction.updateSavedSearch,
          child: Text(l10n.savedSearchUpdate(loaded.search.name)),
        ),
      PopupMenuItem<Object>(
        key: const ValueKey('saved-search-save'),
        enabled: !_onlineEnabled && _hasActiveQuery,
        value: _CollectionCompactAction.saveSearch,
        child: Text(
          loaded != null
              ? l10n.savedSearchSaveAsNewSearch
              : l10n.savedSearchSaveThis,
        ),
      ),
      if (loaded != null) ...[
        PopupMenuItem<Object>(
          key: const ValueKey('saved-search-rename'),
          value: _CollectionCompactAction.renameSavedSearch,
          child: Text(l10n.savedSearchRename(loaded.search.name)),
        ),
        PopupMenuItem<Object>(
          key: const ValueKey('saved-search-delete'),
          value: _CollectionCompactAction.deleteSavedSearch,
          child: Text(l10n.savedSearchDelete(loaded.search.name)),
        ),
      ],
    ];
  }

  /// The group-by-category selector: picks a single tag ("category") to group
  /// the list under, or clears grouping. Session-only — the choice is never
  /// persisted. Rendered only when the collection has tags to group by; grouping
  /// is a pure app-layer partition, so selecting a tag just re-renders (no new
  /// search). A stale [_groupTagId] (e.g. its tag was deleted) reads as inactive.
  Widget _buildGroupByButton(AppLocalizations l10n) {
    final data = _data;
    final tags = data?.tags ?? const <Tag>[];
    if (tags.isEmpty) return const SizedBox.shrink();

    final activeTag = _groupTagId == null
        ? null
        : tags.where((t) => t.id == _groupTagId).firstOrNull;
    final isActive = activeTag != null;

    return Builder(
      key: const ValueKey('collection-group-by-context'),
      builder: (barContext) => PopupMenuButton<String>(
        style: menuButtonStyle(barContext),
        key: const ValueKey('collection-group-by'),
        tooltip: isActive
            ? l10n.collectionGroupByCategoryActiveTooltip(activeTag.name)
            : l10n.collectionGroupByCategoryTooltip,
        initialValue: _groupTagId ?? _noGroupSentinel,
        icon: Icon(isActive ? Icons.category : Icons.category_outlined),
        onSelected: (value) {
          // A null-valued PopupMenuItem is treated as a *cancel* by
          // PopupMenuButton (onSelected never fires), so "No grouping" carries a
          // non-null sentinel that we map back to null here.
          _selectGroup(value);
        },
        itemBuilder: (context) => [
          PopupMenuItem<String>(
            value: _noGroupSentinel,
            child: Text(l10n.collectionGroupByNone),
          ),
          const PopupMenuDivider(),
          // A non-interactive header labelling the tag list below as the set of
          // categories to group by.
          PopupMenuItem<String>(
            enabled: false,
            child: Text(
              l10n.collectionGroupByHeader,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
          for (final tag in tags)
            PopupMenuItem<String>(value: tag.id, child: Text(tag.name)),
        ],
      ),
    );
  }

  /// Whether a Select all icon fits on the selection bar beside the close
  /// button, the count and the three fixed icons. If not it moves to the top of
  /// the ⋮ menu (N4-6), as [_glyphsThatFit] does for the default bar.
  bool _selectAllFitsOnBar(
    BuildContext context,
    AppLocalizations l10n,
    double barWidth,
  ) {
    final theme = Theme.of(context);
    final titleStyle =
        AppBarTheme.of(context).titleTextStyle ?? theme.textTheme.titleLarge;
    final titleWidth = (TextPainter(
      // Widest plausible count, so the icon does not jump as the count grows.
      text: TextSpan(
        text: l10n.collectionSelectedCount(9999),
        style: titleStyle,
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout()).width;
    // The close button's 56 dp leading slot and the title's 16 dp spacing on
    // each side, then the three icons, Select all and the ⋮ menu.
    const taken = 56 + 32 + _actionSlotWidth * 5;
    return barWidth - titleWidth >= taken;
  }

  PreferredSizeWidget _buildSelectionAppBar() {
    return PreferredSize(
      preferredSize: const Size.fromHeight(kToolbarHeight),
      child: LayoutBuilder(
        builder: (context, constraints) =>
            _buildSelectionBar(context, constraints.maxWidth),
      ),
    );
  }

  Widget _buildSelectionBar(BuildContext context, double barWidth) {
    final l10n = AppLocalizations.of(context);
    final count = _selection.length;
    // A failed search leaves no trustworthy list, so nothing acts on the
    // selection until it is retried (N4-1).
    final canAct = count > 0 && _searchError == null;
    final selectAllOnBar = _selectAllFitsOnBar(context, l10n, barWidth);
    final allSelected = _selection.coversAll([
      for (final e in _results) e.dance.id,
    ]);
    final selectAllLabel = allSelected
        ? l10n.collectionDeselectAllTooltip(_results.length)
        : l10n.collectionSelectAllTooltip(_results.length);
    final selectAllEnabled = _canSelectAll;
    final callingCards = CallingCardSettingsScope.of(context).enabled;
    return AppBar(
      leading: IconButton(
        key: const ValueKey('batch-exit'),
        tooltip: l10n.collectionExitSelectionTooltip,
        icon: const Icon(Icons.close),
        onPressed: _exitSelectionMode,
      ),
      title: Semantics(
        liveRegion: true,
        child: Text(l10n.collectionSelectedCount(count)),
      ),
      actions: [
        if (selectAllOnBar)
          IconButton(
            key: const ValueKey('batch-select-all'),
            tooltip: selectAllLabel,
            icon: Icon(allSelected ? Icons.deselect : Icons.select_all),
            onPressed: selectAllEnabled ? _toggleSelectAll : null,
          ),
        IconButton(
          key: const ValueKey('batch-add-tags'),
          tooltip: l10n.collectionAddTags,
          icon: const Icon(Icons.new_label_outlined),
          onPressed: canAct ? () => _batchTag(BatchTagMode.add) : null,
        ),
        IconButton(
          key: const ValueKey('batch-remove-tags'),
          tooltip: l10n.collectionRemoveTags,
          icon: const Icon(Icons.label_off_outlined),
          onPressed: canAct ? () => _batchTag(BatchTagMode.remove) : null,
        ),
        IconButton(
          key: const ValueKey('batch-set-level'),
          tooltip: l10n.collectionSetLevel,
          icon: const Icon(Icons.signal_cellular_alt),
          onPressed: canAct ? _batchSetLevel : null,
        ),
        Builder(
          key: const ValueKey('batch-more-context'),
          builder: (barContext) => PopupMenuButton<_BatchMoreAction>(
            style: menuButtonStyle(barContext),
            key: const ValueKey('batch-more'),
            // With Select all in the menu, the menu must open on an empty
            // selection; its other entries are disabled individually.
            enabled: canAct || (!selectAllOnBar && selectAllEnabled),
            tooltip: l10n.collectionBatchMore,
            icon: const Icon(Icons.more_vert),
            onSelected: (action) {
              switch (action) {
                case _BatchMoreAction.selectAll:
                  _toggleSelectAll();
                case _BatchMoreAction.setRating:
                  _batchSetRating();
                case _BatchMoreAction.setStatus:
                  _batchSetStatus();
                case _BatchMoreAction.addTunes:
                  _batchAddTunes();
                case _BatchMoreAction.clearTunes:
                  _batchClearTunes();
                case _BatchMoreAction.editCustomField:
                  _batchCustomField();
                case _BatchMoreAction.printCallingCards:
                  _batchPrintCallingCards();
                case _BatchMoreAction.exportCsv:
                  _batchExportCsv();
                case _BatchMoreAction.delete:
                  _batchDelete();
              }
            },
            itemBuilder: (_) => [
              if (!selectAllOnBar) ...[
                PopupMenuItem(
                  key: const ValueKey('batch-select-all-menu'),
                  value: _BatchMoreAction.selectAll,
                  enabled: selectAllEnabled,
                  child: Text(selectAllLabel),
                ),
                const PopupMenuDivider(),
              ],
              PopupMenuItem(
                key: const ValueKey('batch-set-rating'),
                value: _BatchMoreAction.setRating,
                enabled: canAct,
                child: Text(l10n.collectionSetRating),
              ),
              PopupMenuItem(
                key: const ValueKey('batch-set-status'),
                value: _BatchMoreAction.setStatus,
                enabled: canAct,
                child: Text(l10n.collectionSetStatus),
              ),
              // Groups follow `bulk-selection.md` "Selection bar layout": Details,
              // Other, then (added by their own branches) Programs and Delete.
              const PopupMenuDivider(),
              PopupMenuItem(
                key: const ValueKey('batch-add-tunes'),
                value: _BatchMoreAction.addTunes,
                enabled: canAct,
                child: Text(l10n.collectionAddTunes),
              ),
              PopupMenuItem(
                key: const ValueKey('batch-clear-tunes'),
                value: _BatchMoreAction.clearTunes,
                enabled: canAct,
                child: Text(l10n.collectionClearTunes),
              ),
              PopupMenuItem(
                key: const ValueKey('batch-edit-custom-field'),
                value: _BatchMoreAction.editCustomField,
                enabled: canAct,
                child: Text(l10n.collectionEditCustomField),
              ),
              // Export changes nothing, so it has its own group after the
              // edits (`bulk-selection.md`, "Selection bar layout"). Calling
              // cards are offered only while their experimental setting is on,
              // as in the Export menus.
              const PopupMenuDivider(),
              if (callingCards)
                PopupMenuItem(
                  key: const ValueKey('batch-print-calling-cards'),
                  value: _BatchMoreAction.printCallingCards,
                  enabled: canAct,
                  child: Text(l10n.collectionPrintCallingCards),
                ),
              PopupMenuItem(
                key: const ValueKey('batch-export-csv'),
                value: _BatchMoreAction.exportCsv,
                enabled: canAct,
                child: Text(l10n.collectionExportCsv),
              ),
              // Delete is last, in its own group and the error colour, so it
              // never sits beside an edit (`bulk-selection.md`, Q4 "Delete").
              const PopupMenuDivider(),
              PopupMenuItem(
                key: const ValueKey('batch-delete'),
                value: _BatchMoreAction.delete,
                enabled: canAct,
                child: _BatchDeleteLabel(
                  label: l10n.commonDelete,
                  enabled: canAct,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  void openNewDance() => unawaited(_openNewDance());

  /// The dance [revealDance] was asked to scroll to and has not reached yet.
  String? _revealId;

  /// Completed searches a request may still wait through for its dance to be
  /// listed. The search after a save can be one that began before the save
  /// (and is not yet replaced), so the first may miss it; past a few, the
  /// dance is not coming (deleted, say, before it was ever listed) and the
  /// request is dropped rather than left to fire much later.
  int _revealSearchesLeft = 0;
  static const _revealSearchBudget = 3;

  /// Identifies the running scroll toward [_revealId], so a newer one (a later
  /// search, a later request) replaces it rather than running beside it.
  int _revealGen = 0;

  /// Frames the running scroll may still spend moving toward a row not built
  /// yet; see [_revealStep].
  int _revealFramesLeft = 0;
  static const _revealFrameBudget = 12;

  /// The snapshot the last completed search ran against: a dance it holds
  /// and [_results] lacks is one the search leaves out.
  CollectionData? _searchedData;

  /// A dance just saved that the search or filters leave out (#3122 P7), which
  /// the list names above its rows ([_buildSavedLeftOutNotice]) until the
  /// dance is listed again or another dance is chosen.
  String? _savedLeftOutId;

  @override
  void revealDance(String danceId) {
    // The search after a save can complete before the request arrives (the
    // save is written before the editor closes), so a dance it already left
    // out is dropped here; otherwise the next search would scroll to it.
    _revealGen++;
    final leftOut = _leftOutBySearch(danceId);
    _revealId = leftOut ? null : danceId;
    _revealSearchesLeft = _revealSearchBudget;
    _revealOnSettle = true;
    _savedFollowUpId = danceId;
    setState(() => _savedLeftOutId = leftOut ? danceId : null);
    _scheduleRevealIfListed();
    unawaited(_awaitSavedForAnnouncement(danceId, ++_announceGen));
  }

  /// The dance just saved, as read back after the save, whose notice a
  /// screen reader has yet to hear: [_announceSavedLeftOutIfSettled] waits for
  /// a search whose copy of the dance equals it. Equality, not `updatedAt`:
  /// stamps are whole seconds, so two quick saves can share one.
  Dance? _pendingAnnouncement;

  /// The dance just saved, as read back after the save, whose visible notice
  /// is still to be decided: [_settleSavedNotice] waits, as the announcement
  /// does, for a search whose copy of the dance equals it. The search that
  /// was current when the editor closed may predate the save and still list
  /// the dance (FIX-A, 2026-12-21).
  Dance? _pendingNotice;

  /// Whether [_settleSavedNotice] should scroll to the dance just saved once
  /// a search that has seen the save lists it. The scroll [revealDance]
  /// starts may be spent on the row of the search from before the save,
  /// which the save can move. Cleared by a user scroll, as the reveal is.
  /// A new search typed meanwhile does not clear it: like the pending reveal
  /// itself, the dance is scrolled to if that search lists it.
  bool _revealOnSettle = false;

  /// Bumped by [_dropPendingNotice], so a read-back in flight when the user
  /// moved on does not arm the notice again.
  int _noticeGen = 0;

  /// The dance the last [revealDance] was about: choosing it (as the shell
  /// does for a new dance) is not moving on from it.
  String? _savedFollowUpId;

  /// Bumped by each [revealDance], so a read-back that a later save overtook
  /// is dropped.
  int _announceGen = 0;

  /// Reads the save [revealDance] was told of, so the notice
  /// ([_pendingNotice]) and the announcement ([_pendingAnnouncement]) can wait
  /// for a search that reflects it: the search current when the editor closed
  /// may predate the save, and would list a dance the save took out, name an
  /// old title, or call a dance left out that the save brought back.
  Future<void> _awaitSavedForAnnouncement(String danceId, int gen) async {
    _pendingAnnouncement = null;
    _pendingNotice = null;
    final noticeGen = _noticeGen;
    final Dance? saved;
    try {
      saved = await _repos.dances.getById(danceId);
    } catch (_) {
      // diagnostics: silent — without the read-back nothing waits for a
      // search that has seen the save: the notice is shown only if the
      // search current at [revealDance], or a later one the pending reveal
      // waits through ([_revealSearchBudget]), leaves the dance out, and it
      // is not announced.
      return;
    }
    if (!mounted || gen != _announceGen || saved == null) return;
    _pendingAnnouncement = saved;
    if (noticeGen == _noticeGen) {
      _pendingNotice = saved;
      _settleSavedNotice();
    }
    _announceSavedLeftOutIfSettled();
  }

  /// Settles the dance just saved once the last finished search has seen the
  /// save ([_pendingNotice]). If that search leaves the dance out, shows the
  /// notice and drops any reveal toward it. If it lists the dance, scrolls to
  /// it again ([_revealOnSettle]) when no reveal is still pending:
  /// [_settleRevealAfterSearch] has cleared any notice, but a scroll spent on
  /// the row from before the save would leave a dance the save moved out of
  /// view.
  void _settleSavedNotice() {
    final pending = _pendingNotice;
    if (pending == null || !mounted) return;
    final known = _searchedData?.dancesById[pending.id];
    if (known == null || known != pending) return;
    _pendingNotice = null;
    final revealAgain = _revealOnSettle;
    _revealOnSettle = false;
    if (!_leftOutBySearch(pending.id)) {
      if (revealAgain && _revealId == null) {
        _revealId = pending.id;
        _revealSearchesLeft = _revealSearchBudget;
        _scheduleRevealIfListed();
      }
      return;
    }
    if (_revealId == pending.id) _cancelReveal();
    if (_savedLeftOutId != pending.id) {
      setState(() => _savedLeftOutId = pending.id);
    }
  }

  /// Tells a screen reader that the dance just saved is not in these results
  /// (#3122 P7), whether or not the notice is in view: with the list
  /// scrolled it sits above the visible rows, and the list does not move to
  /// it (maintainer, 2026-12-19). Once per save, and only when the last
  /// finished search has seen the save and still leaves the dance out, and
  /// this list's page is on top; until then it waits, for the next search or
  /// for the page above to close.
  void _announceSavedLeftOutIfSettled() {
    final pending = _pendingAnnouncement;
    if (pending == null || !mounted) return;
    // Dance equality compares every field, figures included.
    final known = _searchedData?.dancesById[pending.id];
    if (known == null || known != pending) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    _pendingAnnouncement = null;
    if (!_leftOutBySearch(pending.id) || _savedLeftOutId != pending.id) return;
    SemanticsService.sendAnnouncement(
      View.of(context),
      AppLocalizations.of(context).collectionSavedNotInResults(known.title),
      Directionality.of(context),
    );
  }

  /// Drops any pending reveal: the user picked a row, or the list cannot say
  /// where the dance is.
  void _cancelReveal() {
    _revealId = null;
    _revealGen++;
  }

  /// The user moved on (picked a row): neither a pending reveal nor a notice
  /// still to be decided applies.
  void _dropSavedFollowUp() {
    _cancelReveal();
    _dropPendingNotice();
  }

  /// Drops the notice still to be decided for the dance just saved, and the
  /// scroll that would follow it, including a read-back still in flight
  /// ([_noticeGen]), which would otherwise arm them again.
  void _dropPendingNotice() {
    _pendingNotice = null;
    _revealOnSettle = false;
    _noticeGen++;
  }

  /// Whether the last completed search knew of [danceId] and left it out.
  bool _leftOutBySearch(String danceId) =>
      (_searchedData?.dancesById.containsKey(danceId) ?? false) &&
      !_results.any((e) => e.dance.id == danceId);

  /// Settles a pending reveal against the search that just completed: drops it
  /// if the search left the dance out or the request has waited long enough,
  /// and starts the scroll if the dance is listed.
  void _onSearchCompletedForReveal() {
    _settleRevealAfterSearch();
    _settleSavedNotice();
    _announceSavedLeftOutIfSettled();
  }

  void _settleRevealAfterSearch() {
    // The saved dance the notice names is listed again: nothing to say.
    if (_savedLeftOutId case final saved?
        when _results.any((e) => e.dance.id == saved)) {
      setState(() => _savedLeftOutId = null);
    }
    final id = _revealId;
    if (id == null) return;
    if (_leftOutBySearch(id)) {
      _cancelReveal();
      setState(() => _savedLeftOutId = id);
      return;
    }
    if (_results.any((e) => e.dance.id == id)) {
      _scheduleRevealIfListed();
    } else if (--_revealSearchesLeft <= 0) {
      _cancelReveal();
    }
  }

  /// Starts the scroll once [_results] holds the dance to reveal. A
  /// just-saved dance reaches [_results] only when the search that follows
  /// the save completes, so this also runs after each completed search.
  void _scheduleRevealIfListed() {
    final id = _revealId;
    if (id == null || !_results.any((e) => e.dance.id == id)) return;
    final gen = ++_revealGen;
    _revealFramesLeft = _revealFrameBudget;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _revealStep(id, gen))
      // A request on its own changes nothing on screen, so no frame may be
      // coming to run the callback: ask for one.
      ..ensureVisualUpdate();
  }

  /// Scrolls [id]'s row into view if it is built. If not (rows are built
  /// lazily, only near the viewport), measures from the built row nearest it
  /// in the list's order, jumps by that many rows of the built rows' average
  /// height, and tries again next frame. Each jump lands nearer, since it
  /// measures from where the list really is, whatever sits above the rows or
  /// however the rows are grouped. A user scroll meanwhile cancels it (see
  /// [_onUserScroll]).
  void _revealStep(String id, int gen) {
    if (!mounted || gen != _revealGen || _revealId != id) return;
    final rows = _builtRows();
    final row = rows[id];
    if (row != null) {
      _revealId = null;
      if (_fullyInView(row)) return;
      unawaited(
        Scrollable.ensureVisible(
          row,
          alignment: 0.5,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 250),
        ),
      );
      return;
    }
    final order = _displayedDanceIds();
    final target = order.indexOf(id);
    if (target < 0 || rows.isEmpty || --_revealFramesLeft < 0) {
      _cancelReveal();
      return;
    }
    final position = Scrollable.of(rows.values.first).position;
    // The built row nearest the target, by place in the list.
    ({int index, double top})? nearest;
    var heights = 0.0;
    var measured = 0;
    for (final MapEntry(key: rowId, value: element) in rows.entries) {
      final box = element.findRenderObject();
      final index = order.indexOf(rowId);
      if (box is! RenderBox || !box.hasSize || index < 0) continue;
      final viewport = RenderAbstractViewport.maybeOf(box);
      if (viewport == null) continue;
      heights += box.size.height;
      measured++;
      final top = viewport.getOffsetToReveal(box, 0).offset;
      if (nearest == null ||
          (index - target).abs() < (nearest.index - target).abs()) {
        nearest = (index: index, top: top);
      }
    }
    if (nearest == null) {
      _cancelReveal();
      return;
    }
    final average = heights / measured;
    final estimate = nearest.top + (target - nearest.index) * average;
    position.jumpTo(
      estimate.clamp(position.minScrollExtent, position.maxScrollExtent),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealStep(id, gen));
  }

  /// Whether [row] is wholly inside the list's viewport, clear of its pinned
  /// headers: then revealing it would only move the list for nothing.
  bool _fullyInView(Element row) {
    final box = row.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return false;
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (viewport == null) return false;
    final pixels = Scrollable.of(row).position.pixels;
    // The offsets that would put the row's top at the top of the free area,
    // and its bottom at the bottom: between them, all of it shows.
    final topAligned = viewport.getOffsetToReveal(box, 0).offset;
    final bottomAligned = viewport.getOffsetToReveal(box, 1).offset;
    return bottomAligned <= pixels && pixels <= topAligned;
  }

  /// A drag or a wheel turn on the list is the user taking it over: a reveal
  /// still pending or under way stops, rather than jump the list away from
  /// where they are scrolling. The reveal's own jumps and animation are not
  /// user scrolls and send no such notification.
  bool _onUserScroll(UserScrollNotification notification) {
    if (notification.direction != ScrollDirection.idle) {
      _cancelReveal();
      _revealOnSettle = false;
    }
    return false;
  }

  /// Wraps the list's scroll view in the listener for [_onUserScroll].
  Widget _cancelRevealOnUserScroll(Widget scrollView) =>
      NotificationListener<UserScrollNotification>(
        onNotification: _onUserScroll,
        child: scrollView,
      );

  /// The ids of the dance rows in the order the list shows them: grouped into
  /// sections when a category tag groups the list, else [_results]' order.
  List<String> _displayedDanceIds() {
    final grouped = _buildGroupedItems();
    if (grouped == null) return [for (final e in _results) e.dance.id];
    return [
      for (final item in grouped)
        if (item case _DanceRowItem(:final entry)) entry.dance.id,
    ];
  }

  /// The built dance rows by dance id, found by the keys [_buildDanceRow]
  /// gives every row, so no row carries a key only for this.
  Map<String, Element> _builtRows() {
    final rows = <String, Element>{};
    void visit(Element element) {
      if (element.widget.key case ValueKey<String>(:final value)) {
        for (final prefix in const ['slidable-', 'row-']) {
          if (value.startsWith(prefix)) {
            rows[value.substring(prefix.length)] = element;
            return;
          }
        }
      }
      element.visitChildElements(visit);
    }

    (context as Element).visitChildElements(visit);
    return rows;
  }

  @override
  bool focusSearch() {
    // The box is built only once the list has loaded, and not over a load
    // error (see [_buildBody]).
    if (_data == null || _loadError != null) return false;
    _ftsFocusNode.requestFocus();
    _ftsController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _ftsController.text.length,
    );
    return true;
  }

  /// Opens the new-dance editor and, once the dance is saved, makes it the
  /// active dance: an owner's [onNewDance] decides how; without one
  /// (standalone use) the list opens its detail page, as tapping its row
  /// would. Cancelling the editor changes nothing.
  ///
  /// [onNewDance] is taken before the editor opens and called even if this
  /// list has gone meanwhile, so the saved dance still lands. The owner decides
  /// where, and can outlive the list: a split pane showing an embedded view
  /// (custom fields, say) swaps the list out for that view when it narrows,
  /// which can happen before the editor's route covers it.
  Future<void> _openNewDance() async {
    final onNewDance = widget.onNewDance;
    // No explicit reload is needed here, and the reason is the stream rather
    // than the broadcast: a save writes `dances`, which this list watches, so
    // the row and the derived author filter arrive on their own.
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const DanceEditorScreen()),
    );
    if (id == null) return;
    if (onNewDance != null) {
      onNewDance(id);
    } else if (mounted) {
      await _pushDanceDetail(id);
    }
  }

  /// Pushes [danceId]'s detail page, as a row tap does outside the split pane.
  /// The page pops with true when it deletes the dance, and the list then
  /// loads again so the deleted row cannot linger.
  Future<void> _pushDanceDetail(String danceId) async {
    final deleted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => DanceDetailScreen(
          danceId: danceId,
          onReimport: _beginReimportRoute,
          // An edit can take the dance out of the results: the list says so.
          onSaved: revealDance,
        ),
      ),
    );
    if (mounted && deleted == true) await _boot();
  }

  Future<void> _openCustomFields() async {
    final onCustomFields = widget.onCustomFields;
    if (onCustomFields != null) {
      onCustomFields();
      return;
    }
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const CustomFieldsScreen()));
    // Reload so newly-created/edited fields show up as facets.
    if (mounted) await _boot();
  }

  /// Opens Settings ▸ Collection at Collection card fields (#3098), where the
  /// switches that choose this list's row details sit above an example row.
  /// A pushed page, as the calling-history explanation's Settings button
  /// opens one, so Back returns to this list with its search and selection
  /// as they were. It reveals the group as a Settings search result does,
  /// and that reveal stops when the page is left.
  Future<void> _openRowDisplay() =>
      openSettingsAt(Navigator.of(context), SettingsLink.collectionCardFields);

  /// Opens the Repertoire page (#2357). A row there that stands for a set of
  /// dances comes back as a [RepertoireDrillDown], applied as this list's
  /// search.
  Future<void> _openRepertoire() async {
    final drillDown = await Navigator.of(context).push<RepertoireDrillDown>(
      MaterialPageRoute<RepertoireDrillDown>(
        builder: (_) => const RepertoireScreen(),
      ),
    );
    if (drillDown != null && mounted) _applyRepertoireDrillDown(drillDown);
  }

  /// Replaces the search with [drillDown] (#2357): clears the text, every
  /// facet, By phrase and Advanced, as Clear all does, then applies the
  /// drill-down's selections, so the list shows the dances the tapped number
  /// counted. Online mode is left: the numbers are the local library's. A
  /// saved search that was loaded is forgotten, as Clear all forgets it, so
  /// the ⋮ menu cannot Update it with the drill-down.
  void _applyRepertoireDrillDown(RepertoireDrillDown drillDown) {
    _debounceTimer?.cancel();
    _searchSeq++;
    _onlineSeq++;
    final wasOnline = _onlineEnabled;
    setState(() {
      _ftsScope = _localFtsScope;
      _onlineEnabled = false;
      _onlineResults = const [];
      _onlineError = null;
      _onlineSearching = false;
      _followedTagId = null;
      _ftsController.clear();
      _facets.clear();
      _byPhrase.clear();
      _advancedRoot.children.clear();
      _removedTags.clear();
      _advancedRoot.kind = GroupKind.all;
      _panelFromSavedSearch = false;
      _loadedSearch = null;
      drillDown.applyTo(_facets, _advancedRoot);
    });
    _runSearch();
    if (wasOnline) widget.onOnlineSearchOff?.call();
  }

  Future<void> _openRecentlyDeleted() async {
    final onRecentlyDeleted = widget.onRecentlyDeleted;
    if (onRecentlyDeleted != null) {
      onRecentlyDeleted();
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => RecentlyDeletedScreen.dances()),
    );
    // Reload so any restored dances re-appear in the collection.
    if (mounted) await _boot();
  }

  /// Soft-deletes a dance from the collection list and shows an "Undo" snackbar.
  Future<void> _softDeleteFromList(String danceId, String title) async {
    await _repos.dances.softDelete(danceId, at: DateTime.now().toUtc());
    // Remove from local results immediately so the list updates without a full
    // reload (the full _boot() is expensive). On undo, trigger a full reload.
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    // The row, and the ⋮ button that may hold keyboard focus, are about to
    // leave the tree. Focus goes to the next row's ⋮ button (the previous
    // row's at the end of the list, the search field when none is left), so
    // the next Tab continues from where the user was instead of restarting at
    // the app bar. The snackbar's Undo is not the target: it is transient and
    // sits outside the list's traversal order. The move only happens for a
    // user in keyboard navigation mode whose focus was actually dropped
    // ([restoreFocusToRowMenu]), so a touch user, or focus that has since moved,
    // is left alone. A desktop mouse user is in that mode too, so is not.
    // "Next" is in display order, which differs from `_results` order when a
    // category grouping is active.
    final shown = [
      for (final item in _buildGroupedItems() ?? const <_CollectionListItem>[])
        if (item is _DanceRowItem) item.entry.dance.id,
    ];
    final order = shown.isNotEmpty
        ? shown
        : [for (final e in _results) e.dance.id];
    final removedAt = order.indexOf(danceId);
    final neighbours = [
      if (removedAt >= 0 && removedAt + 1 < order.length) order[removedAt + 1],
      if (removedAt > 0) order[removedAt - 1],
    ];
    setState(() => _results.removeWhere((e) => e.dance.id == danceId));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      restoreFocusToRowMenu(
        context,
        candidateKeys: [
          for (final id in neighbours) ValueKey('dance-actions-$id'),
        ],
        fallback: _ftsFocusNode,
      );
    });
    showUndoSnackBar(
      ScaffoldMessenger.of(context),
      key: const ValueKey('list-deleted-snackbar'),
      message: l10n.commonDeletedSnack(title),
      undoLabel: l10n.commonUndo,
      undoFailedMessage: l10n.commonUndoFailed,
      accessibleNavigation: MediaQuery.accessibleNavigationOf(context),
      onUndo: () async {
        await _repos.dances.restore(danceId, at: DateTime.now().toUtc());
        if (!mounted) return;
        await _boot();
        // Pressing Undo dismisses the snackbar that held focus; put it on the
        // restored row if the reload left it nowhere. No fallback: a restored
        // row that is not built (scrolled away) is not worth pulling focus to.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          restoreFocusToRowMenu(
            context,
            candidateKeys: [ValueKey('dance-actions-$danceId')],
          );
        });
      },
    );
  }

  /// Duplicates a dance from the collection list. Mirrors the detail screen's
  /// Duplicate (appends " (copy)" to the copy's title), then reloads so the
  /// copy appears in the list and confirms with a snackbar.
  Future<void> _duplicateFromList(String danceId) async {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now().toUtc();
    final copy = await duplicateDanceWithRelatedLinks(
      _repos,
      id: danceId,
      newId: uuidV4(),
      now: now,
      copyTitle: l10n.commonDuplicateTitleSuffix,
    );
    final newTitle = copy.title;
    if (!mounted) return;
    await _boot();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        key: const ValueKey('list-duplicated-snackbar'),
        content: Text(l10n.collectionDuplicatedSnack(newTitle)),
      ),
    );
  }

  Widget _buildBody() {
    final l10n = AppLocalizations.of(context);
    if (_loadError != null) {
      return LoadErrorView(
        icon: LoadErrorView.errorGlyph(context),
        message: l10n.collectionLoadError,
        onRetry: _retryLoad,
      );
    }

    final data = _data;
    if (data == null) {
      return const SkeletonListView();
    }

    // A brand-new user with no local dances still needs the search UI so they
    // can reach the "Online search" icon (beside the search tools) and import
    // their first dance from The Caller's Box — so the empty-collection message
    // now renders inside the results area rather than replacing the whole body.
    final collectionEmpty = data.dancesById.isEmpty;

    final searchField = SavedSearchField(
      controller: _ftsController,
      focusNode: _ftsFocusNode,
      enabled: !_onlineEnabled,
      onLoad: _loadSavedSearch,
      onSubmitted: () => _onFtsSubmitted(_ftsController.text),
      revision: _savedSearchRevision,
      fieldBuilder: (context, onSubmitted) =>
          _buildSearchTextField(l10n, onSubmitted),
    );
    final searchScope = SearchScopeField(
      fieldKey: const ValueKey('collection-search-scope'),
      scope: _ftsScope,
      online: _onlineEnabled,
      onChanged: _onFtsScopeChanged,
    );
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            0,
          ),
          // Search in sits beside the search box, saving a row above the
          // results, whenever the pane is wide enough at the current text size;
          // a narrow pane or large text stacks it above the box as before.
          child: SearchFieldWithScope(
            searchField: searchField,
            scopeField: searchScope,
          ),
        ),
        Expanded(
          // Ctrl/Cmd-A ([appShortcuts]) is handled here, around the list and
          // not the search box above it, so it acts only while focus is in the
          // list; a text field keeps its own Select all.
          child: Actions(
            actions: {
              SelectAllDancesIntent: _SelectAllDancesAction(
                canAct: () => _canSelectAll,
                onInvoke: _selectAllFromKeyboard,
              ),
            },
            // The search tools' state lives in the bar, which builds the whole
            // scroll view so its row of toggles can be pinned in it.
            child: _buildSearchPanels(
              data,
              collectionEmpty,
              layout: (toggles, panel) => _cancelRevealOnUserScroll(
                CustomScrollView(
                  keyboardDismissBehavior: textEntryKeyboardDismiss(),
                  slivers: [
                    // The row of search tools and the result count stay pinned
                    // while the list scrolls (each while there is room for it),
                    // and the open tool's content scrolls between them. Which
                    // tools appear in which mode is documented on
                    // [_buildSearchPanels]. By-phrase maps onto TCB's own "search
                    // by phrase" fields, so it's offered for the Caller's Box
                    // source even with an empty local collection; for sources
                    // without by-phrase support (ContraDB) it is greyed out, or
                    // absent when the collection is empty.
                    PinnedWhileRoomSliver(
                      child: _pinnedBackground(
                        _NotTheResultList(child: toggles),
                      ),
                    ),
                    SliverToBoxAdapter(child: _NotTheResultList(child: panel)),
                    if (_onlineEnabled || !collectionEmpty)
                      PinnedWhileRoomSliver(
                        child: _pinnedBackground(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildResultCount(),
                              const Divider(height: 1),
                            ],
                          ),
                        ),
                      )
                    else
                      const SliverToBoxAdapter(child: Divider(height: 1)),
                    if (_onlineEnabled)
                      _buildOnlineResultsSliver()
                    else if (collectionEmpty)
                      _buildEmptyCollectionSliver()
                    else ...[
                      if (_onlyTheSampleDance(data) && !_hasActiveQuery)
                        _buildImportCardSliver(),
                      ?_buildSavedLeftOutNotice(),
                      _buildResultsSliver(),
                    ],
                    // Lets the last row scroll clear of the floating New dance.
                    const SliverToBoxAdapter(
                      child: SizedBox(height: AppSpacing.fabClearance),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// The page's own background behind a pinned header, so rows scrolling
  /// under it do not show through. A [Material], so the chips' ink still
  /// draws.
  Widget _pinnedBackground(Widget child) =>
      Material(color: Theme.of(context).scaffoldBackgroundColor, child: child);

  /// Whether the first-run sample is the only dance in the Collection. Judged
  /// from the dance's fixed seed id, so no marker is stored: deleting the
  /// sample, or adding any dance of one's own, ends it.
  bool _onlyTheSampleDance(CollectionData data) =>
      data.dancesById.length == 1 &&
      data.dancesById.containsKey(kBabyRoseSeedDanceId);

  /// Whether the body shows [_startActions]: the empty Collection, or the
  /// first-run card above the sample dance. The same conditions as the body's
  /// own choice in [_buildBody].
  bool _showsStartActions(CollectionData data) =>
      !_onlineEnabled &&
      (data.dancesById.isEmpty ||
          (_onlyTheSampleDance(data) && !_hasActiveQuery));

  /// Import and New dance, the two ways to start filling the Collection; shared
  /// by the empty state and the sample-only card.
  List<Widget> _startActions(AppLocalizations l10n) => [
    if (widget.onImport != null)
      OutlinedButton.icon(
        key: const ValueKey('collection-empty-import'),
        onPressed: widget.onImport,
        icon: const Icon(Icons.file_download_outlined),
        label: Text(l10n.importDances),
      ),
    FilledButton.icon(
      key: const ValueKey('collection-empty-new-dance'),
      onPressed: _openNewDance,
      icon: const Icon(Icons.add),
      label: Text(l10n.collectionNewDance),
    ),
  ];

  Widget _buildEmptyCollectionSliver() {
    final l10n = AppLocalizations.of(context);
    return SliverFillRemaining(
      hasScrollBody: false,
      child: EmptyState(
        key: const ValueKey('collection-empty'),
        icon: BrandMark(
          size: 64,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        title: l10n.collectionEmptyTitle,
        body: l10n.collectionEmptyBody,
        actions: _startActions(l10n),
      ),
    );
  }

  /// Shown above the list while only the sample dance is present, so a first
  /// launch points at importing rather than leaving the sample to read as the
  /// whole app.
  Widget _buildImportCardSliver() {
    final l10n = AppLocalizations.of(context);
    return SliverToBoxAdapter(
      child: Card(
        key: const ValueKey('collection-import-card'),
        margin: const EdgeInsets.all(AppSpacing.md),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.collectionImportCardTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.collectionImportCardBody),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  ..._startActions(l10n),
                  // The signed catalog is the quickest way to a first full
                  // collection, so the card that points at importing points
                  // at it too (U9).
                  TextButton.icon(
                    key: const ValueKey('collection-import-card-browse'),
                    onPressed: () => pushPublishedCollectionCatalog(context),
                    icon: const Icon(Icons.collections_bookmark_outlined),
                    label: Text(l10n.collectionBrowsePublishedCollections),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The search box itself, under the saved-search dropdown
  /// ([SavedSearchField]); [onSubmitted] is the dropdown's Enter.
  Widget _buildSearchTextField(
    AppLocalizations l10n,
    VoidCallback onSubmitted,
  ) {
    return TextField(
      key: const ValueKey('collection-search-field'),
      controller: _ftsController,
      inputFormatters: kLongTextLimit,
      focusNode: _ftsFocusNode,
      onChanged: _onFtsChanged,
      onSubmitted: (_) => onSubmitted(),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        labelText: _onlineEnabled
            ? l10n.onlineSearchFieldLabel(_onlineSource.label)
            : l10n.collectionSearchFieldLabel,
        hintText: _onlineEnabled
            ? l10n.collectionOnlineSearchFieldHint
            : l10n.collectionSearchFieldHint,
        // Dense, like Search in beside it, so the two line up in one row.
        isDense: true,
        prefixIcon: Icon(_onlineEnabled ? kOnlineSearchIcon : Icons.search),
        suffixIcon: _hasActiveQuery
            ? IconButton(
                tooltip: l10n.collectionClearSearchTooltip,
                icon: const Icon(Icons.clear),
                onPressed: _clearAll,
              )
            : null,
      ),
    );
  }

  /// The search tools that apply to the current mode, as one compact row of
  /// toggles ([SearchPanelBar]). Local filters can't apply to online results,
  /// so while online Filters stays in the row greyed out (the row does not
  /// jump, and a choice made in it is still shown as in force for when the user
  /// returns); an empty collection has nothing to filter, so Filters is left
  /// out then. By phrase and Advanced are enabled for local search and for
  /// online sources that support them (By phrase: The Caller's Box; Advanced:
  /// ContraDB), and greyed out for those that do not.
  ///
  /// The Online search icon ends the row in both modes: it is how a user
  /// enters and leaves online mode, so it must not depend on the mode. While
  /// online, the source selector sits full-width under the row, and is pinned
  /// with it.
  ///
  /// [layout] builds the scroll view from the row (`toggles`, with the source
  /// selector) and the open tool's content (`panel`).
  Widget _buildSearchPanels(
    CollectionData data,
    bool collectionEmpty, {
    required Widget Function(Widget toggles, Widget panel) layout,
  }) {
    final l10n = AppLocalizations.of(context);
    final filtersActive = _facets.activeCount;
    final byPhraseActive = _byPhraseActiveCount();
    return SearchPanelBar(
      storageId: 'collection',
      below: (context, bar) => _buildCriteriaRow(data, collectionEmpty, bar),
      trailingWidth: OnlineSearchToggle.width,
      trailing: OnlineSearchToggle(
        key: const ValueKey('online-search-enable'),
        enabled: _onlineEnabled,
        onChanged: _onOnlineToggled,
      ),
      panels: [
        if (!collectionEmpty)
          SearchPanelSpec(
            key: const ValueKey('filters-panel'),
            enabled: !_onlineEnabled,
            label: filtersActive == 0
                ? l10n.collectionFiltersTitle
                : l10n.searchToolActiveCount(
                    l10n.collectionFiltersTitle,
                    filtersActive,
                  ),
            semanticsLabel: filtersActive == 0
                ? null
                : l10n.collectionFiltersActive(filtersActive),
            builder: (_) => _buildFiltersPanel(data),
          ),
        if (!collectionEmpty ||
            (_onlineEnabled && _onlineSource.supportsByPhrase))
          SearchPanelSpec(
            key: const ValueKey('by-phrase-panel'),
            enabled: !_onlineEnabled || _onlineSource.supportsByPhrase,
            label: byPhraseActive == 0
                ? l10n.collectionByPhraseTitle
                : l10n.searchToolActiveCount(
                    l10n.collectionByPhraseTitle,
                    byPhraseActive,
                  ),
            semanticsLabel: byPhraseActive == 0
                ? null
                : l10n.collectionByPhraseActive(byPhraseActive),
            builder: (_) => _buildByPhrasePanel(data),
          ),
        SearchPanelSpec(
          key: const ValueKey('advanced-panel'),
          enabled: !_onlineEnabled || _onlineSource.supportsAdvanced,
          label: _advancedRoot.toFilter() != null
              ? l10n.collectionAdvancedActive
              : l10n.collectionAdvancedTitle,
          builder: (_) => _buildAdvancedPanel(data),
        ),
      ],
      // The bar is built in every mode and holds the scroll view, so toggling
      // online keeps its state (open tool, scroll and focus inside a panel)
      // instead of rebuilding it.
      layoutBuilder: (context, toggles, panel) => layout(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            toggles,
            if (_loadedSearch case final load?
                when load.missing.isNotEmpty && !_savedSearchNoticeClosed)
              SavedSearchNotice(
                load: load,
                onClose: () => setState(() => _savedSearchNoticeClosed = true),
              ),
            if (_onlineEnabled)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.xs,
                ),
                child: SegmentedButton<OnlineSource>(
                  key: const ValueKey('online-source-selector'),
                  // Full width, so the sources read as the row's second line.
                  expandedInsets: EdgeInsets.zero,
                  segments: [
                    for (final source in OnlineSource.values)
                      ButtonSegment<OnlineSource>(
                        value: source,
                        label: Text(source.label),
                      ),
                  ],
                  selected: {_onlineSource},
                  showSelectedIcon: false,
                  onSelectionChanged: (selection) =>
                      _onOnlineSourceChanged(selection.first),
                ),
              ),
          ],
        ),
        panel,
      ),
    );
  }

  /// The row under the search tools that names each criterion in force as a
  /// removable chip (#3087): the Filters selections, then Advanced as one
  /// chip that opens its editor. Only what applies to the search being run:
  /// while online, Filters (local only) shows nothing, and Advanced shows only
  /// for a source that takes it. With nothing in force it takes no space.
  Widget _buildCriteriaRow(
    CollectionData data,
    bool collectionEmpty,
    SearchPanelBarHandle bar,
  ) {
    final l10n = AppLocalizations.of(context);
    const filtersPanel = ValueKey('filters-panel');
    final criteria = [
      if (!_onlineEnabled && !collectionEmpty)
        ...activeFacetCriteria(
          l10n: l10n,
          facets: _facets,
          data: data,
          panel: filtersPanel,
          formatDate: (date) => formatEventDate(
            date,
            DateFormatScope.of(context),
            MaterialLocalizations.of(context),
            l10n,
          ),
          deletedCustomFieldNames:
              _loadedSearch?.deletedCustomFieldNames ?? const {},
          leadId: switch (_followedTagId) {
            final id? => 'tag-$id',
            null => null,
          },
          onChanged: _onFacetsChanged,
        ),
    ];
    // The By phrase panel is offered only with a collection, or online.
    final byPhraseApplies =
        (!_onlineEnabled || _onlineSource.supportsByPhrase) &&
        (_onlineEnabled || !collectionEmpty) &&
        !_byPhrase.isEmpty;
    final advancedApplies =
        (!_onlineEnabled || _onlineSource.supportsAdvanced) &&
        _advancedRoot.toFilter() != null;
    return ActiveCriteriaRow(
      criteria: criteria,
      bar: bar,
      fallbackPanel: filtersPanel,
      byPhrasePanel: byPhraseApplies ? const ValueKey('by-phrase-panel') : null,
      advancedPanel: advancedApplies ? const ValueKey('advanced-panel') : null,
    );
  }

  Widget _buildFiltersPanel(CollectionData data) {
    return FacetPanel(
      facets: _facets,
      forms: data.forms,
      formations: data.formations,
      ecdSet: data.ecdSet,
      progressions: data.progressions,
      statuses: data.statuses,
      levels: data.levels,
      hasMixedLevel: data.hasMixedLevel,
      hasMixer: data.hasMixer,
      hasRating: data.hasRating,
      hasTempo: data.hasTempo,
      venueChoices: VenueChoiceSource(
        repos: _repos,
        callerFilter: data.callerFilter,
        performedOnly: _requirePerformedForHistory,
        requireEventDate: _requireEventDateForHistory,
      ),
      hasCallingHistory: data.callCounts.values.any(
        (counts) =>
            counts.countFor(
              _requirePerformedForHistory,
              requireEventDate: _requireEventDateForHistory,
            ) >
            0,
      ),
      authors: data.authors,
      tags: data.tags,
      citedSources: data.citedSources,
      tunes: data.tunes,
      meters: data.meters,
      musicalKeys: data.musicalKeys,
      choiceFields: data.choiceFields,
      booleanFields: data.booleanFields,
      textFields: data.textFields,
      numberFields: data.numberFields,
      allLevels: data.allLevels,
      authorNames: data.choreographerNames,
      allTagNames: data.allTagNames,
      sourceTitles: data.sourceTitles,
      allCustomFields: data.customFieldDefs,
      deletedCustomFieldNames:
          _loadedSearch?.deletedCustomFieldNames ?? const {},
      historyFromSavedSearch: _panelFromSavedSearch,
      onChanged: _onFacetsChanged,
    );
  }

  Widget _buildByPhrasePanel(CollectionData data) {
    return ByPhrasePanel(
      selections: _byPhrase,
      taxonomy: data.taxonomy,
      sectionLabels: data.sectionLabels,
      dialect: _dialect,
      onChanged: _onByPhraseChanged,
    );
  }

  int _byPhraseActiveCount() {
    var count = 0;
    for (final moves in _byPhrase.match.values) {
      count += moves.length;
    }
    for (final moves in _byPhrase.exclude.values) {
      count += moves.length;
    }
    return count;
  }

  Widget _buildAdvancedPanel(CollectionData data) {
    return AdvancedQueryBuilder(
      root: _advancedRoot,
      taxonomy: data.taxonomy,
      dialect: _dialect,
      // Each figure of your own in its own form's dialect (#2294); the moves
      // stay in the list's, contra's.
      dialects: ActiveDialectScope.maybeOf(context),
      sectionLabels: data.sectionLabels,
      tags: data.tags,
      allTagNames: data.allTagNames,
      tagsUnavailableFor: _onlineEnabled && _onlineSource.hidesAdvancedTags
          ? _onlineSource.label
          : null,
      onChanged: _onAdvancedChanged,
    );
  }

  Widget _buildResultCount() {
    final l10n = AppLocalizations.of(context);
    final bool online = _onlineEnabled;
    final int count = online ? _onlineResults.length : _results.length;
    final bool busy = online ? _onlineSearching : _searching;
    // Selected dances the results do not show (N4-1). Not while the search has
    // failed: `_results` is then empty, and "all 14 are hidden" would be false.
    final int hidden = !online && _selectionMode && _searchError == null
        ? _selection.notShown(_shownIds)
        : 0;
    final String label = online
        ? onlineResultCountLabel(
            l10n,
            _onlineResults,
            hasMore: _onlineHasMore,
            loadFailed: _onlineMoreFailed,
          )
        : l10n.collectionDanceCount(count);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        // A Wrap, not a Row: the selection suffix and its action can outgrow a
        // narrow phone line.
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(label, style: Theme.of(context).textTheme.bodySmall),
            ),
            // Outside the live region: the bar title already announces each
            // change to the selection count, so this line must not say it again.
            if (hidden > 0)
              Text(
                ' · ${l10n.collectionSelectionNotShown(_selection.length, hidden)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (busy) ...[
              const SizedBox(width: AppSpacing.xs),
              const SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ],
            if (hidden > 0) ...[
              const SizedBox(width: AppSpacing.xs),
              TextButton(
                key: const ValueKey('batch-deselect-not-shown'),
                onPressed: _deselectNotShown,
                child: Text(l10n.collectionDeselectNotShown),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Results sliver for online mode: a loading placeholder while searching, a
  /// clear inline error on fetch failure, an empty-query hint, a "no matches"
  /// message, or the [OnlineResultTile] rows.
  Widget _buildOnlineResultsSliver() {
    final l10n = AppLocalizations.of(context);
    if (_onlineError != null) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Center(
            child: Text(
              _onlineError!,
              key: const ValueKey('online-error'),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    if (_onlineSearching && _onlineResults.isEmpty) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.lg),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    if (!_hasOnlineCriteria) {
      final hint = _onlineSource.supportsByPhrase
          ? l10n.collectionOnlineSearchHintByPhrase(_onlineSource.label)
          : l10n.collectionOnlineSearchHintTitle(_onlineSource.label);
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Center(
            child: Text(
              hint,
              key: const ValueKey('online-empty-query'),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    if (_onlineResults.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Center(
            child: Text(
              l10n.onlineNoResults(_onlineSource.label),
              key: const ValueKey('online-no-results'),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    final showFooter = _onlineHasMore || _onlineMoreFailed;
    return SliverList.builder(
      itemCount: _onlineResults.length + (showFooter ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _onlineResults.length) {
          return OnlineMoreFooter(
            key: ValueKey(
              'online-more-$_onlinePagingSeq-${_onlineResults.length}',
            ),
            failed: _onlineMoreFailed,
            failedMessage: l10n.onlineSearchFailed(_onlineSource.label),
            onLoad: _loadMoreOnline,
            onRetry: () {
              setState(() => _onlineMoreFailed = false);
              _loadMoreOnline();
            },
          );
        }
        final result = _onlineResults[index];
        return OnlineResultTile(
          key: ValueKey('online-result-${result.id}'),
          result: result,
          selected:
              widget.onSelectOnlineDance != null &&
              widget.selectedOnlineId == result.id,
          onTap: () => _onOnlineResultTap(result),
        );
      },
    );
  }

  /// The line that names a dance just saved that the search or filters leave
  /// out ([_savedLeftOutId]), so its absence from the list is explained, not
  /// a mystery (#3122 P7). Not a live region: [_announceSavedLeftOutIfSettled]
  /// announces it,
  /// in view or not, and a live region would say it twice where it is in
  /// view. Null while there is nothing to say.
  Widget? _buildSavedLeftOutNotice() {
    final id = _savedLeftOutId;
    final dance = id == null ? null : _searchedData?.dancesById[id];
    if (dance == null) return null;
    final theme = Theme.of(context);
    return SliverToBoxAdapter(
      child: _NotTheResultList(
        child: Semantics(
          container: true,
          child: Padding(
            key: const ValueKey('collection-saved-not-in-results'),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Icon(
                    Icons.info_outline,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    AppLocalizations.of(
                      context,
                    ).collectionSavedNotInResults(dance.title),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultsSliver() {
    final l10n = AppLocalizations.of(context);
    if (_searchError != null) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: LoadErrorView(
            icon: LoadErrorView.errorGlyph(context),
            message: l10n.collectionSearchError,
            onRetry: _runSearch,
          ),
        ),
      );
    }
    if (_results.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            children: [
              Text(l10n.collectionNoResults, textAlign: TextAlign.center),
              if (_hasActiveQuery) ...[
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  key: const ValueKey('collection-no-results-clear'),
                  onPressed: _clearAll,
                  icon: const Icon(Icons.clear),
                  label: Text(l10n.collectionClearSearchTooltip),
                ),
              ],
            ],
          ),
        ),
      );
    }

    // Grouping (issue #373): when a category tag is active, render the list as
    // two labeled sections — the selected tag's dances, then everyone else —
    // instead of a flat list. Grouping is a pure app-layer partition over the
    // already-sorted [_results], so the active sort still orders rows *within*
    // each section. Grouping stays on while selecting (N4-3): selecting changes
    // no tag, so no row moves between sections, and each header gains a
    // checkbox for its rows.
    final groupItems = _buildGroupedItems();
    if (groupItems != null) {
      return SliverList.builder(
        itemCount: groupItems.length,
        itemBuilder: (context, index) {
          final item = groupItems[index];
          return switch (item) {
            _SectionHeaderItem(
              :final keySuffix,
              :final label,
              :final count,
              :final ids,
            ) =>
              _buildSectionHeader(keySuffix, label, count, ids, l10n),
            _DanceRowItem(:final entry) => _buildDanceRow(entry, l10n),
          };
        },
      );
    }

    // Lazily built so large collections stay virtualized (only visible rows
    // are constructed).
    return SliverList.builder(
      itemCount: _results.length,
      itemBuilder: (context, index) => _buildDanceRow(_results[index], l10n),
    );
  }

  /// Partitions [_results] into the two category sections when grouping is
  /// active, or returns `null` when it isn't (so the caller renders the flat
  /// list). Order within each section is preserved from [_results], i.e. the
  /// active sort. A section with no dances is omitted (e.g. every dance carries
  /// the tag → no "Other" section). Returns `null` when [_groupTagId] doesn't
  /// resolve to a current tag (stale selection after a tag delete).
  List<_CollectionListItem>? _buildGroupedItems() {
    final groupTagId = _groupTagId;
    if (groupTagId == null) return null;
    final tags = _data?.tags ?? const <Tag>[];
    final tag = tags.where((t) => t.id == groupTagId).firstOrNull;
    if (tag == null) return null;

    final withTag = <DanceListEntry>[];
    final other = <DanceListEntry>[];
    for (final entry in _results) {
      (entry.dance.tagIds.contains(groupTagId) ? withTag : other).add(entry);
    }

    final l10n = AppLocalizations.of(context);
    final items = <_CollectionListItem>[];
    if (withTag.isNotEmpty) {
      items.add(
        _SectionHeaderItem('tag', tag.name, [
          for (final e in withTag) e.dance.id,
        ]),
      );
      items.addAll(withTag.map(_DanceRowItem.new));
    }
    if (other.isNotEmpty) {
      items.add(
        _SectionHeaderItem('other', l10n.collectionGroupOther, [
          for (final e in other) e.dance.id,
        ]),
      );
      items.addAll(other.map(_DanceRowItem.new));
    }
    return items;
  }

  /// Selects the section's rows, or deselects them when they are all selected.
  /// Selections outside [ids] are kept, hidden ones included (N4-3, N4-1).
  /// Like Select all it waits for a pending search, whose results would replace
  /// the rows [ids] came from.
  void _toggleSection(List<String> ids) {
    if (!_canSelectAll) return;
    setState(() {
      if (_selection.coversAll(ids)) {
        _selection.deselectAll(ids);
      } else {
        _selection.selectAll(ids);
      }
    });
  }

  /// A sticky-styled section header for the grouped view. Announces its label
  /// and dance count as a single AT node (a11y) and is marked as a heading.
  /// While selecting it also carries a tri-state checkbox for the section's
  /// rows; that node keeps its own checked/mixed state and tap action, so a
  /// screen reader can toggle the section without leaving the heading.
  /// [keySuffix] gives each header a stable, collision-free widget key even if a
  /// user's tag happens to be named the same as the "Other" section label.
  Widget _buildSectionHeader(
    String keySuffix,
    String label,
    int count,
    List<String> ids,
    AppLocalizations l10n,
  ) {
    final theme = Theme.of(context);
    final selected = _selectionMode ? ids.where(_selection.contains).length : 0;
    final all = count > 0 && selected == count;
    final canToggle = _canSelectAll;
    final some = selected > 0 && !all;
    Widget header = Container(
      key: ValueKey('group-header-$keySuffix'),
      width: double.infinity,
      color: theme.colorScheme.surfaceContainerHighest,
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: _selectionMode ? 0 : AppSpacing.sm,
      ),
      child: Row(
        children: [
          if (_selectionMode)
            Checkbox(
              key: ValueKey('group-checkbox-$keySuffix'),
              tristate: true,
              value: all ? true : (some ? null : false),
              onChanged: canToggle ? (_) => _toggleSection(ids) : null,
            ),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            '$count',
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
    if (_selectionMode) {
      header = InkWell(
        onTap: canToggle ? () => _toggleSection(ids) : null,
        child: header,
      );
    }
    // The visuals are hidden from AT; the Semantics node below carries the
    // label, state and tap action, so the checkbox is reached exactly once.
    header = ExcludeSemantics(child: header);
    return Semantics(
      header: true,
      container: true,
      label: _selectionMode
          ? l10n.collectionGroupSectionSelectedSemantics(label, count, selected)
          : l10n.collectionGroupSectionSemantics(label, count),
      checked: _selectionMode ? all : null,
      mixed: _selectionMode ? some : null,
      onTap: _selectionMode && canToggle ? () => _toggleSection(ids) : null,
      child: header,
    );
  }

  /// Builds a single dance row (tile + swipe-to-delete affordance), shared by
  /// the flat and grouped list paths so row interaction stays identical
  /// everywhere (issue #373: tap → detail → Perform; long-press → multi-select).
  Widget _buildDanceRow(DanceListEntry entry, AppLocalizations l10n) {
    final tile = DanceListTile(
      entry: entry,
      visibleFields: CollectionTileFieldsScope.of(context),
      expansion: _rowExpansion,
      // Row action menu (⋮): non-swipe access to the row actions for
      // mouse/keyboard/AT users. Unlike the Slidable swipe below, which
      // deletes without a prompt, this path honours "Confirm before delete"
      // (confirmDeleteIfEnabled) before the shared soft-delete + undo flow.
      onDelete: () async {
        if (await confirmDeleteIfEnabled(
          context,
          itemLabel: entry.dance.title,
        )) {
          await _softDeleteFromList(entry.dance.id, entry.dance.title);
        }
      },
      onDuplicate: () => _duplicateFromList(entry.dance.id),
      onAddTags: () => _applyTags(BatchTagMode.add, {entry.dance.id}),
      onTagTap: _applyExternalTagFilter,
      // No reload when the sheet closes: the sheet's write goes to
      // `program_slots`, which the live tallies subscription watches, so the
      // ×N call-count chip updates itself (issue #768, gap 2 — this used to
      // depend on a broadcast reaching a mounted scope).
      onAddToProgram: () => showAddToProgramSheet(
        context,
        repositories: _repos,
        danceId: entry.dance.id,
        danceTitle: entry.dance.title,
      ),
      selectionMode: _selectionMode,
      selectedForBatch: _selection.contains(entry.dance.id),
      onLongPress: _selectionMode
          ? null
          : () => _enterSelectionMode(entry.dance.id),
      // In selection mode a tap toggles the row's checkbox. Highlight
      // reflects batch selection (paired with the checkbox, never color
      // alone); outside selection mode it reflects the split-pane
      // selection as before.
      selected: _selectionMode
          ? _selection.contains(entry.dance.id)
          : (widget.onSelectDance != null &&
                widget.selectedDanceId == entry.dance.id),
      onTap: _selectionMode
          ? () => _toggleSelected(entry.dance.id)
          : widget.onSelectDance != null
          ? () async {
              if (!await widget.onSelectDance!(entry.dance.id) || !mounted) {
                return;
              }
              // The user picked a row: a pending reveal no longer applies,
              // nor does a notice about another dance.
              _dropSavedFollowUp();
              setState(() => _savedLeftOutId = null);
            }
          : () {
              _dropPendingNotice();
              setState(() => _savedLeftOutId = null);
              _pushDanceDetail(entry.dance.id);
            },
    );
    // Swipe-to-delete is disabled while selecting to avoid gesture
    // conflicts with tap-to-toggle.
    if (_selectionMode) {
      return KeyedSubtree(key: ValueKey('row-${entry.dance.id}'), child: tile);
    }
    // Swipe left to reveal a Delete button (issue #352). Tapping the
    // revealed Delete button is the confirmation — a swipe alone never
    // deletes. The tap routes into the same soft-delete + Undo flow as the
    // ⋮ menu; there is no extra dialog on this path (the reveal + tap is
    // the safeguard). The "Confirm before delete" setting continues to gate
    // only the ⋮ overflow-menu Delete above.
    return Slidable(
      key: ValueKey('slidable-${entry.dance.id}'),
      groupTag: 'dance-list',
      endActionPane: ActionPane(
        motion: const DrawerMotion(),
        extentRatio: 0.25,
        children: [
          SlidableAction(
            key: ValueKey('slide-delete-${entry.dance.id}'),
            onPressed: (_) =>
                _softDeleteFromList(entry.dance.id, entry.dance.title),
            backgroundColor: Theme.of(context).colorScheme.errorContainer,
            foregroundColor: Theme.of(context).colorScheme.onErrorContainer,
            icon: Icons.delete_outline,
            label: l10n.commonDelete,
          ),
        ],
      ),
      child: tile,
    );
  }
}

/// An item in the grouped Collection list: either a section header or a dance
/// row. Used only when a category grouping is active (issue #373).
sealed class _CollectionListItem {
  const _CollectionListItem();
}

class _SectionHeaderItem extends _CollectionListItem {
  const _SectionHeaderItem(this.keySuffix, this.label, this.ids);

  /// Stable, collision-free key part ('tag' or 'other'), independent of the
  /// display [label] (which could clash — e.g. a tag literally named "Other").
  final String keySuffix;
  final String label;

  /// The ids of the section's rows in `_results`, in display order. Never the
  /// selection's hidden ids: a header acts on what the list shows (N4-1).
  final List<String> ids;

  int get count => ids.length;
}

class _DanceRowItem extends _CollectionListItem {
  const _DanceRowItem(this.entry);
  final DanceListEntry entry;
}

/// The batch menu's Delete entry: the bin (decision D-10 reserves it for
/// "delete") and the label, both in the error colour while the entry is
/// enabled, so a disabled entry still greys out like its neighbours.
class _BatchDeleteLabel extends StatelessWidget {
  const _BatchDeleteLabel({required this.label, required this.enabled});

  final String label;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final color = enabled ? Theme.of(context).colorScheme.error : null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.delete_outline, color: color),
        const SizedBox(width: 12),
        Flexible(
          child: Text(label, style: TextStyle(color: color)),
        ),
      ],
    );
  }
}
