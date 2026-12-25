import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../data/active_dialect_scope.dart';
import '../data/date_format_scope.dart';
import '../data/display_defaults.dart';
import '../data/editor_draft_shutdown_scope.dart';
import '../data/regional_formats.dart';
import '../data/repositories_scope.dart';
import '../data/related_dance_links.dart';
import '../data/shorthand_mappings_scope.dart';
import '../data/user_figures_scope.dart';
import '../diagnostics/error_log.dart';
import '../editor/draft_save_health.dart';
import '../editor/editor_draft_codec.dart';
import '../editor/editor_snapshot.dart';
import '../editor/figure_draft.dart' show FigureBarsRescale;
import '../search/dance_editor_reference_data.dart';
import '../theme/app_motion.dart';
import '../utils/confirm_delete.dart';
import '../utils/scroll_to_error.dart';
import '../utils/shortcut_platform.dart';
import '../utils/undo_snack_bar.dart';
import '../widgets/app_bar_text_action.dart';
import '../widgets/app_shortcuts.dart';
import '../widgets/author_details_flow.dart';
import '../widgets/awaitable_pop_scope.dart';
import '../widgets/confirm_discard_changes.dart';
import '../widgets/load_error_view.dart';
import '../widgets/published_source_details_dialog.dart';
import 'dance_editor/dance_editor_controller.dart';
import 'dance_editor/dance_editor_form.dart';
import 'dance_editor/name_picker.dart';
import 'dance_editor/set_fields_tile.dart';
import 'settings/library_manager_list.dart';
import 'settings/settings_keys.dart';
import '../theme/app_breakpoints.dart';
import '../theme/state_fills.dart';

/// Dance editor (`docs/design/ux.md` §3). Covers the metadata form — title,
/// authors (with inline choreographer/tag creation), formation, form/type,
/// progression, phrase structure, hook, calling notes, tunes, tags, status,
/// URL links, and values for existing custom fields — plus title-required hard
/// validation and non-blocking `validate()` warnings.
///
/// Structured figure entry (roadmap 3.3b) lives in the editable figure list
/// below the metadata; figure reordering affordances land with 3.3c.
///
/// This screen is a slim coordinator: the mutable draft, undo stack, and
/// autosave live in [DanceEditorController] (unit-testable, no [BuildContext]);
/// the scrolling metadata form is [DanceEditorForm]; and the metadata
/// sub-editors live under `screens/dance_editor/`. The screen owns only the
/// reference-data caches, inline shared-entity create/edit dialogs, load
/// orchestration, save/delete, and the app-bar/undo-redo/save chrome.
class DanceEditorScreen extends StatefulWidget {
  const DanceEditorScreen({super.key, this.danceId, this.initialTitle});

  /// The dance being edited, or `null` to create a new dance.
  final String? danceId;

  /// A title to seed a new dance's title field with (issue #881), e.g. when
  /// converting a program note slot to a dance. Ignored when [danceId] is
  /// non-null.
  final String? initialTitle;

  bool get isNew => danceId == null;

  @override
  State<DanceEditorScreen> createState() => _DanceEditorScreenState();
}

class _DanceEditorScreenState extends State<DanceEditorScreen> {
  late CompendiumRepositories _repos;
  late DanceEditorController _controller;
  final _formKey = GlobalKey<FormState>();
  final _formScroll = ScrollController();

  /// The figures pane's, where the form puts the details beside the figures
  /// (#2231).
  final _figuresScroll = ScrollController();
  final _setupController = SetupPanelController();

  /// The Phrase structure panel's, inside the setup panel.
  final _phraseStructureController = ExpansibleController();

  /// Likewise for the More about the set panel.
  final _setFieldsController = ExpansibleController();

  /// True for the frame in which a failed save opens a folded panel to show
  /// an error inside it ([DanceEditorForm.openPanelsInstantly]).
  bool _openPanelsInstantly = false;
  final _moreDetailsController = ExpansibleController();

  /// Per-move insert-time parameter overrides (ROADMAP DD.3), loaded once in
  /// [_load] from the saved Defaults. Empty until loaded (and on any read
  /// failure), so the editor falls back to pure taxonomy defaults rather than
  /// failing. Applies whenever the user inserts a move — for any dance.
  Map<String, Map<String, Object?>> _moveParamDefaults = {};

  /// Whether the opt-in "Free-text entry" dance-authoring toggle is on (issue
  /// #419), loaded once in [_load] from the saved Defaults. Defaults to `false`
  /// (off) until loaded and on any read failure, so the Add flow keeps its
  /// structured behaviour unless the caller has explicitly opted in.
  bool _freeTextEntry = false;

  /// Active dialect for lingo-line styling (discouraged strike-through + role
  /// underline) on the free-text prose fields. Seeded with the default and
  /// kept in sync with [ActiveDialectScope] in [didChangeDependencies], so the
  /// prose fields restyle live when the caller switches dialects — mirroring
  /// the figure/move field.
  DialectsByForm _activeDialects = DialectsByForm.defaults;

  bool _dependenciesInitialized = false;
  void Function()? _unregisterShutdownFlush;
  Object? _loadError;
  bool _saving = false;

  /// Re-entrancy guard for [_delete]; see the note there.
  bool _deleting = false;

  // ---- Reference-data caches (shared entities) ----
  //
  // Populated by [_subscribeReferenceData]'s live [DanceEditorReferenceData]
  // subscription (issue #768), not by [_load]. These fields are pure
  // reference/display data — never handed to [_controller] and never seeded
  // from it — so a write elsewhere (a choreographer renamed, a tag added, a
  // dance retitled) updates the picker options and lookups here without
  // touching the working draft. See [_subscribeReferenceData] for the
  // draft-safety reasoning.
  List<Dance> _allDances = [];
  Map<String, String> _danceNamesById = {};

  /// Dance options for the related-dance picker: all non-deleted dances except
  /// the dance currently being edited.
  List<NameOption> get _danceOptions => [
    for (final d in _allDances)
      if (d.id != widget.danceId) (id: d.id, name: d.title),
  ];

  List<Choreographer> _choreographers = [];
  List<Tag> _referenceTags = [];
  List<Tag> _tags = [];
  Map<String, String> _choreographerNames = {};
  final Map<String, String> _knownTagNames = {};
  Map<String, String> _tagNames = {};

  /// All reusable published sources (autocomplete options for the picker).
  List<PublishedSource> _publishedSources = [];

  /// Published-source lookup by id, for resolving a citation's display title
  /// (and author/year) without re-querying. Kept in sync after inline
  /// create/edit (an optimistic patch reconciled by the next stream emission,
  /// below), mirroring the choreographer caches.
  Map<String, PublishedSource> _sourcesById = {};

  /// The live reference-data subscription, opened in [didChangeDependencies]
  /// alongside [_load], reopened by [_retryLoad], and cancelled in [dispose].
  StreamSubscription<DanceEditorReferenceData>? _refDataSub;

  /// Resolves once the subscription above has delivered its first event
  /// (data or error). [_load] awaits this so the caches above are already
  /// populated — or the failure already surfaced via [_loadError] — before
  /// its first "loaded" render, rather than issuing a second, independent
  /// read of the same tables that would race the subscription's for no
  /// benefit (see [_subscribeReferenceData]'s doc). Completed defensively in
  /// [dispose] too, so a widget disposed before the first event arrives does
  /// not leave [_load]'s continuation suspended forever.
  Completer<void> _initialReferenceDataReady = Completer<void>();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Keep the prose fields' lingo styling live: when the active dialect
    // changes, ActiveDialectScope (an InheritedNotifier) re-runs this, so we
    // push the new dialect into every prose controller. `Dialect` has deep
    // equality, so only walk the controllers when the dialect actually changed
    // (identity fast-path first) to avoid needless O(n) comparisons and
    // listener churn.
    final newDialects = ActiveDialectScope.of(context);
    if (!_dependenciesInitialized) {
      // Kick off exactly once per widget instance: `_load()` appends into the
      // controller's mutable collections, so a second run would duplicate
      // state and leak controllers.
      _dependenciesInitialized = true;
      _activeDialects = newDialects;
      _repos = RepositoriesScope.of(context);
      _createController();
      _load();
      _subscribeReferenceData();
    } else if (!identical(newDialects, _activeDialects) &&
        newDialects != _activeDialects) {
      _activeDialects = newDialects;
      _controller.updateDialects(newDialects);
    }
  }

  /// Lets the controller re-check the dialect the dance is shown in, which
  /// is lark and robin for the roles while its title and authors say its
  /// choreographer asked for them (`dialectForDance`): after the title, the
  /// authors or an author's name changed.
  void _syncEditorDialect() {
    if (!_dependenciesInitialized) return;
    _controller.setAuthorNames(_choreographerNames);
  }

  void _createController() {
    _controller = DanceEditorController(
      repositories: _repos,
      danceId: widget.danceId,
      dialects: _activeDialects,
      initialTitle: widget.initialTitle,
    );
    _controller.addListener(_onControllerChanged);
    _controller.titleController.addListener(_syncEditorDialect);
    final shutdownController = EditorDraftShutdownScope.maybeOf(context);
    if (shutdownController != null) {
      _unregisterShutdownFlush = shutdownController.register(
        _controller.prepareShutdownFlush,
        flushPending: _controller.flushPendingAutosave,
      );
    }
  }

  /// Retries after a load error.
  ///
  /// When the controller finished loading, the error came from the
  /// reference-data stream failing mid-edit, so the draft it holds is live:
  /// only that subscription is reopened and the draft is kept.
  ///
  /// Otherwise [_load] failed part-way. It appends into the controller's
  /// collections, so re-running it on the same controller could duplicate
  /// state; replacing the controller is the one way to start clean. Nothing is
  /// lost by that: the controller never loaded, so there is no draft in it.
  void _retryLoad() {
    if (_loadInFlight) return;
    if (_controller.loaded) {
      unawaited(_refDataSub?.cancel());
      setState(() => _loadError = null);
      _subscribeReferenceData();
      return;
    }
    _unregisterShutdownFlush?.call();
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    unawaited(_refDataSub?.cancel());
    _initialReferenceDataReady = Completer<void>();
    setState(() {
      _loadError = null;
      _createController();
    });
    unawaited(_load());
    _subscribeReferenceData();
  }

  /// Rebuilds the screen whenever the controller's draft/undo/autosave state
  /// changes. Guarded by [mounted] so a late notification (e.g. from a timer
  /// callback that outlived the route) is a no-op.
  void _onControllerChanged() {
    if (mounted) {
      // The authors may have changed; a conversion this starts notifies
      // again, and the second pass finds nothing left to change.
      _syncEditorDialect();
      _syncFigureBarsNotice();
      setState(_rebuildTagOptions);
    }
  }

  /// The edit [_figureBarsNotice] was shown for, so that each is shown once.
  FigureBarsChange? _figureBarsNoticeFor;

  /// The notice of what the latest Meter edit, or a phrase edit that changed
  /// how the figures are counted in bars, did to an English dance's figure
  /// counts, while it is showing or
  /// waiting to (pre-release audit finding A2-02; decision sheet questions 14
  /// and 48).
  _FigureBarsNotice? _figureBarsNotice;

  /// Shows the notice for an edit that changed or kept the figures' counts
  /// ([DanceEditorController.figureBarsChange]), and puts it away once its
  /// Undo would no longer take that edit back: a later edit, or an Undo or
  /// Redo, moved the history on
  /// ([DanceEditorController.canUndoFigureBarsChange]).
  void _syncFigureBarsNotice() {
    final change = _controller.figureBarsChange;
    if (change != null && !identical(change, _figureBarsNoticeFor)) {
      _figureBarsNoticeFor = change;
      _showFigureBarsNotice(change);
    } else if (_figureBarsNoticeFor case final shown?
        when !_controller.canUndoFigureBarsChange(shown)) {
      _closeFigureBarsNotice();
    }
  }

  void _showFigureBarsNotice(FigureBarsChange change) {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final shown = _FigureBarsNotice(messenger);
    shown.controller = showUndoSnackBar(
      messenger,
      key: const ValueKey('meter-bars-notice'),
      actionKey: const ValueKey('meter-bars-notice-undo'),
      message: switch ((change.outcome, change.beatsPerBar)) {
        (FigureBarsRescale.notExact, final int perBar) =>
          l10n.danceEditorMeterFigureBarsNotKept(perBar),
        (FigureBarsRescale.notExact, null) =>
          l10n.danceEditorPhraseFigureBarsNotKept,
        (_, final int perBar) => l10n.danceEditorMeterFigureBarsKept(perBar),
        (_, null) => l10n.danceEditorPhraseFigureBarsKept,
      },
      undoLabel: l10n.commonUndo,
      undoFailedMessage: l10n.commonUndoFailed,
      accessibleNavigation: MediaQuery.accessibleNavigationOf(context),
      onVisible: shown.cameIn,
      onUndo: () {
        // The prompt has already closed itself; the Undo's own notification
        // must not close it again.
        shown.closed = true;
        if (identical(_figureBarsNotice, shown)) _figureBarsNotice = null;
        _controller.undoFigureBarsChange(change);
      },
    );
    _figureBarsNotice = shown;
    unawaited(
      shown.controller.closed.then((_) {
        shown.closed = true;
        if (identical(_figureBarsNotice, shown)) _figureBarsNotice = null;
      }),
    );
  }

  void _closeFigureBarsNotice() {
    final shown = _figureBarsNotice;
    _figureBarsNotice = null;
    shown?.close();
  }

  void _rebuildTagOptions() {
    final staged = _controller.stagedTags.values;
    final referenceIds = _referenceTags.map((tag) => tag.id).toSet();
    _knownTagNames.addAll({for (final tag in _referenceTags) tag.id: tag.name});
    _tags = [
      ..._referenceTags,
      for (final tag in staged)
        if (!referenceIds.contains(tag.id)) tag,
    ];
    final selectedIds = _controller.tagIds.toSet();
    _tagNames = {
      for (final tag in _tags) tag.id: tag.name,
      for (final id in selectedIds)
        if (_knownTagNames[id] != null) id: _knownTagNames[id]!,
    };
  }

  /// Opens the live [DanceEditorReferenceData] subscription (issue #768):
  /// choreographers, tags, all dances and published sources, re-read whenever
  /// a write touches any of them.
  ///
  /// Started alongside [_load] (and reopened by [_retryLoad]), which awaits
  /// [_initialReferenceDataReady] (completed below, on this subscription's
  /// first event) before proceeding to [DanceEditorController.load] — so the
  /// caches above are populated (or the failure already known) before the
  /// screen's first "loaded" render, without [_load] issuing its own,
  /// independent read of the same tables. A second, unsynchronized read would
  /// race this one for no benefit and, worse, could let the two disagree
  /// about whether the initial read failed (see the recovery discussion
  /// below) — one clean source of truth for the initial snapshot, reused for
  /// every later update too, avoids that.
  ///
  /// **Never touches [_controller].** Reassigning `fieldDefs` or re-running
  /// [DanceEditorController.load] from a stream emission would duplicate
  /// per-field text controllers (`load` is documented as safe to call exactly
  /// once) and — the more serious hazard — a `CustomFieldDef` mutated in place
  /// by [DanceEditorController.addChoiceOption] would be clobbered by a stale
  /// stream value racing the write that produced it. `fieldDefs` is therefore
  /// draft-adjacent state owned by the controller, not reference data, and
  /// stays one-shot.
  ///
  /// A stream error means reference data could not be re-read — most likely a
  /// query failure or a database closed under the widget. Since this screen
  /// (unlike the read-only dance detail screen) cannot render its editing
  /// surface meaningfully without a working reference-data channel — the
  /// author/tag/source pickers would silently go stale with no way to signal
  /// that — the error is treated the same way [_load]'s own catch block
  /// treats a failure: `_loadError` is set and the existing error body at
  /// `_buildBody` renders. The in-memory draft and autosave are untouched by
  /// this (only the *rendered* body changes), so nothing already typed is
  /// lost. [_retryLoad] is the way out: once the controller has loaded it
  /// keeps the draft and only reopens this subscription. `cancelOnError: false` so a
  /// subsequent write can still recover the subscription — including when the
  /// *first* event was the failure: `_controller.load` still runs (once
  /// [_initialReferenceDataReady] completes, error or not), so the screen
  /// isn't stuck showing a spinner while a later successful emission clears
  /// `_loadError` out from under it.
  void _subscribeReferenceData() {
    var isFirstEvent = true;
    void completeInitialReadyOnce() {
      if (isFirstEvent) {
        isFirstEvent = false;
        if (!_initialReferenceDataReady.isCompleted) {
          _initialReferenceDataReady.complete();
        }
      }
    }

    _refDataSub = DanceEditorReferenceData.watch(_repos).listen(
      (data) {
        if (mounted) {
          setState(() {
            _loadError = null;
            _choreographers = data.choreographers;
            _referenceTags = data.tags;
            _knownTagNames.addAll({
              for (final tag in data.tags) tag.id: tag.name,
            });
            _rebuildTagOptions();
            _allDances = data.dances;
            _publishedSources = data.publishedSources;
            _choreographerNames = data.choreographerNames;
            _danceNamesById = data.danceNamesById;
            _sourcesById = data.sourcesById;
          });
          // An author renamed elsewhere can change what the dance requires.
          _syncEditorDialect();
        }
        completeInitialReadyOnce();
      },
      onError: (Object error, StackTrace stackTrace) {
        logCaughtError(
          error,
          stackTrace,
          source: 'dance_editor_screen._subscribeReferenceData',
        );
        if (mounted) setState(() => _loadError = error);
        completeInitialReadyOnce();
      },
      cancelOnError: false,
    );
  }

  /// Whether the one-shot title focus request for a new dance has been made.
  bool _titleFocusRequested = false;

  @override
  void dispose() {
    // Its Undo is this editor's to run. Closed once the tree is unlocked
    // (closing can rebuild the messenger), and only while the messenger is
    // still there: not when the whole app is going.
    if (_figureBarsNotice != null) scheduleMicrotask(_closeFigureBarsNotice);
    _formScroll.dispose();
    _figuresScroll.dispose();
    if (_dependenciesInitialized) {
      _unregisterShutdownFlush?.call();
      _controller.removeListener(_onControllerChanged);
      _controller.titleController.removeListener(_syncEditorDialect);
      _controller.dispose();
      _setupController.dispose();
      _phraseStructureController.dispose();
      _setFieldsController.dispose();
      _moreDetailsController.dispose();
    }
    // Unblocks a still-suspended `_load()` continuation if the widget is
    // disposed before the subscription's first event ever arrives (e.g. the
    // route is popped mid-load): completing with no data is safe because
    // `_load()` checks `mounted` again after the await.
    if (!_initialReferenceDataReady.isCompleted) {
      _initialReferenceDataReady.complete();
    }
    unawaited(_refDataSub?.cancel());
    super.dispose();
  }

  /// Whether a [_load] is still running. [_retryLoad] does nothing while it is,
  /// and the Try again button is disabled, so two loads never fill one controller.
  bool _loadInFlight = false;

  Future<void> _load() async {
    _loadInFlight = true;
    try {
      // `fieldDefs` and `dance` seed [_controller] below and are read once,
      // here — not from [_subscribeReferenceData]'s stream; see that method's
      // doc for why they stay one-shot draft-adjacent state.
      final fieldDefsFuture = _repos.customFieldDefs.listAll();
      final danceFuture = widget.danceId == null
          ? null
          : _repos.dances.getById(widget.danceId!);

      // Wait for [_subscribeReferenceData]'s first event (data or error)
      // before continuing to [DanceEditorController.load] below, so the
      // reference-data caches are already populated — or the failure is
      // already known via [_loadError] — by the time the screen's first
      // "loaded" render happens. See that method's doc for why this awaits
      // the *subscription's* read rather than issuing a second, independent
      // one of the same tables.
      await _initialReferenceDataReady.future;
      if (!mounted) return;

      final fieldDefs = await fieldDefsFuture;
      final dance = danceFuture == null ? null : await danceFuture;

      // Load the per-move insert-time param overrides (ROADMAP DD.3). Applies
      // to ANY dance (new or existing) — per-move defaults are about inserting
      // a move, not new-vs-existing. A read/parse failure falls back to an
      // empty map rather than failing the editor load.
      try {
        _moveParamDefaults = moveParamOverridesFromStored(
          await _repos.settings.get(kDefaultMoveParamOverridesKey),
        );
      } catch (_) {
        // diagnostics: silent — per-move param defaults read failed; falls back to empty map.
        _moveParamDefaults = {};
      }
      _controller.moveParamDefaults = _moveParamDefaults;

      // Load the opt-in "Free-text entry" toggle (#419). A read/parse failure
      // falls back to off, so the Add flow keeps its structured behaviour.
      try {
        final stored = await _repos.settings.get(kFreeTextEntryKey);
        _freeTextEntry = stored is bool ? stored : false;
      } catch (_) {
        // diagnostics: silent — free-text entry toggle read failed; falls back to off (structured behaviour).
        _freeTextEntry = false;
      }

      // Hand off to the controller: it seeds the draft (from the dance or
      // new-dance defaults), seeds custom-field controllers, recomputes
      // warnings, detects a pending autosave draft, and pushes the initial
      // undo entry. Its final notify triggers the loaded-state rebuild.
      await _controller.load(
        dance: dance,
        fieldDefs: fieldDefs,
        freeTextEntry: _freeTextEntry,
      );

      // Show the restore/discard dialog AFTER the first build frame so
      // WidgetTester.pumpAndSettle() can settle on the loaded editor before
      // the dialog animation starts.
      if (mounted && _controller.pendingDraft != null) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _maybeShowRestoreDialog(),
        );
      }
    } catch (error, stackTrace) {
      logCaughtError(error, stackTrace, source: 'dance_editor_screen._load');
      if (mounted) setState(() => _loadError = error);
    } finally {
      _loadInFlight = false;
      if (mounted) setState(() {});
    }
  }

  /// Whether Title, the phrase structure or an English dance's tempo or
  /// stated beats per bar, the fields of the list item (two with the details
  /// beside the figures) that holds Title and the setup panel, would refuse
  /// the draft as it stands.
  bool _firstItemInvalid() {
    if (_controller.titleController.text.trim().isEmpty) return true;
    // An English dance's music fields are in the setup panel, its Tempo
    // above the phrase structure, so they are in this item too.
    if (formHasTempo(_controller.form) &&
        danceTempoFieldError(
              AppLocalizations.of(context),
              _controller.tempoController.text,
            ) !=
            null) {
      return true;
    }
    // As is the order its set finishes in.
    if (_controller.offersSetFields &&
        finishingOrderFieldError(
              AppLocalizations.of(context),
              _controller.finishingOrderController.text,
            ) !=
            null) {
      return true;
    }
    // And its Counted in field (#2970), beside the Meter.
    if (formHasBeatsPerBar(_controller.form) &&
        danceBeatsPerBarFieldError(
              AppLocalizations.of(context),
              _controller.beatsPerBarController.text,
            ) !=
            null) {
      return true;
    }
    if (_controller.isFreeForm) return false;
    return phraseStructureFieldError(
          AppLocalizations.of(context),
          _controller.phraseController.text,
          offersNamedPhrases: _controller.offersNamedPhrases,
        ) !=
        null;
  }

  Future<void> _save({
    bool backAtTop = false,
    bool detailsRevealed = false,
  }) async {
    // Text typed into a Move box and not yet applied is settled as leaving the
    // box settles it (AUTH-1): a move name or shorthand is applied, anything
    // else put back. Tapping Save does not always take focus from the box.
    _controller.pendingMoveText.settle();
    // A line still in the free-text composer is added as Enter would add it,
    // so the dance saves with the figure the caller just typed. A line that
    // could not be added stays in the box and the save waits.
    if (!_controller.freeTextComposer.submitPendingLine()) return;
    // Title and the setup panel are near the top of the form's lazy list (or,
    // with the details beside the figures, of its two lists), which lets go
    // of them once scrolled far enough away; `validate()` then cannot ask
    // their fields, and the save would fail with no message. So the draft is
    // checked here, and on an error the form goes back to the top to build
    // them and validates there (pre-release audit GAPF-01).
    if (!backAtTop &&
        (!isBuiltUnder(_formKey, const ValueKey('title-field')) ||
            !isBuiltUnder(_formKey, const ValueKey('setup-tile'))) &&
        _firstItemInvalid()) {
      for (final scroll in [_formScroll, _figuresScroll]) {
        if (scroll.hasClients) scroll.jumpTo(scroll.position.minScrollExtent);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_save(backAtTop: true));
      });
      setState(() {});
      return;
    }
    final hasInvalidCustomFieldNumber = _controller.hasInvalidCustomFieldNumber;
    final hasUnresolvedRelatedDance = _controller.hasUnresolvedRelatedDance;
    // A custom number and a related dance are in More details, at the far end
    // of the form's lazy list, which may not have built them; `validate()`
    // cannot ask a field that is not built, nor can the form scroll to it. So
    // the list is first scrolled until they are, and the save runs again
    // there to show the error on the field itself (#3120, F15 and F24). Not
    // while the title or setup panel is invalid too: that error, at the top,
    // is shown first, and the message there names the field further down.
    if (!detailsRevealed &&
        (hasInvalidCustomFieldNumber || hasUnresolvedRelatedDance) &&
        !isBuiltUnder(_formKey, const ValueKey('more-details-tile')) &&
        !_firstItemInvalid()) {
      unawaited(_revealMoreDetailsAndSave());
      return;
    }
    final formIsValid = _formKey.currentState?.validate() ?? false;
    if (!formIsValid ||
        hasInvalidCustomFieldNumber ||
        hasUnresolvedRelatedDance) {
      // A field folded away in a panel cannot show its message, so the panel
      // holding it is opened. It opens without its animation, so the field
      // is in its final place by the time it is scrolled to: scrolled to
      // mid-animation, it would be left below the screen.
      final opensSetup =
          !_setupController.isExpanded &&
          hasInvalidFieldUnder(_formKey, const ValueKey('setup-tile'));
      // The Phrase structure panel folds inside the setup panel, so an error
      // in it may need both opened.
      final opensPhraseStructure =
          !_phraseStructureController.isExpanded &&
          hasInvalidFieldUnder(
            _formKey,
            const ValueKey('phrase-structure-tile'),
          );
      // So does the More about the set panel.
      final opensSetFields =
          !_setFieldsController.isExpanded &&
          hasInvalidFieldUnder(_formKey, const ValueKey('set-fields-tile'));
      final opensMoreDetails =
          !_moreDetailsController.isExpanded &&
          (hasInvalidCustomFieldNumber ||
              hasUnresolvedRelatedDance ||
              hasInvalidFieldUnder(
                _formKey,
                const ValueKey('more-details-tile'),
              ));
      void scrollToTheError() {
        // `validate()` has put each message on its own field, and scrolls to
        // none of them, so the first is brought into view here, and focused
        // so it can be corrected at once. Only when More details could not
        // be built (it always can be by scrolling, so this is a fallback) is
        // there no field to go to: the message at the top of the form, which
        // names the field, is shown instead.
        if (!isBuiltUnder(_formKey, const ValueKey('more-details-tile')) &&
            (hasInvalidCustomFieldNumber || hasUnresolvedRelatedDance)) {
          scrollToTopForError(context, _formScroll);
        } else {
          scrollToFirstInvalidField(context, _formKey, focus: true);
        }
      }

      if (!opensSetup &&
          !opensPhraseStructure &&
          !opensSetFields &&
          !opensMoreDetails) {
        setState(() {});
        scrollToTheError();
        return;
      }
      // First a frame with the animation off, then open the panels in it.
      setState(() => _openPanelsInstantly = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (opensSetup) _setupController.expand();
        if (opensPhraseStructure) _phraseStructureController.expand();
        if (opensSetFields) _setFieldsController.expand();
        if (opensMoreDetails) _moreDetailsController.expand();
        setState(() => _openPanelsInstantly = false);
        scrollToTheError();
      });
      return;
    }
    // A figure that must still state a value says so on its card, and the
    // dance waits until it is filled in: one entered in this edit that leaves
    // a required param unstated (taxonomy v40: a pass by's or pass through's
    // who and where), or any `custom` formation with no words (v41).
    if (_controller.figuresMissingRequiredParams.isNotEmpty) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: const ValueKey('save-needs-figure-values'),
          content: Text(
            AppLocalizations.of(context).danceEditorSaveNeedsFigureValues,
          ),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    final Dance dance;
    try {
      // Expand compound placeholders with each compound as it is stored now,
      // not as the last watch event left it (#709), and save a use of a
      // figure deleted meanwhile as plain text (#1023). A dance without
      // either does not depend on the user's glossary being readable.
      if (_controller.hasCompoundPlaceholders ||
          _controller.hasUserFigureUses) {
        await _controller.refreshCompounds();
      }
      dance = _controller.buildDance();
      await _repos.transaction(() async {
        final tagIds = <String, String>{};
        for (final tag in _controller.stagedTags.values) {
          if (!dance.tagIds.contains(tag.id)) continue;
          tagIds[tag.id] = await _repos.tags.upsertStaged(
            tag,
            localUserEdit: true,
          );
        }
        final committedTagIds = <String>[];
        final seenTagIds = <String>{};
        for (final id in dance.tagIds) {
          final resolvedId = tagIds[id] ?? id;
          if (seenTagIds.add(resolvedId)) committedTagIds.add(resolvedId);
        }
        final committedDance = dance.copyWith(tagIds: committedTagIds);
        await saveDanceWithRelatedLinks(
          _repos,
          dance: committedDance,
          original: _controller.original,
        );
      });
    } catch (error, stackTrace) {
      logCaughtError(error, stackTrace, source: 'dance_editor_screen._save');
      if (kDebugMode) {
        debugPrint('Could not save dance: $error\n$stackTrace');
      }
      if (!mounted) return;
      setState(() => _saving = false);
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.danceEditorSaveError)));
      return;
    }
    // The dance is committed. Nothing below may report the save as failed or
    // leave the editor open: for a new dance a second Save would mint a fresh
    // id (`buildDance`) and insert a duplicate.
    if (_controller.original == null) await _rememberNewDanceForm(dance.form);
    await _clearDraftAfterCommit();
    _controller.clearStagedTags();
    _controller.markSaved();
    if (mounted) {
      Navigator.of(context).pop(dance.id);
    }
  }

  /// Scrolls the form's list down a screen at a time until More details is
  /// built, then saves again ([_save]'s `detailsRevealed`), so the error on a
  /// custom number or a related dance shows on its field and the field can be
  /// brought into view. Stops at the end of the list.
  Future<void> _revealMoreDetailsAndSave() async {
    final scroll = _formScroll;
    while (mounted &&
        scroll.hasClients &&
        !isBuiltUnder(_formKey, const ValueKey('more-details-tile'))) {
      final position = scroll.position;
      if (position.pixels >= position.maxScrollExtent) break;
      scroll.jumpTo(
        (position.pixels + position.viewportDimension).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        ),
      );
      await WidgetsBinding.instance.endOfFrame;
    }
    if (mounted) await _save(backAtTop: true, detailsRevealed: true);
  }

  /// Records [form] as the form of the last new dance, which a new dance
  /// starts as while the default form is "last used" (ADR-006 §12.2, S2).
  /// Best-effort: the dance is already saved, so a failure is only logged,
  /// and the next new dance starts as the form recorded before.
  Future<void> _rememberNewDanceForm(DanceForm form) async {
    try {
      await _repos.settings.set(kLastUsedDanceFormKey, form.name);
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'dance_editor_screen._rememberNewDanceForm',
      );
    }
  }

  /// How many times [_clearDraftAfterCommit] tries to remove the autosave draft
  /// before giving up.
  static const int _draftCleanupAttempts = 3;

  /// Best-effort removal of the autosave draft after a committed save. A
  /// failure is logged, not surfaced: the work is already saved, so the editor
  /// still closes. If every attempt fails the stale draft remains and would be
  /// offered for restore the next time an editor opens on the same draft key.
  Future<void> _clearDraftAfterCommit() async {
    for (var attempt = 1; attempt <= _draftCleanupAttempts; attempt++) {
      try {
        await _controller.clearDraft();
        return;
      } catch (error, stackTrace) {
        logCaughtError(
          error,
          stackTrace,
          source: 'dance_editor_screen._clearDraftAfterCommit',
        );
      }
    }
  }

  /// Soft-deletes the dance being edited and pops back (with no result) so the
  /// caller (dance detail / list) can reload. Mirrors [DanceDetailScreen]'s
  /// delete: an "Undo" snackbar restores the dance if tapped. Only reachable
  /// for an existing dance (the action is hidden while `widget.isNew`).
  Future<void> _delete() async {
    final id = widget.danceId;
    if (id == null || _deleting) return;
    final l10n = AppLocalizations.of(context);
    final title =
        _controller.original?.title ?? l10n.danceEditorFallbackDanceTitle;
    // Re-entrancy guard (same pattern as `_saving`): a second tap that lands
    // while the soft-delete is still awaiting would run the whole method
    // again — a second write and a second `pop()`, which targets the route
    // *underneath* this one because the first pop is already in flight.
    setState(() => _deleting = true);
    var deleted = false;
    try {
      // ROADMAP G.7: optional confirm dialog before the (still-undoable) delete.
      if (!await confirmDeleteIfEnabled(context, itemLabel: title)) return;
      if (!mounted) return;
      final now = DateTime.now().toUtc();
      await _repos.dances.softDelete(id, at: now);
      if (!mounted) return;
      // Drop the autosave draft so it can't resurface for a deleted dance.
      await _controller.clearDraft();
      if (!mounted) return;
      deleted = true;
      // Capture the messenger before popping so the snackbar is enqueued while
      // this Scaffold is still registered with it.
      final messenger = ScaffoldMessenger.of(context);
      final accessibleNavigation = MediaQuery.accessibleNavigationOf(context);
      showUndoSnackBar(
        messenger,
        key: const ValueKey('deleted-snackbar'),
        message: l10n.commonDeletedSnack(title),
        undoLabel: l10n.commonUndo,
        undoFailedMessage: l10n.commonUndoFailed,
        accessibleNavigation: accessibleNavigation,
        onUndo: () => _repos.dances.restore(id, at: DateTime.now().toUtc()),
      );
      // Pop without a result: the editor's routes are typed `<void>`/`<String>`
      // and every caller reloads independently, so navigating back is enough.
      Navigator.of(context).pop();
    } finally {
      // Once the delete has gone through the route is on its way out, so the
      // control stays disabled: re-enabling it during the exit transition would
      // let a keyboard activation fire a second pop. Declined or failed
      // deletes re-enable it.
      if (!deleted && mounted) setState(() => _deleting = false);
    }
  }

  /// Shows the restore/discard dialog for a pending autosave draft.
  /// Called from a [WidgetsBinding.addPostFrameCallback] so it fires AFTER
  /// the first build, ensuring [WidgetTester.pumpAndSettle] can settle on the
  /// loaded editor state before the dialog animation begins.
  Future<void> _maybeShowRestoreDialog() async {
    final draft = _controller.pendingDraft;
    if (draft == null || !mounted) return;
    _controller.clearPendingDraft();
    final choices = <String, bool>{};
    final ambiguous = <String, FigureDraftSnapshot>{};
    void collect(List<FigureDraftSnapshot> rows, String parent) {
      for (var i = 0; i < rows.length; i++) {
        final path = '$parent${i + 1}';
        final row = rows[i];
        if (draft.unconfirmedRollAwayPaths.contains(path)) {
          ambiguous[path] = row;
        }
        final children =
            row.meanwhileSides ?? row.modifierFigures ?? row.sequenceFigures;
        if (children != null) collect(children, '$path.');
      }
    }

    collect(draft.figureDrafts, '');

    final restore = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          scrollable: true,
          title: Text(AppLocalizations.of(ctx).danceEditorUnsavedDraftTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _restoreDraftMessage(ctx, draft),
              if (ambiguous.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(AppLocalizations.of(ctx).danceEditorDraftRollAwayMessage),
                for (final entry in ambiguous.entries) ...[
                  const SizedBox(height: 16),
                  Text(
                    AppLocalizations.of(
                      ctx,
                    ).danceEditorDraftRollAwayFigure(entry.key),
                    style: Theme.of(ctx).textTheme.titleSmall,
                  ),
                  if (entry.value.note.isNotEmpty) Text(entry.value.note),
                  RadioGroup<bool>(
                    groupValue: choices[entry.key],
                    onChanged: (value) {
                      if (value != null) {
                        update(() => choices[entry.key] = value);
                      }
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final halfSashay in [true, false])
                          RadioListTile<bool>(
                            key: ValueKey(
                              'draft-roll-${entry.key}-$halfSashay',
                            ),
                            contentPadding: EdgeInsets.zero,
                            value: halfSashay,
                            title: Text(
                              UserFiguresScope.rendererOf(ctx).render(
                                Figure(
                                  move: 'roll_away',
                                  params: {
                                    ...entry.value.params,
                                    'halfSashay': halfSashay,
                                  },
                                ),
                                _activeDialects.forForm(draft.form),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ],
          ),
          actions: [
            if (ambiguous.isNotEmpty)
              TextButton(
                key: const ValueKey('draft-later'),
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(AppLocalizations.of(ctx).commonCancel),
              ),
            TextButton(
              key: const ValueKey('draft-discard'),
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(AppLocalizations.of(ctx).danceEditorDiscard),
            ),
            FilledButton(
              key: const ValueKey('draft-restore'),
              onPressed: choices.length == ambiguous.length
                  ? () => Navigator.of(ctx).pop(true)
                  : null,
              child: Text(AppLocalizations.of(ctx).danceEditorRestore),
            ),
          ],
        ),
      ),
      animationStyle: AppMotion.styleFor(context),
    );

    if (!mounted) return;

    if (restore == true) {
      EditorSnapshot current;
      try {
        current = await _controller.withLiveReferences(
          confirmDraftRollAways(draft, choices),
        );
      } catch (error, stackTrace) {
        // A failed read must not lose the draft: restore it as written.
        logCaughtError(
          error,
          stackTrace,
          source: 'dance_editor_screen._restoreDraft',
        );
        current = confirmDraftRollAways(draft, choices);
      }
      if (!mounted) return;
      _controller.applyRestoredDraft(current);
      if (ambiguous.isNotEmpty) {
        _controller.scheduleAutosave();
        await _controller.flushPendingAutosave();
        if (!mounted) return;
      }
      setState(() {
        _rebuildTagOptions();
      });
    } else if (restore == false) {
      await _controller.discardPendingDraft();
    } else {
      // Back/Escape or Cancel must not silently discard uncertain work.
      if (mounted) Navigator.of(context).pop();
    }
  }

  /// The restore prompt's text (AUTH-10): whose draft it is, when it was
  /// saved, and whether the dance has changed since, which restoring would
  /// replace. A draft written before drafts recorded those leaves them out.
  Widget _restoreDraftMessage(BuildContext context, EditorSnapshot draft) {
    final l10n = AppLocalizations.of(context);
    final title = draft.title.trim();
    final lead = !_controller.pendingDraftIsAnotherNewDance
        ? l10n.danceEditorUnsavedDraftMessage
        : title.isEmpty
        ? l10n.danceEditorUnsavedNewDanceDraftUntitledMessage
        : l10n.danceEditorUnsavedNewDanceDraftMessage(title);
    final savedAt = draft.savedAt;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(lead),
        if (savedAt != null) ...[
          const SizedBox(height: 12),
          Text(
            l10n.danceEditorUnsavedDraftSavedAt(
              formatEventDateTime(
                savedAt,
                DateFormatScope.of(context),
                MaterialLocalizations.of(context),
                l10n,
                use24Hour: use24HourClockOf(context),
              ),
            ),
          ),
        ],
        if (_controller.danceChangedSince(draft)) ...[
          const SizedBox(height: 12),
          Text(
            l10n.danceEditorUnsavedDraftChangedSince,
            key: const ValueKey('draft-changed-since'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
      ],
    );
  }

  /// Prompts before discarding unsaved edits when the user backs out of a dirty
  /// editor. Returns `true` when it is safe to leave (no unsaved changes, or the
  /// user confirmed the discard). Uses the shared [confirmDiscardChanges]
  /// prompt, with this editor's own wording.
  Future<bool> _confirmDiscard() async {
    if (!_controller.dirty) return true;
    final l10n = AppLocalizations.of(context);
    final choice = await confirmDiscardChanges(
      context,
      title: l10n.danceEditorDiscardChangesTitle,
      message: l10n.danceEditorDiscardChangesMessage,
      keepEditingLabel: l10n.danceEditorKeepEditing,
      discardLabel: l10n.danceEditorDiscard,
    );
    return choice == DiscardChangesChoice.discard;
  }

  /// Mints (or, on a natural-key match, revives) a [Choreographer] for [name],
  /// upserts it, and returns its id — or `null` when a live author already holds
  /// the name, in which case the snackbar below has said so and nothing is
  /// added. The in-memory cache update is an optimistic patch reconciled a
  /// moment later by [_subscribeReferenceData]'s live stream, kept for the same
  /// immediate-appearance reason documented on [_createSource].
  ///
  /// **This catch is a net, not the fix.** `NamePicker` suppresses "create" for
  /// a name that matches an option under [naturalKeyMatchKey], which is the key
  /// the repository resolves the incumbent by, so a collision should not reach
  /// here at all. It is caught anyway because the two sides agreeing is a
  /// property nothing enforces: before #1410 the picker compared `toLowerCase()`
  /// on raw text while the repository composed to NFC, and the resulting throw
  /// left an unawaited `async` callback — no author, and no message. A future
  /// divergence should cost a snackbar, not silence.
  Future<String?> _createChoreographer(String name) async {
    final minted = Choreographer(id: uuidV4(), name: name.trim());
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final String id;
    try {
      // `upsert` returns the id the row actually occupies, which differs from
      // the minted one when a tombstone already holds this name (schema v25
      // natural-key adoption). Caching the minted id would point the dance at a
      // row that does not exist, and `dance_authors.choreographer_id` is a real
      // FK, so the save fails rather than corrupting — but it fails on an
      // ordinary action: delete a choreographer, then type that name again.
      id = await _repos.choreographers.upsert(minted, localUserEdit: true);
    } on DuplicateNaturalKeyError catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'dance_editor_screen._createChoreographer',
      );
      if (!mounted) return null;
      messenger.showSnackBar(
        SnackBar(
          key: const ValueKey('choreographer-create-duplicate-snackbar'),
          // Not [danceEditorChoreographerDuplicate]: that one says the name was
          // not changed, which describes a rename. Here nothing was created and
          // the existing author is untouched, so the user's next step is to pick
          // it rather than to rename anything.
          content: Text(
            l10n.danceEditorChoreographerCreateDuplicate(minted.name),
          ),
        ),
      );
      return null;
    }
    final choreographer = minted.id == id
        ? minted
        : Choreographer(id: id, name: minted.name);
    // The upsert is the durable effect; only touch in-memory caches if we're
    // still mounted (the create flow awaits this from the picker).
    if (mounted) {
      _choreographers = [..._choreographers, choreographer];
      _choreographerNames = {..._choreographerNames, id: name.trim()};
    }
    return id;
  }

  /// Opens the shared-author details dialog for [id] and, on save, upserts the
  /// updated record and patches the in-memory caches (optimistically — see
  /// [_createSource]). This is an immediate shared-entity write — independent
  /// of the dance draft/autosave/undo stack (author *selection* lives in the
  /// snapshot; contact data does not).
  ///
  /// A new name another live author already holds is offered as a merge
  /// (`docs/design/tags-and-people.md` T3), as the Authors manager offers it;
  /// until T3 it was refused. A merge rewrites every dance's credits, this
  /// one's draft and undo history included ([DanceEditorController.
  /// replaceAuthors]), and offers Undo, which puts the draft back too.
  Future<void> _editChoreographer(String id) async {
    final existing = _choreographers.firstWhere(
      (c) => c.id == id,
      orElse: () => Choreographer(id: id, name: _choreographerNames[id] ?? id),
    );
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final AuthorDetailsOutcome? outcome;
    try {
      outcome = await editAuthorDetails(context, _repos, existing);
    } on DuplicateNaturalKeyError catch (error, stackTrace) {
      // A net: a collision with no live holder is renamed over a deleted
      // one by `editAuthorDetails`, so this is reached only if `upsert`
      // raises it some other way. The rename was not saved, so the caches must
      // not move (#1348).
      logCaughtError(
        error,
        stackTrace,
        source: 'dance_editor_screen._editChoreographer',
      );
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          key: const ValueKey('choreographer-duplicate-snackbar'),
          content: Text(l10n.danceEditorChoreographerDuplicate(error.value)),
        ),
      );
      return;
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'dance_editor_screen._editChoreographer',
      );
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.libraryManagerEditFailed)),
      );
      return;
    }
    if (outcome == null || !mounted) return;
    switch (outcome) {
      case AuthorDetailsSaved(:final stored):
        _patchChoreographer(stored);
      case AuthorDetailsMerged(:final merge):
        await _applyAuthorMerge(merge, fromName: existing.name);
    }
  }

  /// Replaces [stored]'s entry in the in-memory caches, or appends it if the
  /// author wasn't cached (mirrors the defensive `orElse` in
  /// [_editChoreographer]), so the caches never go stale after a
  /// shared-entity edit. [stored] is the row read back rather than what the
  /// dialog returned: sync-spec §4.1's collision carve-out may store the name
  /// un-normalised.
  void _patchChoreographer(Choreographer stored) {
    setState(() {
      final hasEntry = _choreographers.any((c) => c.id == stored.id);
      _choreographers = [
        for (final c in _choreographers)
          if (c.id == stored.id) stored else c,
        if (!hasEntry) stored,
      ];
      _choreographerNames = {..._choreographerNames, stored.id: stored.name};
    });
    _syncEditorDialect();
  }

  /// Follows [merge] in the draft: every merged author becomes the survivor.
  /// Undo reverses the merge and puts the draft's authors, and its undo
  /// history, back as they were, unless the draft has been edited since.
  Future<void> _applyAuthorMerge(
    AuthorMerge merge, {
    required String fromName,
  }) async {
    final survivorId = merge.survivorId;
    final replacement = _controller.replaceAuthors(
      merge.mergedIds.difference({survivorId}),
      survivorId,
    );
    final survivor = await _repos.choreographers.getById(survivorId);
    if (!mounted) return;
    if (survivor != null) _patchChoreographer(survivor);
    final l10n = AppLocalizations.of(context);
    final repos = _repos;
    showLibraryUndoSnackBar(
      context,
      keyPrefix: 'dance-editor-author-merge',
      message: merge.snackText(l10n, fromName),
      onUndo: () async {
        await repos.references.undo(merge.undo);
        if (!mounted) return;
        _controller.restoreAuthors(replacement);
        for (final id in merge.mergedIds) {
          final restored = await repos.choreographers.getById(id);
          if (restored != null && mounted) _patchChoreographer(restored);
        }
      },
    );
  }

  /// Opens the source details dialog to create a new [PublishedSource] with the
  /// typed [title], upserts it, patches the caches, and returns its id (or
  /// `null` if the user cancels). Mirrors [_createChoreographer], but uses the
  /// richer details dialog since a source carries more than a name.
  ///
  /// The cache update below is an **optimistic patch**, not the only path the
  /// new source reaches these fields by: [_subscribeReferenceData]'s live
  /// stream will independently re-read and reconcile them a moment later (the
  /// write above lands in the same table it watches). It is kept anyway so the
  /// newly-created source appears in the picker immediately rather than after
  /// the next coalesced emission (issue #768) — this screen has editor tests
  /// that assert immediate appearance, and making the create flow visibly
  /// asynchronous would be a regression, not a simplification.
  Future<String?> _createSource(String title) async {
    final draft = PublishedSource(id: uuidV4(), title: title.trim());
    final created = await PublishedSourceDetailsDialog.show(context, draft);
    if (created == null || !mounted) return null;
    await _repos.publishedSources.upsert(created, localUserEdit: true);
    if (!mounted) return null;
    setState(() {
      _publishedSources = [
        ..._publishedSources,
        created,
      ]..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
      _sourcesById = {..._sourcesById, created.id: created};
    });
    return created.id;
  }

  /// Opens the shared-source details dialog for [id] and, on save, upserts the
  /// updated record and patches the in-memory caches. This is an immediate
  /// shared-entity write — independent of the dance draft/autosave/undo stack
  /// (which source a dance cites lives in the snapshot; the source's own
  /// bibliographic data does not). Mirrors [_editChoreographer]. See
  /// [_createSource] for why the patch below is optimistic rather than the
  /// only update path.
  Future<void> _editSource(String id) async {
    final existing = _sourcesById[id];
    if (existing == null) return;
    final updated = await PublishedSourceDetailsDialog.show(context, existing);
    if (updated == null || !mounted) return;
    await _repos.publishedSources.upsert(updated, localUserEdit: true);
    if (!mounted) return;
    setState(() {
      _publishedSources = [
        for (final s in _publishedSources)
          if (s.id == id) updated else s,
      ];
      _sourcesById = {..._sourcesById, id: updated};
    });
  }

  /// Mints a [Tag] for [name] and stages it until the owning dance is saved.
  /// Commit-time natural-key reuse/revival happens in [TagRepository.upsertStaged].
  ///
  /// Widened to `Future<String?>` with the rest of `NamePicker.onCreate` so
  /// there is one contract for "the create did not happen" rather than two.
  /// **It never returns null**: staging writes nothing, so there is no
  /// collision to refuse here, and `upsertStaged` resolves a live natural-key
  /// match to the incumbent's id at commit without raising. Every case that
  /// could already happen behaves exactly as before.
  Future<String?> _createTag(String name) async {
    final minted = Tag(id: uuidV4(), name: name.trim());
    _controller.stageTag(minted);
    if (mounted) {
      setState(() {
        _rebuildTagOptions();
      });
    }
    return minted.id;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AwaitablePopScope(
      // canPop mirrors ProgramEditorScreen: when there are unsaved changes the
      // Back button / system gesture is intercepted so we can confirm before
      // discarding (and only then delete the autosave draft). Programmatic
      // Navigator.pop() (called by _save) bypasses canPop and is not affected.
      canPop: !_controller.dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final ok = await _confirmDiscard();
        if (!ok || !context.mounted) return;
        // User confirmed the discard: drop the autosave draft so it can't
        // resurface, then pop.
        await _controller.clearDraft();
        if (!context.mounted) return;
        Navigator.of(context).pop();
      },
      child: Shortcuts(
        shortcuts: {
          const SingleActivator(LogicalKeyboardKey.keyZ, control: true):
              const _UndoIntent(),
          const SingleActivator(LogicalKeyboardKey.keyZ, meta: true):
              const _UndoIntent(),
          const SingleActivator(
            LogicalKeyboardKey.keyZ,
            control: true,
            shift: true,
          ): const _RedoIntent(),
          const SingleActivator(
            LogicalKeyboardKey.keyZ,
            meta: true,
            shift: true,
          ): const _RedoIntent(),
          const SingleActivator(LogicalKeyboardKey.keyY, control: true):
              const _RedoIntent(),
        },
        child: Actions(
          actions: {
            _UndoIntent: CallbackAction<_UndoIntent>(
              onInvoke: (_) => _controller.undo(),
            ),
            _RedoIntent: CallbackAction<_RedoIntent>(
              onInvoke: (_) => _controller.redo(),
            ),
            // Ctrl/Cmd-S, bound app-wide ([appShortcuts]); the same rule as
            // the Save button's.
            SaveIntent: CallbackAction<SaveIntent>(
              onInvoke: (_) {
                if (_controller.loaded && !_saving) unawaited(_save());
                return null;
              },
            ),
          },
          child: Focus(
            autofocus: true,
            child: Scaffold(
              appBar: AppBar(
                title: Text(
                  widget.isNew
                      ? l10n.danceEditorNewDanceTitle
                      : l10n.danceEditorEditDanceTitle,
                ),
                actions: [
                  if (_controller.loaded) ...[
                    if (_controller.draftSaveFailed)
                      const DraftNotSavedMarker(),
                    Semantics(
                      label: l10n.commonUndo,
                      child: IconButton(
                        key: const ValueKey('undo-button'),
                        tooltip: l10n.danceEditorUndoShortcutTooltip(
                          shortcutPlatform(context),
                        ),
                        icon: const Icon(Icons.undo),
                        onPressed: _controller.canUndo
                            ? _controller.undo
                            : null,
                      ),
                    ),
                    Semantics(
                      label: l10n.danceEditorRedoLabel,
                      child: IconButton(
                        key: const ValueKey('redo-button'),
                        tooltip: l10n.danceEditorRedoShortcutTooltip(
                          shortcutPlatform(context),
                        ),
                        icon: const Icon(Icons.redo),
                        onPressed: _controller.canRedo
                            ? _controller.redo
                            : null,
                      ),
                    ),
                    // Below the compact breakpoint Delete folds into a ⋮
                    // menu, so a stray tap beside Save cannot start it and
                    // the title keeps its room (#3073). A new dance has
                    // nothing to delete, so it has no ⋮.
                    if (!widget.isNew &&
                        MediaQuery.sizeOf(context).width <
                            AppBreakpoints.compact)
                      Builder(
                        key: const ValueKey(
                          'dance-editor-actions-overflow-context',
                        ),
                        builder: (barContext) => PopupMenuButton<void>(
                          style: menuButtonStyle(barContext),
                          key: const ValueKey('dance-editor-actions-overflow'),
                          tooltip: l10n.danceMoreActions,
                          icon: const Icon(Icons.more_vert),
                          itemBuilder: (context) => [
                            PopupMenuItem<void>(
                              key: const ValueKey('delete-dance'),
                              enabled: !_deleting,
                              onTap: _delete,
                              child: ListTile(
                                leading: const Icon(Icons.delete_outline),
                                title: Text(l10n.danceEditorDeleteDanceTooltip),
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ],
                        ),
                      )
                    else if (!widget.isNew)
                      IconButton(
                        key: const ValueKey('delete-dance'),
                        tooltip: l10n.danceEditorDeleteDanceTooltip,
                        icon: const Icon(Icons.delete_outline),
                        onPressed: _deleting ? null : _delete,
                      ),
                    // Save goes last in the top bar, as in every full-screen
                    // editor (`docs/design/ux.md`, "Where Save, New and the
                    // record's name go"): a floating Save covered the form's
                    // fields. On a phone it is the check icon; a spinner
                    // stands in for it while a save runs.
                    AppBarTextAction(
                      key: const ValueKey('save-dance'),
                      label: l10n.commonSave,
                      icon: Icons.check,
                      maxWidthFraction:
                          MediaQuery.sizeOf(context).width <
                              AppBreakpoints.compact
                          ? 0
                          : 0.4,
                      busy: _saving,
                      onPressed: _saving ? null : _save,
                    ),
                  ],
                ],
              ),
              body: _buildBody(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loadError != null) {
      return LoadErrorView(
        icon: LoadErrorView.errorGlyph(context),
        message: AppLocalizations.of(context).danceEditorLoadError,
        onRetry: _loadInFlight ? null : _retryLoad,
      );
    }
    if (!_controller.loaded) {
      return const Center(child: CircularProgressIndicator());
    }
    // Registers a dependency so the whole editor rebuilds (and prose fields
    // restyle) when a dialect changes. The controller holds the dialect of the
    // dance's own form, passed down to the lingo hints so they reflect that
    // dialect's discouraged terms.
    ActiveDialectScope.of(context);
    final dialect = _controller.dialect;
    // The outer shortcut Focus(autofocus: true) owns focus from the spinner
    // frame, so the title's own autofocus is dropped; request it once here.
    if (widget.isNew && !_titleFocusRequested) {
      _titleFocusRequested = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.titleFocusNode.requestFocus();
      });
    }
    return DanceEditorForm(
      controller: _controller,
      formKey: _formKey,
      scrollController: _formScroll,
      figuresScrollController: _figuresScroll,
      setupController: _setupController,
      phraseStructureController: _phraseStructureController,
      setFieldsController: _setFieldsController,
      moreDetailsController: _moreDetailsController,
      openPanelsInstantly: _openPanelsInstantly,
      taxonomy: _controller.taxonomy,
      moveParamDefaults: _moveParamDefaults,
      freeTextEntry: _freeTextEntry,
      shorthandMappings: ShorthandMappingsScope.maybeOf(context)?.store,
      compoundShorthands: ShorthandMappingsScope.maybeOf(
        context,
      )?.compoundStore,
      userFigureShorthands: ShorthandMappingsScope.maybeOf(
        context,
      )?.userFigureStore,
      dialect: dialect,
      isNew: widget.isNew,
      authorOptions: [
        for (final c in _choreographers) (id: c.id, name: c.name),
      ],
      choreographerNames: _choreographerNames,
      tagOptions: [for (final t in _tags) (id: t.id, name: t.name)],
      tagNames: _tagNames,
      publishedSources: _publishedSources,
      sourcesById: _sourcesById,
      danceOptions: _danceOptions,
      danceNamesById: _danceNamesById,
      onAddAuthor: (id) {
        // Reached after an await in the picker's onSelected (create flow), so
        // the editor may have been disposed meanwhile.
        if (!mounted) return;
        _controller.addAuthor(id);
      },
      onAddInterpreter: (id) {
        if (!mounted) return;
        _controller.addInterpreter(id);
      },
      onAddTag: (id) {
        if (!mounted) return;
        _controller.addTag(id);
      },
      onAttachSource: (sourceId) {
        // Reached after an await in the picker's create flow, so the editor may
        // have been disposed meanwhile.
        if (!mounted) return;
        _controller.attachSource(sourceId);
      },
      onCreateChoreographer: _createChoreographer,
      onEditChoreographer: _editChoreographer,
      onCreateSource: _createSource,
      onEditSource: _editSource,
      onCreateTag: _createTag,
    );
  }
}

/// Undo intent for the Ctrl/Cmd+Z keyboard shortcut.
class _UndoIntent extends Intent {
  const _UndoIntent();
}

/// Redo intent for the Ctrl/Cmd+Shift+Z (and Ctrl+Y) keyboard shortcuts.
class _RedoIntent extends Intent {
  const _RedoIntent();
}

/// One notice of what an edit did to the figures' counts
/// ([_DanceEditorScreenState._showFigureBarsNotice]). A snackbar can only be
/// closed while it is the one the messenger shows, and a new one waits behind
/// the one going out, so a close asked for before the notice has come in is
/// made when it does.
class _FigureBarsNotice {
  _FigureBarsNotice(this.messenger);

  final ScaffoldMessengerState messenger;
  late final ScaffoldFeatureController<SnackBar, SnackBarClosedReason>
  controller;

  /// Whether it has come in, so it is the snackbar the messenger shows.
  bool visible = false;

  /// Whether it is closed, or closing: closing it again would close another.
  bool closed = false;

  /// Whether a close was asked for before it came in.
  bool closeWhenVisible = false;

  /// Its snackbar has come in (once for each copy the messenger builds).
  void cameIn() {
    visible = true;
    if (closeWhenVisible) close();
  }

  void close() {
    if (closed) return;
    if (!visible) {
      closeWhenVisible = true;
      return;
    }
    closed = true;
    if (messenger.mounted) controller.close();
  }
}
