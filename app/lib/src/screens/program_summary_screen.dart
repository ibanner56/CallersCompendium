import 'dart:async';

import 'package:clock/clock.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/program_forms.dart';
import '../data/user_figures_scope.dart';
import '../data/active_dialect_scope.dart';
import '../data/canonical_discouraged_terms_scope.dart';
import '../data/date_format_scope.dart';
import '../data/refresh_coalescer.dart';
import '../data/program_times_text.dart';
import '../data/regional_formats.dart';
import '../data/repositories_scope.dart';
import '../data/callersbox_online.dart';
import '../data/contradb_online.dart';
import '../data/import_io.dart';
import '../data/online_search.dart';
import '../data/formation_colors_scope.dart';
import '../data/set_list_color_coding_scope.dart';
import '../data/mark_all_sets_status_scope.dart';
import '../data/show_performed_toggles_scope.dart';
import '../data/show_program_pay_scope.dart';
import '../data/track_history_for_all_callers_scope.dart';
import '../data/calling_history_caller_filter.dart';
import '../data/venue_label.dart';
import '../diagnostics/error_log.dart';
import '../editor/perform_adjustment_write.dart';
import '../editor/program_slot_rebase.dart';
import '../search/collection_data.dart';
import '../search/dance_detail_data.dart';
import '../search/facet_labels.dart';
import '../theme/app_spacing.dart';
import '../theme/app_theme_extension.dart';
import '../theme/set_list_accents.dart';
import '../utils/confirm_delete.dart';
import '../utils/undo_snack_bar.dart';
import '../widgets/load_error_view.dart';
import '../widgets/program_export_menu.dart';
import '../data/calendar_import.dart' show clearCalendarFlag;
import '../widgets/calendar_flag_label.dart';
import '../widgets/program_status_chip.dart';
import 'dance_detail_screen.dart';
import 'dance_reimport_flow.dart';
import '../widgets/command_palette.dart';
import '../utils/slot_dance_title.dart';
import '../utils/slot_display_text.dart';
import 'perform_program_screen.dart';
import 'recently_deleted_screen.dart';
import 'program_editor_screen.dart';
import '../theme/app_breakpoints.dart';
import '../theme/state_fills.dart';
import '../widgets/adaptive_fab.dart';
import '../utils/program_count_label.dart';
import '../utils/program_bulk_mark.dart';

/// How many times a row toggle re-reads and retries after losing a race with
/// another writer before it gives up and says so.
const int _kTogglePerformedAttempts = 3;

/// Full-screen, read-focused summary of a saved program, pushed on **narrow**
/// (phone / tablet-portrait) layouts when the user taps a program in the
/// programs list.
///
/// Mirrors the dance side's [DanceDetailScreen]: tapping a saved item opens a
/// **read view** — a Perform-first summary with a prominent "Perform this
/// program" action and an "Edit program" action — instead of dropping the
/// caller straight into the full-screen builder. Reuses the exact same
/// [ProgramSummaryPane] content the wide split-pane detail renders, so the two
/// layouts stay consistent.
///
/// The programs list reloads unconditionally when this route pops, so the
/// screen only self-manages what it must: **Edit** opens the builder (reloading
/// in place, or popping if the builder deleted or archived the program),
/// **Delete** and **Archive** pop back to the list, and **Duplicate** re-targets
/// this screen at the new copy.
class ProgramSummaryScreen extends StatefulWidget {
  const ProgramSummaryScreen({
    super.key,
    required this.programId,
    this.performResumeStore,
    this.callersBoxOnline,
    this.contraDbOnline,
    this.reimportPicker,
  });

  final String programId;

  /// See [ProgramSummaryPane.performResumeStore]. This screen is the open
  /// program, so it drops the program's resume state when it closes.
  final PerformResumeStore? performResumeStore;
  final OnlineSearchService? callersBoxOnline;
  final OnlineSearchService? contraDbOnline;
  final ImportPicker? reimportPicker;

  @override
  State<ProgramSummaryScreen> createState() => _ProgramSummaryScreenState();
}

class _ProgramSummaryScreenState extends State<ProgramSummaryScreen> {
  late String _programId = widget.programId;

  @override
  void dispose() {
    // This route is popped only when the caller leaves the program: a rotation
    // keeps it, since it sits on the root navigator.
    widget.performResumeStore?.forget(_programId);
    super.dispose();
  }

  Future<void> _openBuilder() async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => ProgramEditorScreen(
          programId: _programId,
          callersBoxOnline: widget.callersBoxOnline,
          contraDbOnline: widget.contraDbOnline,
          reimportPicker: widget.reimportPicker,
        ),
      ),
    );
    if (!mounted) return;
    if (result == 'deleted' || result == 'archived') {
      // The builder deleted or archived the program; leave the summary and
      // return to the list (which reloads and drops the stale row).
      Navigator.of(context).pop();
    }
    // A save under the same id needs no tick: it writes `programs` /
    // `program_slots`, which are in the pane's watched set, so the stream has
    // already reloaded it (issue #768). Bumping a notifier here as well would
    // reload twice for one edit (issue #340) — and once the pane stopped
    // listening, would reload nothing at all while still looking wired.
  }

  @override
  Widget build(BuildContext context) {
    return ProgramSummaryPane(
      // Keyed on the program id so the pane fully resets (fresh load) when a
      // duplicate re-targets this screen.
      key: ValueKey('summary-screen-$_programId'),
      programId: _programId,
      showAppBar: true,
      prominentPerform: true,
      performResumeStore: widget.performResumeStore,
      onOpenBuilder: _openBuilder,
      onDeleted: () => Navigator.of(context).pop(),
      onNavigateTo: (id) {
        widget.performResumeStore?.forget(_programId);
        setState(() => _programId = id);
      },
      callersBoxOnline: widget.callersBoxOnline,
      contraDbOnline: widget.contraDbOnline,
      reimportPicker: widget.reimportPicker,
    );
  }
}

/// Read-only summary of the selected program shown in the wide detail pane. The
/// heavy building work happens in the full-screen [ProgramEditorScreen] route
/// launched by [onOpenBuilder]; this pane keeps quick duplicate/delete actions.
/// Raised into a pending first-value future when its subscription is replaced
/// or disposed (issue #768).
///
/// Deliberately not an error the user ever sees: being superseded is not a
/// failure. `_load` returns on it without touching `_error` or `_loading`,
/// because the load that replaced it owns those now — surfacing it would flash
/// an error banner in the middle of a successful refresh.
class _SupersededLoad implements Exception {
  const _SupersededLoad();
  @override
  String toString() => 'load superseded before its first snapshot';
}

class ProgramSummaryPane extends StatefulWidget {
  const ProgramSummaryPane({
    super.key,
    required this.programId,
    required this.onOpenBuilder,
    required this.onDeleted,
    required this.onNavigateTo,
    this.showAppBar = false,
    this.prominentPerform = false,
    this.performResumeStore,
    this.callersBoxOnline,
    this.contraDbOnline,
    this.reimportPicker,
  });

  final String programId;
  final VoidCallback onOpenBuilder;

  /// Called when the program leaves this view from one of its own actions:
  /// Delete, or Archive, which leaves the way Delete does. The host closes the
  /// pane (wide) or pops the route (narrow).
  final VoidCallback onDeleted;
  final void Function(String id) onNavigateTo;

  /// Wraps the pane in a [Scaffold] [AppBar] (back button + generic title +
  /// the record actions) when pushed as a full-screen route on narrow layouts;
  /// the program's name then has its own line in the body. The wide detail
  /// pane leaves this `false` — it has no app bar, so the name and the same
  /// actions share one row in the body.
  final bool showAppBar;

  /// Renders a prominent full-width "Perform this program" button (Perform-first)
  /// in place of the compact perform icon button, for the narrow read view.
  final bool prominentPerform;

  /// Where Perform's place and clock are kept between launches (GIG-14): the
  /// Programs shell's store, which outlives this pane, so a rotation across
  /// the split breakpoint does not lose them. `null` keeps them in this pane.
  final PerformResumeStore? performResumeStore;
  final OnlineSearchService? callersBoxOnline;
  final OnlineSearchService? contraDbOnline;
  final ImportPicker? reimportPicker;

  @override
  State<ProgramSummaryPane> createState() => _ProgramSummaryPaneState();
}

class _ProgramSummaryPaneState extends State<ProgramSummaryPane> {
  /// The set list, which Mark all performed's **Review** steps through to
  /// find a row the list has not built yet (#3121 P2). A key, not a
  /// controller, so the list keeps the primary scroll controller.
  final GlobalKey _setList = GlobalKey();
  late CompendiumRepositories _repos;
  late DanceReimportCoordinator _reimport;
  bool _started = false;

  /// Last-seen "track calling history for all callers" setting (issue #583),
  /// used to scope the embedded dance data's call counts.
  bool _trackHistoryForAllCallers = false;
  Program? _program;
  Map<String, String> _danceTitles = const {};
  Map<String, Dance> _dances = const {};

  /// Dances a slot's Restore is restoring, so a second tap before this pane
  /// reloads does not restore (and announce) the dance twice.
  final Set<String> _restoringDanceIds = {};

  Future<void> _restoreSlotDance(Dance dance) async {
    if (!_restoringDanceIds.add(dance.id)) return;
    setState(() {});
    try {
      await restoreSlotDanceFromRecentlyDeleted(context, _repos, dance);
    } finally {
      if (mounted) setState(() => _restoringDanceIds.remove(dance.id));
    }
  }

  /// Author names in credit order, by dance id, for a Recently deleted dance
  /// whose authors include one Recently deleted holds, which `CollectionData`
  /// and [_dances] leave out. Only for the text and PDF exports, as Perform
  /// shows them (GIG-11).
  Map<String, List<String>> _authorNamesOverride = const {};

  /// As [_authorNamesOverride], for a dance's interpreters.
  Map<String, List<String>> _interpreterNamesOverride = const {};
  Map<String, Venue> _venuesById = const {};
  CollectionData? _collectionData;
  List<DifficultyLevel> _difficultyLevels = const [];
  bool _loading = true;

  /// True while [_performProgram] resolves deleted dances, so a double tap
  /// cannot push two Perform screens.
  bool _resolvingPerform = false;

  /// Re-entrancy guard for [_delete]. The confirm now reads the history count
  /// before its dialog opens (LIFE-6), so a second tap can land in that gap and
  /// stack a second dialog; confirming the top one would then make a narrow
  /// layout's `onDeleted` pop that dialog instead of this route. Same pattern
  /// as the editor's `_deleting`.
  bool _deleting = false;

  /// Re-entrancy guard for [_archive] and [_unarchive], as [_deleting] is for
  /// [_delete]: a second tap before the first write lands must not leave the
  /// view twice or announce twice.
  bool _archiving = false;
  Object? _error;

  /// In-memory Perform resume state (issue #434), used when the host passes no
  /// [ProgramSummaryPane.performResumeStore]. Perform is pushed on top of this
  /// summary, so this survives that navigation: the Perform view hands back
  /// its live position + clock on exit and the next launch threads it back
  /// in, so re-entry resumes rather than resetting to slot 1 with a fresh
  /// clock.
  final PerformResumeStore _ownPerformResume = PerformResumeStore();

  PerformResumeStore get _performResume =>
      widget.performResumeStore ?? _ownPerformResume;

  /// For prose and formation labels only; a dance's figures go to
  /// `UserFiguresScope.rendererOf`, which shows uses of the user's own
  /// figures live (#1023).
  static final FigureRenderer _proseRenderer = FigureRenderer(
    shippedTaxonomies.anyForm,
  );
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _bulkUndoSnackBar;

  /// Collapses a burst of refresh requests into a single [_load].
  ///
  /// It no longer collapses "the two bumps a dance+program write emits" — this
  /// pane moved to the stream (#768), and the shell's `refreshTrigger` went
  /// with the rest of that plumbing. **One source reaches it now:
  /// [CollectionData.watch].**
  ///
  /// A single source does not make it redundant, which is why it survives
  /// rather than retiring with the subscriptions. `CollectionData.watch`
  /// coalesces on a leading edge with a trailing flush, so one burst can still
  /// deliver two emits — and [_load] pulls the whole collection, so loading
  /// twice is expensive as well as wrong (issue #340).
  late final RefreshCoalescer _refreshCoalescer = RefreshCoalescer(() {
    if (mounted) _load();
  });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Capture the "track all callers" setting so the embedded dance data's
    // call counts are scoped consistently with the Collection list (issue
    // #583). This screen loads once; a live toggle change is picked up on its
    // next refresh.
    _trackHistoryForAllCallers = TrackHistoryForAllCallersScope.of(context);
    if (!_started) {
      _started = true;
      _repos = RepositoriesScope.of(context);
      _reimport = DanceReimportCoordinator(
        repos: _repos,
        callersBox: widget.callersBoxOnline ?? CallersBoxOnline(),
        contraDb: widget.contraDbOnline ?? ContraDbOnline(),
        picker: widget.reimportPicker ?? pickImportFile,
      );
      _load();
    }

    // This pane was the app's only BOTH-channels subscriber — it renders
    // program data *and* dance fields (`dance?.level`, the slot titles), so it
    // went stale from either side. Both subscriptions are gone: the watched
    // source set behind [CollectionData.watch] spans the dance tables *and*
    // `programs`/`program_slots`, so one stream covers what two channels did.
    // Writes made here no longer broadcast either — `ProgramsRefreshScope` was
    // retired once its last reader became stream-driven (issue #768).
  }

  Future<void> _beginReimport(
    BuildContext routeContext,
    DanceDetailData detail,
  ) => _reimport.open(routeContext, detail);

  /// The slots whose toggle write is in flight. A second tap on the same row
  /// while its write is in flight is ignored (it would set the same state).
  /// Other rows are never blocked: their writes serialise through
  /// [ProgramRepository.replaceIfUnchanged] and its retry.
  final Set<String> _togglingSlots = {};

  void _invalidateBulkUndo() {
    _bulkUndoSnackBar?.close();
    _bulkUndoSnackBar = null;
  }

  void _openBuilder() {
    _invalidateBulkUndo();
    widget.onOpenBuilder();
  }

  /// The live Collection reference data for this pane (issue #768).
  ///
  /// Later emits re-run [_load] in full rather than only replacing
  /// `_collectionData`, because this pane renders the *program* too and the
  /// watched source set includes `programs` / `program_slots` — so a slot being
  /// marked performed, or the program renamed elsewhere, arrives on this same
  /// stream. Re-reading the program on emit is what let both refresh-scope
  /// subscriptions come out.
  ///
  /// Safe to reload wholesale here, unlike the program *editor*: this pane is
  /// read-focused and holds no unsaved working copy.
  StreamSubscription<CollectionData>? _dataSub;

  /// The most recent snapshot the stream has delivered, and the filter the
  /// live subscription was opened with.
  ///
  /// [_load] runs again on every emit, because this pane reloads wholesale —
  /// the program, its dances and its venue all have to be re-fetched. Without
  /// these two fields it would also re-enter [_watchCollectionData], which
  /// cancels and re-opens the subscription and therefore re-runs the whole
  /// [CollectionData.load]. One write would cost two full
  /// snapshot loads and a fresh coalescer, which is the issue #340 thrash this
  /// conversion is supposed to avoid rather than introduce.
  CollectionData? _latestData;
  String? _subCallerFilter;

  /// The first-value future of the LIVE subscription, while it is still
  /// pending.
  ///
  /// Held as a field so that whoever abandons the subscription can settle it.
  /// See [_replaceSubscription] for why that is necessary rather than tidy.
  Completer<CollectionData>? _pendingFirst;

  /// Cancels the live subscription, settling its first-value future first.
  ///
  /// ## The invariant, and the full set of exits (issue #768)
  ///
  /// `_load` awaits the stream's FIRST value, so **every path that abandons a
  /// pending first-value future must complete it** — otherwise that `await`
  /// never returns. There are five ways out, and three were already handled by
  /// the listener callbacks:
  ///
  /// 1. a value arrives — `onData` completes it;
  /// 2. the source errors — `onError` completes it;
  /// 3. the source ends unemitted — `onDone` completes it;
  /// 4. **the subscription is replaced** by a re-entrant `_load`;
  /// 5. **the subscription is cancelled** in [dispose].
  ///
  /// 4 and 5 are the ones a listener cannot see: **cancelling a
  /// `StreamSubscription` invokes none of its callbacks**, by design. So they
  /// have to be handled at the point of abandonment, which is here — and this
  /// method exists so that cancelling without settling is not expressible.
  ///
  /// Earlier fixes closed exits one at a time (3 in round 9, 4 reported in
  /// round 11). The exits were enumerated this time instead.
  void _replaceSubscription() {
    final pending = _pendingFirst;
    _pendingFirst = null;
    if (pending != null && !pending.isCompleted) {
      // A sentinel rather than a real error: the caller has been superseded,
      // which is not a failure to report to the user. `_load` returns quietly
      // on it, leaving the newer load to own the screen's state.
      pending.completeError(const _SupersededLoad());
    }
    unawaited(_dataSub?.cancel());
    _dataSub = null;
  }

  /// Opens the subscription and resolves with its FIRST value, so [_load]'s
  /// existing sequence is untouched while later emits drive a refresh.
  ///
  /// Reuses the live subscription when the caller filter is unchanged: a
  /// re-entry from an emit already has a newer snapshot in hand than a fresh
  /// subscription would produce, so re-subscribing would buy nothing and pay
  /// a second full load for it.
  ///
  /// ## Why the gate tests [_pendingFirst], and not just the filter
  ///
  /// The question the reuse branch must answer is **"has THIS subscription
  /// produced the snapshot I am about to hand back?"** — not the narrower
  /// "is the live subscription for this filter?". The two come apart in one
  /// window: between opening a subscription for a NEW filter and its first
  /// emit, [_subCallerFilter] already names the new filter while [_latestData]
  /// still holds the OLD filter's snapshot. A re-entrant [_load] landing in
  /// that window satisfied all three of the earlier conditions and was handed
  /// the previous filter's data — wrong call tallies, wrong last-called.
  ///
  /// `_pendingFirst == null` states the missing precondition directly: it is
  /// non-null exactly while a subscription has yet to deliver its first value,
  /// so requiring it to be null is requiring [_latestData] to have come from
  /// the live subscription. Clearing [_latestData] in [_replaceSubscription]
  /// would also have hidden the symptom, but would have left the gate asking
  /// the question that was wrong — the same shape as the author-sort miss,
  /// where a skip condition was narrower than the cases it had to cover.
  ///
  /// This does not weaken the issue #340 protection above: on the reuse path
  /// the subscription has emitted by definition, so `_pendingFirst` is null
  /// there and the branch still fires.
  ///
  /// ## No longer covered by a test on this screen, and why
  ///
  /// It was, until the Programs refresh plumbing came out (issue #768). The
  /// coalescer is now [_load]'s only caller, so re-entering it is a race inside
  /// the two DB reads that precede this method rather than something a test can
  /// ask for — and the clause only changes the outcome while the replacement
  /// subscription is still pending, which cannot be held open without leaving
  /// the pane with nothing to settle it. A test written for it passed with the
  /// clause deleted; it was withdrawn rather than kept as false coverage, with
  /// the reasoning in `refresh_scopes_test.dart` where it used to live.
  ///
  /// The clause stays. It is one comparison, it is correct, and
  /// `program_editor_screen` reaches this same path deliberately now
  /// (`_resubscribePicker`, issue #948) — so the class is live even though this
  /// screen's instance of it is not.
  Future<CollectionData> _watchCollectionData(String? callerFilter) {
    final cached = _latestData;
    if (_dataSub != null &&
        _pendingFirst == null &&
        _subCallerFilter == callerFilter &&
        cached != null) {
      return Future<CollectionData>.value(cached);
    }
    final first = Completer<CollectionData>();
    _replaceSubscription();
    _pendingFirst = first;
    _subCallerFilter = callerFilter;
    _dataSub =
        CollectionData.watch(
          _repos,
          callerFilter: callerFilter,
          // This pane renders the program's venue label, which is resolved from
          // a table `CollectionData` does not carry (issue #944). Opting in is
          // what makes a venue rename reach `_venuesById` below; the Collection
          // list renders no venue and deliberately does not opt in.
          watchVenues: true,
        ).listen(
          (data) {
            _latestData = data;
            if (!first.isCompleted) {
              _pendingFirst = null;
              first.complete(data);
              return;
            }
            if (mounted) _refreshCoalescer.request();
          },
          onError: (Object error, StackTrace stackTrace) {
            if (!first.isCompleted) {
              _pendingFirst = null;
              first.completeError(error);
              return;
            }
            // Unlike the program EDITOR, this pane can show an error and holds no
            // unsaved work, so a failed refresh is surfaced rather than left to
            // render stale data indefinitely.
            logCaughtError(
              error,
              stackTrace,
              source: 'program_summary_screen._watchCollectionData',
            );
            if (mounted) setState(() => _error = error);
          },
          onDone: () {
            // The source can end without ever emitting — the database closed while
            // this pane was opening. Completing the future is what stops `_load`
            // awaiting forever; the error routes to its existing catch.
            if (!first.isCompleted) {
              _pendingFirst = null;
              first.completeError(
                StateError('collection stream closed before its first value'),
              );
            }
          },
        );
    return first.future;
  }

  @override
  void dispose() {
    _replaceSubscription();
    super.dispose();
  }

  Future<void> _load() async {
    // Blank the pane (spinner) only when there is nothing of this program to
    // keep showing. A reload of the program already on screen — every write to
    // it, such as marking a slot performed — swaps the data in place; replacing
    // the list with a spinner would dispose its ListView and reset the scroll
    // position to the top.
    final keepVisible = _program?.id == widget.programId && _error == null;
    if (!keepVisible) setState(() => _loading = true);
    try {
      final program = await _repos.programs.getById(widget.programId);
      if (program == null) {
        if (!mounted) return;
        setState(() {
          _program = null;
          _danceTitles = const {};
          _dances = const {};
          _authorNamesOverride = const {};
          _interpreterNamesOverride = const {};
          _venuesById = const {};
          _collectionData = null;
          _loading = false;
          _error = null;
        });
        return;
      }
      final callerFilter = await resolveCallingHistoryCallerFilter(
        _repos.settings,
        trackAllCallers: _trackHistoryForAllCallers,
      );
      final data = await _watchCollectionData(callerFilter);
      final difficultyLevels = await _repos.difficultyLevels.listAll();
      final titles = <String, String>{};
      final dances = <String, Dance>{};
      final ids = {
        for (final s in program.slots)
          if (s.danceId != null) s.danceId!,
      };
      // A dance in Recently deleted still renders, marked as deleted, and
      // still reaches the exports (GIG-11): the same lookup as
      // `resolveDeletedSlotDances`, which Perform uses.
      final loaded = await Future.wait(
        ids.map(
          (id) => _repos.dances.getById(
            id,
            includeDeleted: true,
            includeDeletedAuthors: true,
          ),
        ),
      );
      // A dance Recently deleted holds can have an author it holds too, which
      // the collection does not list. As in Perform (`resolveDeletedSlotDances`)
      // the author is credited by name in the text and PDF exports, in credit
      // order; but the dance the share bundle embeds keeps only the authors it
      // can embed. A dance the collection lists is credited from the
      // collection, as before.
      final authorsToName = <String, List<String>>{};
      // The same for the dance's interpreters, credited by name on its cards.
      final interpretersToName = <String, List<String>>{};
      for (final dance in loaded) {
        if (dance != null) {
          titles[dance.id] = dance.title;
          final listed = data.dancesById.containsKey(dance.id);
          final live = [
            for (final id in dance.authorIds)
              if (data.choreographersById.containsKey(id)) id,
          ];
          if (!listed && live.length != dance.authorIds.length) {
            authorsToName[dance.id] = dance.authorIds;
          }
          if (!listed &&
              dance.interpreterIds.any(
                (id) => !data.choreographersById.containsKey(id),
              )) {
            interpretersToName[dance.id] = dance.interpreterIds;
          }
          dances[dance.id] = live.length == dance.authorIds.length
              ? dance
              : dance.copyWith(authorIds: live);
        }
      }
      final authorNames = <String, List<String>>{};
      final interpreterNames = <String, List<String>>{};
      if (authorsToName.isNotEmpty || interpretersToName.isNotEmpty) {
        final names = {
          for (final c in await _repos.choreographers.listAll(
            includeDeleted: true,
          ))
            c.id: c.name,
        };
        Map<String, List<String>> named(Map<String, List<String>> ids) => {
          for (final entry in ids.entries)
            entry.key: [
              for (final id in entry.value)
                if ((data.choreographersById[id]?.name ?? names[id])
                    case final String name when name.isNotEmpty)
                  name,
            ],
        };
        authorNames.addAll(named(authorsToName));
        interpreterNames.addAll(named(interpretersToName));
      }
      // Resolve only the linked venue (if any). The summary shows a single
      // program, so loading the whole catalogue just to look up one id is
      // wasteful; resolveVenueLabel falls back to free text when the map is
      // empty (no link, or the link no longer resolves).
      final venuesById = <String, Venue>{};
      final linkedVenueId = program.venueId;
      if (linkedVenueId != null) {
        final linked = await _repos.venues.getById(linkedVenueId);
        if (linked != null) venuesById[linkedVenueId] = linked;
      }
      if (!mounted) return;
      setState(() {
        _program = program;
        _danceTitles = titles;
        _dances = dances;
        _authorNamesOverride = authorNames;
        _interpreterNamesOverride = interpreterNames;
        _venuesById = venuesById;
        _collectionData = data;
        _difficultyLevels = difficultyLevels;
        _loading = false;
        _error = null;
      });
    } on _SupersededLoad {
      // diagnostics: silent — a newer `_load` replaced this one's
      // subscription before it produced a snapshot. It owns
      // `_loading`/`_error` now, so this call must leave both alone and
      // return — clearing `_loading` here would unblank the pane while the
      // newer load is still running.
      return;
    } catch (error, stackTrace) {
      logCaughtError(error, stackTrace, source: 'program_summary_screen._load');
      if (mounted) {
        setState(() {
          _error = error;
          _loading = false;
        });
      }
    }
  }

  Future<void> _duplicate() async {
    final source = _program;
    if (source == null) return;
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now().toUtc();
    final copy = await _repos.programs.duplicate(
      id: source.id,
      newId: uuidV4(),
      newSlotId: uuidV4,
      now: now,
      newTitle: l10n.commonDuplicateTitleSuffix(source.title),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.programsDuplicatedSnack(copy.title))),
    );
    // The copy carries the same dance slots, so every derived count moved.
    widget.onNavigateTo(copy.id);
  }

  /// "Clear calendar flag" (#2354): removes the label, edits nothing else.
  /// The next calendar import sets it again if the event is still cancelled
  /// or gone.
  Future<void> _clearCalendarFlag(Program program) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    try {
      await clearCalendarFlag(_repos, program, now: clock.now().toUtc());
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'program_summary_screen._clearCalendarFlag',
      );
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.calendarClearFlagError)),
      );
    }
  }

  /// Archives the program and leaves this view, as Delete does, with an Undo.
  Future<void> _archive() async {
    final source = _program;
    if (source == null || _archiving || _deleting) return;
    _archiving = true;
    try {
      final archived = await _repos.programs.archive(
        source.id,
        at: DateTime.now().toUtc(),
      );
      if (!mounted) return;
      if (archived) {
        final l10n = AppLocalizations.of(context);
        // Nothing captured for the Undo beyond the repositories: the unarchive
        // is a write every view of the program watches, as for Delete below.
        showUndoSnackBar(
          ScaffoldMessenger.of(context),
          message: l10n.programsArchivedSnack(source.title),
          undoLabel: l10n.commonUndo,
          undoFailedMessage: l10n.commonUndoFailed,
          accessibleNavigation: MediaQuery.accessibleNavigationOf(context),
          onUndo: () async {
            await _repos.programs.unarchive(
              source.id,
              at: DateTime.now().toUtc(),
            );
          },
        );
      }
      // Leaves even when nothing was written: `false` means the program was
      // archived or deleted elsewhere meanwhile, and either way it is no
      // longer one this view should hold open.
      widget.onDeleted();
    } finally {
      _archiving = false;
    }
  }

  /// Unarchives the program. The view stays open: nothing leaves it.
  Future<void> _unarchive() async {
    final source = _program;
    if (source == null || _archiving) return;
    _archiving = true;
    try {
      final unarchived = await _repos.programs.unarchive(
        source.id,
        at: DateTime.now().toUtc(),
      );
      if (!unarchived || !mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).programsUnarchivedSnack(source.title),
          ),
        ),
      );
    } finally {
      _archiving = false;
    }
  }

  Future<void> _delete() async {
    final source = _program;
    // Both guards, as in the builder: an Archive still in flight would leave the
    // view as well, and two exits pop the route underneath.
    if (source == null || _deleting || _archiving) return;
    _deleting = true;
    try {
      await _deleteConfirmed(source);
    } finally {
      _deleting = false;
    }
  }

  Future<void> _deleteConfirmed(Program source) async {
    // ROADMAP G.7: optional confirm dialog before the (still-undoable) delete.
    if (!await confirmDeleteProgramIfEnabled(
      context,
      itemLabel: source.title,
      programId: source.id,
      repositories: _repos,
    )) {
      return;
    }
    if (!mounted) return;
    await _repos.programs.softDelete(source.id, at: DateTime.now().toUtc());
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    // Nothing is captured before the snackbar any more. [onDeleted] unmounts
    // this pane in BOTH layouts — the wide shell clears the selection and swaps
    // in the empty pane, the narrow route pops — so a broadcast from inside the
    // undo callback had to hold a notifier resolved up-front, and a
    // `mounted`-guarded bump would never have fired at all. The restore is now
    // its own notification: every program view watches `programs` (issue #768),
    // whether or not the screen that offered the Undo still exists.
    showUndoSnackBar(
      ScaffoldMessenger.of(context),
      message: l10n.programsDeletedSnack(source.title),
      undoLabel: l10n.commonUndo,
      undoFailedMessage: l10n.commonUndoFailed,
      accessibleNavigation: MediaQuery.accessibleNavigationOf(context),
      onUndo: () async {
        await _repos.programs.restore(source.id, at: DateTime.now().toUtc());
      },
    );
    widget.onDeleted();
  }

  /// Launches the large-print Perform view for the current saved program: the
  /// app's only way into program Perform. No-op when there is nothing to
  /// perform or the reference data has not finished loading.
  Future<void> _performProgram() async {
    final program = _program;
    final data = _collectionData;
    if (program == null || data == null || program.slots.isEmpty) return;
    if (_resolvingPerform) return;
    _resolvingPerform = true;
    _invalidateBulkUndo();
    final DeletedSlotDances deletedDances;
    try {
      deletedDances = await resolveDeletedSlotDances(
        _repos.dances,
        _repos.choreographers,
        program.slots,
        data,
      );
    } finally {
      _resolvingPerform = false;
    }
    if (!mounted) return;
    // Each Perform write, as stored: the token the post-exit Undo compares
    // the stored program against (flows-1). Keyed by the adjusted program's
    // identity, so a stale Undo cannot match a later adjustment's write.
    final storedAfterWrite = Expando<Program>();
    final resumeStore = _performResume;
    final resume = resumeStore[program.id];
    // The stored program Perform's copy is based on: the one it opens with,
    // then each adjustment's write as stored (GIG-6). Writes run one after
    // another, so each compares with the one before it rather than finding
    // its own earlier write "changed elsewhere".
    var performBase = program;
    Future<void> performWrites = Future<void>.value();
    // Resolved before the push: the route may rebuild after this screen has
    // gone, when its context can no longer be read.
    final renderer = UserFiguresScope.rendererOf(context);
    final repos = _repos;
    // This screen's own messenger, which shows Perform's Undo prompt after
    // Perform closes ([PerformProgramScreen.afterExitMessenger]).
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        // Ctrl-K is suppressed while this route is on top ([performRouteName]).
        settings: const RouteSettings(name: performRouteName),
        builder: (_) => PerformProgramScreen(
          program: program,
          data: data,
          danceOverrides: deletedDances.dances,
          authorNameOverrides: deletedDances.authorNames,
          difficultyLevels: _difficultyLevels,
          renderer: renderer,
          // Resume where the caller left off (issue #434), from the shell's
          // store when there is one, so the place survives this pane being
          // rebuilt by a rotation across the breakpoint (GIG-14).
          initialGroup: resume?.groupIndex ?? 0,
          initialElapsedSeconds: resume?.elapsedSeconds ?? 0,
          initialSlotStartSeconds: resume?.slotStartSeconds ?? 0,
          initialPaused: resume?.paused ?? false,
          initialWalkthroughEndedAtSlotSeconds:
              resume?.walkthroughEndedAtSlotSeconds,
          initialWalkthroughEndedSlotId: resume?.walkthroughEndedSlotId,
          // The exact card that was showing, by slot id (#3084).
          initialSlotId: resume?.slotId,
          initialSlotContent: resume?.slotContent,
          initialPrimarySlotId: resume?.primarySlotId,
          onExit: (state) => resumeStore[program.id] = state,
          afterExitMessenger: messenger,
          // This is the real in-event path: the program is saved, so in-event
          // adjustments (`docs/design/ux.md` §5) persist immediately via the
          // repository (bumping `updatedAt`, and possibly the slot count). The
          // summary and the coexisting Programs list both re-render from their
          // own subscriptions, so neither needs telling.
          //
          // Only the adjustment's own change is written, onto the program as
          // stored and as a compare-and-replace, so a change that landed while
          // Perform was open (Device Sync, typically) is kept rather than
          // overwritten by Perform's copy; Perform is then handed the newer
          // program to show (GIG-6). Uses the repository rather than this
          // pane, which may itself have closed by then.
          onProgramChanged: (before, updated) async {
            final queued = performWrites.then(
              (_) =>
                  writePerformAdjustment(
                    repos.programs,
                    programId: program.id,
                    expected: performBase,
                    before: before.slots,
                    after: updated.slots,
                  ).then((write) {
                    performBase = write.stored;
                    return write;
                  }),
            );
            performWrites = queued.then<void>(
              (_) {},
              // diagnostics: silent — the failure is logged below, where this write is awaited; the next write only needs the queue to move on.
              onError: (_) {},
            );
            final PerformAdjustmentWrite write;
            try {
              write = await queued;
            } on Object catch (error, stackTrace) {
              // export-guard: exempt — Perform adjustment write, not an export
              // diagnostics: logged — Perform keeps the change on screen.
              // `Object`: a program deleted meanwhile fails with a StateError.
              logCaughtError(
                error,
                stackTrace,
                source: 'program_summary_screen._performPersist',
              );
              return null;
            }
            // A refused adjustment wrote nothing: there is nothing to undo after
            // leaving Perform.
            if (!write.refused) storedAfterWrite[updated] = write.stored;
            // The write itself is what reloads this pane and every other view
            // of these slots — the coexisting program list, the Collection's
            // "called N times" badge, a mounted dance detail's calling history.
            // Calling `_load` here as well would load this pane twice for one
            // adjustment (issue #340).
            if (write.refused) {
              return PerformAdjustmentResult.refused(write.stored);
            }
            return write.changedUnderneath
                ? PerformAdjustmentResult.newer(write.stored)
                : null;
          },
          // The "Program adjusted" Undo after leaving Perform restores only
          // while the stored program still equals, field for field, what that
          // adjustment's write stored; the compare and the restore are one
          // transaction, so no edit or sync apply can slip between them
          // (flows-1). It reverses only the adjustment's own change, so a
          // change from elsewhere that the write was applied on top of stays.
          restoreIfUnchanged: (previous, adjusted) async {
            final expected = storedAfterWrite[adjusted];
            if (expected == null) return false;
            return repos.programs.replaceIfUnchanged(
              expected: expected,
              replacement: expected.copyWith(
                slots: renumberSlots(
                  rebaseSlotEdits(
                    before: adjusted.slots,
                    after: previous.slots,
                    onto: expected.slots,
                  ),
                ),
              ),
              updatedAt: DateTime.now().toUtc(),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // One width read for both the top bar and the body, so the two never
    // disagree about whether the secondary actions are inline or folded.
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < AppBreakpoints.compact;
        final program = _loading || _error != null ? null : _program;
        return Scaffold(
          // D-11 "(B) Actions to top bar" (UX6-2): with a top bar, it keeps
          // the word "Program" and carries the record actions; the program's
          // own name keeps its line in the body. The wide split pane has no
          // top bar and keeps the same actions in its body row.
          appBar: widget.showAppBar
              ? AppBar(
                  title: Text(l10n.programsSummaryTitle),
                  actions: program == null
                      ? null
                      : _buildActions(program, compact: compact),
                )
              : null,
          body: _buildBody(compact: compact),
          floatingActionButton: (_program != null)
              ? adaptiveExtendedFab(
                  context,
                  key: const ValueKey('open-builder'),
                  heroTag: 'open-builder',
                  onPressed: _openBuilder,
                  icon: const Icon(Icons.edit_outlined),
                  label: l10n.programsEditProgram,
                )
              : null,
        );
      },
    );
  }

  /// The record actions, in tab order: Perform (only when it is not the
  /// prominent body button), Export, then Mark all performed, Duplicate,
  /// Archive (Unarchive for an archived program) and Delete. Below
  /// [AppBreakpoints.compact] the last four fold into [_secondaryActionsMenu].
  /// Shown in the top bar when there
  /// is one, else at the end of the body's title row.
  List<Widget> _buildActions(Program program, {required bool compact}) {
    final l10n = AppLocalizations.of(context);
    return [
      if (!widget.prominentPerform) _buildPerformAction(program),
      ProgramExportMenu(
        program: program,
        titleFor: (id) => switch (_dances[id]) {
          final dance? => slotDanceTitle(l10n, dance),
          null => _danceTitles[id],
        },
        venuesById: _venuesById,
        danceFor: (id) => _dances[id],
        choreographerFor: (id) => _collectionData?.choreographersById[id],
        authorNamesOverrideFor: (id) => _authorNamesOverride[id],
        interpreterNamesOverrideFor: (id) => _interpreterNamesOverride[id],
        tagFor: (id) => _collectionData?.tagFor(id),
        publishedSourceFor: (id) => _collectionData?.publishedSourceFor(id),
        customFieldFor: (id) => _collectionData?.customFieldFor(id),
        difficultyLevelFor: (id) => _difficultyLevelFor(_dances[id]),
      ),
      if (compact)
        _secondaryActionsMenu(program)
      else ...[
        if (program.slots.any((s) => s.danceId != null))
          IconButton(
            key: const ValueKey('mark-all-performed'),
            tooltip: l10n.programsMarkAllPerformedTooltip,
            icon: const Icon(Icons.done_all),
            onPressed: _markAllPerformed,
          ),
        IconButton(
          key: const ValueKey('summary-duplicate'),
          tooltip: l10n.commonDuplicate,
          icon: const Icon(Icons.copy_all_outlined),
          onPressed: _duplicate,
        ),
        IconButton(
          key: const ValueKey('summary-archive'),
          tooltip: program.isArchived
              ? l10n.programsUnarchive
              : l10n.programsArchive,
          icon: Icon(
            program.isArchived
                ? Icons.unarchive_outlined
                : Icons.archive_outlined,
          ),
          onPressed: program.isArchived ? _unarchive : _archive,
        ),
        IconButton(
          key: const ValueKey('summary-delete'),
          tooltip: l10n.commonDelete,
          icon: const Icon(Icons.delete_outline),
          onPressed: _delete,
        ),
      ],
    ];
  }

  Widget _buildBody({required bool compact}) {
    final l10n = AppLocalizations.of(context);
    if (_loading) {
      return Center(
        child: CircularProgressIndicator(semanticsLabel: l10n.programsLoading),
      );
    }
    final program = _program;
    if (_error != null || program == null) {
      // A failed read can succeed on a second try; a program that is gone
      // cannot, so it offers the way out instead.
      return LoadErrorView(
        icon: LoadErrorView.errorGlyph(context),
        message: _error != null
            ? l10n.programsLoadError
            : l10n.programsSummaryUnavailable,
        onRetry: _error != null ? _load : null,
        onBack: _error != null ? null : widget.onDeleted,
      );
    }

    final theme = Theme.of(context);
    final dateLabel = program.eventDate == null
        ? null
        : formatEventDate(
            program.eventDate!,
            DateFormatScope.of(context),
            MaterialLocalizations.of(context),
            l10n,
          );

    return ListView(
      key: _setList,
      // The bottom inset lets the last slot scroll clear of the Edit FAB.
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.fabClearance,
      ),
      children: [
        if (widget.showAppBar)
          Text(program.title, style: theme.textTheme.headlineSmall)
        else
          Row(
            children: [
              Expanded(
                child: Text(
                  program.title,
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              ..._buildActions(program, compact: compact),
            ],
          ),
        const SizedBox(height: 8),
        _statusLine(program),
        if (program.isArchived)
          const Padding(
            padding: EdgeInsets.only(top: AppSpacing.xxs),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: ProgramArchivedChip(),
            ),
          ),
        if (program.calendarFlag != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.xs,
              children: [
                CalendarFlagLabel(program: program),
                TextButton(
                  key: const ValueKey('clear-calendar-flag'),
                  onPressed: () => _clearCalendarFlag(program),
                  child: Text(AppLocalizations.of(context).calendarClearFlag),
                ),
              ],
            ),
          ),
        if (widget.prominentPerform) ...[
          const SizedBox(height: 16),
          _buildProminentPerform(program),
        ],
        const SizedBox(height: 16),
        if (programFormsLabel(l10n, programSlotForms(program.slots, _dances))
            case final formsLabel?)
          KeyedSubtree(
            key: const ValueKey('program-summary-forms'),
            child: _summaryRow(Icons.category_outlined, formsLabel),
          ),
        if (dateLabel != null) _summaryRow(Icons.event_outlined, dateLabel),
        // The times line under the date (#2350); shown with no date too.
        if (programTimesSummary(
              program,
              l10n,
              use24Hour: use24HourClockOf(context),
            )
            case final times?)
          KeyedSubtree(
            key: const ValueKey('program-summary-times'),
            child: _summaryRow(Icons.schedule_outlined, times),
          ),
        if (resolveVenueLabel(program, _venuesById) case final venueLabel?)
          _summaryRow(Icons.place_outlined, venueLabel),
        if (program.band != null)
          _summaryRow(
            Icons.music_note_outlined,
            l10n.programsSummaryBand(program.band!),
          ),
        if (program.caller != null)
          _summaryRow(
            Icons.campaign_outlined,
            l10n.programsSummaryCaller(program.caller!),
          ),
        if (program.dancerLevel != null)
          _summaryRow(
            Icons.signal_cellular_alt_outlined,
            l10n.programsSummaryLevel(_displayProse(program.dancerLevel!)),
          ),
        // Hidden while Show pay is off (#2355); the stored pay is untouched.
        if ((program.payMinorUnits, program.payCurrency) case (
          final pay?,
          final currency?,
        ) when ShowProgramPayScope.of(context))
          _summaryRow(
            Icons.payments_outlined,
            l10n.programsSummaryPay(
              '${formatPayMinorUnits(pay, currency)} $currency',
            ),
          ),
        if (program.notes.trim().isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(l10n.programsNotesLabel, style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(_displayProse(program.notes)),
        ],
        const SizedBox(height: 24),
        Text(
          programSetListHeader(l10n, program.slots),
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        ..._buildSetList(program),
        const SizedBox(height: AppSpacing.fabClearance),
      ],
    );
  }

  /// The narrow layout's "⋮" menu: Mark all performed, Duplicate, Archive (or
  /// Unarchive) and Delete, under the keys and labels of the buttons they
  /// replace.
  Widget _secondaryActionsMenu(Program program) {
    final l10n = AppLocalizations.of(context);
    return Builder(
      key: const ValueKey('summary-actions-overflow-context'),
      builder: (barContext) => PopupMenuButton<void>(
        style: menuButtonStyle(barContext),
        key: const ValueKey('summary-actions-overflow'),
        tooltip: l10n.programsMoreActions,
        icon: const Icon(Icons.more_vert),
        itemBuilder: (context) => [
          if (program.slots.any((s) => s.danceId != null))
            PopupMenuItem<void>(
              key: const ValueKey('mark-all-performed'),
              onTap: _markAllPerformed,
              child: ListTile(
                leading: const Icon(Icons.done_all),
                title: Text(l10n.programsMarkAllPerformedTooltip),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          PopupMenuItem<void>(
            key: const ValueKey('summary-duplicate'),
            onTap: _duplicate,
            child: ListTile(
              leading: const Icon(Icons.copy_all_outlined),
              title: Text(l10n.commonDuplicate),
              contentPadding: EdgeInsets.zero,
            ),
          ),
          PopupMenuItem<void>(
            key: const ValueKey('summary-archive'),
            onTap: program.isArchived ? _unarchive : _archive,
            child: ListTile(
              leading: Icon(
                program.isArchived
                    ? Icons.unarchive_outlined
                    : Icons.archive_outlined,
              ),
              title: Text(
                program.isArchived
                    ? l10n.programsUnarchive
                    : l10n.programsArchive,
              ),
              contentPadding: EdgeInsets.zero,
            ),
          ),
          PopupMenuItem<void>(
            key: const ValueKey('summary-delete'),
            onTap: _delete,
            child: ListTile(
              leading: const Icon(Icons.delete_outline),
              title: Text(l10n.commonDelete),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
  }

  /// "Perform this program" action shown in the summary's top action Row, the
  /// way into Perform for a saved program (the builder has none). Disabled
  /// (with an explanatory tooltip) when the program has no slots or the
  /// reference data has not loaded yet — never a dead button. The disabled state is exposed to assistive
  /// technology via the button's own disabled semantics, not colour alone.
  Widget _buildPerformAction(Program program) {
    final l10n = AppLocalizations.of(context);
    final canPerform = program.slots.isNotEmpty && _collectionData != null;
    return IconButton(
      key: const ValueKey('summary-perform'),
      tooltip: canPerform
          ? l10n.programsPerformTooltip
          : l10n.programsPerformDisabledTooltip,
      icon: const Icon(Icons.slideshow),
      onPressed: canPerform ? _performProgram : null,
    );
  }

  /// Prominent, full-width "Perform this program" button for the narrow
  /// read-focused summary — the Perform-first primary action a caller reaches
  /// for at a gig. Shares the [ValueKey]`('summary-perform')` and disabled-state
  /// semantics of [_buildPerformAction] (only one is ever in the tree at a
  /// time), so the same dead-button guard and tooltip apply: disabled (never
  /// absent-and-tappable) with an explanatory tooltip when the program has no
  /// slots or the reference data has not loaded yet.
  Widget _buildProminentPerform(Program program) {
    final l10n = AppLocalizations.of(context);
    final canPerform = program.slots.isNotEmpty && _collectionData != null;
    return Tooltip(
      message: canPerform
          ? l10n.programsPerformTooltip
          : l10n.programsPerformDisabledTooltip,
      child: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          key: const ValueKey('summary-perform'),
          onPressed: canPerform ? _performProgram : null,
          icon: const Icon(Icons.slideshow),
          label: Text(l10n.programsPerformTooltip),
        ),
      ),
    );
  }

  /// Marks every primary slot with a dance as performed (now) — alternates are
  /// skipped ([ProgramSlot.isBulkMarkPerformedTarget]) — persists the change,
  /// and reloads the summary. Mirrors [ProgramEditorScreen]'s
  /// `_markAllPerformed` (no confirm dialog), but writes through the repository
  /// immediately because the summary shows a saved program — there is no draft
  /// to fold into a later save. Only reachable when at least one slot has a
  /// dance, matching the builder's guard; with only alternates it marks nothing.
  ///
  /// While "Mark all performed sets the status" is on (the default, GIG-12), it
  /// also sets the status to Performed — even when every primary was already
  /// marked — and Undo puts the status back with the marks.
  Future<void> _markAllPerformed() async {
    final program = _program;
    if (program == null) return;
    final setsStatus =
        MarkAllSetsStatusScope.read(context) &&
        program.status != ProgramStatus.performed;
    final now = nextStoredTimestamp(
      now: DateTime.now().toUtc(),
      current: program.slots.map((s) => s.performedAt),
    );
    final markedSlotIds = <String>{};
    final updatedSlots = <ProgramSlot>[];
    for (final s in program.slots) {
      // Alternates are skipped: one counts as called only once the caller
      // marks it by hand (maintainer ruling, 2026-10-28).
      if (s.isBulkMarkPerformedTarget) {
        markedSlotIds.add(s.id);
        updatedSlots.add(s.copyWith(performedAt: now));
      } else {
        updatedSlots.add(s);
      }
    }
    if (markedSlotIds.isEmpty && !setsStatus) {
      // Every primary was already marked: say why the alternates still are not,
      // rather than doing nothing visible. There is nothing to undo.
      if (program.slots.any(_isUnmarkedAlternate)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(
                context,
              ).programsMarkedAllPerformedExceptAlternates,
            ),
          ),
        );
      }
      return;
    }
    final updated = program.copyWith(
      slots: updatedSlots,
      updatedAt: now,
      status: setsStatus ? ProgramStatus.performed : null,
    );
    // Every stamp target is already marked, so the repository's stamp on the
    // move to Performed (#356) finds nothing left to stamp.
    await _repos.programs.update(updated);
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final exceptAlternates = updatedSlots.any(_isUnmarkedAlternate);
    // A position left with both its planned dance and an alternate marked is
    // named, with Review; both marks stay (#3121 P2).
    final bothMarked = positionsWithBothMarked(updatedSlots, markedSlotIds);
    _bulkUndoSnackBar = showUndoSnackBar(
      messenger,
      message: withBothMarkedCue(l10n, switch ((exceptAlternates, setsStatus)) {
        (true, true) =>
          l10n.programsMarkedAllPerformedExceptAlternatesSetStatus,
        (true, false) => l10n.programsMarkedAllPerformedExceptAlternates,
        (false, true) => l10n.programsMarkedAllPerformedSetStatus,
        (false, false) => l10n.programsMarkedAllPerformed,
      }, bothMarked),
      extraActions: [
        if (bothMarked.isNotEmpty)
          TextButton(
            key: const ValueKey('mark-all-review'),
            onPressed: () => unawaited(_reviewBothMarked(bothMarked.first)),
            child: Text(l10n.programsMarkAllBothMarkedReview),
          ),
      ],
      undoLabel: l10n.commonUndo,
      undoFailedMessage: l10n.commonUndoFailed,
      accessibleNavigation: MediaQuery.accessibleNavigationOf(context),
      onUndo: () => unawaited(
        _undoMarkAllPerformed(
          programId: program.id,
          markedSlotIds: markedSlotIds,
          actionTimestamp: now,
          restoreStatus: setsStatus ? program.status : null,
          messenger: messenger,
          errorMessage: l10n.programsUndoPerformedError,
        ),
      ),
    );
    // Mark-all-performed is exactly the write that made the Collection's
    // "called N times" badge stale (issue #768, gap 3). It used to broadcast
    // for that reason; the badge and the calling history watch `program_slots`
    // themselves now, so the write reaches them unaided and this pane's own
    // stream re-emits for it.
  }

  /// **Review**: scrolls the set list to [primary]'s row, the first position
  /// Mark all performed left with both marks, and says which it is. The
  /// message stays, so its Undo is still there.
  Future<void> _reviewBothMarked(ProgramSlot primary) async {
    final l10n = AppLocalizations.of(context);
    final found = await revealKeyed(
      context,
      ValueKey('summary-slot-${primary.id}'),
      scrollView: _setList,
    );
    if (!found || !mounted) return;
    final danceId = primary.danceId;
    final title = danceId == null
        ? l10n.programsSlotNoteFallback
        : _dances[danceId]?.title ??
              _danceTitles[danceId] ??
              l10n.programsDeletedDanceFallback;
    SemanticsService.sendAnnouncement(
      View.of(context),
      l10n.programsMarkAllBothMarkedRevealed(title),
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  /// The per-row mark-performed toggle (shown while "Show mark-performed
  /// toggles" is on). A plain button in the row, so it needs no swipe or long
  /// press; the semantics name the dance and its state, and the 48dp target is
  /// the [IconButton] default.
  Widget _performedToggle(ProgramSlot slot, String title) {
    final l10n = AppLocalizations.of(context);
    final performed = slot.performedAt != null;
    return Semantics(
      container: true,
      excludeSemantics: true,
      button: true,
      toggled: performed,
      label: performed
          ? l10n.programsSummaryPerformedToggleOn(title)
          : l10n.programsSummaryPerformedToggleOff(title),
      onTap: () => unawaited(_setPerformed(slot.id, title, !performed)),
      child: IconButton(
        key: ValueKey('summary-slot-${slot.id}-performed-toggle'),
        tooltip: performed
            ? l10n.programsSummaryClearPerformedTooltip(title)
            : l10n.programsSummaryMarkPerformedTooltip(title),
        isSelected: performed,
        icon: const Icon(Icons.radio_button_unchecked),
        selectedIcon: const Icon(Icons.check_circle_outline),
        onPressed: () => unawaited(_setPerformed(slot.id, title, !performed)),
      ),
    );
  }

  /// Sets one slot's performed mark to [marking] — what the tapped row
  /// showed, flipped — and offers Undo. A slot already in that state in the
  /// store (another device synced the same mark in, or a double tap) is left
  /// alone rather than flipped back, so a tap never does the opposite of what
  /// the caller saw.
  ///
  /// Marking stamps with [nextStoredTimestamp]; clearing removes the stamp —
  /// the same per-slot behaviour as the builder. The write is computed from the
  /// *stored* program, never [_program] (this pane's possibly stale loaded
  /// copy), and lands through [ProgramRepository.replaceIfUnchanged], so an edit
  /// or sync apply that landed since the read is neither overwritten nor
  /// silently dropped: the compare fails and the toggle re-reads and retries.
  Future<void> _setPerformed(String slotId, String title, bool marking) async {
    final programId = _program?.id;
    if (programId == null || !_togglingSlots.add(slotId)) return;
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final accessibleNavigation = MediaQuery.accessibleNavigationOf(context);
    _invalidateBulkUndo();
    try {
      for (var attempt = 0; attempt < _kTogglePerformedAttempts; attempt++) {
        final stored = await _repos.programs.getById(programId);
        final before = stored?.slots.where((s) => s.id == slotId).firstOrNull;
        // The program or the row is gone (deleted, or removed elsewhere).
        if (stored == null || before == null) return;
        if ((before.performedAt != null) == marking) return;
        final updatedSlots = [
          for (final s in stored.slots)
            if (s.id != slotId)
              s
            else if (marking)
              s.copyWith(
                performedAt: nextStoredTimestamp(
                  now: DateTime.now().toUtc(),
                  current: stored.slots.map((x) => x.performedAt),
                ),
              )
            else
              s.copyWith(clearPerformedAt: true),
        ];
        final wrote = await _repos.programs.replaceIfUnchanged(
          expected: stored,
          replacement: stored.copyWith(slots: updatedSlots),
          updatedAt: DateTime.now().toUtc(),
        );
        if (!wrote) continue;
        // The Undo token is the program as the write stored it. Read back now;
        // if something else already changed this slot there is nothing of ours
        // left to undo, so no Undo is offered.
        final after = await _repos.programs.getById(programId);
        final afterSlot = after?.slots.where((s) => s.id == slotId).firstOrNull;
        final message = marking
            ? l10n.programsSummaryMarkedPerformedSnack(title)
            : l10n.programsSummaryClearedPerformedSnack(title);
        if (!mounted) return;
        if (after == null ||
            afterSlot == null ||
            (afterSlot.performedAt == null) == marking) {
          messenger.showSnackBar(SnackBar(content: Text(message)));
          return;
        }
        showUndoSnackBar(
          messenger,
          message: message,
          undoLabel: l10n.commonUndo,
          undoFailedMessage: l10n.commonUndoFailed,
          accessibleNavigation: accessibleNavigation,
          onUndo: () => unawaited(
            _undoTogglePerformed(
              token: after,
              slotId: slotId,
              restore: before,
              messenger: messenger,
              errorMessage: l10n.programsSummaryUndoPerformedToggleError,
            ),
          ),
        );
        return;
      }
      // Every attempt lost a race with another writer.
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.programsSummaryPerformedToggleError)),
        );
      }
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'program_summary_screen._setPerformed',
      );
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.programsSummaryPerformedToggleError)),
        );
      }
    } finally {
      _togglingSlots.remove(slotId);
    }
  }

  /// Puts one slot back to [restore]'s performed state, but only while the
  /// stored program is still [token] (what the toggle's write stored). The
  /// replacement is [token] with just that slot reverted, so nothing else is
  /// rewritten from an older snapshot.
  Future<void> _undoTogglePerformed({
    required Program token,
    required String slotId,
    required ProgramSlot restore,
    required ScaffoldMessengerState messenger,
    required String errorMessage,
  }) async {
    var restored = false;
    try {
      restored = await _repos.programs.replaceIfUnchanged(
        expected: token,
        replacement: token.copyWith(
          slots: [
            for (final s in token.slots)
              if (s.id != slotId)
                s
              else if (restore.performedAt == null)
                s.copyWith(clearPerformedAt: true)
              else
                s.copyWith(performedAt: restore.performedAt),
          ],
        ),
        updatedAt: DateTime.now().toUtc(),
      );
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'program_summary_screen._undoTogglePerformed',
      );
    }
    if (restored) return;
    messenger
      ..clearSnackBars()
      ..removeCurrentSnackBar();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!messenger.mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(errorMessage)));
    });
  }

  static bool _isUnmarkedAlternate(ProgramSlot s) =>
      s.danceId != null && s.isAlt && s.performedAt == null;

  Future<void> _undoMarkAllPerformed({
    required String programId,
    required Set<String> markedSlotIds,
    required DateTime actionTimestamp,
    required ProgramStatus? restoreStatus,
    required ScaffoldMessengerState messenger,
    required String errorMessage,
  }) async {
    try {
      await _repos.programs.clearPerformedAtIfMatches(
        programId: programId,
        slotIds: markedSlotIds,
        performedAt: actionTimestamp,
        updatedAt: DateTime.now().toUtc(),
        restoreStatus: restoreStatus,
      );
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'program_summary_screen._undoMarkAllPerformed',
      );
      messenger
        ..clearSnackBars()
        ..removeCurrentSnackBar();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!messenger.mounted) return;
        messenger.showSnackBar(SnackBar(content: Text(errorMessage)));
      });
    }
  }

  /// Builds the read-only, ordered set list. Planned dances are numbered 1..n
  /// and the break is not; ALT alternates render indented beneath their
  /// primary with an icon + text label (never colour alone), per
  /// `docs/design/ux.md` §4. With Hide alternates on, only alternates marked
  /// performed remain. Dance rows are tappable and open
  /// [DanceDetailScreen], except a dance in Recently deleted; free-text slots
  /// are plain, non-interactive text. Editing/reordering stays behind the builder FAB.
  List<Widget> _buildSetList(Program program) {
    if (program.slots.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: Text(
            AppLocalizations.of(context).programsSummaryEmptySetList,
            key: const ValueKey('summary-set-list-empty'),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ];
    }

    final rows = <Widget>[];
    // Planned dances are numbered and the break is not, as in the set list's
    // text and PDF (GIG-10).
    var ordinal = 0;
    // The summary is where marks are checked and corrected, so with Hide
    // alternates on it still shows an alternate marked performed (it counts
    // toward calling history); unmarked alternates stay hidden. Output
    // ([Program.outputGrouped]: set list, PDF, exports) is unchanged.
    bool shown(ProgramSlot s) =>
        !program.hideAlternates || !s.isAlt || s.performedAt != null;
    for (final group in program.grouped) {
      // An orphaned leading ALT run is grouped under its first alternate, so
      // a hidden primary must not hide the marked alternates after it.
      if (shown(group.primary)) {
        rows.add(
          _slotRow(
            group.primary,
            ordinalLabel: group.primary.isPlannedDance ? '${++ordinal}' : null,
          ),
        );
      }
      for (final alt in group.alternates.where(shown)) {
        rows.add(_slotRow(alt, ordinalLabel: null, indented: true));
      }
    }
    return rows;
  }

  /// [dance]'s form's dialect, with lark and robin for the roles when [dance]'s
  /// choreographer asked for them (`dialectForDance`), credited as the
  /// exports credit it.
  Dialect _danceDialect(Dance dance) => dialectForDance(
    (ActiveDialectScope.maybeOf(context) ?? DialectsByForm.defaults)
        .wordingForDance(dance),
    title: dance.title,
    authorNames:
        _authorNamesOverride[dance.id] ??
        [
          for (final id in dance.authorIds)
            if (_collectionData?.choreographersById[id]?.name
                case final String name)
              name,
        ],
  );

  String _displayProse(String text) {
    if (!CanonicalDiscouragedTermsScope.of(context)) return text;
    // Program prose (slot and program notes) has no dance form: contra's.
    final dialect =
        (ActiveDialectScope.maybeOf(context) ?? DialectsByForm.defaults)
            .forForm(DanceForm.contra);
    return FigureRenderer(
      shippedTaxonomies.anyForm,
    ).renderFreeTextWithCanonicalDiscouragedTerms(text, dialect);
  }

  Widget _slotRow(
    ProgramSlot slot, {
    required String? ordinalLabel,
    bool indented = false,
  }) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final danceId = slot.danceId;
    // Colour-code accent (issue #270): a *redundant* cue paired with the
    // formation text below. Suppressed when the user disables it. Dark and
    // high-contrast themes (the app's or the OS setting) use the brighter
    // palette.
    final colorCodingEnabled = SetListColorCodingScope.of(context);
    final brightAccents = setListAccentsBright(context);

    Widget leading = SizedBox(
      width: 28,
      child: Text(
        ordinalLabel ?? '',
        textAlign: TextAlign.center,
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );

    // Secondary metadata line (guest caller / planned minutes), shared by all
    // slot types when present. Trimmed for display, matching the builder UI.
    final extras = <String>[
      if (slot.guestCaller != null && slot.guestCaller!.trim().isNotEmpty)
        l10n.programsSummaryGuest(slot.guestCaller!.trim()),
      if (slot.plannedTotalMinutes != null)
        l10n.programsPlannedMinutes(slot.plannedTotalMinutes!),
    ];

    final altBadge = slot.isAlt
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.subdirectory_arrow_right,
                size: 16,
                color: theme.colorScheme.tertiary,
              ),
              const SizedBox(width: 2),
              Text(
                l10n.programsAltBadge,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.tertiary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 6),
            ],
          )
        : null;

    if (danceId != null) {
      final dance = _dances[danceId];
      final storedTitle = dance?.title ?? _danceTitles[danceId];
      // A dance in Recently deleted is marked as Perform marks it, and its row
      // opens nothing: the dance details read live dances only.
      final deleted = dance?.isDeleted ?? false;
      final title = dance == null
          ? storedTitle
          : slotDanceTitle(l10n, dance, markDeleted: true);
      final performed = slot.performedAt != null;
      final showToggle = title != null && ShowPerformedTogglesScope.of(context);
      if (title == null) {
        // The dance no longer resolves (deleted/tombstoned). Render a graceful,
        // non-interactive fallback rather than a broken tappable row.
        return Padding(
          padding: EdgeInsets.only(
            left: indented ? AppSpacing.xl : 0,
            top: AppSpacing.xxs,
            bottom: AppSpacing.xxs,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              leading,
              Icon(
                Icons.report_gmailerrorred_outlined,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ?altBadge,
                    Text(
                      l10n.programsDanceUnavailable,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }

      // The dance's form, named only when the program mixes forms, as the
      // builder and Perform name it (ADR-006 S5). A dance in Recently deleted
      // names none, as it counts toward no mix.
      final formLabel = dance != null && !dance.isDeleted && _mixesForms
          ? danceFormLabel(l10n, dance.form)
          : null;
      final secondaryParts = <String>[
        ?formLabel,
        if (dance != null)
          formationDisplayLabel(
            l10n,
            dance.shownFormation,
            _proseRenderer,
            _danceDialect(dance),
            canonicalizeDiscouragedTerms: CanonicalDiscouragedTermsScope.of(
              context,
            ),
          ),
        if (dance != null)
          if (_difficultyLevelFor(dance) case final level?)
            danceLevelLabel(l10n, level),
        if (dance != null && dance.mixer) l10n.commonMixer,
        // A dance slot may also carry a per-slot caller note (per ProgramSlot
        // docs); surface it like the builder UI does.
        if (slot.text != null && slot.text!.trim().isNotEmpty)
          l10n.programsSummaryNote(_displayProse(slot.text!.trim())),
        ...extras,
      ];
      final secondary = secondaryParts.join(' · ');
      // Non-blocking cue flag, from the dances already loaded (no row reads):
      // unreadable figures, or a dance with nothing at all to call from. A
      // dance with notes or a walkthrough but no figures is normal, unflagged.
      final cueFlag = (dance == null || deleted)
          ? null
          : switch (dance.figuresSource) {
              UnreadableFigures() => l10n.danceFiguresUnreadable,
              DecodedFigures(:final figures)
                  when figures.isEmpty &&
                      dance.callingNotes.trim().isEmpty &&
                      dance.walkthrough.trim().isEmpty =>
                l10n.programsSummaryNoCues,
              _ => null,
            };
      final cueFlagIsError = dance?.figuresSource is UnreadableFigures;

      // Resolve the redundant formation accent (issue #270, extended for mixer
      // flag in issue #732). Only when a dance resolves, color-coding is on, and
      // the family has a themed accent. Mixer-flagged dances get the mixer accent
      // regardless of shape; otherwise the user's own formation colour wins
      // over the family tint (PRES-12) — see setListAccentForRow.
      final accent = (dance != null && colorCodingEnabled)
          ? setListAccentForRow(
              dance.formation.shape,
              dance.mixer,
              userColor: FormationColorsScope.of(
                context,
              )?.overrideFor(dance.formation.shape),
              brightPalette: brightAccents,
            )
          : null;
      // Expose the formation and, for mixer-flagged dances, the mixer term to AT
      // so the row is fully readable without colour (ux.md §4): the accent is
      // never the sole carrier of type/form — mixer-flagged dances append the
      // mixer term to both the visible secondary text and the semantics label.
      final semanticsLabel = [
        slot.isAlt ? l10n.programsSummaryAlternateSemantic(title) : title,
        ?formLabel,
        if (dance != null)
          formationDisplayLabel(
            l10n,
            dance.shownFormation,
            _proseRenderer,
            _danceDialect(dance),
            canonicalizeDiscouragedTerms: CanonicalDiscouragedTermsScope.of(
              context,
            ),
          ),
        if (dance != null && dance.mixer) l10n.commonMixer,
        ?cueFlag,
        // The toggle announces the state itself, so the row does not repeat it.
        if (performed && !showToggle) l10n.programsPerformed,
      ].join('. ');

      final rowBody = MergeSemantics(
        child: Semantics(
          button: !deleted,
          label: semanticsLabel,
          child: InkWell(
            key: ValueKey('summary-slot-${slot.id}'),
            onTap: deleted
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (routeContext) => DanceDetailScreen(
                        danceId: danceId,
                        onReimport: (detail) =>
                            _beginReimport(routeContext, detail),
                      ),
                    ),
                  ),
            child: ExcludeSemantics(
              child: Container(
                key: accent != null
                    ? ValueKey('summary-slot-${slot.id}-accent')
                    : null,
                decoration: accent != null
                    ? BoxDecoration(
                        border: Border(
                          left: BorderSide(color: accent, width: 4),
                        ),
                      )
                    : null,
                padding: EdgeInsets.only(
                  left: accent != null ? AppSpacing.xs : 0,
                  top: AppSpacing.xs,
                  bottom: AppSpacing.xs,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    leading,
                    Icon(
                      deleted
                          ? Icons.report_gmailerrorred_outlined
                          : Icons.music_note_outlined,
                      size: 20,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ?altBadge,
                          Text(title, style: theme.textTheme.bodyLarge),
                          if (secondary.isNotEmpty)
                            Text(
                              secondary,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          if (cueFlag != null)
                            Padding(
                              padding: const EdgeInsets.only(
                                top: AppSpacing.xxxs,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Decorative: the row's label carries the text.
                                  Icon(
                                    cueFlagIsError
                                        ? Icons.warning_amber_outlined
                                        : Icons.info_outline,
                                    size: 16,
                                    color: cueFlagIsError
                                        ? theme.colorScheme.error
                                        : theme.colorScheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      cueFlag,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: cueFlagIsError
                                                ? theme.colorScheme.error
                                                : theme
                                                      .colorScheme
                                                      .onSurfaceVariant,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (performed && !showToggle) ...[
                      Icon(
                        Icons.check_circle_outline,
                        size: 20,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 4),
                    ],
                    if (!deleted)
                      Icon(
                        Icons.chevron_right,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      // A dance in Recently deleted can be restored from its row (LIFE-8).
      // Outside the row's merged semantics, so it is its own button. The row
      // loses its marking when this pane reloads on the restore's write.
      final restoreButton = dance != null && canRestoreSlotDance(dance)
          ? Tooltip(
              message: l10n.programsRestoreDeletedDance,
              child: TextButton(
                key: ValueKey('summary-slot-${slot.id}-restore-dance'),
                onPressed: _restoringDanceIds.contains(dance.id)
                    ? null
                    : () => _restoreSlotDance(dance),
                child: Text(l10n.recentlyDeletedRestore),
              ),
            )
          : null;
      return Padding(
        padding: EdgeInsets.only(
          left: indented ? AppSpacing.xl : 0,
          top: AppSpacing.xxxs,
          bottom: AppSpacing.xxxs,
        ),
        child: showToggle || restoreButton != null
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: rowBody),
                  ?restoreButton,
                  if (showToggle) _performedToggle(slot, title),
                ],
              )
            : rowBody,
      );
    }

    // Free-text slot (break / waltz / announcement): non-interactive text.
    final text = (slotDisplayText(l10n, slot) ?? '').trim();
    final displayText = slot.isPurgedDance != false || slot.isBreak
        ? text
        : _displayProse(text);
    return Padding(
      padding: EdgeInsets.only(
        left: indented ? AppSpacing.xl : 0,
        top: AppSpacing.xs,
        bottom: AppSpacing.xs,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          leading,
          Icon(
            Icons.notes_outlined,
            size: 20,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ?altBadge,
                Text(
                  displayText,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontStyle: FontStyle.italic,
                  ),
                ),
                if (extras.isNotEmpty)
                  Text(
                    extras.join(' · '),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Whether the program's dances are of more than one form, when each
  /// dance's row names its form (ADR-006 S5).
  /// The same set as the type line at the top ([programSlotForms]), so a
  /// dance in Recently deleted counts for neither.
  bool get _mixesForms =>
      programSlotForms(
        _program?.slots ?? const <ProgramSlot>[],
        _dances,
      ).length >
      1;

  DifficultyLevel? _difficultyLevelFor(Dance? dance) {
    if (dance == null) return null;
    for (final level in _difficultyLevels) {
      if (level.id == dance.difficultyLevelId) return level;
    }
    for (final level in _collectionData?.levels ?? const <DifficultyLevel>[]) {
      if (level.id == dance.difficultyLevelId) return level;
    }
    return DifficultyLevel.knownForId(dance.difficultyLevelId);
  }

  /// The program's status as a plain, start-aligned line under the title: the
  /// icon and label with no fill, border or elevation, so it reads as a status
  /// rather than a button. (The list row keeps the chip; there it is one more
  /// piece of metadata on a tappable row, not a lone control.)
  Widget _statusLine(Program program) {
    final theme = Theme.of(context);
    final presentation = programStatusPresentation(
      program.status,
      AppLocalizations.of(context),
    );
    final color = programStatusColor(program.status, theme);
    return Row(
      key: const ValueKey('program-summary-status'),
      children: [
        Icon(
          presentation.icon,
          size: 18,
          color: AppThemeExtension.statusIconColor(color, theme.colorScheme),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(presentation.label, style: theme.textTheme.bodyMedium),
        ),
      ],
    );
  }

  Widget _summaryRow(IconData icon, String text) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: Row(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
