import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/callersbox_online.dart';
import '../data/contradb_online.dart';
import '../data/dance_reimport.dart';
import '../data/import_error_labels.dart';
import '../data/import_io.dart';
import '../data/online_search.dart';
import '../data/repositories_scope.dart';
import '../diagnostics/error_log.dart';
import '../search/dance_detail_data.dart';
import '../widgets/brand_mark.dart';
import '../widgets/empty_state.dart';
import '../widgets/load_error_view.dart';
import '../widgets/online_import_dialogs.dart';
import '../widgets/online_import_snack_bar.dart';
import '../published_collections/published_collection_service.dart';
import 'dance_detail_screen.dart';
import 'dance_editor_screen.dart';
import 'dance_list_screen.dart';
import 'dance_reimport_flow.dart';
import 'custom_fields_screen.dart';
import 'import_review_screen.dart';
import 'recently_deleted_screen.dart';
import '../theme/app_breakpoints.dart';
import '../utils/app_scaffold_messenger.dart';

/// Responsive collection shell (`docs/design/ux.md` — list/detail split pane
/// for desktop/tablet; `docs/ROADMAP.md` deferred follow-up
/// `defer-editor-splitpane`).
///
/// **Breakpoint: [AppBreakpoints.split] (900 px) of window width**, the same
/// for every destination, so the rail beside this shell does not move it.
/// - **Narrow (below 900 px):** renders [DanceListScreen] directly, with
///   push-navigation to [DanceDetailScreen]. From [AppBreakpoints.rail]
///   (720 px) the app shell's rail sits beside it, or its horizontal bar
///   above it when a desktop has that on.
/// - **Wide (from 900 px):** renders a master-detail [Row]:
///   - *List pane* (fixed 400 px): [DanceListScreen] with [onSelectDance] wired
///     to update the detail pane, and the currently selected row highlighted.
///   - *Detail pane* (flexible remaining space): the selected
///     [DanceDetailScreen]; or an empty-state placeholder when nothing is
///     selected yet.
///
/// Deletion from the detail pane (via [DanceDetailScreen.onDeleted]) refreshes
/// the list and clears the selection back to the empty-state placeholder.
/// Undo-restore (via [DanceDetailScreen.onRestored]) refreshes the list without
/// clearing the selection so the restored dance is visible again.
/// Duplication (via [DanceDetailScreen.onNavigateTo]) refreshes the list and
/// switches the selection to the new copy's id. Saving a new dance selects it
/// in the detail pane, under an import that is open there; on the narrow layout
/// its detail page is pushed instead (see [_CollectionShellState._onNewDance]).
class CollectionShell extends StatefulWidget {
  const CollectionShell({
    super.key,
    this.importPicker,
    this.urlFetcher,
    this.importSources,
    this.publishedCollectionService,
    this.callersBoxOnline,
    this.contraDbOnline,
    this.commands,
    this.isActive = true,
  });

  /// Whether the Collection is the destination showing. The shell keeps it
  /// mounted while another destination is selected, and a review open in its
  /// detail pane must not then intercept system back (see
  /// [ImportReviewScreen.isActive]).
  final bool isActive;

  /// Lets the app shell run this Collection's New dance, Import and search
  /// commands from the keyboard map and the macOS menu bar (PLAT-7, PLAT-8).
  final CollectionCommands? commands;

  /// Test seam for choosing an import file; forwarded to [ImportReviewScreen],
  /// where null opens the native dialog ([pickImportAnyFile]) and an injected
  /// picker skips extension-based source detection. The reimport flow still
  /// defaults to [pickImportFile] when null.
  final ImportPicker? importPicker;

  /// Test seam for fetching an import URL; forwarded to [ImportReviewScreen].
  /// Defaults to [fetchImportUrl] (real HTTP GET) when null.
  final UrlFetcher? urlFetcher;

  /// Override for the selectable import sources; defaults to
  /// [defaultImportSources]. Exists so widget tests can inject a trimmed or
  /// fake source list without real file-picking / network.
  final List<ImportSource>? importSources;

  /// Test seam for the signed catalog shown inside Collection import.
  final PublishedCollectionService? publishedCollectionService;

  /// The Caller's Box online service, shared by the list pane and the
  /// detail-pane preview. Injected in tests with a seam-backed instance;
  /// defaults to a network-backed [CallersBoxOnline].
  final CallersBoxOnline? callersBoxOnline;

  /// The ContraDB online service, shared by the list pane and the detail-pane
  /// preview. Injected in tests with a seam-backed instance; defaults to a
  /// network-backed [ContraDbOnline].
  final ContraDbOnline? contraDbOnline;

  /// Fixed width (logical pixels) of the list pane in split mode.
  static const double listPaneWidth = 400;

  @override
  State<CollectionShell> createState() => _CollectionShellState();
}

/// The Collection's own commands, for callers above it: the app shell runs
/// them for Ctrl/Cmd-N, Ctrl/Cmd-F and the macOS menu bar (PLAT-7, PLAT-8).
///
/// Each returns whether a mounted Collection took it. The app shell keeps one
/// [CollectionShell] State across its layouts (it moves its body with a
/// GlobalKey, so turning a phone across the rail width does not remount the
/// Collection), and that State holds the commands. If they are handed to a
/// newer shell, the newest one wins, and the old one's dispose leaves it
/// attached.
class CollectionCommands {
  _CollectionShellState? _shell;

  /// Opens the new-dance editor, as the New dance button does.
  bool newDance() => _shell?._newDance() ?? false;

  /// Starts a dance import, as the Import dances action does.
  bool importDances() => _shell?._importDances() ?? false;

  /// Moves the keyboard focus to the search box and selects its text. Returns
  /// false when the dance list, and so its search box, is not showing.
  bool focusSearch() => _shell?._focusSearch() ?? false;

  /// Shows the dance [danceId] in the list, or names it there when the search
  /// or filters leave it out, as a save from the Collection's own pages does
  /// (#3122 P7). For a dance page opened from elsewhere, such as Ctrl-K.
  void revealDance(String danceId) => _shell?._list?.revealDance(danceId);
}

class _CollectionShellState extends State<CollectionShell> {
  String? _selectedDanceId;

  /// Whether the last layout was the split pane, so a command knows which
  /// import view to open.
  bool _wide = false;

  @override
  void initState() {
    super.initState();
    widget.commands?._shell = this;
  }

  @override
  void didUpdateWidget(CollectionShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.commands, widget.commands)) {
      if (oldWidget.commands?._shell == this) oldWidget.commands?._shell = null;
      widget.commands?._shell = this;
    }
  }

  @override
  void dispose() {
    if (widget.commands?._shell == this) widget.commands?._shell = null;
    super.dispose();
  }

  /// The mounted dance list, when it is showing.
  DanceListCommands? get _list => switch (_listKey.currentState) {
    final DanceListCommands list => list,
    _ => null,
  };

  bool _newDance() {
    final list = _list;
    if (list != null) {
      list.openNewDance();
    } else {
      unawaited(_newDanceOverEmbeddedView());
    }
    return true;
  }

  /// The narrow layout is showing an embedded view in place of the list, so
  /// the list cannot open the editor. Opens it here and lands the saved dance
  /// as the list's own New dance does, through [_onNewDance].
  Future<void> _newDanceOverEmbeddedView() async {
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const DanceEditorScreen()),
    );
    if (!mounted || id == null) return;
    await _onNewDance(id);
  }

  bool _importDances() {
    // Already importing, or committing one: nothing new to open.
    if (_importCommitInFlight || _detailMode == _DetailMode.importReview) {
      return true;
    }
    // The narrow layout keeps an embedded view showing across a breakpoint
    // change, in place of the list ([build]); swap it as the wide layout
    // would, rather than pushing a page over it.
    final embedded =
        _detailMode != _DetailMode.none &&
        _detailMode != _DetailMode.onlinePreview;
    if (_wide || embedded) {
      _onImport();
    } else {
      _pushImportRoute();
    }
    return true;
  }

  bool _focusSearch() => _list?.focusSearch() ?? false;

  /// Which non-dance view (if any) the wide-layout detail pane currently shows,
  /// instead of a [DanceDetailScreen] / the empty placeholder. The states are
  /// mutually exclusive: opening one clears the others. When [_DetailMode.none],
  /// the pane shows the selected dance (or the empty placeholder). Generalizes
  /// the earlier `_showImport` bool so the online preview is a first-class third
  /// state.
  _DetailMode _detailMode = _DetailMode.none;

  /// The import sources, resolved once and cached for the lifetime of this
  /// state. [defaultImportSources] builds fresh [ImportSource] instances on
  /// every call and [ImportSource] uses identity equality, so rebuilding the
  /// list on each access would leave the embedded [ImportReviewScreen]'s
  /// source dropdown showing nothing (its selected value would no longer match
  /// any entry in a freshly-built list).
  late final List<ImportSource> _importSources =
      widget.importSources ?? defaultImportSources();

  late final CallersBoxOnline _callersBox =
      widget.callersBoxOnline ?? CallersBoxOnline();
  late final ContraDbOnline _contraDb =
      widget.contraDbOnline ?? ContraDbOnline();
  late final PublishedCollectionService _publishedCollectionService =
      widget.publishedCollectionService ?? PublishedCollectionService();

  /// Resolves the online service for a given [source], so a tapped result / its
  /// preview is loaded and imported through the source it came from.
  OnlineSearchService _serviceFor(OnlineSource source) =>
      source == OnlineSource.contraDb ? _contraDb : _callersBox;

  /// Messenger for the detail pane. Snackbars from the online Import button must
  /// be shown here (not via the shell's own context, which sits above the two
  /// per-pane [ScaffoldMessenger]s and would find no Scaffold to attach to).
  final _detailMessengerKey = GlobalKey<ScaffoldMessengerState>();

  /// Identifies the single logical [DanceListScreen] across both
  /// [LayoutBuilder] branches (the narrow branch vs `_buildSplitPane`).
  ///
  /// Those branches place the list at structurally different tree positions
  /// (bare vs nested in `Row > SizedBox > ScaffoldMessenger`), so without a
  /// stable key Flutter treats a breakpoint crossing (e.g. a tablet rotation)
  /// as removing one Element and inserting a different one — discarding the
  /// list's State (its sort choice, search text, facets, and scroll position)
  /// even though it is logically the same screen (issue #895). A [GlobalKey]
  /// on the same widget in both branches makes Flutter *move* the existing
  /// Element (and its State) to the new position instead, mirroring
  /// [_detailMessengerKey] above.
  final _listKey = GlobalKey();
  final _importReviewKey = GlobalKey();
  final _customFieldsKey = GlobalKey();
  final _recentlyDeletedKey = GlobalKey();

  /// The currently previewed online dance in the detail pane, plus its
  /// loading/error state. Meaningful only while [_detailMode] is
  /// [_DetailMode.onlinePreview].
  OnlinePreview? _onlinePreview;
  bool _onlinePreviewLoading = false;
  String? _onlinePreviewError;

  /// The result whose record is being fetched, kept so a failed fetch can be
  /// retried from the pane without going back to the list and tapping again.
  OnlineSearchResultRow? _onlinePreviewRequest;
  int _onlineSeq = 0;

  /// Guards the direct-import commit so a rapid double-tap (or re-tap) of the
  /// preview Import button cannot commit the same plan twice.
  bool _importing = false;
  bool _importCommitInFlight = false;
  String? _reimportTargetId;
  DateTime? _reimportTargetUpdatedAt;
  DanceDetailData? _reimportPreview;
  ReimportFormChange? _reimportFormChange;

  /// Whether the user's own choice of something else for the detail pane may
  /// replace what is there. An open import with something to lose asks first,
  /// as its Close button does; one that is committing refuses.
  Future<bool> _mayReplacePane() async {
    if (_importCommitInFlight) return false;
    if (_detailMode != _DetailMode.importReview) return true;
    if (_importReviewKey.currentState case final ImportReviewCommands review) {
      return await review.confirmLeave() && mounted && !_importCommitInFlight;
    }
    return true;
  }

  Future<bool> _onSelectDance(String danceId) async {
    if (!await _mayReplacePane()) return false;
    _landOn(danceId, closeImport: true);
    return true;
  }

  /// Selects [danceId] and shows it in the detail pane, clearing any online
  /// preview.
  ///
  /// Unless [closeImport], an open import stays open over it, whatever step it
  /// is on, and closing the import shows the dance. That is for a dance that
  /// arrives without the user having chosen to leave the import: a new dance
  /// saved while it is open, or an online import or re-import that finishes
  /// after it was opened. The pane holds one thing under an import, so the
  /// latest to arrive is the one that shows: a dance here takes the place of a
  /// re-import preview waiting there ([_beginReimport]), and the other way
  /// round.
  void _landOn(String danceId, {bool closeImport = false}) {
    setState(() {
      _selectedDanceId = danceId;
      if (closeImport || _detailMode != _DetailMode.importReview) {
        _detailMode = _DetailMode.none;
      }
      _clearOnlinePreview();
    });
  }

  /// Called after a successful new-dance save, in either layout, to make the
  /// new dance the active one. Wide, it selects the dance so the detail pane
  /// shows it, through [_landOn], and has the list scroll to the dance's row
  /// ([DanceListCommands.revealDance]). Narrow, it pushes the dance's detail
  /// page, as a row tap and an online import do. It broadcasts nothing and
  /// reloads nothing: the list and the detail screen read the database
  /// directly, so the save reaches them on its own.
  ///
  /// The layout is read only after a frame. The editor's result arrives as it
  /// pops, while this shell, covered by the editor, has not been laid out since
  /// it opened: a window resized across [AppBreakpoints.split] meanwhile would
  /// otherwise land the dance the way the old layout expected.
  Future<void> _onNewDance(String danceId) async {
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    if (_wide) {
      _landOn(danceId);
      _list?.revealDance(danceId);
      return;
    }
    // Under the page about to cover it, the list finds the new dance, or says
    // that the search leaves it out (#3122 P7), for when the user comes back.
    _list?.revealDance(danceId);
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => DanceDetailScreen(
          danceId: danceId,
          onSaved: (id) => _list?.revealDance(id),
          onReimport: (target) => DanceReimportCoordinator(
            repos: RepositoriesScope.of(context),
            callersBox: _callersBox,
            contraDb: _contraDb,
            picker: widget.importPicker ?? pickImportFile,
          ).open(context, target),
        ),
      ),
    );
  }

  /// Wide layout: swap the detail pane over to the embedded import view.
  void _onImport() {
    // Already open: a re-import preview waiting under it stays.
    if (_detailMode == _DetailMode.importReview) return;
    setState(() {
      _detailMode = _DetailMode.importReview;
      _clearOnlinePreview();
    });
  }

  /// Wide layout: leave the embedded import view, returning to the previously
  /// selected dance (or the empty placeholder), or to the re-import preview
  /// that arrived while the import was open ([_beginReimport]).
  void _onImportClose() {
    setState(
      () => _detailMode = _reimportPreview == null
          ? _DetailMode.none
          : _DetailMode.onlinePreview,
    );
  }

  /// Narrow layout: push the import view as a full-screen route (it has its own
  /// Scaffold/AppBar). Mirrors how detail uses push-nav on narrow.
  void _pushImportRoute() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ImportReviewScreen(
          sources: _importSources,
          picker: widget.importPicker,
          fetcher: widget.urlFetcher,
          publishedCollectionService: _publishedCollectionService,
        ),
      ),
    );
  }

  Future<void> _onCustomFields() async {
    if (!await _mayReplacePane()) return;
    setState(() {
      _detailMode = _DetailMode.customFields;
      _clearOnlinePreview();
    });
  }

  Future<void> _onRecentlyDeleted() async {
    if (!await _mayReplacePane()) return;
    setState(() {
      _detailMode = _DetailMode.recentlyDeleted;
      _clearOnlinePreview();
    });
  }

  /// The list left online search ([DanceListScreen.onOnlineSearchOff]): a
  /// preview of one of its results goes with the results. A re-import
  /// preview, opened from a local dance, stays.
  void _onOnlineSearchOff() {
    if (_detailMode != _DetailMode.onlinePreview || _reimportPreview != null) {
      return;
    }
    // A preview still loading must not land after this.
    _onlineSeq++;
    setState(() {
      _detailMode = _DetailMode.none;
      _clearOnlinePreview();
    });
  }

  void _onDetailModeClose() {
    setState(() => _detailMode = _DetailMode.none);
  }

  /// Resets the online-preview sub-state. Call when leaving the online preview.
  void _clearOnlinePreview() {
    _onlinePreview = null;
    _onlinePreviewLoading = false;
    _onlinePreviewError = null;
    _onlinePreviewRequest = null;
    _reimportTargetId = null;
    _reimportTargetUpdatedAt = null;
    _reimportPreview = null;
    _reimportFormChange = null;
  }

  Future<void> _beginReimport(DanceDetailData detail) async {
    final messenger = _detailMessengerKey.currentState;
    try {
      final preview = await selectReimportDance(
        context,
        target: detail,
        repos: RepositoriesScope.of(context),
        callersBox: _callersBox,
        contraDb: _contraDb,
        picker: widget.importPicker ?? pickImportFile,
      );
      if (!mounted || preview == null) return;
      setState(() {
        _reimportTargetId = detail.dance.id;
        _reimportTargetUpdatedAt = detail.dance.updatedAt;
        _reimportPreview = preview;
        _reimportFormChange = reimportFormChange(detail.dance, preview.dance);
        _onlinePreview = null;
        _onlinePreviewLoading = false;
        _onlinePreviewError = null;
        // An import opened while the dance was being fetched stays open; the
        // preview shows once it closes ([_onImportClose]).
        if (_detailMode != _DetailMode.importReview) {
          _detailMode = _DetailMode.onlinePreview;
        }
      });
    } on UrlFetchException catch (error, stackTrace) {
      // Log-safe by construction: a typed reason plus status/timeout numbers.
      logCaughtError(
        error,
        stackTrace,
        source: 'collection_shell._beginReimport',
      );
      if (!mounted) return;
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            importErrorMessage(AppLocalizations.of(context), error),
          ),
        ),
      );
    } on DanceReimportFiguresUnavailableException catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'collection_shell._beginReimport',
      );
      if (!mounted) return;
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).danceReimportFiguresUnavailable,
          ),
        ),
      );
    } on DanceReimportJsonException catch (error) {
      logCaughtErrorTypeOnly(
        error,
        StackTrace.current,
        source: 'collection_shell._beginReimport',
      );
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            error.programBearing
                ? AppLocalizations.of(context).danceReimportProgramArchive
                : AppLocalizations.of(context).danceReimportInvalidJson,
          ),
        ),
      );
    } catch (error, stackTrace) {
      logCaughtErrorTypeOnly(
        error,
        stackTrace,
        source: 'collection_shell._beginReimport',
      );
      messenger?.showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).danceReimportSourceFailed),
        ),
      );
    }
  }

  Future<void> _commitReimport(DanceDetailData preview) async {
    final target = _reimportTargetId;
    final expectedUpdatedAt = _reimportTargetUpdatedAt;
    if (_importing || target == null || expectedUpdatedAt == null) return;
    _importing = true;
    try {
      final result = await replaceDanceChoreography(
        RepositoriesScope.of(context),
        targetDanceId: target,
        incoming: preview.dance,
        expectedUpdatedAt: expectedUpdatedAt,
      );
      if (!mounted) return;
      if (result == DanceReimportResult.replaced) {
        _landOn(target);
        _detailMessengerKey.currentState?.showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).danceReimported)),
        );
      } else {
        _detailMessengerKey.currentState?.showSnackBar(
          SnackBar(
            content: Text(
              result == DanceReimportResult.targetMissing
                  ? AppLocalizations.of(context).danceReimportTargetMissing
                  : AppLocalizations.of(context).danceReimportTargetChanged,
            ),
          ),
        );
      }
    } catch (error, stackTrace) {
      logCaughtErrorTypeOnly(
        error,
        stackTrace,
        source: 'collection_shell._commitReimport',
      );
      if (mounted) {
        _detailMessengerKey.currentState?.showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).danceReimportApplyFailed,
            ),
          ),
        );
      }
    } finally {
      _importing = false;
    }
  }

  /// Fetches the tapped online result's full record and shows it in the detail
  /// pane. Guarded by a sequence number so a slow fetch can't overwrite a newer
  /// selection.
  Future<void> _onSelectOnlineDance(OnlineSearchResultRow result) async {
    if (!await _mayReplacePane() || !mounted) return;
    final repos = RepositoriesScope.of(context);
    final l10n = AppLocalizations.of(context);
    final seq = ++_onlineSeq;
    setState(() {
      _selectedDanceId = null;
      _detailMode = _DetailMode.onlinePreview;
      // A re-import preview, showing or waiting under an import, goes too: the
      // pane would show it in place of this result, over another dance.
      _clearOnlinePreview();
      _onlinePreviewRequest = result;
      _onlinePreviewLoading = true;
    });
    try {
      final preview = await _serviceFor(
        result.source,
      ).loadPreview(repos, result);
      if (!mounted || seq != _onlineSeq) return;
      setState(() {
        _onlinePreview = preview;
        _onlinePreviewLoading = false;
      });
    } on UrlFetchException catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'collection_shell._onSelectOnlineDance',
      );
      if (!mounted || seq != _onlineSeq) return;
      setState(() {
        _onlinePreviewError = importErrorMessage(l10n, error);
        _onlinePreviewLoading = false;
      });
    } catch (error, stackTrace) {
      logCaughtErrorTypeOnly(
        error,
        stackTrace,
        source: 'collection_shell._onSelectOnlineDance',
      );
      if (!mounted || seq != _onlineSeq) return;
      setState(() {
        _onlinePreviewError = l10n.onlineLoadError(result.source.label);
        _onlinePreviewLoading = false;
      });
    }
  }

  /// Directly imports the previewed online dance into the local collection
  /// (dedup-aware) and, on success, lands the user on the now-persisted dance in
  /// the detail pane (a full [DanceDetailScreen], not the preview) so they need
  /// not hunt for it in the list. An exact re-import opens the existing matching
  /// dance when its id is known. Reports the outcome via a detail-pane snackbar.
  ///
  /// Navigating away from the preview also removes its Import button, so the
  /// commit can't be repeated; an [_importing] guard additionally blocks a rapid
  /// double-tap before the first commit resolves.
  Future<void> _importOnline(OnlinePreview preview) async {
    if (_importing) return;
    _importing = true;
    final messenger = _detailMessengerKey.currentState;
    final repos = RepositoriesScope.of(context);
    final l10n = AppLocalizations.of(context);
    try {
      final service = _serviceFor(preview.result.source);
      final result = await resolveAndImportOnline(
        context,
        service: service,
        repos: repos,
        preview: preview,
        l10n: l10n,
      );
      if (result == null) return; // cancelled, or the shell went away
      if (!mounted) return;
      final danceId = result.danceId;
      // Land on the imported dance ONLY for a single-dance import. This online
      // path is single-dance by construction; the explicit count guard ensures
      // the auto-open can never fire for a multi-dance result (those go through
      // ImportReviewScreen, which keeps its result summary + Done affordance).
      if (result.danceCount == 1 && danceId != null) {
        _landOn(danceId);
      }
      if (messenger != null) {
        showOnlineImportSnackBar(
          messenger,
          l10n: l10n,
          result: result,
          repos: repos,
          accessibleNavigation: MediaQuery.accessibleNavigationOf(context),
          // Undo took the new dance away: clear the pane if it still shows it.
          onDanceRemoved: () {
            if (mounted && _selectedDanceId == danceId) {
              setState(() => _selectedDanceId = null);
            }
          },
        );
      }
    } on UrlFetchException catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'collection_shell._importOnline',
      );
      if (!mounted) return;
      messenger?.showSnackBar(
        SnackBar(content: Text(importErrorMessage(l10n, error))),
      );
    } catch (error, stackTrace) {
      logCaughtErrorTypeOnly(
        error,
        stackTrace,
        source: 'collection_shell._importOnline',
      );
      if (!mounted) return;
      messenger?.showSnackBar(SnackBar(content: Text(l10n.onlineImportError)));
    } finally {
      _importing = false;
    }
  }

  /// Called by the embedded [DanceDetailScreen] after a successful soft-delete.
  /// Clears the selection; the list removes the dance from its own stream.
  void _onDetailDeleted() {
    setState(() => _selectedDanceId = null);
  }

  /// Called by the embedded [DanceDetailScreen] when the Undo snackbar restores
  /// a dance.
  ///
  /// Now a no-op, and deliberately kept rather than removed from
  /// [DanceDetailScreen]'s contract: the restore is a database write, so the
  /// list's stream reinstates the row without being told. The callback stays
  /// because the detail screen has no other way to say "I restored something"
  /// and a future consumer may need to know.
  void _onDetailRestored() {}

  /// Called by the embedded [DanceDetailScreen] after duplication.
  /// Selects the new id and scrolls the list to it once the copy reaches the
  /// list through its own stream.
  void _onNavigateTo(String danceId) {
    _landOn(danceId);
    _list?.revealDance(danceId);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _wide = AppBreakpoints.showsSplit(context, constraints.maxWidth);
        if (_wide) {
          return _buildSplitPane();
        }
        // Narrow: standard single-pane list with existing push navigation.
        // Import pushes its own full-screen route (there is no detail pane); the
        // list likewise pushes its own preview route for online results (its
        // onSelectOnlineDance is left null), sharing the online service so the
        // same seam is used in tests.
        if (_detailMode != _DetailMode.none &&
            _detailMode != _DetailMode.onlinePreview) {
          // Keep an active detail mode mounted across a breakpoint change.
          // Embedded screens own their transient state, so replacing one with
          // the narrow list would discard its current context.
          return _buildDetailPane();
        }
        return DanceListScreen(
          key: _listKey,
          isActive: widget.isActive,
          onNewDance: _onNewDance,
          onImport: _pushImportRoute,
          // Narrow shows no preview pane, but one kept from the wide layout
          // would come back on widening.
          onOnlineSearchOff: _onOnlineSearchOff,
          callersBoxOnline: _callersBox,
          contraDbOnline: _contraDb,
        );
      },
    );
  }

  Widget _buildSplitPane() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Each pane gets its own ScaffoldMessenger so snackbars from the list
        // (e.g. swipe-to-delete) and the detail pane (delete/undo/import) appear
        // in the correct pane and are never duplicated across both.
        SizedBox(
          width: CollectionShell.listPaneWidth,
          child: AppScaffoldMessenger(
            child: DanceListScreen(
              key: _listKey,
              isActive: widget.isActive,
              onSelectDance: _onSelectDance,
              onNewDance: _onNewDance,
              selectedDanceId: _selectedDanceId,
              onImport: _onImport,
              onCustomFields: _onCustomFields,
              onRecentlyDeleted: _onRecentlyDeleted,
              onSelectOnlineDance: _onSelectOnlineDance,
              selectedOnlineId: _onlinePreview?.result.id,
              onOnlineSearchOff: _onOnlineSearchOff,
              callersBoxOnline: _callersBox,
              contraDbOnline: _contraDb,
            ),
          ),
        ),
        const VerticalDivider(width: 1, thickness: 1),
        Expanded(
          child: AppScaffoldMessenger(
            key: _detailMessengerKey,
            child: _buildDetailPane(),
          ),
        ),
      ],
    );
  }

  /// The wide-layout detail pane. Shows, in precedence order: the online preview
  /// (with its loading/error sub-states) when [_detailMode] is
  /// [_DetailMode.onlinePreview]; the embedded import review when
  /// [_DetailMode.importReview]; otherwise the selected [DanceDetailScreen], or
  /// the empty-state placeholder when nothing is selected.
  Widget _buildDetailPane() {
    switch (_detailMode) {
      case _DetailMode.onlinePreview:
        {
          if (_onlinePreviewLoading) {
            return const Scaffold(
              body: Center(
                child: CircularProgressIndicator(
                  key: ValueKey('online-preview-loading'),
                ),
              ),
            );
          }
          if (_onlinePreviewError != null) {
            return Scaffold(
              body: LoadErrorView(
                key: const ValueKey('online-preview-error'),
                icon: LoadErrorView.errorGlyph(context),
                message: _onlinePreviewError!,
                // Retrying is refused while a direct import is committing, so
                // the button leaves then rather than pressing to no effect.
                onRetry: _importCommitInFlight || _onlinePreviewRequest == null
                    ? null
                    : () => _onSelectOnlineDance(_onlinePreviewRequest!),
                onBack: () => setState(() {
                  _detailMode = _DetailMode.none;
                  _clearOnlinePreview();
                }),
              ),
            );
          }
          final preview = _onlinePreview;
          final reimportPreview = _reimportPreview;
          if (reimportPreview != null) {
            return DanceDetailScreen.preview(
              key: ValueKey('reimport-preview-${_reimportTargetId!}'),
              data: reimportPreview,
              importNotice: danceReimportNotice(
                AppLocalizations.of(context),
                _reimportFormChange,
              ),
              onImport: () => _commitReimport(reimportPreview),
            );
          }
          if (preview != null) {
            return DanceDetailScreen.preview(
              key: ValueKey('online-preview-${preview.result.id}'),
              data: preview.detail,
              onImport: () => _importOnline(preview),
            );
          }
        }
        // No explicit fall-through in Dart 3; an empty preview state falls out
        // of the switch to the selected-dance / empty-pane logic below.
        break;
      case _DetailMode.importReview:
        return ImportReviewScreen(
          // GlobalKey preserves the review when a responsive layout moves it
          // between the split detail pane and the narrow surface.
          key: _importReviewKey,
          sources: _importSources,
          picker: widget.importPicker,
          fetcher: widget.urlFetcher,
          publishedCollectionService: _publishedCollectionService,
          onClose: _onImportClose,
          isActive: widget.isActive,
          onCommitStateChanged: (active) {
            _importCommitInFlight = active;
          },
        );
      case _DetailMode.customFields:
        return CustomFieldsScreen(
          key: _customFieldsKey,
          onClose: _onDetailModeClose,
        );
      case _DetailMode.recentlyDeleted:
        return RecentlyDeletedScreen.dances(
          key: _recentlyDeletedKey,
          onClose: _onDetailModeClose,
        );
      case _DetailMode.none:
        break;
    }
    final selectedId = _selectedDanceId;
    if (selectedId != null) {
      return DanceDetailScreen(
        // Keyed on the dance id so the pane fully resets when the selection
        // changes — a fresh subscription, and a clean canonical/dialect
        // toggle. Note the key changes only with the *selection*: an edit to
        // the dance already shown does not re-create this pane, so nothing
        // here carries that edit into it. What does is the pane's own watch on
        // the database (#768); this key is why it needs one.
        key: ValueKey('detail-$selectedId'),
        danceId: selectedId,
        onDeleted: _onDetailDeleted,
        onRestored: _onDetailRestored,
        onNavigateTo: _onNavigateTo,
        onReimport: _beginReimport,
        // An edit can take the dance out of the results: the list says so.
        onSaved: (id) => _list?.revealDance(id),
      );
    }
    return const _EmptyDetailPane();
  }
}

/// The mutually-exclusive non-dance views the wide-layout detail pane can show.
/// [none] means the pane shows the selected dance (or the empty placeholder).
enum _DetailMode {
  none,
  importReview,
  onlinePreview,
  customFields,
  recentlyDeleted,
}

/// Placeholder shown in the detail pane before the user selects a dance.
class _EmptyDetailPane extends StatelessWidget {
  const _EmptyDetailPane();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: EmptyState(
        icon: BrandMark(
          size: 64,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        title: l10n.collectionSplitEmptyTitle,
        body: l10n.collectionSplitEmptySubtitle,
      ),
    );
  }
}
