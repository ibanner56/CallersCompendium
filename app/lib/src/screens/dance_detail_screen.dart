import 'dart:async';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../widgets/bar_timing.dart';
import '../data/user_figures_scope.dart';
import '../data/dance_side_panel_scope.dart';
import '../data/active_dialect_scope.dart';
import '../data/calling_card_settings_scope.dart';
import '../data/canonical_discouraged_terms_scope.dart';
import '../data/check_choreography_scope.dart';
import '../data/choreography_check.dart';
import '../data/collection_filter_scope.dart';
import '../data/dance_share_fields_scope.dart';
import '../data/dialect_library_scope.dart';
import '../data/display_defaults.dart';
import '../data/formation_colors_scope.dart';
import '../data/numbered_part_headings_scope.dart';
import '../data/related_dance_links.dart';
import '../data/repositories_scope.dart';
import '../data/require_event_date_for_history_scope.dart';
import '../data/calling_history_tracking_scope.dart';
import '../data/require_performed_for_history_scope.dart';
import '../data/track_history_for_all_callers_scope.dart';
import '../data/venue_call_count_scope.dart';
import '../diagnostics/error_log.dart';
import '../export/json_export.dart';
import '../export/share_file.dart';
import '../search/dance_detail_data.dart';
import '../search/facet_labels.dart';
import '../theme/app_shapes.dart';
import '../theme/app_theme_extension.dart';
import '../theme/app_spacing.dart';
import '../utils/confirm_delete.dart';
import '../utils/launch_external_url.dart';
import '../utils/license_label.dart';
import '../utils/undo_snack_bar.dart';
import '../widgets/add_to_program_sheet.dart';
import '../widgets/command_palette.dart';
import '../widgets/dance_export_actions.dart';
import '../widgets/dance_export_menu.dart';
import '../widgets/dance_row_chip_line.dart';
import '../widgets/dialect_quick_switch.dart';
import '../widgets/setting_link_line.dart';
import 'settings/settings_links.dart';
import '../widgets/choreography_check_chip.dart';
import '../widgets/colour_dance_theme.dart';
import '../widgets/figure_table.dart';
import '../widgets/formation_color_badge.dart';
import '../widgets/load_error_view.dart';
import '../widgets/program_status_chip.dart';
import '../widgets/selectable_content.dart';
import '../widgets/skeleton.dart';
import '../widgets/tag_chip.dart';
import 'dance_detail/calling_history_section.dart';
import 'dance_editor_screen.dart';
import 'perform_dance_screen.dart';
import 'program_summary_screen.dart';
import '../widgets/provenance_labels.dart';
import '../theme/app_breakpoints.dart';
import '../theme/state_fills.dart';
import '../widgets/adaptive_fab.dart';

/// Dance detail / card (`docs/design/ux.md` §2): header (title, authors,
/// formation, meter and key, hook, tags, status banner, provenance line), a
/// figure table grouped by derived section with a canonical ⇄ dialect toggle,
/// and the calling notes / links / custom-field sections. The Edit action opens the
/// [DanceEditorScreen] (roadmap 3.3).
///
/// [onRestored] is called (if provided) when the user taps the Undo action
/// on the delete snackbar — allowing the caller (e.g. the Collection screen)
/// to reload its list so the restored dance reappears immediately.
///
/// [onDeleted] is called (if provided) instead of [Navigator.pop] when a
/// delete is confirmed — used by [CollectionShell] when this screen is
/// embedded in the split-pane detail pane rather than pushed as a route.
///
/// [onNavigateTo] is called (if provided) instead of [Navigator.pushReplacement]
/// when the user duplicates a dance — used by [CollectionShell] to update the
/// selected dance id in the detail pane without a route push.
class DanceDetailScreen extends StatefulWidget {
  const DanceDetailScreen({
    super.key,
    required this.danceId,
    this.onRestored,
    this.onDeleted,
    this.onNavigateTo,
    this.onReimport,
    this.onSaved,
    this.readOnly = false,
    this.onPreviewNavigate,
    this.jsonExportDelivery,
    this.shareInvoker,
    this.pdfLayouter,
    this.onClose,
  }) : previewData = null,
       onImport = null,
       importNotice = null;

  /// Preview mode for a **non-persisted** dance (e.g. an online Caller's Box
  /// search result before it is imported). Renders [data] directly with the
  /// same body as a saved dance, but hides the collection-only actions (dialect
  /// switch, Perform, Export, Duplicate, Add-to-program, Delete) and the calling
  /// history, and swaps the Edit FAB for an **Import** FAB wired to [onImport].
  const DanceDetailScreen.preview({
    super.key,
    required DanceDetailData data,
    required this.onImport,
    this.importNotice,
  }) : danceId = null,
       previewData = data,
       onRestored = null,
       onDeleted = null,
       onNavigateTo = null,
       onReimport = null,
       onSaved = null,
       readOnly = false,
       onPreviewNavigate = null,
       onClose = null,
       jsonExportDelivery = null,
       shareInvoker = null,
       pdfLayouter = null;

  /// Read-only presentation for an online result. Unlike [preview], this
  /// intentionally exposes neither an import nor any collection mutation.
  const DanceDetailScreen.readOnlyPreview({
    super.key,
    required DanceDetailData data,
    this.onPreviewNavigate,
    this.onClose,
  }) : danceId = null,
       previewData = data,
       onImport = null,
       importNotice = null,
       onRestored = null,
       onDeleted = null,
       onNavigateTo = null,
       onReimport = null,
       onSaved = null,
       readOnly = true,
       jsonExportDelivery = null,
       shareInvoker = null,
       pdfLayouter = null;

  /// Id of the persisted dance to load, or `null` in preview mode (see
  /// [DanceDetailScreen.preview]).
  final String? danceId;

  /// In-memory detail data to render instead of loading from the database.
  /// Non-null only in preview mode.
  final DanceDetailData? previewData;

  /// Called when the preview-mode Import FAB is tapped. Non-null only in
  /// preview mode; the caller performs the direct import (and its snackbar /
  /// collection refresh).
  final Future<void> Function()? onImport;

  /// A notice shown above a preview's details: what importing it changes on
  /// a saved dance that the preview cannot show, such as a re-import that
  /// changes the dance's form (`danceReimportNotice`). Preview mode only.
  final String? importNotice;

  /// Hides mutation affordances while retaining the detail body. A persisted
  /// read-only view may still expose [onReimport] as its sole mutation.
  final bool readOnly;

  /// Replaces this read-only preview with a linked saved dance preview.
  final void Function(String danceId)? onPreviewNavigate;

  /// Closes an embedded detail view instead of popping the surrounding route.
  final VoidCallback? onClose;

  /// Optional callback invoked after a soft-delete is undone (restored).
  /// The Collection screen passes `() => _boot()` here so the list reloads.
  final VoidCallback? onRestored;

  /// Optional callback invoked after a soft-delete is confirmed. When set
  /// (split-pane embedded mode), the parent handles navigation; when null
  /// (routed mode), [Navigator.pop] with `true` is used instead.
  final VoidCallback? onDeleted;

  /// Optional callback invoked with a [danceId] when navigation to a different
  /// dance is needed (e.g. after duplication). When set (split-pane mode), the
  /// parent updates the selected id; when null (routed mode), the screen uses
  /// [Navigator.pushReplacement] instead.
  final void Function(String danceId)? onNavigateTo;

  /// Opens the owner-controlled re-import flow for this saved dance. The list
  /// owns routed navigation; the collection shell owns its split-pane preview.
  final Future<void> Function(DanceDetailData detail)? onReimport;

  /// Called with the dance's id after its editor saves it, so the list it was
  /// opened from can say when the search no longer lists it (#3122 P7).
  final ValueChanged<String>? onSaved;

  /// Shared JSON delivery seam for exports in both layouts. Its
  /// `saveInvoker` also receives the `.ccshare` bundle where
  /// [isBundleShareUnsupported] (Linux) turns "Share dance file" into Save As.
  final JsonExportDelivery? jsonExportDelivery;

  /// Overrides the OS share sheet for text and `.ccshare` file shares in both
  /// layouts (the latter is Save As where
  /// [isBundleShareUnsupported] is true).
  /// Defaults to [SharePlus.instance.share]; tests use it to force a failure.
  final ShareInvoker? shareInvoker;

  /// Overrides the OS print/save dialog for PDF exports in both layouts.
  /// Defaults to [Printing.layoutPdf]; tests use it to force a failure.
  final PdfLayouter? pdfLayouter;

  @override
  State<DanceDetailScreen> createState() => _DanceDetailScreenState();
}

class _DanceDetailScreenState extends State<DanceDetailScreen> {
  late CompendiumRepositories _repos;

  /// The live record (issue #768), and whether it has arrived yet.
  ///
  /// Two fields rather than one nullable, because `null` is a real value here:
  /// the dance may not exist, or may have been deleted while this screen is
  /// open. Without [_loaded], "still loading" and "loaded, no such dance" are
  /// the same state and the screen renders its not-found message during the
  /// first frame of every open.
  DanceDetailData? _data;
  bool _loaded = false;

  /// Whether the last read failed, as opposed to finding no such dance.
  /// Only meaningful once [_loaded]; a data event clears it.
  bool _loadFailed = false;

  /// Re-entrancy guard for [_delete]; see the note there.
  bool _deleting = false;

  /// The live subscription, and the id it was opened for.
  ///
  /// Held in the State and opened once — never built in [build], which would
  /// re-subscribe and re-query on every frame. Replaced only when the id
  /// changes, which is what [didUpdateWidget] checks.
  StreamSubscription<DanceDetailData?>? _dataSub;
  String? _subscribedId;

  /// Whether the one-shot start sequence has run. Distinct from [_loaded]:
  /// this is set before the settings seed is awaited, so a second
  /// [didChangeDependencies] cannot start it twice.
  bool _started = false;

  /// Whether this screen is rendering a non-persisted preview dance (online
  /// Caller's Box result) rather than a saved one. Guards all collection-only
  /// behavior (loading, reload-on-setting-change, app-bar actions, delete/etc).
  bool get _isPreview => widget.previewData != null;

  bool get _isReadOnly => widget.readOnly;

  /// The last-seen value of the "require mark-performed for calling history"
  /// setting (ROADMAP G.2). Tracked so [didChangeDependencies] can reload the
  /// calling history when the setting is toggled while this screen is open.
  bool _requirePerformedForHistory = false;

  /// The last-seen value of the "require an event date" calling-history
  /// setting, tracked like [_requirePerformedForHistory].
  bool _requireEventDateForHistory = false;
  CallingHistoryTracking _tracking = CallingHistoryTracking.defaults;

  /// The last-seen value of the "track calling history for all callers" setting
  /// (issue #583). Tracked so [didChangeDependencies] can reload the calling
  /// history when the setting is toggled while this screen is open.
  bool _trackHistoryForAllCallers = false;
  int _venueCallCount = kVenueCallCountDefault;

  /// When `false` the figure table renders in the user's active dialect;
  /// when `true` it renders canonical role/move tokens. The toggle is hidden
  /// when the dialect chosen for the dance's form is already
  /// [Dialect.canonical] and no figure the dance borrows has its home form's
  /// own words ([_borrowsRewordedFigure], ADR-010 §4.7).
  ///
  /// Seeded from the saved default dance-detail rendering (ROADMAP G.6b) on
  /// first load; the in-view toggle overrides it for this session.
  bool _canonicalView = false;
  bool _canonicalFigureTextEnabled = false;

  /// Whether the user has flipped the in-view canonical⇄dialect toggle this
  /// session. Guards the saved-default seed against clobbering a user change
  /// (mirrors the settings-screen load-vs-toggle race guard).
  bool _canonicalUserSet = false;

  /// For prose and formation labels only; the dance's figures go to
  /// `UserFiguresScope.rendererOf`, which shows uses of the user's own
  /// figures live (#1023).
  static final FigureRenderer _proseRenderer = FigureRenderer(
    shippedTaxonomies.anyForm,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Preview mode renders in-memory data directly and reads no scopes (repos,
    // calling-history setting) — none of the collection-only paths apply, and
    // in particular it opens no stream: a non-persisted dance has no row for a
    // watcher to watch.
    if (_isPreview) {
      if (!_loaded) {
        _data = widget.previewData;
        _loaded = true;
      }
      return;
    }
    // The calling-history settings are passed straight down to
    // [CallingHistorySection], which rebuilds its query when any changes.
    // didChangeDependencies is always followed by a build, so keeping the
    // fields current is all that is needed — toggling a setting no longer
    // reloads this whole screen to re-run one query (issue #768).
    _requirePerformedForHistory = RequirePerformedForHistoryScope.of(context);
    _requireEventDateForHistory = RequireEventDateForHistoryScope.of(context);
    _tracking = callingHistoryTrackingOf(context);
    _trackHistoryForAllCallers = TrackHistoryForAllCallersScope.of(context);
    _venueCallCount = VenueCallCountScope.of(context);
    if (!_started) {
      _started = true;
      _repos = RepositoriesScope.of(context);
      unawaited(_start());
    }
  }

  @override
  void didUpdateWidget(DanceDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Re-subscribe when the id changes, so the stream never outlives the
    // question it was opened to answer.
    //
    // Whether any caller does this is not something this widget can know, and
    // an earlier version of this comment asserted that none did — a claim about
    // other files' navigation and keying, which is exactly the shape that goes
    // stale silently. What it is here for is local and checkable: without it a
    // rebuild with a new id would render one dance while subscribed to another,
    // which is worse than either staleness or churn.
    if (!_isPreview && _started && widget.danceId != oldWidget.danceId) {
      _loaded = false;
      _loadFailed = false;
      _data = null;
      _subscribe();
    }
  }

  void _retryLoad() {
    setState(() {
      _loaded = false;
      _loadFailed = false;
    });
    _subscribe();
  }

  /// Seeds the rendering preference, then opens the live subscription.
  ///
  /// Ordered, not concurrent: the seed decides how the figure table renders, so
  /// running it after the first record arrived would render the body once in
  /// the wrong dialect and then flip it.
  Future<void> _start() async {
    await _seedCanonicalDefault();
    if (!mounted) return;
    _subscribe();
  }

  /// Reads the canonical-text gate and saved default dance-detail rendering
  /// (ROADMAP G.6b) once per mount and seeds [_canonicalView] from them.
  ///
  /// **One-shot, and outside the stream.** This is a preference, not part of
  /// the record: it decides the initial state of a control the user can then
  /// flip. Re-reading it on every emit would cost a query per write for a value
  /// that changes only when the user changes a preference or restores a backup;
  /// watching the table it lives in is worse still, because an unrelated editor
  /// autosaves into that table on a debounce while the user types.
  ///
  /// It was previously re-read on each reload, guarded by [_canonicalUserSet] —
  /// incidental to being inside the load rather than a designed refresh, since
  /// nothing bumped the old channel for a preference write either. A change
  /// made while this screen is open is picked up the next time it opens, as it
  /// was before.
  ///
  /// The [_canonicalUserSet] guard is kept regardless, because this now runs
  /// concurrently with nothing but is still awaited before the body renders;
  /// it mirrors the settings-screen load-vs-toggle race guard. A settings
  /// read/decode failure must not fail the whole screen — fall back silently to
  /// the historical active-dialect rendering.
  Future<void> _seedCanonicalDefault() async {
    if (_canonicalUserSet) return;
    try {
      await initializeCanonicalFigureTextGate(_repos.settings);
      final storedGate = await _repos.settings.get(kCanonicalFigureTextKey);
      final storedRendering = await _repos.settings.get(
        kDefaultDanceDetailRenderingKey,
      );
      if (!_canonicalUserSet) {
        _canonicalFigureTextEnabled = storedGate is bool && storedGate;
        _canonicalView =
            _canonicalFigureTextEnabled &&
            danceDetailRenderingFromStored(storedRendering) ==
                DanceDetailRendering.canonical;
      }
    } catch (_) {
      // diagnostics: silent — rendering preference read failed; keeps historical default (active dialect).
    }
  }

  /// Opens (or reopens) the live subscription for the current id.
  ///
  /// The previous subscription is replaced **synchronously** and cancelled
  /// afterwards, rather than awaited first. Awaiting first leaves a window in
  /// which two calls can both read the same `_dataSub`, both replace it, and
  /// leak whichever assignment lost. Nothing reaches that window today — it
  /// needs an id change while the preference seed is still pending — but the
  /// ordering costs nothing and removes the case rather than relying on no
  /// caller finding it.
  void _subscribe() {
    final danceId = widget.danceId!;
    final previous = _dataSub;
    _subscribedId = danceId;
    _dataSub = DanceDetailData.watch(_repos, danceId).listen(
      (data) {
        if (!mounted || _subscribedId != danceId) return;
        setState(() {
          _data = data;
          _loaded = true;
          _loadFailed = false;
        });
      },
      // A stream error means the record could not be re-read — a failing query,
      // a database closed under us. Rendered as its own "couldn't load" body
      // with Try again, apart from the not-found body: telling the caller their
      // dance is gone when it merely failed to read would be wrong. It is
      // still logged, so "the dance won't open" reaches the diagnostic log
      // (issue #963).
      //
      // `logCaughtError` rather than the type-only variant: this is our own
      // local database, not untrusted network or parse content being echoed
      // back, which is the case that variant exists for.
      //
      // `cancelOnError: false`, so a failure does not tear down the
      // subscription — the next write re-runs the load and the screen recovers
      // on its own, where a failed one-shot future stayed failed until
      // something forced a reload.
      onError: (Object error, StackTrace stackTrace) {
        logCaughtError(
          error,
          stackTrace,
          source: 'dance_detail_screen._subscribe',
        );
        if (!mounted || _subscribedId != danceId) return;
        setState(() {
          _data = null;
          _loaded = true;
          _loadFailed = true;
        });
      },
      cancelOnError: false,
    );
    unawaited(previous?.cancel());
  }

  @override
  void dispose() {
    unawaited(_dataSub?.cancel());
    super.dispose();
  }

  /// Human-readable difficulty label for the export card, combining the
  /// ordered difficulty level with the [Dance.mixedLevel] flag. Returns `null`
  /// when neither is set so the export omits the Level line.
  static String? _levelLabel(
    AppLocalizations l10n,
    Dance dance,
    DifficultyLevel? difficultyLevel,
  ) {
    final base = difficultyLevel == null
        ? null
        : danceLevelLabel(l10n, difficultyLevel);
    if (base != null) {
      return dance.mixedLevel ? l10n.exportLevelWithMixed(base) : base;
    }
    return dance.mixedLevel ? l10n.exportLevelMixedOnly : null;
  }

  /// Opens the full-screen large-print [PerformDanceScreen] for this dance,
  /// passing a renderer that shows uses of the user's own figures live and
  /// the already-resolved author names.
  Future<void> _perform(DanceDetailData detail) async {
    // Resolved before the push: the route may rebuild after this screen has
    // gone, when its context can no longer be read.
    final renderer = UserFiguresScope.rendererOf(context);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        // Ctrl-K is suppressed while this route is open ([performRouteName]).
        settings: const RouteSettings(name: performRouteName),
        builder: (_) => PerformDanceScreen(
          dance: detail.dance,
          renderer: renderer,
          authorNames: detail.authorNames,
          interpreterNames: detail.interpreterNames,
          difficultyLevel: detail.difficultyLevel,
        ),
      ),
    );
  }

  Future<void> _openEditor() async {
    final saved = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => DanceEditorScreen(danceId: widget.danceId!),
      ),
    );
    if (saved != null) widget.onSaved?.call(saved);
    // Nothing to reload: a save writes `dances`, which this screen watches, so
    // the edit arrives on its own — with no broadcast to remember and no
    // dependence on a scope being mounted. Reloading here as well would load
    // twice for one edit (issue #340).
  }

  /// Opens another dance's detail — from an auto cross-reference link in the
  /// hook / calling notes, or from a `relatedDance` link row. Both route here
  /// so the two kinds of dance-to-dance link behave identically (issue #768).
  ///
  /// Nothing is reloaded when the pushed screen pops, and that is now correct
  /// rather than the gap it once was. The pushed screen can edit, duplicate or
  /// delete the dance it shows, and this screen renders that dance's title in
  /// its cross-reference and related-link rows — but all three write `dances`,
  /// which this screen watches, so each arrives on its own.
  ///
  /// The `bool` result is still consumed by the routes that pop into a list;
  /// this screen simply no longer needs it, so it is not awaited for its value.
  Future<void> _openDance(String danceId) async {
    final onPreviewNavigate = widget.onPreviewNavigate;
    if (onPreviewNavigate != null) {
      onPreviewNavigate(danceId);
      return;
    }
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => DanceDetailScreen(
          danceId: danceId,
          onReimport: widget.onReimport,
          onSaved: widget.onSaved,
        ),
      ),
    );
  }

  /// Duplicates the dance, appends " (copy)" to the copy's title (since
  /// [Dance.duplicate] preserves the original title verbatim), then navigates
  /// to the new copy's detail screen. In routed mode, uses
  /// [Navigator.pushReplacement]; in embedded split-pane mode, calls
  /// [widget.onNavigateTo] so the parent shell updates the selected id.
  Future<void> _duplicate() async {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now().toUtc();
    // The "(copy)" suffix is persisted into the copy's title so the duplicate
    // is visually distinct in the list. It is applied in the same write that
    // creates the copy, not by a second update afterwards.
    final copy = await duplicateDanceWithRelatedLinks(
      _repos,
      id: widget.danceId!,
      newId: uuidV4(),
      now: now,
      copyTitle: l10n.commonDuplicateTitleSuffix,
    );
    if (!mounted) return;
    if (widget.onNavigateTo != null) {
      // Embedded (split-pane) mode: let the shell display the new dance.
      widget.onNavigateTo!(copy.id);
    } else {
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => DanceDetailScreen(
            danceId: copy.id,
            onReimport: widget.onReimport,
            onSaved: widget.onSaved,
          ),
        ),
      );
    }
  }

  /// Soft-deletes the dance immediately and shows an "Undo" snackbar that
  /// calls [DanceRepository.restore] if tapped. In routed mode (no [onDeleted]
  /// callback), pops back to the list with `true` so the caller can reload.
  /// In embedded split-pane mode ([onDeleted] is set), calls that callback
  /// instead of popping (the screen is not on the Navigator stack).
  /// [widget.onRestored] is called on undo so the Collection can re-display
  /// the dance without requiring user-initiated navigation.
  ///
  /// Note: the snackbar is shown BEFORE [onDeleted] or pop so the current
  /// Scaffold is still registered with its [ScaffoldMessenger] when the
  /// snackbar is enqueued. In split-pane mode, this ensures the snackbar
  /// appears in the detail pane rather than being lost on unmount.
  Future<void> _delete() async {
    if (_deleting) return;
    final l10n = AppLocalizations.of(context);
    final title = _data?.dance.title ?? l10n.danceScreenTitle;
    // Re-entrancy guard: a second tap that lands while the soft-delete is
    // still awaiting would run the whole method again — a second write and a
    // second `pop()`. The second pop targets the route *underneath* (the first
    // is already popping), and on a phone that is the shell root, so it
    // empties the navigator with no exception: a blank app.
    setState(() => _deleting = true);
    var deleted = false;
    try {
      // ROADMAP G.7: optional confirm dialog before the (still-undoable) delete.
      if (!await confirmDeleteIfEnabled(context, itemLabel: title)) return;
      if (!mounted) return;
      final now = DateTime.now().toUtc();
      await _repos.dances.softDelete(widget.danceId!, at: now);
      if (!mounted) return;
      deleted = true;
      // Capture ScaffoldMessengerState before any navigation/callback so we
      // don't read a deactivating context after the widget is removed.
      final messenger = ScaffoldMessenger.of(context);
      final accessibleNavigation = MediaQuery.accessibleNavigationOf(context);
      // Show the snackbar first so the Scaffold is still in the tree when the
      // messenger enqueues it — then notify the parent (which may unmount this
      // widget) or pop the route.
      showUndoSnackBar(
        messenger,
        key: const ValueKey('deleted-snackbar'),
        message: l10n.commonDeletedSnack(title),
        undoLabel: l10n.commonUndo,
        undoFailedMessage: l10n.commonUndoFailed,
        accessibleNavigation: accessibleNavigation,
        onUndo: () async {
          await _repos.dances.restore(
            widget.danceId!,
            at: DateTime.now().toUtc(),
          );
          widget.onRestored?.call();
        },
      );
      if (widget.onDeleted != null) {
        // Embedded (split-pane) mode: notify the parent; no route to pop.
        widget.onDeleted!.call();
      } else {
        // Routed mode: pop with true so the list screen can reload.
        Navigator.of(context).pop(true);
      }
    } finally {
      // Once the delete has gone through the route is on its way out (or the
      // parent is replacing this pane), so the control stays disabled;
      // declined or failed deletes re-enable it.
      if (!deleted && mounted) setState(() => _deleting = false);
    }
  }

  /// Opens the shared "Add to program" sheet (`showAddToProgramSheet`) so this
  /// dance can be appended to an existing program or seed a new one. The flow
  /// (and its snackbars) is shared with the Collection list's row action menu.
  ///
  /// Nothing is reloaded when the sheet closes, and that is now correct rather
  /// than the gap-1 bug it once was (issue #768: this was expression-bodied and
  /// returned the sheet's future without awaiting or reloading, so the
  /// **Calling history** section kept the pre-add data). The section watches
  /// `program_slots` itself, so the sheet's write reaches it directly — with no
  /// broadcast to remember, and no dependence on a scope being mounted.
  Future<void> _addToProgram(String danceTitle) => showAddToProgramSheet(
    context,
    repositories: _repos,
    danceId: widget.danceId!,
    danceTitle: danceTitle,
  );

  // --- App-bar actions -------------------------------------------------------
  // The dance-detail bar carries more affordances than a bar can hold (dialect
  // switch, Perform, Share, Duplicate, Add-to-program, Re-import, Delete, plus
  // the Edit FAB). At every width Duplicate, Re-import and Delete (last) and
  // the dialect choice live in an overflow menu. Below [AppBreakpoints.compact]
  // (Material 3's compact window-size-class cutoff) the Share actions fold
  // into it too and Perform is an icon; at or above it Perform is a labelled
  // button and Share stays on the bar. Every action keeps its key,
  // tooltip/label and behaviour in both layouts.

  Widget _performButton(DanceDetailData detail) {
    final l10n = AppLocalizations.of(context);
    return IconButton(
      key: const ValueKey('perform-dance'),
      tooltip: l10n.dancePerformTooltip,
      icon: const Icon(Icons.slideshow),
      onPressed: () => _perform(detail),
    );
  }

  Widget _addToProgramButton(DanceDetailData detail) {
    final l10n = AppLocalizations.of(context);
    return IconButton(
      key: const ValueKey('add-dance-to-program'),
      tooltip: l10n.commonAddToProgram,
      icon: const Icon(Icons.playlist_add),
      onPressed: () => _addToProgram(detail.dance.title),
    );
  }

  /// The dialect [detail]'s dance is shown and exported in: [active], with
  /// lark and robin for the roles when the dance's choreographer asked for
  /// them (`dialectForDance`). [active] itself when nothing is set aside.
  Dialect _danceDialect(DanceDetailData detail, Dialect active) =>
      dialectForDance(
        active,
        title: detail.dance.title,
        authorNames: detail.authorNames,
      );

  DanceExportMenu _exportMenu(BuildContext context, DanceDetailData detail) {
    final l10n = AppLocalizations.of(context);
    final dialect = _danceDialect(
      detail,
      ActiveDialectScope.of(context).wordingForDance(detail.dance),
    );
    final canonicalDiscouragedTerms = CanonicalDiscouragedTermsScope.of(
      context,
    );
    return DanceExportMenu(
      dance: detail.dance,
      dialect: dialect,
      authorNames: detail.authorNames,
      interpreterNames: detail.interpreterNames,
      formationLabel: _formationDisplayLabel(
        l10n,
        detail.dance.shownFormation,
        dialect,
        canonicalDiscouragedTerms,
      ),
      levelLabel: _levelLabel(l10n, detail.dance, detail.difficultyLevel),
      statusLabel: danceStatusLabel(l10n, detail.dance.status),
      renderer: UserFiguresScope.rendererOf(context),
      fields: DanceShareFieldsScope.of(context),
      choreographersById: detail.choreographersById,
      tagsById: detail.tagsById,
      sourcesById: detail.sourcesById,
      customFieldsById: detail.customFieldsById,
      difficultyLevelFor: (id) =>
          id == detail.dance.difficultyLevelId ? detail.difficultyLevel : null,
      shareInvoker: widget.shareInvoker,
      pdfLayouter: widget.pdfLayouter,
      jsonExportDelivery: widget.jsonExportDelivery,
    );
  }

  /// Wide layout: Perform (labelled), Share and Add-to-program stay one tap
  /// away; the dialect choice, Duplicate, Re-import and Delete live in the
  /// overflow menu, with Delete last, as on the phone layout.
  Widget _fullActions(BuildContext context, DanceDetailData detail) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _performLabelledButton(detail),
        _exportMenu(context, detail),
        _addToProgramButton(detail),
        _overflowMenu(context, detail, wide: true),
      ],
    );
  }

  Widget _performLabelledButton(DanceDetailData detail) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: TextButton.icon(
        key: const ValueKey('perform-dance'),
        icon: const Icon(Icons.slideshow),
        label: Text(l10n.performTitle),
        onPressed: () => _perform(detail),
      ),
    );
  }

  Widget _reimportButton(DanceDetailData detail) => widget.onReimport == null
      ? const SizedBox.shrink()
      : IconButton(
          key: const ValueKey('reimport-dance'),
          tooltip: AppLocalizations.of(context).danceReimport,
          icon: const Icon(Icons.refresh),
          onPressed: () => widget.onReimport!(detail),
        );

  /// Read-only saved previews expose re-import without exposing the other
  /// collection mutations in [_fullActions] or [_overflowMenu].
  Widget _readOnlyActions(DanceDetailData detail) => widget.onReimport == null
      ? const SizedBox.shrink()
      : Row(
          mainAxisSize: MainAxisSize.min,
          children: [_reimportButton(detail)],
        );

  /// Narrow layout: primary actions stay as icon buttons; the rest collapse
  /// into the overflow menu.
  Widget _compactActions(BuildContext context, DanceDetailData detail) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _performButton(detail),
      _addToProgramButton(detail),
      _overflowMenu(context, detail),
    ],
  );

  /// Single "⋮" menu holding the secondary actions. On narrow widths it holds
  /// the share actions too; with [wide] they stay on the bar and are left out.
  /// Every entry is a first-class [PopupMenuItem] so it stays keyboard- and
  /// screen-reader-activatable: the dialect choices are [CheckedPopupMenuItem]s
  /// (mirroring [DialectQuickSwitch]), the six export items (share text, share dance
  /// file, show code, copy, share JSON, PDF) are flattened in from [DanceExportMenu] and run through the same
  /// [DanceExportActions], and Duplicate / Delete call the same handlers
  /// whichever layout opens them. Nothing is a nested popup, so activating any row performs
  /// its action rather than dismissing the menu.
  Widget _overflowMenu(
    BuildContext context,
    DanceDetailData detail, {
    bool wide = false,
  }) {
    final l10n = AppLocalizations.of(context);
    // The dance's own form's dialects: switching here changes that form's
    // active dialect only (ADR-006 §9.1, point 1).
    final form = detail.dance.form;
    final controller = DialectLibraryScope.maybeOf(context)?.forForm(form);
    final activeDialectName = controller == null
        ? null
        : (controller.activeName ?? controller.active.name);
    final dialect = _danceDialect(
      detail,
      ActiveDialectScope.of(context).wordingForDance(detail.dance),
    );
    // Everything the export actions need is resolved here, before the menu
    // route pops: the `onTap`s below run after it has, and the actions run
    // across awaits.
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final canonicalizeDiscouragedTerms = CanonicalDiscouragedTermsScope.of(
      context,
    );
    final callingCards = CallingCardSettingsScope.of(context);
    final exportActions = DanceExportActions(
      dance: detail.dance,
      dialect: dialect,
      authorNames: detail.authorNames,
      interpreterNames: detail.interpreterNames,
      formationLabel: _formationDisplayLabel(
        l10n,
        detail.dance.shownFormation,
        dialect,
        canonicalizeDiscouragedTerms,
      ),
      levelLabel: _levelLabel(l10n, detail.dance, detail.difficultyLevel),
      statusLabel: danceStatusLabel(l10n, detail.dance.status),
      renderer: UserFiguresScope.rendererOf(context),
      fields: DanceShareFieldsScope.of(context),
      canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
      numberedPartHeadings: NumberedPartHeadingsScope.of(context),
      choreographersById: detail.choreographersById,
      tagsById: detail.tagsById,
      sourcesById: detail.sourcesById,
      customFieldsById: detail.customFieldsById,
      difficultyLevelFor: (id) =>
          id == detail.dance.difficultyLevelId ? detail.difficultyLevel : null,
      userFigureFor: UserFiguresScope.entryLookupOf(context),
      shareInvoker: widget.shareInvoker,
      pdfLayouter: widget.pdfLayouter,
      jsonExportDelivery: widget.jsonExportDelivery,
    );
    // The compact menu has no anchor widget to measure, so file shares anchor
    // to the screen centre (the native popover needs some origin on desktop).
    final size = MediaQuery.sizeOf(context);
    final centerOrigin = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: 1,
      height: 1,
    );

    return Builder(
      key: const ValueKey('dance-actions-overflow-context'),
      builder: (barContext) => PopupMenuButton<void>(
        style: menuButtonStyle(barContext),
        key: const ValueKey('dance-actions-overflow'),
        tooltip: l10n.danceMoreActions,
        icon: const Icon(Icons.more_vert),
        itemBuilder: (context) => [
          if (controller != null) ...[
            // Said here because Perform's list, which looks the same, changes
            // that performance only (#3128).
            PopupMenuHeading(
              key: const ValueKey('dialect-menu-heading'),
              text: l10n.danceDialectMenuHeading(danceFormLabel(l10n, form)),
            ),
            for (final entry in controller.all)
              CheckedPopupMenuItem<void>(
                key: ValueKey('dialect-quick-switch-${entry.name}'),
                checked: entry.name == activeDialectName,
                onTap: () => controller.setActive(entry.name),
                child: Text(entry.name),
              ),
            if (settingsLinksAllowed(context))
              PopupMenuItem<void>(
                key: const ValueKey('manage-dialects'),
                onTap: () => openSettingsAt(
                  navigator,
                  SettingsLink.dialects,
                  dialectForm: form,
                ),
                child: ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: Text(l10n.danceManageDialects),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            const PopupMenuDivider(),
          ],
          if (!wide) ...[
            PopupMenuItem<void>(
              key: const ValueKey('overflow-share-dance'),
              onTap: () => exportActions.shareText(messenger, l10n),
              child: ListTile(
                leading: const Icon(Icons.mail_outline),
                title: Text(l10n.exportShareDanceText),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            PopupMenuItem<void>(
              key: const ValueKey('overflow-share-dance-bundle'),
              onTap: () => exportActions.shareBundle(
                messenger,
                l10n,
                origin: centerOrigin,
              ),
              child: ListTile(
                leading: Icon(
                  isBundleShareUnsupported()
                      ? Icons.save_alt_outlined
                      : Icons.share_outlined,
                ),
                title: Text(
                  isBundleShareUnsupported()
                      ? l10n.exportSaveDanceBundle
                      : l10n.exportShareDanceBundle,
                ),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            PopupMenuItem<void>(
              key: const ValueKey('overflow-show-code'),
              onTap: () => exportActions.showCode(navigator, messenger, l10n),
              child: ListTile(
                leading: const Icon(Icons.qr_code_2),
                title: Text(l10n.exportShowCode),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            PopupMenuItem<void>(
              key: const ValueKey('overflow-copy-dance'),
              onTap: () => exportActions.copyText(messenger, l10n),
              child: ListTile(
                leading: const Icon(Icons.copy_outlined),
                title: Text(l10n.exportCopyDance),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            PopupMenuItem<void>(
              key: const ValueKey('overflow-share-dance-json'),
              onTap: () {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) {
                    // The State's context, not the popup item's: the item's route
                    // has popped by now, and the choice dialog needs a live one.
                    exportActions.exportJson(
                      this.context,
                      messenger,
                      l10n,
                      origin: centerOrigin,
                    );
                  }
                });
              },
              child: ListTile(
                leading: const Icon(Icons.data_object_outlined),
                title: Text(l10n.exportShareDanceJson),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            PopupMenuItem<void>(
              key: const ValueKey('overflow-export-pdf'),
              onTap: () => exportActions.exportPdf(messenger, l10n),
              child: ListTile(
                leading: const Icon(Icons.picture_as_pdf_outlined),
                title: Text(l10n.exportPrintPdf),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            if (callingCards.enabled)
              PopupMenuItem<void>(
                key: const ValueKey('overflow-calling-card'),
                onTap: () => exportActions.printCallingCard(
                  messenger,
                  l10n,
                  callingCards,
                ),
                child: ListTile(
                  leading: const Icon(Icons.style_outlined),
                  title: Text(l10n.exportPrintCallingCard),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
          ],
          if (!wide) const PopupMenuDivider(),
          if (widget.onReimport != null)
            PopupMenuItem<void>(
              key: const ValueKey('reimport-dance'),
              onTap: () => widget.onReimport!(detail),
              child: ListTile(
                leading: const Icon(Icons.refresh),
                title: Text(l10n.danceReimport),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          PopupMenuItem<void>(
            key: const ValueKey('duplicate-dance'),
            onTap: _duplicate,
            child: ListTile(
              leading: const Icon(Icons.copy_all_outlined),
              title: Text(l10n.danceDuplicateTooltip),
              contentPadding: EdgeInsets.zero,
            ),
          ),
          PopupMenuItem<void>(
            key: const ValueKey('delete-dance'),
            enabled: !_deleting,
            onTap: _delete,
            child: ListTile(
              leading: const Icon(Icons.delete_outline),
              title: Text(l10n.danceDeleteTooltip),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
  }

  String _formationDisplayLabel(
    AppLocalizations l10n,
    Formation formation,
    Dialect dialect,
    bool canonicalizeDiscouragedTerms,
  ) => formationDisplayLabel(
    l10n,
    formation,
    _proseRenderer,
    dialect,
    canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final detail = _data;
    // No builders here: the record is a State field fed by one subscription, so
    // the four places that read it share one value and one rebuild. Four
    // builders over a stream would need four subscriptions — a single-listener
    // stream cannot serve them — and would run the query four times over.
    //
    // Wrap the whole screen (AppBar + body + FAB) so the colour tint covers the
    // dance's entire view, consistent with the Perform screens. Until the
    // record arrives the title is null and the tint is a no-op.
    return ColourDanceTheme(
      title: detail?.dance.title,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < AppBreakpoints.compact;
          return Scaffold(
            appBar: AppBar(
              title: Text(l10n.danceScreenTitle),
              leading: widget.onClose == null
                  ? null
                  : IconButton(
                      key: const ValueKey('dance-detail-close'),
                      tooltip: l10n.commonClose,
                      icon: const Icon(Icons.close),
                      onPressed: widget.onClose,
                    ),
              actions: [
                if (!_isPreview && detail != null)
                  _isReadOnly
                      ? _readOnlyActions(detail)
                      : compact
                      ? _compactActions(context, detail)
                      : _fullActions(context, detail),
              ],
            ),
            // [_loaded] is what separates "still loading" from "loaded, and
            // there is no such dance" — the distinction a `ConnectionState`
            // used to carry. A stream has no equivalent, and without the flag
            // every open would render the not-found message for a frame.
            body: !_loaded
                ? const SkeletonDetailView()
                : detail == null
                ? (_loadFailed
                      ? LoadErrorView(
                          icon: LoadErrorView.errorGlyph(context),
                          message: l10n.danceLoadError,
                          onRetry: _retryLoad,
                        )
                      : _buildNotFound(l10n))
                : SelectableContent(child: _buildBody(detail)),
            // Edit mirrors the program preview's builder affordance: a bottom-right
            // extended FAB rather than an AppBar action, so opening the editor is
            // consistent across the dance and program views.
            // In preview mode the same slot becomes an Import button.
            floatingActionButton: detail == null || _isReadOnly
                ? null
                : _isPreview
                ? adaptiveExtendedFab(
                    context,
                    key: const ValueKey('import-dance'),
                    heroTag: 'import-dance',
                    onPressed: widget.onImport == null
                        ? null
                        : () => widget.onImport!(),
                    icon: const Icon(Icons.library_add_outlined),
                    label: l10n.importAction,
                  )
                : adaptiveExtendedFab(
                    context,
                    key: const ValueKey('edit-dance'),
                    heroTag: 'edit-dance',
                    onPressed: _openEditor,
                    icon: const Icon(Icons.edit_outlined),
                    label: l10n.danceEditFab,
                  ),
          );
        },
      ),
    );
  }

  /// The explanation shown in place of content whose stored text could not be
  /// decoded (#1347).
  ///
  /// Every clause of the copy is literally true of the behaviour: the row is
  /// intact, the stored text is written back verbatim, and an edit to another
  /// field preserves it. It deliberately says nothing about syncing — such a
  /// dance is withheld from Device Sync, and this notice neither promises nor
  /// denies that.
  Widget _unreadableNotice(BuildContext context, String headline) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            headline,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            l10n.danceUnreadableReassurance,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  /// The body for a dance that is gone. Retrying would find nothing, so the
  /// way forward is out of the pane: Back, when this screen can leave (a close
  /// callback, or it is a route above another). The wide Collection pane can do
  /// neither, since the list beside it is the way to another dance, and there
  /// the plain message stands rather than a button that would do nothing.
  ///
  /// Reads the route, not `Navigator.canPop`: [ModalRoute.of] rebuilds this
  /// when the route changes, and a route the pane sits on never stops being
  /// first when something is pushed over it.
  Widget _buildNotFound(AppLocalizations l10n) {
    final route = ModalRoute.of(context);
    final canLeave =
        widget.onClose != null || (route != null && !route.isFirst);
    if (!canLeave) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LoadErrorView.errorGlyph(context),
              const SizedBox(height: AppSpacing.md),
              Text(l10n.danceNotFound, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }
    return LoadErrorView(
      icon: LoadErrorView.errorGlyph(context),
      message: l10n.danceNotFound,
      onRetry: null,
      onBack: widget.onClose ?? () => Navigator.of(context).maybePop(),
    );
  }

  /// Whether [dance] holds a figure it borrows from another form
  /// ([FigureCounterparts.isBorrowed]) whose name or wording differs between
  /// [chosen], the dialect chosen for its form, and [shown], the one its
  /// figures are shown in (ADR-010 §4.7). A wording still as the editor started
  /// it words nothing (#2996), so it is no difference.
  static bool _borrowsRewordedFigure(
    Dance dance,
    Dialect chosenDialect,
    Dialect shownDialect,
  ) {
    if (identical(chosenDialect, shownDialect)) return false;
    final renderer = FigureRenderer(shippedTaxonomies.anyForm);
    final chosen = renderer.withoutStartingMoveWordings(chosenDialect);
    final shown = renderer.withoutStartingMoveWordings(shownDialect);
    // A gerundive wording (#2996) shows only where a figure reads as one.
    bool differs(String key, {required bool asGerund}) =>
        (asGerund &&
            chosen.moveWordings[gerundWordingKey(key)] !=
                shown.moveWordings[gerundWordingKey(key)]) ||
        chosen.moves[key] != shown.moves[key] ||
        chosen.moveWordings[key] != shown.moveWordings[key] ||
        !mapEquals(
          chosen.moveWordingBranches[key],
          shown.moveWordingBranches[key],
        );
    bool reworded(Figure figure, {bool asGerund = false}) {
      if (figure.isContainer) {
        // Below a modifier: all but its core, a meanwhile's first figure, and
        // every figure of a sequence.
        return figure.subFigures.indexed.any(
          (child) => reworded(
            child.$2,
            asGerund: figure.isModifier
                ? child.$1 > 0
                : asGerund && (figure.isSequence || child.$1 == 0),
          ),
        );
      }
      if (!shippedCounterparts.isBorrowed(figure.move, dance.form)) {
        return false;
      }
      final id = shippedTaxonomies.anyForm.resolve(figure.move)?.id;
      return differs(figure.move, asGerund: asGerund) ||
          (id != null && differs(id, asGerund: asGerund));
    }

    return switch (dance.figuresSource) {
      DecodedFigures(:final figures) => figures.any(reworded),
      UnreadableFigures() => false,
    };
  }

  Widget _buildBody(DanceDetailData detail) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final dance = detail.dance;
    final activeDialect = ActiveDialectScope.of(context).wordingForDance(dance);
    // The dialect this dance is shown in: the reader's, unless the dance's
    // choreographer asked that it only be called with larks and robins.
    final danceDialect = _danceDialect(detail, activeDialect);
    // Only a role-term swap earns the note: a Fifer dance can also leave out a
    // gendered move wording, which returns a copy whose role terms are the
    // reader's own.
    final roleTermsOverridden = overridesRoleTerms(
      activeDialect,
      title: dance.title,
      authorNames: detail.authorNames,
    );
    final canonicalDiscouragedTerms = CanonicalDiscouragedTermsScope.of(
      context,
    );
    // When the dance already reads canonically, _canonicalView is a no-op
    // (both sides of the toggle are identical). In that case hide the toggle.
    // The dialect chosen for the dance's form decides, unless a figure the
    // dance borrows reads in its home form's other words (ADR-010 §4.7): an
    // English dialect that renames English figures must not show the toggle
    // on every contra dance, only on one that holds such a figure.
    final chosenDialect = _danceDialect(
      detail,
      ActiveDialectScope.of(context).forDance(dance),
    );
    final isCanonicalDialect =
        chosenDialect == Dialect.canonical &&
        !_borrowsRewordedFigure(dance, chosenDialect, danceDialect);
    final dialect = _canonicalFigureTextEnabled && _canonicalView
        ? Dialect.canonical
        : danceDialect;
    final visibleLinks = dance.links
        .where(
          (link) =>
              link.kind != LinkKind.relatedDance ||
              !detail.tombstonedRelatedDanceIds.contains(link.targetDanceId),
        )
        .toList();

    final showChoreographyCheck =
        CheckChoreographyScope.of(context) && choreographyCheckApplies(dance);

    return _layOutBody(
      figures: [
        if (widget.importNotice case final notice?) ...[
          _ImportNotice(notice),
          const SizedBox(height: AppSpacing.sm),
        ],
        Card(
          color: theme.colorScheme.surfaceContainer,
          // The check's strip is tinted to the card's edges, so the card
          // clips it to its corners. The app's card themes clip every card
          // this way already; stated here because the strip relies on it.
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableLine(
                      child: Text(
                        dance.title,
                        style: theme.textTheme.headlineMedium,
                      ),
                    ),
                    if (dance.alternateTitles.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xxs),
                      SelectableLine(
                        child: Text(
                          l10n.danceAlsoKnownAs(
                            dance.alternateTitles.join(
                              l10n.danceAlsoKnownAsSeparator,
                            ),
                          ),
                          key: const ValueKey('dance-alternate-titles'),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                    ],
                    if (authorsWithYearLabel(
                          l10n,
                          detail.authorNames,
                          dance.composedOn,
                        )
                        case final authors?) ...[
                      const SizedBox(height: AppSpacing.xxs),
                      SelectableLine(
                        key: const ValueKey('dance-detail-authors'),
                        child: Text(authors, style: theme.textTheme.bodyLarge),
                      ),
                    ],
                    if (interpretersWithYearLabel(
                          l10n,
                          detail.interpreterNames,
                          dance.interpretedOn,
                        )
                        case final interpreters?) ...[
                      const SizedBox(height: AppSpacing.xxs),
                      SelectableLine(
                        key: const ValueKey('dance-detail-interpreters'),
                        child: Text(
                          interpreters,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ],
                    if (roleTermsOverridden) ...[
                      const SizedBox(height: AppSpacing.xs),
                      const _RoleTermsOverrideNote(),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        const Icon(formationIcon, size: 18),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Builder(
                            builder: (context) {
                              // Per-formation label colour (issue #367): highlight
                              // only when the user overrode this shape.
                              final color = FormationColorsScope.of(
                                context,
                              )?.overrideFor(dance.formation.shape);
                              final text = Text(
                                _formationDisplayLabel(
                                  l10n,
                                  dance.shownFormation,
                                  dialect,
                                  canonicalDiscouragedTerms,
                                ),
                              );
                              if (color == null) return text;
                              return Align(
                                alignment: Alignment.centerLeft,
                                child: FormationColorBadge(
                                  color: color,
                                  child: text,
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Row(
                      children: [
                        const Icon(progressionIcon, size: 18),
                        const SizedBox(width: AppSpacing.xs),
                        Text(progressionLabel(l10n, dance.progression)),
                      ],
                    ),
                    if (dance.mixer) ...[
                      const SizedBox(height: AppSpacing.xxs),
                      Row(
                        children: [
                          const Icon(Icons.sync_alt, size: 18),
                          const SizedBox(width: AppSpacing.xs),
                          Text(l10n.commonMixer),
                        ],
                      ),
                    ],
                    // A square's own fields (ADR-007 §8.1), each only when it
                    // says something: a main part with nothing stated shows none.
                    if (dance.form == DanceForm.square)
                      for (final (key, icon, text) in _squareFieldLines(
                        l10n,
                        dance,
                        dialect,
                        render: (value) => canonicalDiscouragedTerms
                            ? _proseRenderer
                                  .renderFreeTextWithCanonicalDiscouragedTerms(
                                    value,
                                    dialect,
                                  )
                            : _proseRenderer.renderFreeText(value, dialect),
                      )) ...[
                        const SizedBox(height: AppSpacing.xxs),
                        Row(
                          key: ValueKey('dance-detail-$key'),
                          children: [
                            Icon(icon, size: 18),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(child: SelectableLine(child: Text(text))),
                          ],
                        ),
                      ],
                    if (tuneDetailsLabel(
                          l10n,
                          dance,
                          render: (value) => canonicalDiscouragedTerms
                              ? _proseRenderer
                                    .renderFreeTextWithCanonicalDiscouragedTerms(
                                      value,
                                      dialect,
                                    )
                              : _proseRenderer.renderFreeText(value, dialect),
                        )
                        case final tuneDetails?) ...[
                      const SizedBox(height: AppSpacing.xxs),
                      Row(
                        key: const ValueKey('dance-detail-tune-details'),
                        children: [
                          const Icon(tuneDetailsIcon, size: 18),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: SelectableLine(child: Text(tuneDetails)),
                          ),
                        ],
                      ),
                    ],
                    if (dance.status != DanceStatus.active) ...[
                      const SizedBox(height: AppSpacing.sm),
                      _StatusBanner(status: dance.status),
                    ],
                    if (dance.provenance != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      _ProvenanceLine(provenance: dance.provenance!),
                    ],
                    if (dance.hook.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      _CrossReferenceText(
                        text: canonicalDiscouragedTerms
                            ? _proseRenderer
                                  .renderFreeTextWithCanonicalDiscouragedTerms(
                                    dance.hook,
                                    dialect,
                                  )
                            : _proseRenderer.renderFreeText(
                                dance.hook,
                                dialect,
                              ),
                        linkText: dance.hook,
                        transformUnlinkedText: (value) =>
                            canonicalDiscouragedTerms
                            ? _proseRenderer
                                  .renderFreeTextWithCanonicalDiscouragedTerms(
                                    value,
                                    dialect,
                                  )
                            : _proseRenderer.renderFreeText(value, dialect),
                        style: theme.textTheme.bodyLarge,
                        linker: detail.crossRefLinker,
                        onOpenDance: _openDance,
                      ),
                    ],
                  ],
                ),
              ),
              // The experimental choreography check (#1031, ADR-008 §5.6;
              // #3082): off by default, and only for contra dances, the one
              // form Rubric models. The card's last child, edge to edge.
              if (showChoreographyCheck)
                // A control, not copy text: its label stays out of a copy.
                SelectionContainer.disabled(
                  child: ChoreographyCheckStrip(
                    dance: dance,
                    canEdit: !_isPreview && !_isReadOnly,
                    describeFigure: (index) =>
                        describeCheckedFigure(context, dance, dialect, index),
                  ),
                ),
            ],
          ),
        ),
        if (detail.tags.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Builder(
            builder: (context) {
              // Tapping a tag adds it to the Collection's filter (issue #414,
              // FIND-14). Only wired for a saved dance (not an online preview)
              // and only when the app-level coordinator scope is present;
              // otherwise the chips stay non-interactive, preserving prior
              // behaviour.
              final filter = _isPreview || _isReadOnly
                  ? null
                  : CollectionFilterScope.maybeOf(context);
              // Chips are controls, not copy text: a drag that starts on a tag
              // name must not select it, and its name stays out of a copy.
              //
              // The tags fold onto one line with "+N more", which opens it in
              // place, as a Collection row's chips do (#3120, P1): the same
              // line, so the same thing reads the same way in both places.
              return SelectionContainer.disabled(
                child: DanceRowChipLine(
                  danceId: dance.id,
                  danceTitle: dance.title,
                  chips: [
                    for (final tag in detail.tags)
                      DanceRowChip(
                        label: tag.name,
                        spoken: tag.name,
                        hasAvatar: true,
                        chip: filter != null
                            ? TagChip(
                                key: ValueKey('tag-filter-chip-${tag.id}'),
                                name: tag.name,
                                color: tag.color,
                                tooltip: l10n.commonShowDancesTaggedTooltip(
                                  tag.name,
                                ),
                                onPressed: () => filter.filterByTag(tag.id),
                              )
                            : TagChip(name: tag.name, color: tag.color),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            SelectableLine(
              child: Text(
                l10n.danceSectionFigures,
                style: theme.textTheme.titleMedium,
              ),
            ),
            const Spacer(),
            // A control, not copy text: its label stays out of a copy.
            if (_canonicalFigureTextEnabled && !isCanonicalDialect)
              SelectionContainer.disabled(
                child: _DialectToggle(
                  canonical: _canonicalView,
                  onChanged: (value) => setState(() {
                    _canonicalUserSet = true;
                    _canonicalView = value;
                  }),
                ),
              ),
          ],
        ),
        switch (dance.figuresSource) {
          DecodedFigures(:final figures) => BarTimingScope.forDance(
            dance,
            child: FigureTable(
              figures: NumberedPartHeadingsScope.figuresFor(context, figures),
              phraseStructure: dance.phraseStructure,
              renderer: UserFiguresScope.rendererOf(context),
              dialect: dialect,
              checkPhraseFill: dance.form == DanceForm.square,
              freeForm: dance.isFreeForm,
            ),
          ),
          // An empty table would say the dance has no figures, which is false
          // and is the claim this whole change exists to stop making.
          UnreadableFigures() => _unreadableNotice(
            context,
            l10n.danceFiguresUnreadable,
          ),
        },
      ],
      details: [
        // Blank notes are no notes; the text itself is rendered as stored.
        if (dance.callingNotes.trim().isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          SelectableLine(
            child: Text(
              l10n.danceSectionCallingNotes,
              style: theme.textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          _CrossReferenceText(
            text: canonicalDiscouragedTerms
                ? _proseRenderer.renderFreeTextWithCanonicalDiscouragedTerms(
                    dance.callingNotes,
                    dialect,
                  )
                : _proseRenderer.renderFreeText(dance.callingNotes, dialect),
            linkText: dance.callingNotes,
            transformUnlinkedText: (value) => canonicalDiscouragedTerms
                ? _proseRenderer.renderFreeTextWithCanonicalDiscouragedTerms(
                    value,
                    dialect,
                  )
                : _proseRenderer.renderFreeText(value, dialect),
            style: theme.textTheme.bodyMedium,
            linker: detail.crossRefLinker,
            onOpenDance: _openDance,
          ),
        ],
        if (dance.walkthrough.trim().isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          SelectableLine(
            child: Text(
              l10n.danceSectionWalkthrough,
              style: theme.textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          _CrossReferenceText(
            text: canonicalDiscouragedTerms
                ? _proseRenderer.renderFreeTextWithCanonicalDiscouragedTerms(
                    dance.walkthrough.trim(),
                    dialect,
                  )
                : _proseRenderer.renderFreeText(
                    dance.walkthrough.trim(),
                    dialect,
                  ),
            linkText: dance.walkthrough.trim(),
            transformUnlinkedText: (value) => canonicalDiscouragedTerms
                ? _proseRenderer.renderFreeTextWithCanonicalDiscouragedTerms(
                    value,
                    dialect,
                  )
                : _proseRenderer.renderFreeText(value, dialect),
            style: theme.textTheme.bodyMedium,
            linker: detail.crossRefLinker,
            onOpenDance: _openDance,
          ),
        ],
        // Two mutually exclusive branches. This one claims the undecodable
        // case and says so; the decoded branch below folds `UnreadableTunes` to
        // an empty list, which is only honest because this branch has already
        // rendered the notice. Delete this branch and the fold silently becomes
        // the lie that the dance has no tunes.
        if (dance.tunesSource case UnreadableTunes()) ...[
          const SizedBox(height: AppSpacing.lg),
          SelectableLine(
            child: Text(
              l10n.danceSectionTunes,
              style: theme.textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          _unreadableNotice(context, l10n.danceTunesUnreadable),
        ],
        if (switch (dance.tunesSource) {
          DecodedTunes(:final tunes) => tunes,
          UnreadableTunes() => const <String>[],
        }.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          SelectableLine(
            child: Text(
              l10n.danceSectionTunes,
              style: theme.textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            canonicalDiscouragedTerms
                ? switch (dance.tunesSource) {
                        DecodedTunes(:final tunes) => tunes,
                        UnreadableTunes() => const <String>[],
                      }
                      .map(
                        (tune) => _proseRenderer
                            .renderFreeTextWithCanonicalDiscouragedTerms(
                              tune,
                              dialect,
                            ),
                      )
                      .join(', ')
                : switch (dance.tunesSource) {
                    DecodedTunes(:final tunes) => tunes,
                    UnreadableTunes() => const <String>[],
                  }.join(', '),
          ),
        ],
        if (dance.barnesReference.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          SelectableLine(
            child: Text(
              l10n.danceSectionBarnes,
              style: theme.textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          SelectableLine(
            // As typed, as the title is: a Barnes reference names a book and
            // often a tune, whose name the discouraged-term conversion would
            // reword (the maintainer, decision sheet question 18).
            child: Text(
              dance.barnesReference,
              key: const ValueKey('dance-barnes-reference'),
            ),
          ),
        ],
        if (visibleLinks.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          // Folded until asked for: a dance can carry a long list of videos
          // and sources that would push the sections below it off the screen.
          // Collapsed, the rows are not built at all; see [_LinksSection].
          KeyedSubtree(
            key: const ValueKey('dance-links-section'),
            child: _LinksSection(
              // Keyed by dance so another dance gets a new section, controller
              // and all, rather than inheriting this one's open state.
              key: ValueKey('dance-links-${dance.id}'),
              danceId: dance.id,
              count: visibleLinks.length,
              children: [
                for (final link in visibleLinks)
                  _LinkRow(
                    form: dance.form,
                    key: ValueKey('link-row-${link.id}'),
                    link: link,
                    relatedDanceTitle: link.kind == LinkKind.relatedDance
                        ? (detail.relatedDanceTitles[link.targetDanceId ??
                                  ''] ??
                              l10n.danceMissingRelated)
                        : null,
                    // Routed through [_openDance] rather than pushing inline:
                    // this was a second, un-awaited copy of the same navigation,
                    // so a dance renamed on the pushed screen left this row
                    // showing the old title (issue #768).
                    onTap:
                        link.kind == LinkKind.relatedDance &&
                            link.targetDanceId != null &&
                            detail.relatedDanceTitles.containsKey(
                              link.targetDanceId,
                            )
                        ? () => _openDance(link.targetDanceId!)
                        : null,
                  ),
              ],
            ),
          ),
        ],
        if (dance.sourceCitations.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          SelectableLine(
            child: Text(
              l10n.danceSectionPublishedSources,
              style: theme.textTheme.titleMedium,
            ),
          ),
          for (final citation in dance.sourceCitations)
            _SourceCitationRow(
              key: ValueKey('source-citation-${citation.sourceId}'),
              citation: citation,
              source: detail.sourcesById[citation.sourceId],
            ),
        ],
        if (detail.customFields.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          SelectableLine(
            child: Text(
              l10n.danceSectionCustomFields,
              style: theme.textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          for (final field in detail.customFields.map(
            (f) =>
                (label: f.label, text: formatCustomFieldValue(l10n, f.value)),
          ))
            Padding(
              // intentional: 2px optical inset, below the 4px AppSpacing grid
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxxs),
              child: Text(
                '${field.label}: ${canonicalDiscouragedTerms ? _proseRenderer.renderFreeTextWithCanonicalDiscouragedTerms(field.text, dialect) : field.text}',
              ),
            ),
        ],
        // Calling history is a collection-only concept — hidden for a
        // not-yet-imported online preview. Unlike every other section here it
        // is NOT read from [detail]: it subscribes to the database directly
        // (issue #768), so a program-side write reaches it without this screen
        // reloading. See [CallingHistorySection] for the pattern.
        if (!_isPreview && !_isReadOnly)
          CallingHistorySection(
            repositories: _repos,
            danceId: widget.danceId!,
            performedOnly: _requirePerformedForHistory,
            requireEventDate: _requireEventDateForHistory,
            tracking: _tracking,
            trackAllCallers: _trackHistoryForAllCallers,
            venueCallCount: _venueCallCount,
            onOpenProgram: _openProgram,
          ),
      ],
    );
  }

  /// The page's [figures] (the header, tags and figure table) and its other
  /// [details] (notes, walkthrough, tunes, Barnes books, links, sources, custom fields and
  /// calling history): one column, or, with Settings › Appearance › "Dance
  /// details beside the figures" on and a pane at least
  /// [AppBreakpoints.sidePanel] wide, two (#2231). Each pane scrolls on its
  /// own, and both stay in the page's one selection region.
  Widget _layOutBody({
    required List<Widget> figures,
    required List<Widget> details,
  }) {
    // The bottom inset lets the last section scroll clear of the Edit FAB.
    const padding = EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.md,
      AppSpacing.md,
      AppSpacing.fabClearance,
    );
    final sidePanel = DanceSidePanelScope.of(context);
    // A window crossing the cut, or the setting changing, builds the page
    // again in its new layout. What a reader opened survives it: the Links
    // section keeps its open state in the page's PageStorage. Only the scroll
    // position and a text selection start over.
    return LayoutBuilder(
      builder: (context, constraints) {
        // Nothing to put beside the figures (a preview of a dance with only
        // figures): no empty pane.
        if (!sidePanel ||
            details.isEmpty ||
            constraints.maxWidth < AppBreakpoints.sidePanel) {
          return ListView(padding: padding, children: [...figures, ...details]);
        }
        final sideWidth = dancePageSidePanelWidth(constraints.maxWidth);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                key: const ValueKey('dance-detail-figures-pane'),
                padding: padding,
                children: figures,
              ),
            ),
            const VerticalDivider(width: 1),
            SizedBox(
              width: sideWidth,
              child: ListView(
                key: const ValueKey('dance-detail-side-pane'),
                // One primary scroll view a page: the figures are the main one.
                primary: false,
                padding: padding,
                children: details,
              ),
            ),
          ],
        );
      },
    );
  }

  /// Opens the read-focused [ProgramSummaryScreen] for [programId] — the same
  /// destination tapping a saved program in the programs list reaches, with
  /// Perform first and the builder a tap away behind "Edit program".
  ///
  /// No reload on return, deliberately. The summary can mark slots performed
  /// ("Mark all performed", or adjustments made while performing) and can
  /// delete the program outright, all of which change the calling history —
  /// and all of which are writes to `program_slots` / `programs`, so
  /// [CallingHistorySection] receives them while this route is still on top.
  /// Nothing else on this screen is program-derived (issue #768).
  Future<void> _openProgram(String programId) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ProgramSummaryScreen(programId: programId),
    ),
  );
}

/// Says the dance is shown with larks and robins rather than the role terms
/// of the reader's dialect, because its choreographer asked for them
/// (`dialectForDance`). Shown only when the reader's dialect calls the roles
/// something else.
class _RoleTermsOverrideNote extends StatelessWidget {
  const _RoleTermsOverrideNote();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    // About the page, not the dance: it stays out of a copy of the dance.
    return SelectionContainer.disabled(
      child: Row(
        key: const ValueKey('role-terms-override-note'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Icon(Icons.info_outline, size: 18, color: color),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              AppLocalizations.of(context).danceRoleTermsOverrideNote,
              style: theme.textTheme.bodySmall?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// [DanceDetailScreen.importNotice]: what the preview's Import changes on the
/// saved dance. A warning, since it can remove what the person typed.
class _ImportNotice extends StatelessWidget {
  const _ImportNotice(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onTertiaryContainer;
    // About the import, not the dance: it stays out of a copy of the dance.
    return SelectionContainer.disabled(
      child: Card(
        key: const ValueKey('preview-import-notice'),
        color: theme.colorScheme.tertiaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Icon(Icons.warning_amber_outlined, color: color),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  text,
                  style: theme.textTheme.bodyMedium?.copyWith(color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DialectToggle extends StatelessWidget {
  const _DialectToggle({required this.canonical, required this.onChanged});

  final bool canonical;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      label: l10n.danceShowCanonicalTerms,
      toggled: canonical,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.danceCanonicalToggleLabel),
          Switch(
            key: const ValueKey('dialect-toggle'),
            value: canonical,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.status});

  final DanceStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    // The same glyph and §2 status token as the Collection list's chip, so a
    // status reads identically wherever it appears.
    final (:icon, :label) = danceStatusPresentation(status, l10n);
    final color = danceStatusColor(status, theme);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: color.withValues(alpha: AppThemeExtension.statusTintAlpha),
        borderRadius: AppShapes.borderRadiusSmall,
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 18,
            color: AppThemeExtension.statusIconColor(
              color,
              theme.colorScheme,
              // On the details card (`surfaceContainer`), as the
              // choreography check's strip is.
              onContainer: true,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProvenanceLine extends StatelessWidget {
  const _ProvenanceLine({required this.provenance});

  final Provenance provenance;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final license = provenance.license;
    final text = [
      l10n.danceProvenanceVia(provenanceViaLabel(l10n, provenance.source)),
      if (license != null && license.isNotEmpty) licenseLabel(l10n, license),
    ].join(' · ');
    return Row(
      children: [
        const Icon(Icons.source_outlined, size: 16),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

/// The dance page's Links section: a heading that folds the link rows away
/// until it is opened, and says how many there are while they are hidden.
///
/// The tile's PageStorageKey keeps the open state when the page scrolls the
/// section out of the ListView and back (the tile is then rebuilt, and reads
/// it back into [_controller]). The caller keys this widget by dance id, so a
/// different dance gets a new state and controller instead of carrying this
/// one's open state over; the dance id in the PageStorageKey keeps each
/// dance's stored state apart.
class _LinksSection extends StatefulWidget {
  const _LinksSection({
    super.key,
    required this.danceId,
    required this.count,
    required this.children,
  });

  final String danceId;

  /// How many links the section holds, shown in the heading while folded.
  final int count;

  final List<Widget> children;

  @override
  State<_LinksSection> createState() => _LinksSectionState();
}

class _LinksSectionState extends State<_LinksSection> {
  final _controller = ExpansibleController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = Theme.of(context).textTheme.titleMedium;
    return ExpansionTile(
      key: PageStorageKey<String>('dance-links-${widget.danceId}'),
      controller: _controller,
      dense: true,
      // No outline: the other sections here are bare headings.
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: EdgeInsets.zero,
      childrenPadding: EdgeInsets.zero,
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      title: SelectableLine(
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => Text(
            _controller.isExpanded
                ? l10n.danceSectionLinks
                : l10n.danceSectionLinksFolded(widget.count),
            style: style,
          ),
        ),
      ),
      children: widget.children,
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({
    super.key,
    required this.form,
    required this.link,
    this.relatedDanceTitle,
    this.onTap,
  });

  /// The form of the dance the link belongs to, whose dialect it reads in.
  final DanceForm form;

  final DanceLink link;

  /// For relatedDance links: the target dance's title, or `"(missing dance)"`
  /// if the target row no longer exists. `null` for non-relatedDance links.
  final String? relatedDanceTitle;

  /// If non-null, the row is tappable and calls this callback.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label = link.label?.trim();
    final canonicalizeDiscouragedTerms = CanonicalDiscouragedTermsScope.of(
      context,
    );
    final dialect =
        (ActiveDialectScope.maybeOf(context) ?? DialectsByForm.defaults)
            .forForm(form);
    final renderer = FigureRenderer(shippedTaxonomies.anyForm);
    final note = label == null || label.isEmpty
        ? null
        : canonicalizeDiscouragedTerms
        ? renderer.renderFreeTextWithCanonicalDiscouragedTerms(label, dialect)
        : label;
    final String display;
    if (link.kind == LinkKind.relatedDance) {
      // The dance is always named, and a note follows it rather than
      // standing in for it (#3120 P10), as a cited source's details follow
      // its title.
      final title = relatedDanceTitle ?? link.targetDanceId ?? '';
      display = note == null ? title : '$title — $note';
    } else if (note != null) {
      display = note;
    } else {
      display = link.url ?? '';
    }
    final icon = switch (link.kind) {
      LinkKind.source => Icons.article_outlined,
      LinkKind.video => Icons.play_circle_outline,
      LinkKind.relatedDance => Icons.link,
      LinkKind.other => Icons.open_in_new,
    };

    // A URL-bearing kind (source/video/other) is launchable only when it
    // carries a valid http(s) URL. relatedDance keeps its internal-nav [onTap];
    // an invalid/missing external URL falls back to plain, non-interactive text.
    final externalUrl = link.kind == LinkKind.relatedDance
        ? null
        : (tryParseHttpUrl(link.url) != null ? link.url : null);

    if (externalUrl != null) {
      final kindNoun = switch (link.kind) {
        LinkKind.video => l10n.danceLinkKindVideo,
        LinkKind.source => l10n.danceLinkKindSource,
        LinkKind.relatedDance => l10n.danceLinkKindLink,
        LinkKind.other => l10n.danceLinkKindLink,
      };
      // MergeSemantics + Semantics(button:) collapses the row into a single
      // focusable button node whose label conveys that it leaves the app; the
      // icons (kind + open_in_new affordance) are decorative.
      return MergeSemantics(
        child: Semantics(
          button: true,
          label: l10n.danceOpenLinkSemantic(kindNoun, display),
          child: InkWell(
            onTap: () => launchExternalUrl(context, externalUrl),
            child: ExcludeSemantics(
              child: Padding(
                // intentional: 2px optical inset, below the 4px AppSpacing grid
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxxs),
                child: Row(
                  children: [
                    Icon(icon, size: 16),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(child: Text(display)),
                    const Icon(Icons.open_in_new, size: 16),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget content = Padding(
      // intentional: 2px optical inset, below the 4px AppSpacing grid
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxxs),
      child: Row(
        children: [
          Icon(icon, size: 16),
          const SizedBox(width: AppSpacing.xs),
          Expanded(child: Text(display)),
          if (onTap != null) const Icon(Icons.chevron_right, size: 16),
        ],
      ),
    );
    if (onTap != null) {
      // One node, read as a button: the dance and its note together, the
      // icons decorative.
      content = MergeSemantics(
        child: Semantics(
          button: true,
          label: display,
          child: InkWell(
            onTap: onTap,
            child: ExcludeSemantics(child: content),
          ),
        ),
      );
    }
    return content;
  }
}

/// A single cited published source: title (+ author/year), the citation's
/// page/number, and the source's URL if present. Read-only display mirroring
/// [_LinkRow]. A [Semantics] label collapses the multi-line content into one
/// screen-reader announcement.
class _SourceCitationRow extends StatelessWidget {
  const _SourceCitationRow({super.key, required this.citation, this.source});

  final SourceCitation citation;

  /// The resolved shared source, or `null` if it has been purged.
  final PublishedSource? source;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final title = source?.title ?? l10n.danceSourceUnknown;

    final bibParts = <String>[
      if (source?.author != null) source!.author!,
      if (source?.year != null) source!.year!.toString(),
    ];
    final bib = bibParts.isEmpty ? null : bibParts.join(', ');

    final locParts = <String>[
      if (citation.page != null) l10n.danceSourcePage(citation.page!),
      if (citation.number != null) l10n.danceSourceNumber(citation.number!),
    ];
    final loc = locParts.isEmpty ? null : locParts.join(', ');
    final url = source?.url;
    final launchableUrl = tryParseHttpUrl(url) != null ? url : null;

    final infoColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          bib == null ? title : '$title — $bib',
          style: theme.textTheme.bodyMedium,
        ),
        if (loc != null) Text(loc, style: theme.textTheme.bodySmall),
        if (url != null)
          launchableUrl != null
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        url,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xxs),
                    Icon(
                      Icons.open_in_new,
                      size: 14,
                      color: theme.colorScheme.primary,
                    ),
                  ],
                )
              : Text(
                  url,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
      ],
    );

    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            // intentional: 2px optical inset, below the 4px AppSpacing grid
            padding: EdgeInsets.only(top: AppSpacing.xxxs),
            child: Icon(Icons.menu_book_outlined, size: 16),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(child: infoColumn),
        ],
      ),
    );

    // When the source carries a valid http(s) URL, the whole row becomes a
    // single launchable button node whose label conveys it opens externally.
    // Otherwise it stays a read-only announcement (mirroring the plain-text
    // display for missing/invalid URLs).
    if (launchableUrl != null) {
      return MergeSemantics(
        child: Semantics(
          button: true,
          label: l10n.danceOpenSourceLinkSemantic(title),
          child: InkWell(
            onTap: () => launchExternalUrl(context, launchableUrl),
            child: ExcludeSemantics(child: row),
          ),
        ),
      );
    }

    final semanticLabel = [
      l10n.danceSourceSemanticPrefix(title),
      ?bib,
      ?loc,
      ?url,
    ].join(', ');
    return Semantics(label: semanticLabel, excludeSemantics: true, child: row);
  }
}

/// Renders free text (hook / calling notes) with any mention of another
/// dance's title turned into a tappable cross-reference link that opens that
/// dance. Falls back to a plain [Text] when there is nothing to link, so
/// non-matching text is rendered exactly as before.
class _CrossReferenceText extends StatelessWidget {
  const _CrossReferenceText({
    required this.text,
    this.linkText,
    this.transformUnlinkedText,
    required this.style,
    required this.linker,
    required this.onOpenDance,
  });

  final String text;
  final String? linkText;
  final String Function(String text)? transformUnlinkedText;
  final TextStyle? style;
  final DanceTitleLinker linker;
  final void Function(String danceId) onOpenDance;

  @override
  Widget build(BuildContext context) =>
      SelectableLine(child: _buildText(context));

  Widget _buildText(BuildContext context) {
    if (!linker.hasTitles) {
      return Text(text, style: style);
    }

    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final linkStyle = (style ?? const TextStyle()).copyWith(
      color: theme.colorScheme.primary,
      decoration: TextDecoration.underline,
      decorationColor: theme.colorScheme.primary,
    );

    final spans = linker.spansFor(
      linkText ?? text,
      baseStyle: style,
      buildLink: (matchedText, danceId) => WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        // One semantics node per link: link role + descriptive label +
        // focusable + tap action (via InkWell); the visible text is decorative.
        child: MergeSemantics(
          child: Semantics(
            link: true,
            label: l10n.danceOpenDanceCrossRefSemantic(matchedText),
            child: InkWell(
              onTap: () => onOpenDance(danceId),
              child: ExcludeSemantics(
                child: Text(matchedText, style: linkStyle),
              ),
            ),
          ),
        ),
      ),
    );

    final displaySpans = transformUnlinkedText == null
        ? spans
        : spans.map(_transformUnlinkedSpan).toList();

    if (displaySpans.length == 1 && displaySpans.first is TextSpan) {
      // No links were produced (e.g. all matches resolved to unknown ids);
      // render as plain text.
      final only = displaySpans.first as TextSpan;
      if (only.children == null) {
        return Text(only.text ?? text, style: style);
      }
    }
    return Text.rich(TextSpan(children: displaySpans));
  }

  InlineSpan _transformUnlinkedSpan(InlineSpan span) {
    if (span is! TextSpan || transformUnlinkedText == null) return span;
    return TextSpan(
      text: span.text == null ? null : transformUnlinkedText!(span.text!),
      style: span.style,
      recognizer: span.recognizer,
      mouseCursor: span.mouseCursor,
      onEnter: span.onEnter,
      onExit: span.onExit,
      semanticsLabel: span.semanticsLabel,
      locale: span.locale,
      spellOut: span.spellOut,
      children: span.children?.map(_transformUnlinkedSpan).toList(),
    );
  }
}

/// The lines a square dance's page shows for its own fields (ADR-007 §8.1),
/// as (key, icon, text): each field that is off its default, and the text of
/// an `other` in place of the word "Other", shown through [render] as the
/// page shows other typed text.
List<(String, IconData, String)> _squareFieldLines(
  AppLocalizations l10n,
  Dance dance,
  Dialect dialect, {
  required String Function(String) render,
}) {
  String line(String field, String value) =>
      l10n.danceDetailSquareField(field, value);
  return [
    if (dance.squareKind != SquareKind.main)
      (
        'square-kind',
        Icons.view_module_outlined,
        line(
          l10n.danceEditorSquareKindLabel,
          squareKindLabel(l10n, dance.squareKind),
        ),
      ),
    if (dance.singing && dance.squareKind == SquareKind.main)
      ('singing', Icons.music_note_outlined, l10n.danceEditorSingingLabel),
    // Free form says why the figures have no phrase headings.
    if (dance.isFreeForm)
      ('free-form', Icons.all_inclusive, l10n.danceEditorFreeFormLabel),
    if (dance.repeatOrder != SquareRepeatOrder.unstated)
      (
        'repeat-order',
        Icons.repeat,
        line(
          l10n.danceEditorRepeatOrderLabel,
          dance.repeatOrder == SquareRepeatOrder.other &&
                  dance.repeatOrderText.isNotEmpty
              ? render(dance.repeatOrderText)
              : squareRepeatOrderLabel(l10n, dance.repeatOrder),
        ),
      ),
    if (dance.newPartner != SquareNewPartner.unstated)
      (
        'new-partner',
        Icons.people_alt_outlined,
        line(
          l10n.danceEditorNewPartnerLabel,
          dance.newPartner == SquareNewPartner.other &&
                  dance.newPartnerText.isNotEmpty
              ? render(dance.newPartnerText)
              : squareNewPartnerLabel(l10n, dance.newPartner, dialect),
        ),
      ),
  ];
}
