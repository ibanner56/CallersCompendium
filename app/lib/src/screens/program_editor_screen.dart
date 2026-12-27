import 'dart:async';
import 'dart:math' as math;

import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:printing/printing.dart';

import '../../l10n/app_localizations.dart';
import '../data/user_figures_scope.dart';
import '../data/active_dialect_scope.dart';
import '../data/matrix_column_dialect.dart';
import '../data/canonical_discouraged_terms_scope.dart';
import '../data/date_format_scope.dart';
import '../data/dialect_library_scope.dart';
import '../data/display_defaults.dart';
import '../data/event_rules_scope.dart';
import '../data/calling_history_tracking_scope.dart';
import '../data/require_event_date_for_history_scope.dart';
import '../data/require_performed_for_history_scope.dart';
import '../search/event_rule_check.dart';
import '../search/saved_search_context.dart';
import '../widgets/add_again_dialog.dart';
import '../widgets/program_event_rules.dart';
import '../data/program_templates.dart';
import '../data/editor_draft_shutdown_scope.dart';
import '../data/mark_all_sets_status_scope.dart';
import '../data/matrix_collision_mode_scope.dart';
import '../data/program_matrix_column_config_scope.dart';
import '../data/program_auto_commit_scope.dart';
import '../data/program_dialect.dart';
import '../data/program_times_text.dart';
import '../data/regional_formats.dart';
import '../data/repeated_dance_scope.dart';
import '../data/repositories_scope.dart';
import '../data/show_program_pay_scope.dart';
import '../data/track_history_for_all_callers_scope.dart';
import '../data/calling_history_caller_filter.dart';
import '../data/callersbox_online.dart';
import '../data/contradb_online.dart';
import '../data/import_io.dart';
import '../data/online_search.dart';
import '../data/validation_issue_labels.dart';
import '../data/venue_entity_mode_scope.dart';
import '../diagnostics/error_log.dart';

import '../editor/draft_save_health.dart';
import '../editor/pay_currency.dart';
import '../editor/program_editor_draft_codec.dart';
import '../editor/program_slot_rebase.dart';
import '../editor/program_times.dart';
import '../export/export_labels_l10n.dart';
import '../export/program_matrix_pdf.dart';
import '../export/share_sanitization.dart';
import '../search/collection_data.dart';
import '../search/dance_detail_data.dart';
import '../search/facet_labels.dart' show formationDisplayLabel;
import '../theme/app_motion.dart';
import '../theme/app_shapes.dart';
import '../theme/app_spacing.dart';
import '../theme/keyboard_dismiss.dart';
import '../theme/on_selection_fill.dart';
import '../utils/confirm_delete.dart';
import '../utils/safe_name.dart';
import '../utils/scroll_to_error.dart';
import '../utils/undo_snack_bar.dart';
import '../widgets/app_date_picker.dart';
import '../widgets/app_dropdown_field.dart';
import '../widgets/exclude_focus_when_collapsed.dart';
import '../widgets/app_bar_text_action.dart';
import '../widgets/app_shortcuts.dart';
import '../widgets/awaitable_pop_scope.dart';
import '../widgets/collection_picker.dart';
import '../widgets/picker_suggestions.dart'
    show PickerEventRules, PickerProgramContext;
import '../widgets/placeholder_fill.dart';
import '../widgets/confirm_discard_changes.dart';
import '../widgets/dirty_dialog_guard.dart';
import '../widgets/notice_card.dart';
import '../widgets/venue_picker.dart';
import 'dance_editor_screen.dart';
import 'dance_detail_screen.dart';
import 'dance_reimport_flow.dart';
import 'perform_program_screen.dart';
import 'recently_deleted_screen.dart';
import '../widgets/export_guard.dart';
import '../widgets/load_error_view.dart';
import '../widgets/program_export_menu.dart';
import '../widgets/program_matrix_table.dart';
import '../widgets/program_slot_list_editor.dart';
import '../widgets/program_status_chip.dart';
import '../utils/slot_dance_title.dart';
import '../utils/slot_display_text.dart';
import '../theme/app_breakpoints.dart';
import '../utils/program_count_label.dart';
import '../utils/program_bulk_mark.dart';

/// Full-screen Program Builder (`docs/design/ux.md` §4).
///
/// Builds on the Phase 4.1 metadata editor with the slot list, a dance picker,
/// CC-parity event metadata (band / caller / dancer level), per-slot structured
/// fields (guest caller, planned minutes), ALT grouping, and mark-performed.
///
/// It is pushed as a **focused full-screen route** so its two-pane layout
/// (slots | picker) gets the full content width. It also still supports the
/// Phase 4.1 embedded callbacks so existing callers keep working, but its own
/// [LayoutBuilder] drives the internal responsive behaviour: from
/// [AppBreakpoints.split] (900 px, where every other screen puts a list beside
/// its detail) it shows an inline persistent picker pane; narrower, the picker
/// opens in a modal bottom sheet.
///
/// Language-neutral sentinel stored in [_ProgramEditorScreenState._loadError]
/// when the requested program no longer exists or Undo recovery cannot
/// reconcile the editor. Kept locale-independent (rather than a resolved
/// string) so the message re-localizes if the app language is switched live
/// while this retained editor is off-screen.
enum _ProgramLoadError { missing, undoRecoveryFailed }

enum _PreviewPane { editor, picker }

/// A pending "Add a dance before/after" (#2339): the next dance chosen lands
/// at the boundary of the alternate group holding [slotId]
/// ([Program.insertSlotAtGroupBoundary]), and the insertion then ends.
@immutable
class _SlotInsertion {
  const _SlotInsertion({required this.slotId, required this.after});

  /// The target group's primary when the insertion started. Tracked by id,
  /// not index, so a reorder while the wide-screen banner is up keeps the
  /// target. The banner and announcements name the group's primary as it is
  /// now ([_ProgramEditorScreenState._insertionTargetTitle]), so they follow a
  /// promotion or an edit.
  final String slotId;
  final bool after;
}

enum _AutoCommitResultKind { notCommitted, committed, failed }

class _AutoCommitOutcome {
  const _AutoCommitOutcome({required this.generation, required this.kind});

  const _AutoCommitOutcome.none()
    : generation = null,
      kind = _AutoCommitResultKind.notCommitted;

  const _AutoCommitOutcome.notCommitted(this.generation)
    : kind = _AutoCommitResultKind.notCommitted;

  const _AutoCommitOutcome.committed(this.generation)
    : kind = _AutoCommitResultKind.committed;

  const _AutoCommitOutcome.failed(this.generation)
    : kind = _AutoCommitResultKind.failed;

  final int? generation;
  final _AutoCommitResultKind kind;

  bool get committed => kind == _AutoCommitResultKind.committed;
}

/// [programId] null ⇒ create a new program; otherwise edit that program.
/// Raised into a pending first-value future when its subscription is replaced
/// or disposed (issue #768). Being superseded is not a user-visible failure,
/// so [_ProgramEditorScreenState._load] returns on it without setting state.
class _SupersededLoad implements Exception {
  const _SupersededLoad();
  @override
  String toString() => 'load superseded before its first snapshot';
}

class ProgramEditorScreen extends StatefulWidget {
  const ProgramEditorScreen({
    super.key,
    this.programId,
    this.onSaved,
    this.onDeleted,
    this.onNavigateTo,
    this.callersBoxOnline,
    this.contraDbOnline,
    this.reimportPicker,
    this.pdfLayouter,
    this.templateChoice = const ProgramTemplateChoice.useDefault(),
    this.eventRuleEvaluator = evaluateEventRules,
  });

  final String? programId;

  /// For a new program ([isNew]), which program template it starts from
  /// (#2337): the New program chooser's pick, else the Default template.
  /// Ignored when opening an existing program.
  final ProgramTemplateChoice templateChoice;

  /// Called after a successful save with the program's id (embedded mode).
  final void Function(String programId)? onSaved;

  /// Called when the program leaves the builder from its own actions
  /// (embedded mode): after a successful soft-delete, or after Archive, which
  /// leaves the way Delete does (also when the program was already archived
  /// or deleted elsewhere, so the archive wrote nothing).
  final VoidCallback? onDeleted;

  /// Called after duplication with the new copy's id (embedded mode).
  final void Function(String programId)? onNavigateTo;

  /// Online services used by the picker; omitted in production for the normal
  /// network-backed services and supplied by widget tests.
  final OnlineSearchService? callersBoxOnline;
  final OnlineSearchService? contraDbOnline;
  final ImportPicker? reimportPicker;

  /// Print/share seam for the Matrix tab's PDF export; defaults to
  /// [Printing.layoutPdf]. Supplied by widget tests.
  final PdfLayouter? pdfLayouter;

  /// Checks the program's applied event rules (#2340); a seam so a test can
  /// watch whether it is called. Never called while Event rules is off.
  final EventRuleEvaluator eventRuleEvaluator;

  bool get isNew => programId == null;
  bool get isEmbedded =>
      onSaved != null || onDeleted != null || onNavigateTo != null;

  @override
  State<ProgramEditorScreen> createState() => _ProgramEditorScreenState();
}

class _ProgramEditorScreenState extends State<ProgramEditorScreen>
    with SingleTickerProviderStateMixin {
  /// The editor column's list, which Mark all performed's **Review** steps
  /// through to reach a slot the lazy list has not built (#3121 P2). A key,
  /// not a controller, so the list keeps the primary scroll controller.
  final GlobalKey _editorList = GlobalKey();
  late CompendiumRepositories _repos;

  /// Soft-deleted dances behind [_slots], from [resolveDeletedSlotDances], so
  /// a dance in Recently deleted keeps its title in the slot list and its
  /// figures in the matrix, as it does in Perform (GIG-11). [_danceById]
  /// falls back to it after the live snapshot.
  Map<String, Dance> _deletedSlotDances = const {};

  /// Names of the authors of [_deletedSlotDances] that the collection does not
  /// list because they are in Recently deleted, by choreographer id, from
  /// [resolveDeletedSlotDances]. For the text and PDF exports only (GIG-11).
  Map<String, String> _deletedSlotAuthorNames = const {};

  /// Dance ids [_lookUpDeletedSlotDances] has asked about since the last
  /// collection snapshot, so a rebuild does not ask again for one that
  /// resolved to nothing (a purged dance). Cleared with each snapshot, which
  /// is when a trashed dance can have been restored, purged or newly trashed.
  final Set<String> _deletedSlotLookups = {};

  /// Whether a **Fill** or **Replace…** dance picker is opening or open
  /// (#2338): one at a time across the whole program, so a second tap, on
  /// this slot or another, opens no second sheet.
  bool _dancePickerBusy = false;
  int _deletedSlotLookupGeneration = 0;
  late DanceReimportCoordinator _reimport;
  late final TabController _tabController;
  final _formKey = GlobalKey<FormState>();
  final _moreDetailsController = ExpansibleController();
  final _titleController = TextEditingController();
  final _venueController = TextEditingController();
  final _bandController = TextEditingController();
  final _callerController = TextEditingController();
  final _levelController = TextEditingController();
  final _notesController = TextEditingController();

  /// The pay amount as typed (a plain decimal in [_payCurrency]); empty means
  /// no pay is recorded (issue #1418).
  final _payController = TextEditingController();

  /// Whether the Show pay setting is on ([ShowProgramPayScope], issue #2355),
  /// read in [didChangeDependencies] so the save and draft paths, which run
  /// outside build, see the live value.
  bool _showPay = true;

  /// The ISO 4217 code chosen for the pay; `null` until the person or a loaded
  /// program picks one, in which case the locale's default applies.
  String? _payCurrency;

  bool _loaded = false;
  void Function()? _unregisterShutdownFlush;

  /// Last-seen "track calling history for all callers" setting (issue #583),
  /// used to scope the embedded dance picker's call counts.
  bool _trackHistoryForAllCallers = false;
  Object? _loadError;

  Program? _existing;
  DateTime? _eventDate;

  /// The program's start, end, lesson and arrival times as edited (#2350).
  ProgramTimes _times = const ProgramTimes();

  /// The times the editor last took from the stored program (on load, and
  /// after each save). A save writes a time only if the person changed it away
  /// from this; any other keeps what is stored, so a time synced from another
  /// device while the editor was open is not erased by this editor's stale
  /// copy ([ProgramTimes.merge]; the same rule as [_venueIdBaseline]).
  ProgramTimes _timesBaseline = const ProgramTimes();
  ProgramStatus _status = ProgramStatus.draft;
  bool _hideAlternates = false;

  /// The event rules applied to this program (#2340), in the order they were
  /// applied. The Rules picker changes them straight on the stored program
  /// ([ProgramRepository.updateEventRuleIds]), so a save takes the stored
  /// list; this copy takes the stored one after each pick and save, and when
  /// sync or another writer changes it ([_storedRulesWatch]).
  List<String> _eventRuleIds = const [];

  /// Takes a stored program's rule ids into [_eventRuleIds] as they change.
  StreamSubscription<Object?>? _storedRulesWatch;

  /// Checks [_eventRuleIds] whenever the program changes, while Event rules
  /// is on ([EventRulesEnabledScope]).
  ProgramEventRulesController? _eventRules;

  /// The stored dialect name Perform uses for this program; `null` follows the
  /// application dialect. May name a dialect that no longer exists, which the
  /// picker shows as unavailable instead of dropping (issue #1554).
  String? _dialectName;
  List<ProgramSlot> _slotsBacking = const [];

  /// Live view of [_danceSlotCounts] for the modal picker sheet, which does not
  /// rebuild with this [State]. Kept in step by the `_slots` setter.
  final ValueNotifier<Map<String, int>> _pickerCounts = ValueNotifier(const {});

  CollectionData? _data;
  List<DifficultyLevel> _difficultyLevels = const [];
  _PreviewPane? _previewPane;
  String? _previewDanceId;
  OnlinePreview? _previewOnline;
  OnlineSearchResultRow? _previewOnlineResult;
  String? _previewError;
  bool _previewLoading = false;
  bool _previewPersistent = false;

  /// The pending "Add a dance before/after", or null when the next add goes to
  /// the end (#2339).
  _SlotInsertion? _insertion;

  /// Whether the narrow-screen picker sheet for [_insertion] is open.
  bool _insertionSheetOpen = false;
  int _previewGeneration = 0;
  bool _saving = false;

  /// Re-entrancy guard for [_delete]; see the note there.
  bool _deleting = false;

  /// Re-entrancy guard for [_archive] and [_unarchive], as [_deleting] is for
  /// [_delete].
  bool _archiving = false;

  /// Re-entrancy guard for [_duplicate], which replaces this route.
  bool _duplicating = false;

  /// Whether an action that can take the builder off screen (Save, Archive or
  /// Unarchive, Delete, Duplicate) is running. Each of them refuses to start
  /// meanwhile: two of them would pop or replace twice, and the second would
  /// take the route underneath.
  bool get _leaving => _saving || _archiving || _deleting || _duplicating;
  bool _dirty = false;
  final Set<Object> _pickerImportOwners = {};
  bool _autoCommitEnabled = false;
  bool _autoCommitInFlight = false;
  int? _autoCommitPersistedGeneration;
  int _bulkUndoActionToken = 0;
  int? _pendingBulkUndoActionToken;
  int? _persistedBulkUndoActionToken;
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _bulkUndoSnackBar;
  Set<String>? _pendingBulkUndoSlotIds;
  Program? _pendingBulkUndoBaseline;
  DateTime? _pendingBulkUndoTimestamp;

  /// The status Mark all performed replaced when it also set Performed
  /// (GIG-12), so Undo can put it back; `null` when it left the status alone.
  ProgramStatus? _pendingBulkUndoPriorStatus;
  bool? _pendingBulkUndoWasDirty;
  int? _pendingBulkUndoEditGeneration;
  int _bulkUndoGeneration = 0;
  int _editGeneration = 0;

  int _collectionDataGeneration = 0;

  bool get _pickerImporting => _pickerImportOwners.isNotEmpty;

  void _setPickerImportActivity(Object owner, bool active) {
    if (!mounted || active == _pickerImportOwners.contains(owner)) return;
    setState(() {
      if (active) {
        _pickerImportOwners.add(owner);
      } else {
        _pickerImportOwners.remove(owner);
      }
    });
  }

  OnlineSearchService _onlineServiceFor(OnlineSource source) =>
      switch (source) {
        OnlineSource.callersBox =>
          widget.callersBoxOnline ?? CallersBoxOnline(),
        OnlineSource.contraDb => widget.contraDbOnline ?? ContraDbOnline(),
      };

  void _showSavedPreview(
    String danceId,
    _PreviewPane pane, {
    required bool persistent,
  }) {
    ++_previewGeneration;
    setState(() {
      _previewPane = pane;
      _previewDanceId = danceId;
      _previewOnline = null;
      _previewOnlineResult = null;
      _previewError = null;
      _previewLoading = false;
      _previewPersistent = persistent;
    });
  }

  void _endSavedPreview(String danceId) {
    if (_previewPersistent || _previewDanceId != danceId) return;
    _clearPreview();
  }

  Future<void> _showOnlinePreview(
    OnlineSearchResultRow result,
    _PreviewPane pane, {
    required bool persistent,
  }) async {
    final generation = ++_previewGeneration;
    setState(() {
      _previewPane = pane;
      _previewDanceId = null;
      _previewOnline = null;
      _previewOnlineResult = result;
      _previewError = null;
      _previewLoading = true;
      _previewPersistent = persistent;
    });
    try {
      final preview = await _onlineServiceFor(
        result.source,
      ).loadPreview(_repos, result);
      if (!mounted || generation != _previewGeneration) return;
      setState(() {
        _previewOnline = preview;
        _previewLoading = false;
      });
    } catch (error, stackTrace) {
      logCaughtErrorTypeOnly(
        error,
        stackTrace,
        source: 'program_editor_screen._showOnlinePreview',
      );
      if (!mounted || generation != _previewGeneration) return;
      setState(() {
        _previewError = AppLocalizations.of(
          context,
        ).onlineLoadError(result.source.label);
        _previewLoading = false;
      });
    }
  }

  void _endOnlinePreview(OnlineSearchResultRow result) {
    final previewResult = _previewOnlineResult;
    if (_previewPersistent ||
        _previewPane == null ||
        previewResult == null ||
        previewResult.source != result.source ||
        previewResult.id != result.id) {
      return;
    }
    _clearPreview();
  }

  void _clearPreview() {
    ++_previewGeneration;
    if (_previewPane == null) return;
    setState(() {
      _previewPane = null;
      _previewDanceId = null;
      _previewOnline = null;
      _previewOnlineResult = null;
      _previewError = null;
      _previewLoading = false;
      _previewPersistent = false;
    });
  }

  Widget _buildPreviewPane() {
    final danceId = _previewDanceId;
    final online = _previewOnline;
    final content = _previewLoading
        ? const Center(child: CircularProgressIndicator())
        : _previewError != null
        ? Center(child: Text(_previewError!, textAlign: TextAlign.center))
        : danceId != null
        ? DanceDetailScreen(
            key: ValueKey('program-preview-$danceId'),
            danceId: danceId,
            readOnly: true,
            onReimport: _beginReimport,
            onClose: _clearPreview,
            onPreviewNavigate: (target) => _showSavedPreview(
              target,
              _previewPane!,
              persistent: _previewPersistent,
            ),
          )
        : online != null
        ? DanceDetailScreen.readOnlyPreview(
            key: ValueKey(
              'program-online-preview-${online.result.source.name}-${online.result.id}',
            ),
            data: online.detail,
            onClose: _clearPreview,
            onPreviewNavigate: (target) => _showSavedPreview(
              target,
              _previewPane!,
              persistent: _previewPersistent,
            ),
          )
        : const SizedBox.shrink();
    return Column(
      children: [
        if (_previewPersistent && (_previewLoading || _previewError != null))
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              key: const ValueKey('program-preview-close'),
              tooltip: AppLocalizations.of(context).commonClose,
              icon: const Icon(Icons.close),
              onPressed: _clearPreview,
            ),
          ),
        Expanded(child: content),
      ],
    );
  }

  Future<void> _openSavedPreviewSheet(String danceId) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * 0.9,
          child: DanceDetailScreen(
            key: ValueKey('program-preview-sheet-$danceId'),
            danceId: danceId,
            readOnly: true,
            onReimport: _beginReimport,
            onPreviewNavigate: (target) {
              Navigator.of(sheetContext).pop();
              unawaited(_openSavedPreviewSheet(target));
            },
          ),
        ),
      ),
      sheetAnimationStyle: AppMotion.styleFor(context),
    );
  }

  Future<void> _openOnlinePreviewSheet(OnlineSearchResultRow result) {
    final preview = _loadOnlinePreviewForSheet(result);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * 0.9,
          child: FutureBuilder<OnlinePreview>(
            future: preview,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Text(
                    AppLocalizations.of(
                      context,
                    ).onlineLoadError(result.source.label),
                    textAlign: TextAlign.center,
                  ),
                );
              }

              final data = snapshot.data;
              if (data == null) return const SizedBox.shrink();
              return DanceDetailScreen.readOnlyPreview(
                key: ValueKey(
                  'program-online-preview-sheet-${result.source.name}-${result.id}',
                ),
                data: data.detail,
                onPreviewNavigate: (target) {
                  Navigator.of(sheetContext).pop();
                  unawaited(_openSavedPreviewSheet(target));
                },
              );
            },
          ),
        ),
      ),
      sheetAnimationStyle: AppMotion.styleFor(context),
    );
  }

  Future<OnlinePreview> _loadOnlinePreviewForSheet(
    OnlineSearchResultRow result,
  ) async {
    try {
      return await _onlineServiceFor(result.source).loadPreview(_repos, result);
    } catch (error, stackTrace) {
      logCaughtErrorTypeOnly(
        error,
        stackTrace,
        source: 'program_editor_screen._openOnlinePreviewSheet',
      );
      rethrow;
    }
  }

  /// Column **ids** (`MatrixColumn.moveId`) the caller has hidden from the
  /// on-screen program matrix via each column header's hide glyph (#669).
  /// Keyed by id, not index (issue #935), so a reorder or removal of the
  /// app-wide column config can never make a stored index hide the wrong
  /// column. Purely an ephemeral view preference — session-only, not persisted
  /// with the program — and scoped to this screen instance, so it naturally
  /// resets whenever a different program is opened (each open creates a fresh
  /// `ProgramEditorScreen`/state, never reuses this one for another
  /// program id). Never affects the PDF export, which always renders every
  /// column regardless of what's hidden on screen.
  final Set<String> _hiddenMatrixColumns = {};

  /// Whether alternate rows are included in the on-screen matrix. This is a
  /// transient view preference, independent of the persisted set-list output
  /// flag [_hideAlternates].
  bool _showMatrixAlternates = true;

  /// Whether the on-screen matrix shows phrase labels alongside priority
  /// glyphs. This is transient and deliberately never exported.
  bool _showMatrixPhrases = false;

  /// Debounced autosave timer for the in-progress draft (issue #436). Persists
  /// the working set list to [SettingsRepository] so an OS background/kill
  /// before an explicit Save no longer silently loses it.
  Timer? _autosaveTimer;
  Timer? _autoCommitTimer;

  /// Chains every [_saveDraft] write onto its predecessor so writes to
  /// [_draftKey] never run concurrently. [_clearDraft] awaits the tail before
  /// removing the draft; because each link only starts once the previous one
  /// has finished, awaiting the *latest* tail transitively waits for *every*
  /// write scheduled so far — not just the most recent one — so an in-flight
  /// autosave (however many are queued) can never complete *after* the
  /// removal and resurrect a just-cleared draft (issue #616).
  Future<void> _saveQueueTail = Future<void>.value();
  Future<_AutoCommitOutcome> _commitQueueTail =
      Future<_AutoCommitOutcome>.value(const _AutoCommitOutcome.none());

  /// Bumped by every [_clearDraft] call. A save started before the bump
  /// skips its write if it observes a newer generation, so a cleanup that
  /// races a save can never be undone by that save — without permanently
  /// disabling autosave for the rest of the session (e.g. after the
  /// corrupt-draft cleanup in [_maybeStageDraft]).
  int _draftGeneration = 0;

  /// `true` while [_applyRestoredDraft] repopulates state from a restored draft,
  /// so [_scheduleAutosave] doesn't re-arm a write mid-restore.
  bool _restoringDraft = false;
  bool _shutdownFlushActive = false;

  /// A decoded draft staged by [_load] awaiting a restore/discard prompt; shown
  /// after the first frame by [_maybeShowRestoreDialog].
  ProgramEditorDraft? _pendingDraft;

  /// The program's linked venue id (enriched venue mode). Kept independently
  /// from [_venueController] (free-text simple mode) so flipping the venue
  /// entity mode is lossless — neither field clears the other.
  String? _venueId;

  /// The `venueId` the editor last took from the stored program (on load, and
  /// after each save). A save writes [_venueId] only if the person changed it
  /// away from this; otherwise it keeps whatever is stored, so a link made
  /// elsewhere while the editor was open (the offer to link typed venues, a
  /// sync) is not erased by this editor's stale copy (GIG-7).
  String? _venueIdBaseline;

  /// The resolved [Venue] for [_venueId], loaded so the simple-mode read-only
  /// fallback can show its name. `null` when no venue is linked.
  Venue? _linkedVenue;

  /// The dialect of each dance form, from [ActiveDialectScope].
  DialectsByForm _dialects = DialectsByForm.defaults;

  /// The dialect of the program's own text and of what spans dances (the
  /// picker's query; a matrix column whose figure has no single form, see
  /// [_dialectForMatrixColumn]): contra's. A program has no form
  /// (ADR-006 §12.2, S5); each dance reads in its own form's ([_dialects]).
  Dialect get _dialect => _dialects.forForm(DanceForm.contra);

  /// The dialect the dance [danceId] is shown in: its own form's, with lark
  /// and robin when its choreographer asked for them. `null` when the dance
  /// isn't loaded.
  Dialect? _dialectForSlotDance(String danceId) =>
      switch (_danceById(danceId)) {
        final dance? => dialectForDance(
          _dialects.wordingForDance(dance),
          title: dance.title,
          authorNames: _slotDanceAuthorNames(dance),
        ),
        null => null,
      };

  /// The dialect a column of [matrix] is named in ([matrixColumnDialect]):
  /// its figure's form's. A figure of a form with its own taxonomy (an `ecd_`
  /// or `sq_` move) reads in that form's. A figure with no prefix is
  /// contra's, and a dance of any form can use it (an English or square
  /// dance may keep a contra figure from an earlier import): it reads in the
  /// form of the dances that use it when they are all of one form, and in
  /// [_dialect] when they mix forms. A contra or English figure that every
  /// dance using it borrows reads in those dances' form's wording dialect
  /// (`DialectsByForm.wordingFor`, ADR-010 §4.7). A column no dance uses (a
  /// baseline swing column the matrix always shows) reads in the program's
  /// form when all its dances are of one form. A column of a figure of the
  /// user's own reads in the dialect of the form it was made for, however the
  /// dances using it read (#2294); a free-text custom column, or one that
  /// isn't a figure, reads in [_dialect].
  Dialect _dialectForMatrixColumn(ProgramMatrix matrix, MatrixColumn column) =>
      _dialectForColumn(
        column,
        usedBy: () => {
          for (final row in matrix.rows)
            if (row.contains(column)) _danceById(row.danceId)?.form,
        },
        program: () => {
          for (final row in matrix.rows) _danceById(row.danceId)?.form,
        },
      );

  /// The dialect a column a **Suggested** reason names is read in, so a reason
  /// names a figure as its column in the matrix does (#2294). The picker has
  /// no matrix to say which dances use the column, so an unprefixed figure
  /// reads in the form of the program's dances when they are all of one form,
  /// and in [_dialect] when they mix forms or there are none (the same fallback
  /// [_dialectForMatrixColumn] gives a column no dance uses).
  Dialect _dialectForSuggestedColumn(MatrixColumn column) => _dialectForColumn(
    column,
    usedBy: () => const {},
    program: () => {
      for (final slot in _slots)
        if (slot.danceId case final id?) _danceById(id)?.form,
    },
  );

  /// [matrixColumnDialect] for [column], with the dances that use it
  /// ([usedBy]) and all the program's dances ([program]).
  Dialect _dialectForColumn(
    MatrixColumn column, {
    required Set<DanceForm?> Function() usedBy,
    required Set<DanceForm?> Function() program,
  }) => matrixColumnDialect(
    column,
    dialects: _dialects,
    fallback: _dialect,
    userFigure: (id) => UserFiguresScope.shownCatalogOf(context)[id],
    usedBy: usedBy,
    program: program,
  );

  /// [_dialectForMatrixColumn] for every column of [matrix], by move ID, and
  /// each row's dance's dialect ([_dialectForSlotDance]) by dance ID: worked
  /// out once per matrix, not once per cell.
  ({Map<String, Dialect> columns, Map<String, Dialect> rows}) _matrixDialects(
    ProgramMatrix matrix,
  ) => (
    columns: {
      for (final column in matrix.columns)
        column.moveId: _dialectForMatrixColumn(matrix, column),
    },
    rows: {
      for (final row in matrix.rows)
        row.danceId: _dialectForSlotDance(row.danceId) ?? _dialect,
    },
  );

  /// The Programs "flag exact beat overlap only" matrix-collision setting
  /// (issue #962), read unconditionally in [didChangeDependencies] every
  /// build so a live toggle updates the Matrix tab immediately — mirroring
  /// the #948 fix for [_trackHistoryForAllCallers] below (a value read only
  /// once behind a first-load guard never re-reads on a later scope change).
  bool _matrixExactBeatCollision = true;

  /// The app-wide program-matrix column configuration (issue #935), read live
  /// from [ProgramMatrixColumnConfigScope] in [didChangeDependencies] (same
  /// #948 reasoning as [_matrixExactBeatCollision]) so an edit to the config
  /// rebuilds the Matrix tab immediately. Defaults to
  /// [MatrixColumnConfig.empty] — today's matrix — when no scope is present.
  MatrixColumnConfig _matrixColumnConfig = MatrixColumnConfig.empty;

  /// Always-on search enrichment for the embedded [CollectionPicker], built
  /// from the union of every saved dialect (presets + custom) so the picker's
  /// search resolves saved-dialect vocabulary regardless of the active dialect
  /// — parity with the main Collection search. Rebuilt in
  /// [didChangeDependencies] when the library changes.
  SearchEnrichment _enrichment = SearchEnrichment.empty;

  /// The dialect list [_enrichment] was built from, used to avoid rebuilding
  /// the union when nothing changed.
  List<Dialect> _enrichmentDialects = const [];

  @override
  void initState() {
    super.initState();
    if (widget.isNew) _openDraftKeys.add(_newProgramDraftKey);
    // Nothing saves or schedules work on a tab change: Save shows on both tabs
    // (#3074), and a switch must never commit or save by itself.
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_unregisterShutdownFlush == null) {
      final shutdownController = EditorDraftShutdownScope.maybeOf(context);
      if (shutdownController != null) {
        _unregisterShutdownFlush = shutdownController.register(
          _prepareShutdownFlush,
          flushPending: _flushPendingAutosave,
        );
      }
    }
    _defaultPayCurrency = defaultPayCurrency(Localizations.localeOf(context));
    _showPay = ShowProgramPayScope.of(context);
    // Read the active dialect if a scope is present; tolerate its absence
    // (e.g. narrow embedded tests) with a sensible default.
    final scope = context
        .dependOnInheritedWidgetOfExactType<ActiveDialectScope>();
    if (scope != null) _dialects = ActiveDialectScope.of(context);

    // Read unconditionally so a live toggle of the setting updates the Matrix
    // tab immediately (the #948 lesson — see the field doc comment).
    _matrixExactBeatCollision = MatrixCollisionModeScope.of(context);
    _matrixColumnConfig = ProgramMatrixColumnConfigScope.of(context);
    final autoCommitEnabled = ProgramAutoCommitScope.of(context);
    if (_autoCommitEnabled != autoCommitEnabled) {
      final wasEnabled = _autoCommitEnabled;
      _autoCommitEnabled = autoCommitEnabled;
      if (!autoCommitEnabled) {
        _autoCommitTimer?.cancel();
      } else if (!wasEnabled && _dirty) {
        _scheduleAutoCommit();
      }
    }

    // Build the always-on enrichment from the union of every saved dialect
    // (presets + custom). Registers a rebuild dependency on the library so a
    // dialect add/edit/delete updates the picker's search live.
    final library = DialectLibraryScope.maybeOf(context);
    final newDialects = library?.all ?? const <Dialect>[];
    if (!listEquals(newDialects, _enrichmentDialects)) {
      _enrichmentDialects = newDialects;
      _enrichment = SearchEnrichment.fromDialects(newDialects);
    }

    // Scope the picker's call counts consistently with the Collection list
    // (issue #583); [of] returns false when the scope is absent (narrow
    // embedded tests), i.e. track all callers.
    //
    // Read UNCONDITIONALLY, outside the first-load guard. It used to be read
    // only inside it, which meant the setting was captured once and never
    // again: `TrackHistoryForAllCallersScope` is an `InheritedNotifier`, so a
    // toggle did rebuild this screen and did call this method — the value was
    // simply never re-read, and the picker served the previous filter's call
    // counts for the rest of the screen's life (issue #948).
    _trackHistoryForAllCallers = TrackHistoryForAllCallersScope.of(context);

    if (!_loaded && _loadError == null && _data == null) {
      _repos = RepositoriesScope.of(context);
      _eventRules ??= ProgramEventRulesController(
        repos: _repos,
        evaluate: widget.eventRuleEvaluator,
      )..addListener(_onEventRulesChecked);
      _storedRulesWatch ??= watchStoredEventRuleIds(
        _repos,
        programId: () => _existing?.id,
        onStored: _adoptStoredEventRuleIds,
      );
      _reimport = DanceReimportCoordinator(
        repos: _repos,
        callersBox: widget.callersBoxOnline ?? CallersBoxOnline(),
        contraDb: widget.contraDbOnline ?? ContraDbOnline(),
        picker: widget.reimportPicker ?? pickImportFile,
      );
      _load();
    } else if (_loaded &&
        _subscribedTrackAllCallers != null &&
        _subscribedTrackAllCallers != _trackHistoryForAllCallers) {
      unawaited(_resubscribePicker());
    }
  }

  Future<void> _beginReimport(DanceDetailData detail) =>
      _reimport.open(context, detail);

  /// Re-opens the picker's subscription under the current caller filter.
  ///
  /// **Reference data only.** The list screen answers the same change with a
  /// full `_boot`, and copying that here would be wrong: this screen holds a
  /// working copy of the program with debounced autosave, so re-running [_load]
  /// would re-read the program from the database and discard whatever the user
  /// has typed. The filter affects the picker's call counts and nothing else on
  /// this screen, so re-subscribing is both sufficient and the only safe scope.
  ///
  /// Gated on [_loaded] so it cannot supersede the initial load: that load
  /// awaits this same first-value future, and cancelling it mid-flight would
  /// raise `_SupersededLoad` into a caller that owns `_loaded` — leaving the
  /// editor on its loading state with nothing left to clear it. The residual
  /// window is a toggle landing *during* the initial load, which needs the user
  /// to reach Settings inside that load's own `await`; the subscription then
  /// keeps the filter it opened with. Left rather than closed with machinery,
  /// because the reconciliation would be unreachable code guarding a state no
  /// navigation can produce.
  Future<void> _resubscribePicker() async {
    try {
      final callerFilter = await resolveCallingHistoryCallerFilter(
        _repos.settings,
        trackAllCallers: _trackHistoryForAllCallers,
      );
      final data = await _watchCollectionData(callerFilter);
      final difficultyLevels = await _repos.difficultyLevels.listAll();
      if (!mounted) return;
      setState(() {
        _setCollectionData(_latestData ?? data);
        _difficultyLevels = difficultyLevels;
      });
    } on _SupersededLoad {
      // diagnostics: silent — a newer re-subscribe replaced this one; it owns
      // `_data` now. Not a failure, just a superseded race loser.
      return;
    } catch (_) {
      // diagnostics: silent — keep last good picker data beside unsaved work; blanking it would be worse than stale.
    }
  }

  /// The live Collection reference data backing the dance picker (issue #768).
  ///
  /// Only the *picker's* data is reactive. The program being edited is
  /// deliberately NOT re-read from the database: this screen holds a working
  /// copy with debounced autosave, so refreshing it from underneath the user
  /// would discard in-flight edits. The split matters — the dances, tags and
  /// authors the picker offers are reference data that should stay current,
  /// while the program is the user's own document.
  StreamSubscription<CollectionData>? _dataSub;

  /// The most recent snapshot the stream has delivered.
  ///
  /// [_load] captures the stream's FIRST value and then awaits more work — the
  /// program fetch, the venue lookup, the default prefill — before assigning
  /// `_data`. A write landing in that gap would otherwise be overwritten by
  /// the older captured value, leaving the picker stale until the *next*
  /// write; this is read at assignment time instead, so the newest value wins.
  CollectionData? _latestData;

  /// Opens the subscription and resolves with its FIRST value, so the existing
  /// load sequence is unchanged while later emits flow into [_data].
  ///
  /// One subscription serves both, rather than a `load()` for the initial
  /// render plus a `watch()` for updates — that would run the whole snapshot
  /// load twice on open.
  /// The live subscription's first-value future, while still pending.
  ///
  /// Held so that whoever abandons the subscription can settle it — see
  /// [_replaceSubscription].
  Completer<CollectionData>? _pendingFirst;

  /// Cancels the live subscription, settling its first-value future first.
  ///
  /// [_load] awaits the stream's FIRST value, so **every path that abandons a
  /// pending first-value future must complete it**. Three exits are handled by
  /// the listener (a value, an error, the source ending); the other two are
  /// invisible to it, because **cancelling a `StreamSubscription` invokes none
  /// of its callbacks**: replacing the subscription, and [dispose].
  ///
  /// Both paths are reachable here. The replace path became reachable when
  /// [_resubscribePicker] landed (issue #948) — before that this screen's
  /// `_load` ran once, guarded by `!_loaded`, and only dispose could abandon a
  /// pending future. The guard was written for the class rather than for the
  /// reachable half, which is why that change needed no new machinery; see
  /// `program_summary_screen`, where round 11 found the replace path live.
  void _replaceSubscription() {
    final pending = _pendingFirst;
    _pendingFirst = null;
    if (pending != null && !pending.isCompleted) {
      pending.completeError(const _SupersededLoad());
    }
    unawaited(_dataSub?.cancel());
    _dataSub = null;
  }

  /// Whether the LIVE subscription was opened under "track all callers".
  ///
  /// Compared against the scope's current value rather than against
  /// [_trackHistoryForAllCallers], which is updated on every dependency change
  /// and so cannot say what the open subscription is actually serving. Null
  /// until the first subscription exists.
  bool? _subscribedTrackAllCallers;

  Future<CollectionData> _watchCollectionData(String? callerFilter) {
    final first = Completer<CollectionData>();
    _replaceSubscription();
    _pendingFirst = first;
    _subscribedTrackAllCallers = _trackHistoryForAllCallers;
    _dataSub =
        CollectionData.watch(
          _repos,
          callerFilter: callerFilter,
          // The editor renders the linked venue's name in simple mode's
          // read-only fallback, from a table `CollectionData` does not carry
          // (issue #944).
          watchVenues: true,
        ).listen(
          (data) {
            _latestData = data;
            if (!first.isCompleted) {
              _pendingFirst = null;
              first.complete(data);
              return;
            }
            if (mounted) {
              setState(() => _setCollectionData(data));
            }
            // Re-resolve the linked venue on every later emit (issue #944).
            //
            // Opting into `watchVenues` is necessary and not sufficient: it makes
            // the stream fire on a venue write, but `_linkedVenue` is populated by
            // `_load`, which runs once per editor. Without this the rename would
            // wake the picker and leave the label beside it showing the old name —
            // a *partially* refreshed screen, which is harder to notice than one
            // that never updates.
            //
            // `_refreshLinkedVenue` already drops a result whose id no longer
            // matches `_venueId`, so a rename landing while the user is changing
            // the link cannot resurrect the old selection.
            final linkedId = _venueId;
            if (linkedId != null) unawaited(_refreshLinkedVenue(linkedId));
          },
          onError: (Object error) {
            if (!first.isCompleted) {
              // diagnostics: silent — propagates via `first.completeError`, which
              // `_resubscribePicker`'s `catch` (logged there) or `_load`'s `catch`
              // (also logged) receives, depending on which call opened this
              // subscription; not logged twice for the same failure.
              _pendingFirst = null;
              first.completeError(error);
              return;
            }
            // diagnostics: silent — a LATER failure keeps the picker on its last
            // good data rather than blanking it: this is reference data beside an
            // editor holding unsaved work, so an empty picker would be worse than
            // a slightly stale one. Only a first-load failure (branch above) is
            // logged, via wherever it propagates to.
          },
          onDone: () {
            // The source can end without ever emitting — the database closed while
            // this screen was opening, which happens in teardown. Completing the
            // future is what stops `_load` awaiting forever; the error routes to
            // the screen's existing load-failure branch.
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

  /// Re-runs [_load] after a failed read. Safe to do without a discard prompt:
  /// the editor body is not shown while [_loadError] is set, so there is no
  /// typed input to lose.
  void _retryLoad() {
    setState(() {
      _loadError = null;
      _loaded = false;
    });
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final callerFilter = await resolveCallingHistoryCallerFilter(
        _repos.settings,
        trackAllCallers: _trackHistoryForAllCallers,
      );
      final data = await _watchCollectionData(callerFilter);
      final difficultyLevels = await _repos.difficultyLevels.listAll();
      Program? program;
      if (!widget.isNew) {
        program = await _repos.programs.getById(widget.programId!);
        if (program == null) {
          if (!mounted) return;
          setState(() {
            _setCollectionData(_latestData ?? data);
            _difficultyLevels = difficultyLevels;
            _loadError = _ProgramLoadError.missing;
            _loaded = true;
          });
          return;
        }
      }
      if (!mounted) return;
      List<ProgramSlot> newProgramSlots = const [];
      List<String> newProgramRuleIds = const [];
      if (program != null) {
        _applyProgramToEditor(program);
        // Resolve the linked venue (if any) up front so the simple-mode
        // read-only fallback can show its name without an async gap.
        if (program.venueId != null) {
          _linkedVenue = await _repos.venues.getById(program.venueId!);
        }
      } else if (widget.isNew) {
        // ROADMAP G.3: prefill a new program's caller/band from saved defaults.
        // Only seeds a still-blank field, never overrides; a settings read
        // failure falls back silently to a blank field.
        await _prefillNewProgramDefaults();
        (newProgramSlots, newProgramRuleIds) = await _loadTemplateStart(data);
      }
      // Guard again: the venue lookup / defaults prefill above are async, so the
      // widget may have been disposed while they were in-flight.
      if (!mounted) return;
      setState(() {
        _setCollectionData(_latestData ?? data);
        _existing = program;
        _eventDate = program?.eventDate;
        _times = program == null
            ? const ProgramTimes()
            : ProgramTimes.of(program);
        _timesBaseline = _times;
        _venueId = program?.venueId;
        _venueIdBaseline = program?.venueId;
        _status = program?.status ?? ProgramStatus.draft;
        _hideAlternates = program?.hideAlternates ?? false;
        // A new program applies only the rules the caller adds (#2340):
        // choosing a template that carries rules adds them (#2342).
        _eventRuleIds = program?.eventRuleIds ?? newProgramRuleIds;
        _dialectName = program?.dialectName;
        _slots = program?.slots.toList() ?? newProgramSlots;
        _insertion = null;
        _difficultyLevels = difficultyLevels;
        _loaded = true;
      });
      // Detect an autosaved draft from an interrupted prior session and stage a
      // restore/discard prompt (issue #436). Runs after the loaded-state
      // setState so the editor is fully built before any dialog appears.
      await _maybeStageDraft();
    } on _SupersededLoad {
      // diagnostics: silent — superseded before a snapshot arrived; the load
      // that replaced this one owns `_loaded`/`_loadError`. Returning leaves
      // the editor on its loading state for that load to clear.
      return;
    } catch (error, stackTrace) {
      logCaughtError(error, stackTrace, source: 'program_editor_screen._load');
      if (mounted) {
        setState(() {
          _loadError = error;
          _loaded = true;
        });
      }
    }
  }

  /// Whether the pay input differs from what [baseline] would display: typed
  /// text (valid or not) or a chosen currency the program does not carry.
  bool _payEditedSince(Program baseline) {
    final units = baseline.payMinorUnits;
    final currency = baseline.payCurrency;
    final baselineText = units == null || currency == null
        ? ''
        : formatPayMinorUnits(units, currency);
    final baselineCurrency = units == null ? null : currency;
    return _payController.text.trim() != baselineText ||
        _payCurrency != baselineCurrency;
  }

  /// Whether pay is hidden by the Show pay setting (issue #2355) and the pay
  /// input still says what [_existing] holds, so a save or draft must keep the
  /// program's stored pay rather than read it from the input.
  ///
  /// Compared by value, not by text: after an auto-commit [_existing] is the
  /// stored program while the input keeps what was typed (`250` against a
  /// stored `250.00`, or no chosen currency against a stored one), and that
  /// must not read as an edit. With no pay, a chosen currency is no pay either.
  ///
  /// A pay change typed before pay was hidden is not held back: it is the
  /// person's input and is saved like any other edit.
  bool get _payHeldBack {
    if (_showPay) return false;
    final pay = _parsedPay();
    if (pay.isInvalid) return false;
    final existing = _existing;
    final storedUnits = existing?.payMinorUnits;
    final storedCurrency = existing?.payCurrency;
    if (pay.isEmpty) return storedUnits == null || storedCurrency == null;
    return pay.units == storedUnits && pay.currency == storedCurrency;
  }

  /// Loads [program] into the editor. When [payBaseline] is given (an Undo
  /// rebase of a live editor) and the person has changed the pay input since
  /// that baseline, the raw pay text and currency are kept: [program] carries a
  /// stored fallback for an unparseable amount, which must not overwrite what
  /// was typed. Ordinary loads pass nothing and initialise the pay field.
  ///
  /// The venue-link baseline ([_venueIdBaseline]) is [program]'s `venueId`
  /// unless [venueIdBaseline] says otherwise. A rebase passes the *stored*
  /// program's link: its [program] is a merge that can carry the person's own
  /// unsaved pick, and a baseline that included the pick would make the next
  /// save read the pick as untouched and write the stored link over it.
  /// [timesBaseline] does the same for the times.
  void _applyProgramToEditor(
    Program program, {
    Program? payBaseline,
    ({String? value})? venueIdBaseline,
    ProgramTimes? timesBaseline,
  }) {
    _titleController.text = program.title;
    _venueController.text = program.venue ?? '';
    _bandController.text = program.band ?? '';
    _callerController.text = program.caller ?? '';
    _levelController.text = program.dancerLevel ?? '';
    _notesController.text = program.notes;
    if (payBaseline == null || !_payEditedSince(payBaseline)) {
      _setPayFrom(program);
    }
    _existing = program;
    _eventDate = program.eventDate;
    _times = ProgramTimes.of(program);
    _timesBaseline = timesBaseline ?? _times;
    _venueId = program.venueId;
    _venueIdBaseline = venueIdBaseline != null
        ? venueIdBaseline.value
        : program.venueId;
    _status = program.status;
    _hideAlternates = program.hideAlternates;
    _eventRuleIds = program.eventRuleIds;
    _dialectName = program.dialectName;
    _slots = program.slots.toList();
    _insertion = null;
  }

  /// Seeds the caller/band controllers for a NEW program from the saved G.3
  /// defaults, only when the controller is still blank. Each key is read
  /// independently so a failure (or corrupt value) reading one never blocks the
  /// other, and a settings read failure is swallowed so the editor still opens
  /// (with that field blank).
  Future<void> _prefillNewProgramDefaults() async {
    await _prefillControllerFromDefault(
      _callerController,
      kDefaultProgramCallerKey,
    );
    await _prefillControllerFromDefault(
      _bandController,
      kDefaultProgramBandKey,
    );
  }

  /// Loads the slots and event rules of the program template this new
  /// program starts from ([ProgramEditorScreen.templateChoice], #2337,
  /// #2342).
  ///
  /// Stale dance references can remain in a template after a dance was
  /// purged. They are omitted while valid entries retain their order and
  /// fresh database identity is generated for every slot. The rules are the
  /// template's live ones, while Event rules is on
  /// ([newProgramEventRuleIds]). A settings read failure starts the program
  /// blank.
  Future<(List<ProgramSlot>, List<String>)> _loadTemplateStart(
    CollectionData data,
  ) async {
    if (!mounted) return (const <ProgramSlot>[], const <String>[]);
    final ProgramTemplate? template;
    final List<String> ruleIds;
    try {
      final templates = await loadProgramTemplates(_repos.settings);
      template = programTemplateFor(templates, widget.templateChoice);
      ruleIds = await newProgramEventRuleIds(_repos, template);
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'program_editor_screen.program_template',
      );
      return (const <ProgramSlot>[], const <String>[]);
    }
    final availableDances = _latestData?.dancesById ?? data.dancesById;
    return (
      programSlotsFromTemplate(
        template?.entries ?? const [],
        danceExists: availableDances.containsKey,
      ),
      ruleIds,
    );
  }

  Future<void> _prefillControllerFromDefault(
    TextEditingController controller,
    String key,
  ) async {
    if (controller.text.isNotEmpty) return;
    try {
      final stored = await _repos.settings.get(key);
      final value = stored is String ? stored.trim() : '';
      if (value.isNotEmpty) controller.text = value;
    } catch (_) {
      // diagnostics: silent — default field value read failed; leaves the field blank.
    }
  }

  @override
  void dispose() {
    _releaseOfferedDraftKey();
    _openDraftKeys.remove(_newProgramDraftKey);
    _unregisterShutdownFlush?.call();
    _autosaveTimer?.cancel();
    _autoCommitTimer?.cancel();
    _bulkUndoSnackBar?.close();
    _replaceSubscription();
    _pickerCounts.dispose();
    _eventRules?.dispose();
    unawaited(_storedRulesWatch?.cancel());
    final buildTabSettled = _buildTabSettled;
    if (buildTabSettled != null && !buildTabSettled.isCompleted) {
      buildTabSettled.complete();
    }
    _tabController.dispose();
    _moreDetailsController.dispose();
    _titleController.dispose();
    _venueController.dispose();
    _bandController.dispose();
    _callerController.dispose();
    _levelController.dispose();
    _notesController.dispose();
    _payController.dispose();
    super.dispose();
  }

  void _markDirty() {
    _editGeneration++;
    if (!_dirty) setState(() => _dirty = true);
    _scheduleAutosave();
    _scheduleAutoCommit();
  }

  // --- Autosave / draft persistence (issue #436) ----------------------------

  /// Settings-table key for this editor's draft, keyed by program id,
  /// mirroring the dance editor's `editor_draft:<id>`; for an unsaved program,
  /// [_newProgramDraftKey].
  String get _draftKey => switch (_existing?.id ?? widget.programId) {
    final id? => programEditorDraftKey(id),
    null => _newProgramDraftKey,
  };

  /// The draft key of the program this editor creates, until it is saved: one
  /// made for this editor, so two new programs never share a draft (as for
  /// new dances, AUTH-10). Restoring another new program's draft adopts its
  /// key.
  late String _newProgramDraftKey = programEditorDraftKey(
    '$kNewProgramDraftIdPrefix${uuidV4()}',
  );

  /// The draft keys of the editors open in this process, and of the drafts
  /// they are offering, so a new-program editor never offers, or discards, a
  /// draft another editor is writing or may take up.
  static final Set<String> _openDraftKeys = {};

  /// The key [_pendingDraft] was read from, which a discard removes and a
  /// restore adopts.
  String? _pendingDraftKey;

  /// Gives back the key of another new program's draft this editor offered
  /// and did not take up, so a later editor can offer it again.
  void _releaseOfferedDraftKey() {
    if (_pendingDraftKey case final key? when key != _draftKey) {
      _openDraftKeys.remove(key);
    }
  }

  /// Debounces autosave writes (500 ms after the last change), matching the
  /// dance editor. No-op before the initial load completes or while restoring a
  /// draft, so neither seeding defaults nor a restore triggers a spurious write.
  void _scheduleAutosave() {
    if (_shutdownFlushActive || !_loaded || _restoringDraft) return;
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(const Duration(milliseconds: 500), _saveDraft);
  }

  /// Captures the current working state as an immutable draft snapshot. The
  /// title is kept verbatim (may be empty for an in-progress build); slots are
  /// renumbered so positions stay contiguous.
  ProgramEditorDraft _captureDraft() {
    String? nn(TextEditingController c) {
      final v = c.text.trim();
      return v.isEmpty ? null : v;
    }

    return ProgramEditorDraft(
      title: _titleController.text,
      eventDate: _eventDate,
      venue: nn(_venueController),
      venueId: _venueId,
      band: nn(_bandController),
      caller: nn(_callerController),
      dancerLevel: nn(_levelController),
      notes: _notesController.text,
      status: _status,
      hideAlternates: _hideAlternates,
      dialectName: _dialectName,
      // Pay hidden and untouched: write the draft without pay, so restoring
      // it keeps the program's pay as stored then, not this copy (#2355).
      hasPay: !_payHeldBack,
      payText: _payController.text.trim(),
      payCurrency: _effectivePayCurrency,
      times: _times,
      // What this editor last took from storage, so a restore can tell the
      // person's edits from values that were merely loaded. Only for a stored
      // program: a new one has nothing stored to fall back on.
      timesBaseline: _existing == null ? null : _timesBaseline,
      venueIdBaseline: _venueIdBaseline,
      hasVenueIdBaseline: _existing != null,
      // A stored program's rules are written to it as they are picked; only
      // a new one's live here until its first save (#2340).
      eventRuleIds: _existing == null ? _eventRuleIds : const [],
      slots: List.unmodifiable(_renumber(_slots)),
    );
  }

  final DraftSaveHealth _draftHealth = DraftSaveHealth();

  Future<void> _saveDraft({bool surfaceErrors = false}) {
    if (_shutdownFlushActive) return Future<void>.value();
    if (!_loaded || !mounted || _restoringDraft) {
      return Future<void>.value();
    }
    final generation = _draftGeneration;
    final draft = _captureDraft();
    final key = _draftKey;
    // Chain onto the tail (rather than racing a fresh write) so overlapping
    // autosaves never write concurrently, and so the tail always reflects
    // every write scheduled so far.
    final future = _saveQueueTail.then(
      (_) => _writeDraft(generation, key, draft, surfaceErrors: surfaceErrors),
    );
    _saveQueueTail = future;
    return future;
  }

  void _scheduleAutoCommit() {
    if (_shutdownFlushActive ||
        !_autoCommitEnabled ||
        !_loaded ||
        _restoringDraft ||
        !_dirty ||
        _saving) {
      return;
    }
    _autoCommitTimer?.cancel();
    _autoCommitTimer = Timer(
      const Duration(milliseconds: 500),
      _enqueueAutoCommit,
    );
  }

  void _enqueueAutoCommit() {
    if (_shutdownFlushActive ||
        !_autoCommitEnabled ||
        !_dirty ||
        _saving ||
        !mounted) {
      return;
    }
    final generation = _editGeneration;
    final future = _commitQueueTail.then((_) => _autoCommit(generation));
    _commitQueueTail = future;
  }

  /// Writes the draft the autosave debounce is waiting to write, now, for the
  /// app being paused or hidden (PLAT-19). Unlike [_prepareShutdownFlush] this
  /// is not final: it leaves autosave and auto-commit running. A no-op when no
  /// autosave is pending.
  Future<void> _flushPendingAutosave() {
    final timer = _autosaveTimer;
    if (timer == null || !timer.isActive) return Future<void>.value();
    timer.cancel();
    return _saveDraft();
  }

  /// Prepares the final shutdown write without reading this State after the
  /// commit tail has been awaited. The auto-commit reports an immutable
  /// outcome, so a successful commit does not recreate the draft it cleared.
  EditorDraftShutdownOperation _prepareShutdownFlush() {
    _shutdownFlushActive = true;
    _autosaveTimer?.cancel();
    _autoCommitTimer?.cancel();
    if (!_loaded || !mounted || _restoringDraft) {
      return () async {};
    }

    final generation = _editGeneration;
    final dirty = _dirty;
    final snapshot = _captureDraft();
    final key = _draftKey;
    final commitTail = _commitQueueTail;
    final saveTail = _saveQueueTail;
    return () async {
      final outcome = await commitTail;
      if (!dirty) return;
      if (outcome.generation == generation && outcome.committed) return;
      final finalWrite = saveTail.then(
        (_) => _writePreparedDraft(key, snapshot),
      );
      _saveQueueTail = finalWrite;
      await finalWrite;
    };
  }

  Future<_AutoCommitOutcome> _autoCommit(int generation) async {
    _autoCommitInFlight = true;
    try {
      if (!mounted ||
          !_autoCommitEnabled ||
          !_dirty ||
          generation != _editGeneration) {
        return _AutoCommitOutcome.notCommitted(generation);
      }
      final draft = _draftProgram;
      if (draft == null) return _AutoCommitOutcome.notCommitted(generation);
      // `_draftProgram` substitutes the stored pay for an unparseable amount;
      // committing that would drop the typed text and clear its recovery
      // draft. Leave it dirty (and autosaved) until the amount is valid.
      if (_parsedPay().isInvalid) {
        return _AutoCommitOutcome.notCommitted(generation);
      }
      final wasNew = _existing == null;
      final oldDraftKey = _draftKey;
      final bulkUndoEditGeneration = _pendingBulkUndoEditGeneration;
      final bulkUndoActionToken = _pendingBulkUndoActionToken;
      final bulkUndoSlotIds = _pendingBulkUndoSlotIds;
      final bulkUndoTimestamp = _pendingBulkUndoTimestamp;
      try {
        final persisted = await _persistDraft(draft);
        _autoCommitPersistedGeneration = generation;
        if (bulkUndoEditGeneration != null &&
            bulkUndoActionToken != null &&
            bulkUndoSlotIds != null &&
            bulkUndoTimestamp != null &&
            persisted.slots.any(
              (slot) =>
                  bulkUndoSlotIds.contains(slot.id) &&
                  slot.performedAt == bulkUndoTimestamp,
            )) {
          _persistedBulkUndoActionToken = bulkUndoActionToken;
        }
        if (!mounted) return _AutoCommitOutcome.notCommitted(generation);
        if (wasNew && _existing == null) {
          _existing = persisted;
          await _clearDraftKey(oldDraftKey);
          if (_dirty && generation != _editGeneration) {
            await _saveDraft();
          }
        }
        if (!mounted) {
          return _AutoCommitOutcome.notCommitted(generation);
        }
        if (generation != _editGeneration) {
          _adoptOvertakenCommit(draft, persisted);
          // Rewrite the draft as the second branch below does: one written
          // while this commit was in flight still records the baselines from
          // before it, and a restore would read the committed values as the
          // person's own edits over anything synced since.
          await _saveDraft();
          if (!mounted) return _AutoCommitOutcome.notCommitted(generation);
          if (_autoCommitEnabled && _dirty) _scheduleAutoCommit();
          return _AutoCommitOutcome.notCommitted(generation);
        }
        await _clearDraft(waitForCommits: false, resetEditorState: false);
        if (!mounted) return _AutoCommitOutcome.notCommitted(generation);
        if (generation != _editGeneration) {
          _adoptOvertakenCommit(draft, persisted);
          await _saveDraft();
          if (!mounted) return _AutoCommitOutcome.notCommitted(generation);
          if (_autoCommitEnabled && _dirty) _scheduleAutoCommit();
          return _AutoCommitOutcome.notCommitted(generation);
        }
        setState(() {
          _existing = persisted;
          _dirty = false;
          _slots = persisted.slots;
        });
        return _AutoCommitOutcome.committed(generation);
      } catch (error, stackTrace) {
        logCaughtError(
          error,
          stackTrace,
          source: 'program_editor_screen._autoCommit',
        );
        if (!mounted) return _AutoCommitOutcome.failed(generation);
        if (_saving) return _AutoCommitOutcome.failed(generation);
        final errorMessage = AppLocalizations.of(context).programsSaveError;
        if (_pendingBulkUndoSlotIds != null) {
          _showBulkUndoSnackBar(message: errorMessage);
        } else {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(errorMessage)));
        }
        return _AutoCommitOutcome.failed(generation);
      }
    } finally {
      _autoCommitInFlight = false;
    }
  }

  /// Adopts a commit that a newer edit overtook: [stored] becomes the base,
  /// and what the write changed in the slots of [draft] (the stamps a change
  /// of status to Performed adds) is applied to the working slots, which
  /// keep the newer edit. Without it the next commit writes the slots back
  /// unstamped (GIG-3).
  void _adoptOvertakenCommit(Program draft, Program stored) {
    setState(() {
      _existing = stored;
      _slots = _renumber(
        rebaseSlotEdits(before: draft.slots, after: stored.slots, onto: _slots),
      );
    });
  }

  Future<void> _clearDraftKey(String key) async {
    _autosaveTimer?.cancel();
    final generation = ++_draftGeneration;
    await _saveQueueTail;
    if (!mounted) return;
    if (generation == _draftGeneration) {
      await _repos.settings.remove(key, permanent: true);
    }
  }

  Future<void> _writeDraft(
    int generation,
    String key,
    ProgramEditorDraft draft, {
    required bool surfaceErrors,
  }) async {
    if (!mounted) return;
    try {
      // A _clearDraft() ran since this save was scheduled — it will (or
      // did) remove the draft itself, so skip the write rather than race it.
      if (generation != _draftGeneration) return;
      await _repos.settings.set(key, encodeProgramDraft(draft));
      if (_draftHealth.recordSuccess() && mounted) setState(() {});
    } catch (error, stackTrace) {
      // Logged once per session and shown as a marker, never thrown: it must
      // not stall editing or permanently block later autosaves (FAIL-8).
      if (_draftHealth.claimFirstLog()) {
        logCaughtErrorTypeOnly(
          error,
          stackTrace,
          source: 'program_editor_screen._writeDraft',
        );
      }
      final changed = _draftHealth.recordFailure();
      if (changed && mounted) setState(() {});
      if (surfaceErrors) Error.throwWithStackTrace(error, stackTrace);
    }
  }

  Future<void> _writePreparedDraft(String key, ProgramEditorDraft draft) async {
    await _repos.settings.set(key, encodeProgramDraft(draft));
  }

  /// Cancels the pending autosave and removes the draft from storage. Called on
  /// every terminal path (explicit save, delete, confirmed discard) so a
  /// committed or abandoned program never leaves a stale draft behind.
  ///
  /// Awaits every autosave write scheduled so far (via the chained
  /// [_saveQueueTail]) before removing, so none of them can complete *after*
  /// the removal and resurrect the draft (issue #616).
  Future<void> _clearDraft({
    bool waitForCommits = true,
    bool resetEditorState = true,
  }) async {
    _autosaveTimer?.cancel();
    _autoCommitTimer?.cancel();
    _draftGeneration++;
    if (resetEditorState) {
      _editGeneration++;
      if (mounted) setState(() => _dirty = false);
    }
    if (waitForCommits) await _commitQueueTail;
    await _saveQueueTail;
    try {
      await _repos.settings.remove(_draftKey, permanent: true);
      // Nothing is left unsaved, so a "Draft not saved" marker would be stale.
      if (_draftHealth.recordSuccess() && mounted) setState(() {});
    } catch (_) {
      // diagnostics: silent — draft removal best-effort; non-fatal.
    }
  }

  /// Reads any autosaved draft for this program, decodes it (silently
  /// discarding a corrupt/unrecognised one), and stages a restore/discard
  /// prompt after the first frame.
  ///
  /// A new program's own key is new, so what it can find is a draft another
  /// new-program editor left: offered as that program, never as this one.
  /// Of several, the one saved most recently is offered; the rest wait for
  /// the next new program.
  Future<void> _maybeStageDraft() async {
    if (!mounted) return;
    final List<String> candidates;
    try {
      candidates = _existing != null || widget.programId != null
          ? [_draftKey]
          : ([
              for (final key in await _repos.settings.keysWithPrefixNewestFirst(
                kProgramEditorDraftKeyPrefix,
              ))
                if (isNewProgramEditorDraftKey(key) &&
                    !_openDraftKeys.contains(key))
                  key,
            ]);
    } catch (_) {
      // diagnostics: silent — the draft lookup is best-effort; the editor loads without one.
      return;
    }
    for (final key in candidates) {
      if (!mounted) return;
      ProgramEditorDraft? draft;
      try {
        if (await _repos.settings.contains(key)) {
          draft = decodeProgramDraft(await _repos.settings.get(key));
        }
      } catch (_) {
        // diagnostics: silent — corrupt/unrecognised draft version; discard rather than fail the editor load.
        if (key == _draftKey) {
          await _clearDraft();
        } else {
          try {
            await _repos.settings.remove(key, permanent: true);
          } catch (_) {
            // diagnostics: silent — draft removal best-effort; non-fatal.
          }
        }
        draft = null;
      }
      if (draft == null || !mounted) continue;
      // Another editor may have taken it up during the reads above.
      if (key != _draftKey && _openDraftKeys.contains(key)) continue;
      _pendingDraft = draft;
      _pendingDraftKey = key;
      _openDraftKeys.add(key);
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _maybeShowRestoreDialog(),
      );
      return;
    }
  }

  /// Shows the restore/discard dialog for a staged draft. Restoring applies the
  /// draft and keeps it (it is still unsaved work); discarding removes it.
  Future<void> _maybeShowRestoreDialog() async {
    final draft = _pendingDraft;
    if (draft == null || !mounted) return;
    _pendingDraft = null;
    final l10n = AppLocalizations.of(context);
    final title = draft.title.trim();
    final body = _pendingDraftKey == _draftKey
        ? l10n.programsDraftBody
        : title.isEmpty
        ? l10n.programsDraftAnotherNewProgramUntitledBody
        : l10n.programsDraftAnotherNewProgramBody(title);
    final restore = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.programsDraftTitle),
        content: Text(body),
        actions: [
          TextButton(
            key: const ValueKey('program-draft-discard'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.programsDraftDiscard),
          ),
          FilledButton(
            key: const ValueKey('program-draft-restore'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.programsDraftRestore),
          ),
        ],
      ),
      animationStyle: AppMotion.styleFor(context),
    );
    final key = _pendingDraftKey;
    _pendingDraftKey = null;
    if (!mounted) {
      if (key != null && key != _draftKey) _openDraftKeys.remove(key);
      return;
    }
    if (restore == true) {
      // Restoring another new program's draft continues that program: this
      // editor autosaves under its key from now on, so the draft is replaced
      // rather than left behind, and cleared when the program is saved.
      if (key != null && key != _draftKey) {
        _openDraftKeys.remove(_newProgramDraftKey);
        _newProgramDraftKey = key;
      }
      _applyRestoredDraft(draft);
    } else if (key == null || key == _draftKey) {
      await _clearDraft();
    } else {
      _openDraftKeys.remove(key);
      try {
        await _repos.settings.remove(key, permanent: true);
      } catch (_) {
        // diagnostics: silent — draft removal best-effort; non-fatal.
      }
    }
  }

  /// Repopulates the editor's working state from a restored [draft] and marks it
  /// dirty (restored content is unsaved work). The [_restoringDraft] guard stops
  /// the repopulation from re-arming autosave; the on-disk draft is left intact.
  void _applyRestoredDraft(ProgramEditorDraft draft) {
    _restoringDraft = true;
    try {
      _titleController.text = draft.title;
      _venueController.text = draft.venue ?? '';
      _bandController.text = draft.band ?? '';
      _callerController.text = draft.caller ?? '';
      _levelController.text = draft.dancerLevel ?? '';
      _notesController.text = draft.notes;
      // A draft from before the field existed never captured it: keep the
      // program's current pay instead of reading the absence as a clear.
      if (draft.hasPay) {
        _payController.text = draft.payText;
        _payCurrency = draft.payCurrency;
      } else if (_existing case final existing?) {
        _setPayFrom(existing);
      } else {
        _payController.clear();
        _payCurrency = null;
      }
      setState(() {
        _eventDate = draft.eventDate;
        // A draft from before the times existed never captured them: keep the
        // program's current times instead of reading the absence as a clear.
        // A time the person did not change before the draft was written takes
        // what is stored now, so one synced since is not put back to the
        // draft's stale copy; their own edits come back. A draft that did
        // not record its baseline restores as written.
        final existing = _existing;
        final draftBaseline = draft.timesBaseline;
        _times = !draft.hasTimes
            ? (existing == null
                  ? const ProgramTimes()
                  : ProgramTimes.of(existing))
            : (existing == null || draftBaseline == null)
            ? draft.times
            : ProgramTimes.merge(
                baseline: draftBaseline,
                local: draft.times,
                stored: ProgramTimes.of(existing),
              );
        // The venue link follows the same rule.
        _venueId =
            existing != null &&
                draft.hasVenueIdBaseline &&
                draft.venueId == draft.venueIdBaseline
            ? existing.venueId
            : draft.venueId;
        _linkedVenue = null;
        _status = draft.status;
        _hideAlternates = draft.hideAlternates;
        // A draft from before the field existed never captured it: keep the
        // program's current dialect instead of reading the absence as a clear.
        _dialectName = draft.hasDialectName
            ? draft.dialectName
            : _existing?.dialectName;
        // A new program's rules come back with it, not those the template
        // this editor opened with added (#2342); a stored program keeps the
        // rules stored for it.
        if (_existing == null) _eventRuleIds = draft.eventRuleIds;
        _slots = _renumber(draft.slots);
        _insertion = null;
        _dirty = true;
      });
    } finally {
      _restoringDraft = false;
    }
    _editGeneration++;
    _scheduleAutoCommit();
    // Resolve the linked venue's display name off the restore path. This only
    // refreshes the read-only simple-mode fallback hint; it does not re-arm
    // autosave, and the on-disk draft is left intact.
    final restoredVenueId = _venueId;
    if (restoredVenueId != null) _refreshLinkedVenue(restoredVenueId);
  }

  /// Handles a change from the enriched-mode [VenuePicker]: records the new
  /// linked venue id (or `null` to unlink), marks the editor dirty, and
  /// refreshes [_linkedVenue] so the simple-mode read-only fallback stays in
  /// sync if the user flips the toggle back. Never touches [_venueController],
  /// keeping the free-text value intact (lossless).
  Future<void> _onVenueLinkChanged(String? id) async {
    setState(() {
      _venueId = id;
      if (id == null) _linkedVenue = null;
    });
    _markDirty();
    if (id == null) return;
    await _refreshLinkedVenue(id);
  }

  /// Resolves [id] to its [Venue] and refreshes [_linkedVenue] so the
  /// simple-mode read-only fallback can show the name. Guards against a stale
  /// late result: if the selection changed again while this fetch was in
  /// flight, `_venueId` no longer matches [id], so the result is dropped.
  Future<void> _refreshLinkedVenue(String id) async {
    final venue = await _repos.venues.getById(id);
    if (!mounted || _venueId != id) return;
    setState(() => _linkedVenue = venue);
  }

  Future<void> _refreshLinkedVenueForId(String? id) async {
    if (id == null) {
      if (mounted) setState(() => _linkedVenue = null);
      return;
    }
    await _refreshLinkedVenue(id);
  }

  /// [local]'s slot with every field the editor left as it was at
  /// [atReadStart] taken from [live] instead, field by field (as
  /// `program_slot_rebase.dart`'s `_mergeFields` does). Every field is
  /// passed: one left out takes the constructor's default, which for
  /// [ProgramSlot.isPurgedDance] turned a deleted dance's slot into a plain
  /// note (pre-release audit finding GAPC-03).
  ProgramSlot _mergeUndoSlot({
    required ProgramSlot atReadStart,
    required ProgramSlot local,
    required ProgramSlot live,
  }) {
    final danceId = local.danceId == atReadStart.danceId
        ? live.danceId
        : local.danceId;
    final text = local.text == atReadStart.text ? live.text : local.text;
    final isPurgedDance = local.isPurgedDance == atReadStart.isPurgedDance
        ? live.isPurgedDance
        : local.isPurgedDance;
    return ProgramSlot(
      id: local.id,
      position: local.position == atReadStart.position
          ? live.position
          : local.position,
      danceId: danceId,
      text: text,
      // Only a slot left with text and no dance can be a deleted dance's: a
      // mix that took the dance from one side keeps no marker.
      isPurgedDance: isPurgedDance == true && (danceId != null || text == null)
          ? false
          : isPurgedDance,
      isAlt: local.isAlt == atReadStart.isAlt ? live.isAlt : local.isAlt,
      guestCaller: local.guestCaller == atReadStart.guestCaller
          ? live.guestCaller
          : local.guestCaller,
      walkthroughMinutes:
          local.walkthroughMinutes == atReadStart.walkthroughMinutes
          ? live.walkthroughMinutes
          : local.walkthroughMinutes,
      danceMinutes: local.danceMinutes == atReadStart.danceMinutes
          ? live.danceMinutes
          : local.danceMinutes,
      performedAt: local.performedAt == atReadStart.performedAt
          ? live.performedAt
          : local.performedAt,
      placeholderSearchId:
          local.placeholderSearchId == atReadStart.placeholderSearchId
          ? live.placeholderSearchId
          : local.placeholderSearchId,
    );
  }

  Program _mergeUndoProgram({
    required Program atReadStart,
    required Program local,
    required Program live,
    required List<ProgramSlot> slots,
  }) => Program(
    id: live.id,
    title: local.title == atReadStart.title ? live.title : local.title,
    eventDate: local.eventDate == atReadStart.eventDate
        ? live.eventDate
        : local.eventDate,
    venue: local.venue == atReadStart.venue ? live.venue : local.venue,
    venueId: local.venueId == atReadStart.venueId
        ? live.venueId
        : local.venueId,
    band: local.band == atReadStart.band ? live.band : local.band,
    caller: local.caller == atReadStart.caller ? live.caller : local.caller,
    dancerLevel: local.dancerLevel == atReadStart.dancerLevel
        ? live.dancerLevel
        : local.dancerLevel,
    notes: local.notes == atReadStart.notes ? live.notes : local.notes,
    status: local.status == atReadStart.status ? live.status : local.status,
    hideAlternates: local.hideAlternates == atReadStart.hideAlternates
        ? live.hideAlternates
        : local.hideAlternates,
    dialectName: local.dialectName == atReadStart.dialectName
        ? live.dialectName
        : local.dialectName,
    // Amount and currency merge as one pair: half a pay is not a pay.
    payMinorUnits:
        local.payMinorUnits == atReadStart.payMinorUnits &&
            local.payCurrency == atReadStart.payCurrency
        ? live.payMinorUnits
        : local.payMinorUnits,
    payCurrency:
        local.payMinorUnits == atReadStart.payMinorUnits &&
            local.payCurrency == atReadStart.payCurrency
        ? live.payCurrency
        : local.payCurrency,
    // Each time merges on its own, as the other fields do.
    startMinute: local.startMinute == atReadStart.startMinute
        ? live.startMinute
        : local.startMinute,
    endMinute: local.endMinute == atReadStart.endMinute
        ? live.endMinute
        : local.endMinute,
    lessonMinute: local.lessonMinute == atReadStart.lessonMinute
        ? live.lessonMinute
        : local.lessonMinute,
    arrivalMinute: local.arrivalMinute == atReadStart.arrivalMinute
        ? live.arrivalMinute
        : local.arrivalMinute,
    slots: slots,
    createdAt: live.createdAt,
    updatedAt: live.updatedAt,
    deletedAt: live.deletedAt,
    // The builder never edits this itself (Archive and Unarchive write it
    // directly), so the stored value always stands.
    archivedAt: live.archivedAt,
    // The editor never edits it: the stored one stands (#2352).
    calendarEventKey: live.calendarEventKey,
    // The Rules picker writes these directly, so the stored ones stand
    // (#2340).
    eventRuleIds: live.eventRuleIds,
    calendarEventFingerprint: live.calendarEventFingerprint,
    calendarWrittenAt: live.calendarWrittenAt,
    calendarFlag: live.calendarFlag,
    calendarFeedDigest: live.calendarFeedDigest,
    provenance: live.provenance,
  );

  List<ProgramSlot> _mergeUndoSlots({
    required List<ProgramSlot> atReadStart,
    required List<ProgramSlot> local,
    required List<ProgramSlot> live,
  }) {
    final baselineSlotsById = {for (final slot in atReadStart) slot.id: slot};
    final localSlotsById = {for (final slot in local) slot.id: slot};
    final liveSlotsById = {for (final slot in live) slot.id: slot};
    final refreshedSlots = <ProgramSlot>[];
    for (final slot in local) {
      final baseline = baselineSlotsById[slot.id];
      if (baseline == null) {
        refreshedSlots.add(slot);
        continue;
      }
      final liveSlot = liveSlotsById[slot.id];
      if (liveSlot == null) {
        if (slot != baseline) refreshedSlots.add(slot);
        continue;
      }
      refreshedSlots.add(
        _mergeUndoSlot(atReadStart: baseline, local: slot, live: liveSlot),
      );
    }
    for (final liveSlot in live) {
      if (!localSlotsById.containsKey(liveSlot.id) &&
          !baselineSlotsById.containsKey(liveSlot.id)) {
        refreshedSlots.add(liveSlot);
      }
    }
    refreshedSlots.sort((a, b) => a.position.compareTo(b.position));
    return _renumber(refreshedSlots);
  }

  Future<bool> _refreshPerformedAtForUndo() async {
    final storedBaseline = _pendingBulkUndoBaseline ?? _existing;
    if (storedBaseline == null) return false;
    final live = await _repos.programs.getById(storedBaseline.id);
    if (!mounted) return false;
    if (live == null) {
      await _showMissingProgramAfterUndo();
      return false;
    }
    final local = _draftProgram ?? storedBaseline;
    final merged = _mergeUndoProgram(
      atReadStart: storedBaseline,
      local: local,
      live: live,
      slots: _mergeUndoSlots(
        atReadStart: storedBaseline.slots,
        local: _slots,
        live: live.slots,
      ),
    );
    setState(
      () => _applyProgramToEditor(
        merged,
        payBaseline: storedBaseline,
        venueIdBaseline: (value: live.venueId),
        timesBaseline: ProgramTimes.of(live),
      ),
    );
    await _refreshLinkedVenueForId(merged.venueId);
    return true;
  }

  Future<void> _showMissingProgramAfterUndo() async {
    if (!mounted) return;
    _bulkUndoGeneration++;
    _bulkUndoSnackBar?.close();
    _bulkUndoSnackBar = null;
    _pendingBulkUndoSlotIds = null;
    _pendingBulkUndoBaseline = null;
    _pendingBulkUndoTimestamp = null;
    _pendingBulkUndoPriorStatus = null;
    _pendingBulkUndoWasDirty = null;
    _pendingBulkUndoEditGeneration = null;
    _pendingBulkUndoActionToken = null;
    _persistedBulkUndoActionToken = null;
    _autosaveTimer?.cancel();
    _autoCommitTimer?.cancel();
    _editGeneration++;
    setState(() {
      _existing = null;
      _loadError = _ProgramLoadError.missing;
      _dirty = false;
      _eventDate = null;
      _times = const ProgramTimes();
      _timesBaseline = const ProgramTimes();
      _venueId = null;
      _linkedVenue = null;
      _slots = const [];
      _insertion = null;
    });
    await _clearDraft(waitForCommits: false, resetEditorState: false);
  }

  Future<void> _restoreEditorAfterUndoFailure({
    required bool noInterveningEdit,
    required int undoEditGeneration,
  }) async {
    try {
      final live = await _repos.programs.getById(_existing!.id);
      if (!mounted) return;
      if (live == null) {
        await _showMissingProgramAfterUndo();
        return;
      }
      if (noInterveningEdit && _editGeneration == undoEditGeneration) {
        _applyProgramToEditor(live);
        await _refreshLinkedVenueForId(live.venueId);
        if (!mounted) return;
        if (_editGeneration != undoEditGeneration) {
          setState(() {
            _dirty = true;
          });
          _scheduleAutosave();
          _scheduleAutoCommit();
          return;
        }
        setState(() => _dirty = false);
        return;
      }
      final baseline = _pendingBulkUndoBaseline ?? _existing!;
      final local = _draftProgram ?? baseline;
      final merged = _mergeUndoProgram(
        atReadStart: baseline,
        local: local,
        live: live,
        slots: _mergeUndoSlots(
          atReadStart: baseline.slots,
          local: _slots,
          live: live.slots,
        ),
      );
      setState(() {
        _applyProgramToEditor(
          merged,
          payBaseline: baseline,
          venueIdBaseline: (value: live.venueId),
          timesBaseline: ProgramTimes.of(live),
        );
        _dirty = true;
      });
      await _refreshLinkedVenueForId(merged.venueId);
      if (!mounted) return;
      _scheduleAutosave();
      _scheduleAutoCommit();
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'program_editor_screen._restoreEditorAfterUndoFailure',
      );
      await _enterUndoRecoveryFailureState();
    }
  }

  Future<void> _enterUndoRecoveryFailureState() async {
    if (!mounted) return;
    _autosaveTimer?.cancel();
    _autoCommitTimer?.cancel();
    setState(() {
      _loadError = _ProgramLoadError.undoRecoveryFailed;
      _dirty = false;
    });
    await _clearDraft(waitForCommits: false, resetEditorState: false);
  }

  /// Renumbers positions contiguously (0..n-1) in list order.
  List<ProgramSlot> _renumber(List<ProgramSlot> slots) => [
    for (var i = 0; i < slots.length; i++)
      slots[i].position == i ? slots[i] : slots[i].copyWith(position: i),
  ];

  /// Dances created or imported during this screen's lifetime, keyed by id.
  ///
  /// [_data] is a *live but debounced* snapshot: [CollectionData.watch]
  /// coalesces on a short trailing window and then re-`load()`s the whole
  /// collection, so a dance created moments ago is briefly absent from
  /// `_data.dancesById`. Every dance lookup in this screen goes through
  /// [_danceById] rather than `_data` directly, so the slot row, the export
  /// menu, and the matrix tab all resolve a just-created dance immediately
  /// instead of rendering the deleted-dance placeholder until the snapshot
  /// catches up.
  final Map<String, Dance> _createdDances = {};
  final Map<String, Choreographer> _createdChoreographers = {};
  final Set<String> _pendingChoreographerReconciliations = {};
  final Set<String> _pendingDanceStatusChecks = {};

  void _setCollectionData(CollectionData data) {
    _collectionDataGeneration++;
    _data = data;
    _deletedSlotLookupGeneration++;
    _deletedSlotLookups.clear();
    _createdDances.removeWhere((id, created) {
      final current = data.dancesById[id];
      if (current != null && !current.updatedAt.isBefore(created.updatedAt)) {
        return true;
      }
      if (current == null && _pendingDanceStatusChecks.add(id)) {
        unawaited(_checkCreatedDanceStatus(id, created));
      }
      return false;
    });
    for (final entry in _createdChoreographers.entries.toList()) {
      final current = data.choreographersById[entry.key];
      if (current == entry.value) {
        _createdChoreographers.remove(entry.key);
      } else if (_pendingChoreographerReconciliations.add(entry.key)) {
        unawaited(_reconcileChoreographer(entry.key));
      }
    }
  }

  Future<void> _checkCreatedDanceStatus(String id, Dance observed) async {
    try {
      final current = await _repos.dances.getById(id, includeDeleted: true);
      if (!mounted) return;
      setState(() {
        final created = _createdDances[id];
        if (created == null || created != observed) return;
        if (current == null ||
            (current.isDeleted &&
                !current.updatedAt.isBefore(created.updatedAt))) {
          _createdDances.remove(id);
        }
      });
    } finally {
      _pendingDanceStatusChecks.remove(id);
    }
  }

  Future<void> _reconcileChoreographer(String id) async {
    final observed = _createdChoreographers[id];
    var retry = false;
    try {
      if (observed == null) return;
      final generation = _collectionDataGeneration;
      final current = await _repos.choreographers.getById(id);
      if (!mounted) return;
      final created = _createdChoreographers[id];
      if (created == null || created != observed) return;
      setState(() {
        if (generation != _collectionDataGeneration) {
          final live = _data?.choreographersById[id];
          if (live == current || current == null) {
            _createdChoreographers.remove(id);
          } else {
            retry = true;
          }
          return;
        }
        if (current == null ||
            (current == created && _data?.choreographersById[id] == current)) {
          _createdChoreographers.remove(id);
          return;
        }
        _createdChoreographers[id] = current;
      });
    } finally {
      _pendingChoreographerReconciliations.remove(id);
      if (retry &&
          mounted &&
          _createdChoreographers.containsKey(id) &&
          _pendingChoreographerReconciliations.add(id)) {
        unawaited(_reconcileChoreographer(id));
      }
    }
  }

  /// Resolves [danceId] to a [Dance], preferring the overlay while the live
  /// snapshot catches up with a newly imported or updated record. A dance in
  /// Recently deleted resolves from [_deletedSlotDances], with
  /// [Dance.isDeleted] set.
  Dance? _danceById(String danceId) =>
      _createdDances[danceId] ??
      _data?.dancesById[danceId] ??
      _deletedSlotDances[danceId];

  /// A dance's author names in credit order for the text and PDF exports, when
  /// some of its authors are in Recently deleted and so are missing from the
  /// collection; null otherwise, so the export names authors as usual. As in
  /// the program summary, the share bundle is unaffected: it embeds only the
  /// author records the collection holds.
  List<String>? _authorNamesOverrideFor(String danceId) =>
      _deletedNamesOverrideFor(danceId, (dance) => dance.authorIds);

  /// A dance's interpreter names, as [_authorNamesOverrideFor] gives its
  /// authors' names.
  List<String>? _interpreterNamesOverrideFor(String danceId) =>
      _deletedNamesOverrideFor(danceId, (dance) => dance.interpreterIds);

  /// The names of [idsOf] for a dance in Recently deleted when some of those
  /// people are in Recently deleted too; null otherwise.
  List<String>? _deletedNamesOverrideFor(
    String danceId,
    List<String> Function(Dance dance) idsOf,
  ) {
    final dance = _deletedSlotDances[danceId];
    // Same precedence as [_danceById]: a dance the collection lists (restored
    // since the lookup) is credited from the collection.
    if (dance == null ||
        _createdDances.containsKey(danceId) ||
        (_data?.dancesById.containsKey(danceId) ?? false)) {
      return null;
    }
    String? nameOf(String id) =>
        _createdChoreographers[id]?.name ??
        _data?.choreographersById[id]?.name ??
        _deletedSlotAuthorNames[id];
    final ids = idsOf(dance);
    final names = [
      for (final id in ids)
        if (nameOf(id) case final String name when name.isNotEmpty) name,
    ];
    final live = ids.where(
      (id) =>
          _createdChoreographers.containsKey(id) ||
          (_data?.choreographersById.containsKey(id) ?? false),
    );
    return live.length == ids.length ? null : names;
  }

  /// [dance]'s author names in credit order, as the exports credit them
  /// ([_authorNamesOverrideFor] for a dance with authors in Recently
  /// deleted).
  List<String> _slotDanceAuthorNames(Dance dance) =>
      _authorNamesOverrideFor(dance.id) ??
      [
        for (final id in dance.authorIds)
          if (_createdChoreographers[id]?.name ??
                  _data?.choreographersById[id]?.name
              case final String name when name.isNotEmpty)
            name,
      ];

  /// Looks up, once per collection snapshot, every slot dance that neither
  /// the snapshot nor the created-dance overlay holds, through
  /// [resolveDeletedSlotDances]: the same lookup Perform uses. Called from
  /// [build], so slots that arrive by any route (load, draft restore, undo)
  /// are covered; the result lands in a later frame, and until then the slot
  /// shows the deleted-dance placeholder it showed before. A result from an
  /// older snapshot is dropped, as a newer lookup supersedes it.
  void _lookUpDeletedSlotDances() {
    final data = _data;
    if (data == null) return;
    final missing = [
      for (final slot in _slots)
        if (slot.danceId case final id?
            when !_createdDances.containsKey(id) &&
                !data.dancesById.containsKey(id) &&
                _deletedSlotLookups.add(id))
          slot,
    ];
    if (missing.isEmpty) return;
    final generation = _deletedSlotLookupGeneration;
    unawaited(
      resolveDeletedSlotDances(
        _repos.dances,
        _repos.choreographers,
        missing,
        data,
      ).then((resolved) {
        if (!mounted || generation != _deletedSlotLookupGeneration) return;
        // A failed read resolves nothing; keep what earlier lookups found
        // rather than turning those slots back into tombstones. The next
        // snapshot asks again.
        if (resolved.lookupFailed) return;
        setState(() {
          _deletedSlotDances = {
            for (final entry in _deletedSlotDances.entries)
              if (!missing.any((s) => s.danceId == entry.key))
                entry.key: entry.value,
            ...resolved.dances,
          };
          _deletedSlotAuthorNames = {
            ..._deletedSlotAuthorNames,
            ...resolved.authorNames,
          };
        });
      }),
    );
  }

  /// Restores a slot's dance from Recently deleted (LIFE-8). The slot loses
  /// its "deleted" marking when the collection snapshot lists the dance again,
  /// as [_danceById] prefers the snapshot to [_deletedSlotDances].
  Future<void> _restoreDeletedSlotDance(String danceId) async {
    final dance = _danceById(danceId);
    if (dance == null || !canRestoreSlotDance(dance)) return;
    await restoreSlotDanceFromRecentlyDeleted(context, _repos, dance);
  }

  void _onEventRulesChecked() {
    if (mounted) setState(() {});
  }

  /// Hands the program as it is now to the rule checker (#2340), which
  /// re-checks only when the slots or the applied rules changed. While Event
  /// rules is off it checks nothing.
  void _updateEventRules({required bool enabled}) {
    final controller = _eventRules;
    if (controller == null) return;
    if (!enabled || !_loaded) {
      controller.update(
        enabled: false,
        ruleIds: const [],
        slots: const [],
        readContext: _readRuleSearchContext,
      );
      return;
    }
    controller.update(
      enabled: true,
      ruleIds: _eventRuleIds,
      slots: List.unmodifiable(_renumber(_slots)),
      readContext: _readRuleSearchContext,
      contextKey: _ruleSearchContextKey(),
      dialect: _dialect,
      enrichment: _enrichment,
    );
  }

  /// What [_readRuleSearchContext] reads besides the tables the controller
  /// watches: when this changes, the kept context is read again.
  Object _ruleSearchContextKey() => Object.hashAll([
    _existing?.id,
    _data?.callerFilter,
    _data?.taxonomy,
    _dialect,
    _enrichment,
    context
        .getInheritedWidgetOfExactType<UserFiguresScope>()
        ?.notifier
        ?.catalog,
    RequirePerformedForHistoryScope.of(context),
    RequireEventDateForHistoryScope.of(context),
    callingHistoryTrackingOf(context),
    const SearchClock().today(),
  ]);

  /// The context a rule's saved search resolves against: the live data, the
  /// Calling history settings in force now, and this program, which never
  /// counts as its own history.
  Future<SavedSearchContext> _readRuleSearchContext() {
    final catalog =
        context
            .getInheritedWidgetOfExactType<UserFiguresScope>()
            ?.notifier
            ?.catalog ??
        UserFigureCatalog.empty;
    final dialect = _dialect;
    return readSavedSearchContext(
      _repos,
      today: const SearchClock().today(),
      taxonomy: _data?.taxonomy ?? shippedTaxonomies.anyForm,
      text: savedSearchTextCodec(
        saveDialect: dialect,
        showDialect: dialect,
        enrichment: _enrichment,
        renderer: FigureRenderer(
          shippedTaxonomies.anyForm,
          userFigures: catalog,
        ),
      ),
      callerFilter: _data?.callerFilter,
      performedOnly: RequirePerformedForHistoryScope.of(context),
      requireEventDate: RequireEventDateForHistoryScope.of(context),
      tracking: callingHistoryTrackingOf(context),
      currentProgramId: _existing?.id,
    );
  }

  /// What the Rules strip calls slot [slotId]: its dance's title, or its text.
  String? _slotTitleById(String slotId) {
    for (final slot in _slots) {
      if (slot.id != slotId) continue;
      if (slot.danceId case final id?) {
        return _slotTitleForDance(id) ?? slot.text;
      }
      return slotDisplayText(AppLocalizations.of(context), slot);
    }
    return null;
  }

  /// Takes the stored program's rule ids, as read after a pick, a save or
  /// another writer's change.
  void _adoptStoredEventRuleIds(List<String> ids) {
    if (!mounted || listEquals(ids, _eventRuleIds)) return;
    setState(() => _eventRuleIds = List.unmodifiable(ids));
  }

  /// The Rules control (#2340): the picker applies each change to a stored
  /// program's list as stored at the write, and keeps a new program's for its
  /// first save.
  Future<void> _openRulesPicker() => showProgramRulesPicker(
    context,
    applied: _eventRuleIds,
    onChange: (change) async {
      if (!mounted) return null;
      final existing = _existing;
      if (existing == null) {
        final next = change(_eventRuleIds);
        if (next != null) {
          setState(() => _eventRuleIds = List.unmodifiable(next));
          _markDirty();
        }
        return _eventRuleIds;
      }
      try {
        final ids = await _repos.programs.updateEventRuleIds(
          existing.id,
          change,
        );
        if (ids == null) return null;
        _adoptStoredEventRuleIds(ids);
        final stored = await _repos.programs.getById(existing.id);
        if (!mounted || stored == null) return ids;
        // Merge only the rules, and the write's stamp, into the copy as it is
        // now: a save, an archive or an unarchive may have replaced it while
        // the write was in flight, and the copy from before must not undo
        // that. The stamp keeps this copy the stored program's own token, as
        // `_unarchive` does.
        final current = _existing;
        if (current != null && current.id == existing.id) {
          setState(
            () => _existing = current.copyWith(
              eventRuleIds: stored.eventRuleIds,
              updatedAt: stored.updatedAt,
            ),
          );
        }
        return ids;
      } catch (error, stackTrace) {
        logCaughtError(
          error,
          stackTrace,
          source: 'program_editor_screen._openRulesPicker',
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Text(
                AppLocalizations.of(context).programsRulesChangeFailed,
              ),
            ),
          );
        }
        return null;
      }
    },
  );

  /// The slot list's title for [danceId]: the dance's title, marked as
  /// deleted while the dance is in Recently deleted, as Perform marks it.
  /// Exports use [_titleForDance], which leaves the mark out: the band is
  /// still playing for that dance.
  String? _slotTitleForDance(String danceId) {
    final dance = _danceById(danceId);
    if (dance == null) return null;
    return slotDanceTitle(
      AppLocalizations.of(context),
      dance,
      markDeleted: true,
    );
  }

  Future<void> _rememberImportedDance(String danceId) async {
    final dance = await _repos.dances.getById(danceId);
    if (!mounted || dance == null) return;
    final authorIds = dance.authorIds.toSet();
    final knownAuthorIds = _data?.choreographersById.keys.toSet() ?? {};
    final choreographers = await Future.wait(
      authorIds
          .where((id) => !knownAuthorIds.contains(id))
          .map(_repos.choreographers.getById),
    );
    if (!mounted) return;
    final choreographersToReconcile = <String>[];
    setState(() {
      final currentDance = _data?.dancesById[danceId];
      if (currentDance == null ||
          currentDance.updatedAt.isBefore(dance.updatedAt)) {
        _createdDances[danceId] = dance;
      }
      for (final choreographer in choreographers) {
        if (choreographer != null) {
          _createdChoreographers[choreographer.id] = choreographer;
          if (_pendingChoreographerReconciliations.add(choreographer.id)) {
            choreographersToReconcile.add(choreographer.id);
          }
        }
      }
    });
    for (final id in choreographersToReconcile) {
      unawaited(_reconcileChoreographer(id));
    }
  }

  String? _titleForDance(String danceId) => switch (_danceById(danceId)) {
    final dance? => slotDanceTitle(AppLocalizations.of(context), dance),
    null => null,
  };

  /// Resolves a dance's formation for the slot editor's redundant accent +
  /// formation text (issue #270). Null when the dance is unavailable.
  Formation? _formationForDance(String danceId) =>
      _danceById(danceId)?.formation;

  /// Resolves a dance's mixer flag for the slot editor (issue #732).
  /// Returns false when the dance is unavailable.
  bool _mixerForDance(String danceId) => _danceById(danceId)?.mixer ?? false;

  // --- Slot mutations -------------------------------------------------------

  /// The working slot list.
  ///
  /// Reads go through the getter; every assignment refreshes [_pickerCounts].
  /// That indirection exists because the dance picker is presented two ways,
  /// and only one of them rebuilds with this [State]: the two-pane inline pane
  /// is part of this widget's subtree, but the narrow-layout sheet is a
  /// separate `Navigator` route, so `setState` here never reaches it. The sheet
  /// deliberately stays open across several adds, so without a live channel its
  /// picker would keep the counts it was born with for the whole session.
  ///
  /// Routing through a setter rather than updating the notifier at each mutation
  /// site means a future slot mutation cannot forget to keep the two in step.
  List<ProgramSlot> get _slots => _slotsBacking;

  set _slots(List<ProgramSlot> value) {
    _slotsBacking = value;
    _pickerCounts.value = _danceSlotCounts();
  }

  /// How many times each dance already appears in the program being built, by
  /// the same rule as the add-to-program sheet's marker
  /// ([Program.danceSlotCountsOf]).
  Map<String, int> _danceSlotCounts() => Program.danceSlotCountsOf(_slots);

  /// Index of [_insertion]'s target slot, or null when there is no pending
  /// insertion or its slot has left the program.
  int? get _insertionIndex {
    final insertion = _insertion;
    if (insertion == null) return null;
    final index = _slots.indexWhere((slot) => slot.id == insertion.slotId);
    return index < 0 ? null : index;
  }

  /// The slots a pending insertion lands next to: its target's whole
  /// alternate group, highlighted in the slot list.
  Set<String> get _insertionTargetSlotIds {
    final index = _insertionIndex;
    if (index == null) return const {};
    final range = Program.alternateGroupRange(_slots, index);
    return {for (var i = range.start; i < range.end; i++) _slots[i].id};
  }

  /// The name of the pending insertion's target: its group's primary as the
  /// slot list names it now, or null when there is no target.
  String? _insertionTargetTitle(AppLocalizations l10n) {
    final index = _insertionIndex;
    if (index == null) return null;
    final primary = Program.alternateGroupRange(_slots, index).start;
    return programSlotTitle(
      l10n,
      _slots[primary],
      danceTitles: _slotTitleForDance,
      dialect: _dialect,
      canonicalizeDiscouragedTerms: CanonicalDiscouragedTermsScope.of(context),
    );
  }

  /// Ends a pending insertion without adding, and says so to screen readers.
  void _endInsertionAnnounced() {
    if (_insertion == null) return;
    setState(() => _insertion = null);
    SemanticsService.sendAnnouncement(
      View.of(context),
      AppLocalizations.of(context).programsInsertionCancelledAnnounce,
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  /// [CollectionPicker.confirmAdd]: while **Repeated dances** says to ask, asks
  /// before a dance the program already holds goes in again, counting it as the
  /// picker's marker does. Answers at once when there is nothing to ask.
  ///
  /// A pick that takes the place of [replacing]'s dance counts the other slots
  /// only, and asks nothing when it is the dance [replacing] shows already.
  FutureOr<bool> _confirmRepeatedAdd(String danceId, {ProgramSlot? replacing}) {
    if (!mounted) return false;
    if (replacing != null && danceId == replacing.danceId) return true;
    final count =
        Program.danceSlotCountsOf([
          for (final slot in _slots)
            if (slot.id != replacing?.id) slot,
        ])[danceId] ??
        0;
    if (count == 0 ||
        RepeatedDanceScope.of(context) != RepeatedDanceHandling.ask) {
      return true;
    }
    final l10n = AppLocalizations.of(context);
    final programTitle = _titleController.text.trim();
    // Narrowing the window under the question ends a wide-screen insertion;
    // Add again still puts the dance where the question was asked for.
    final insertion = replacing == null ? _insertion : null;
    return confirmAddAgain(
      context,
      danceTitle: _titleForDance(danceId) ?? l10n.programsUntitledDanceFallback,
      programTitle: programTitle.isEmpty
          ? l10n.programsNewProgram
          : programTitle,
      count: count,
      l10n: l10n,
    ).then((confirmed) {
      if (confirmed && mounted) _insertion ??= insertion;
      return confirmed;
    });
  }

  /// Adds [danceId] as a new primary: at the pending insertion's group
  /// boundary when there is one, which this then ends, or at the end.
  void _addDanceSlot(String danceId) {
    if (!mounted) return;
    final insertion = _insertion;
    final targetIndex = _insertionIndex;
    final l10n = AppLocalizations.of(context);
    final targetTitle = _insertionTargetTitle(l10n);
    final slot = ProgramSlot(
      id: uuidV4(),
      position: _slots.length,
      danceId: danceId,
    );
    setState(() {
      // One add per insertion: the next add goes to the end again.
      _insertion = null;
      _slots = _renumber(
        insertion == null || targetIndex == null
            ? [..._slots, slot]
            : Program.insertSlotAtGroupBoundary(
                _slots,
                targetIndex,
                slot,
                after: insertion.after,
              ),
      );
    });
    _markDirty();
    final title = _titleForDance(danceId) ?? l10n.programsUntitledDanceFallback;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.programsAddedDanceSnack(title))),
    );
    SemanticsService.sendAnnouncement(View.of(context), switch (insertion) {
      _ when targetTitle == null => l10n.programsAddedDanceAnnounce(title),
      _SlotInsertion(after: true) => l10n.programsAddedDanceAfterAnnounce(
        title,
        targetTitle,
      ),
      _SlotInsertion() => l10n.programsAddedDanceBeforeAnnounce(
        title,
        targetTitle,
      ),
      null => l10n.programsAddedDanceAnnounce(title),
    }, Directionality.maybeOf(context) ?? TextDirection.ltr);
  }

  /// "Add a dance before/after" on the group whose primary is at [index]
  /// (#2339). Beside the
  /// program (two-pane) the inline picker shows a banner naming the target;
  /// on a narrow screen a picker sheet opens, titled with it, and closes on
  /// the first dance chosen.
  void _startInsertion(
    int index, {
    required bool after,
    required bool twoPane,
  }) {
    if (index < 0 || index >= _slots.length) return;
    final primary = Program.alternateGroupRange(_slots, index).start;
    final insertion = _SlotInsertion(slotId: _slots[primary].id, after: after);
    setState(() => _insertion = insertion);
    if (!twoPane) {
      _openPickerSheet(insertion: insertion);
      return;
    }
    // A preview held over the picker would hide the banner and the picker.
    if (_previewPane == _PreviewPane.picker) _clearPreview();
    final l10n = AppLocalizations.of(context);
    final targetTitle = _insertionTargetTitle(l10n)!;
    SemanticsService.sendAnnouncement(
      View.of(context),
      after
          ? l10n.programsAddingAfterBanner(targetTitle)
          : l10n.programsAddingBeforeBanner(targetTitle),
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  /// The wide-screen banner's Cancel: ends the insertion without adding.
  void _cancelInsertion() => _endInsertionAnnounced();

  /// The banner above the inline picker while an insertion is pending, or an
  /// empty box (kept in the tree so the picker below keeps its state).
  Widget _buildInsertionBanner(AppLocalizations l10n) {
    final insertion = _insertion;
    final targetTitle = _insertionTargetTitle(l10n);
    if (insertion == null || targetTitle == null) {
      return const SizedBox.shrink();
    }
    final colors = Theme.of(context).colorScheme;
    return Material(
      key: const ValueKey('insertion-banner'),
      color: colors.secondaryContainer,
      child: OnSelectionFill(
        color: colors.onSecondaryContainer,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            children: [
              Icon(
                insertion.after
                    ? Icons.vertical_align_bottom
                    : Icons.vertical_align_top,
                color: colors.onSecondaryContainer,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  insertion.after
                      ? l10n.programsAddingAfterBanner(targetTitle)
                      : l10n.programsAddingBeforeBanner(targetTitle),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.onSecondaryContainer,
                  ),
                ),
              ),
              TextButton(
                key: const ValueKey('insertion-banner-cancel'),
                // The banner's own foreground: the theme's primary is not
                // legible on its fill in every theme (#3118).
                style: TextButton.styleFrom(
                  foregroundColor: colors.onSecondaryContainer,
                ),
                onPressed: _cancelInsertion,
                child: Text(l10n.commonCancel),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _addFreeTextSlot() async {
    // The dialog route would hand focus back to a focused Title field on close.
    FocusManager.instance.primaryFocus?.unfocus();
    final text = await showDialog<String>(
      context: context,
      builder: (_) => const _FreeTextSlotDialog(),
      animationStyle: AppMotion.styleFor(context),
    );
    if (text == null || text.isEmpty || !mounted) return;
    setState(() {
      _slots = _renumber([
        ..._slots,
        ProgramSlot(id: uuidV4(), position: _slots.length, text: text),
      ]);
    });
    _markDirty();
    SemanticsService.sendAnnouncement(
      View.of(context),
      AppLocalizations.of(context).programsAddedNoteAnnounce,
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  void _insertBreakSlot() {
    setState(() {
      _slots = _renumber([
        ..._slots,
        ProgramSlot(
          id: uuidV4(),
          position: _slots.length,
          text: Program.breakSlotText,
        ),
      ]);
    });
    _markDirty();
    SemanticsService.sendAnnouncement(
      View.of(context),
      AppLocalizations.of(context).programsAddedBreakAnnounce,
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  /// Takes the slot list's new order ([ProgramSlotListEditor.onReorder]): a
  /// primary moves with its alternates, and an alternate moved out of its
  /// stack has become what its dialog chose.
  void _reorderSlots(List<ProgramSlot> reordered) {
    setState(() {
      _slots = _renumber(reordered);
    });
    _markDirty();
  }

  void _updateSlot(int index, ProgramSlot updated) {
    setState(() {
      final list = [..._slots];
      list[index] = updated;
      _slots = _renumber(list);
    });
    _markDirty();
  }

  void _promoteAlternate(int index, ProgramSlot updated) {
    setState(() {
      final list = [..._slots];
      var primaryIndex = index - 1;
      while (primaryIndex >= 0 && list[primaryIndex].isAlt) {
        primaryIndex--;
      }

      if (primaryIndex < 0) {
        list[index] = updated.copyWith(isAlt: false);
      } else {
        final primary = list[primaryIndex];
        list[primaryIndex] = updated.copyWith(isAlt: false);
        list[index] = primary.copyWith(isAlt: true);
      }
      _slots = _renumber(list);
    });
    _markDirty();
  }

  /// Cuts the slot at [index]. A primary's first alternate takes its place
  /// rather than its alternates joining the slot above (LIFE-10).
  void _removeSlot(int index) {
    setState(() {
      _slots = _renumber(Program.removeSlotPromotingAlternate(_slots, index));
    });
    _markDirty();
    // A cut target ends its insertion, and says so, rather than leaving it to
    // land at the end when the next dance is chosen. The target is the group's
    // primary, the slot the banner names; cutting one of its alternates keeps
    // it.
    if (_insertion != null && _insertionIndex == null) {
      _endInsertionAnnounced();
    }
  }

  /// Opens the dance editor seeded from the note-slot at [index]'s text
  /// (issue #881's "create a dance from this" menu action), and — if a dance
  /// was saved — converts that slot to reference it. The note text is always
  /// discarded on conversion (Isaac decided: it only ever stood in for the
  /// missing dance). Cancelling the editor (a null pop) leaves the slot
  /// exactly as it was, still a note.
  ///
  /// Re-derives the slot's current index by id after the `await`, in case the
  /// list changed while the editor was open (reordered, cut, or removed) — an
  /// index captured before an `await` cannot be trusted afterward.
  Future<void> _createDanceFromSlot(int index) async {
    if (index < 0 || index >= _slots.length) return;
    final slot = _slots[index];
    final noteText = slot.text;
    if (slot.danceId != null || noteText == null) return;
    final seedTitle = danceTitleFromSlotNote(noteText);

    final newId = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => DanceEditorScreen(initialTitle: seedTitle),
      ),
    );
    if (newId == null || !mounted) return;

    final currentIndex = _slots.indexWhere((s) => s.id == slot.id);
    if (currentIndex == -1) return; // the slot was removed while we were away

    // Populate the created-dance overlay immediately: CollectionData.watch's
    // coalesced snapshot hasn't necessarily caught up to the new dance yet
    // (see _createdDances' doc comment), so every dance lookup in this
    // screen resolves it right away instead of showing the deleted-dance
    // placeholder.
    final dance = await _repos.dances.getById(newId);
    if (dance != null) _createdDances[newId] = dance;
    if (!mounted) return;

    final current = _slots[currentIndex];
    // Rebuild rather than `copyWith`: `copyWith` cannot clear `text` (only
    // guestCaller/timing/performedAt have clear flags — see
    // ProgramSlot.copyWith), and the note is always cleared on conversion.
    final updated = ProgramSlot(
      id: current.id,
      position: current.position,
      danceId: newId,
      isAlt: current.isAlt,
      guestCaller: current.guestCaller,
      walkthroughMinutes: current.walkthroughMinutes,
      danceMinutes: current.danceMinutes,
      performedAt: current.performedAt,
    );
    _updateSlot(currentIndex, updated);

    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    SemanticsService.sendAnnouncement(
      View.of(context),
      l10n.programsCreatedDanceFromNoteAnnounce(dance?.title ?? seedTitle),
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  Future<void> _markAllPerformed() async {
    if (!mounted || _saving || _pickerImporting) return;
    final now = nextStoredTimestamp(
      now: DateTime.now().toUtc(),
      current: [..._slots.map((s) => s.performedAt), _pendingBulkUndoTimestamp],
    );
    final wasDirty = _dirty;
    final l10n = AppLocalizations.of(context);
    final markedSlotIds = <String>{};
    // GIG-12: while "Mark all performed sets the status" is on (the default),
    // the action also sets Performed — even with every primary already marked
    // — and remembers the status it replaced for Undo.
    final priorStatus =
        MarkAllSetsStatusScope.read(context) &&
            _status != ProgramStatus.performed
        ? _status
        : null;
    setState(() {
      final updatedSlots = <ProgramSlot>[];
      for (final s in _slots) {
        // Alternates are skipped: one counts as called only once the caller
        // marks it by hand (maintainer ruling, 2026-10-28).
        if (s.isBulkMarkPerformedTarget) {
          markedSlotIds.add(s.id);
          updatedSlots.add(s.copyWith(performedAt: now));
        } else {
          updatedSlots.add(s);
        }
      }
      _slots = updatedSlots;
      if (priorStatus != null) _status = ProgramStatus.performed;
      if (markedSlotIds.isNotEmpty || priorStatus != null) {
        _pendingBulkUndoTimestamp = now;
      }
    });
    if (markedSlotIds.isEmpty && priorStatus == null) {
      // Every primary was already marked: say why the alternates still are not,
      // rather than doing nothing visible. There is nothing to undo.
      if (_slots.any(_isUnmarkedAlternate)) {
        final message = l10n.programsMarkedAllPerformedExceptAlternates;
        SemanticsService.sendAnnouncement(
          View.of(context),
          message,
          Directionality.maybeOf(context) ?? TextDirection.ltr,
        );
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
      return;
    }
    _pendingBulkUndoBaseline = _existing;
    _markDirty();
    final actionToken = ++_bulkUndoActionToken;
    _pendingBulkUndoSlotIds = {...markedSlotIds};
    _pendingBulkUndoPriorStatus = priorStatus;
    _pendingBulkUndoWasDirty = wasDirty;
    _pendingBulkUndoEditGeneration = _editGeneration;
    _pendingBulkUndoActionToken = actionToken;
    _persistedBulkUndoActionToken = null;
    SemanticsService.sendAnnouncement(
      View.of(context),
      _markedAllPerformedMessage(l10n),
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
    _showBulkUndoSnackBar();
  }

  static bool _isUnmarkedAlternate(ProgramSlot s) =>
      s.danceId != null && s.isAlt && s.performedAt == null;

  /// What Mark all performed reports: it says so when it left an alternate
  /// unmarked, so the caller knows to mark the one they used, and when it also
  /// set the status, so the caller knows Undo puts that back too. A position
  /// it left with both its planned dance and an alternate marked is named on
  /// a line of its own (#3121 P2).
  String _markedAllPerformedMessage(AppLocalizations l10n) => withBothMarkedCue(
    l10n,
    switch ((
      _slots.any(_isUnmarkedAlternate),
      _pendingBulkUndoPriorStatus != null,
    )) {
      (true, true) => l10n.programsMarkedAllPerformedExceptAlternatesSetStatus,
      (true, false) => l10n.programsMarkedAllPerformedExceptAlternates,
      (false, true) => l10n.programsMarkedAllPerformedSetStatus,
      (false, false) => l10n.programsMarkedAllPerformed,
    },
    _bothMarkedPositions(),
  );

  /// The positions Mark all performed left with both marks, while its Undo
  /// can still run ([positionsWithBothMarked]).
  List<ProgramSlot> _bothMarkedPositions() {
    final marked = _pendingBulkUndoSlotIds;
    return marked == null ? const [] : positionsWithBothMarked(_slots, marked);
  }

  /// **Review**: scrolls to the first position left with both marks and says
  /// which it is. The message stays, so its Undo is still there.
  Future<void> _reviewBothMarked() async {
    final positions = _bothMarkedPositions();
    if (positions.isEmpty) return;
    final first = positions.first;
    final l10n = AppLocalizations.of(context);
    // Mark all performed is on the Matrix tab's app bar too; the slots are
    // only built on Build.
    if (!await _settleOnBuildTab() || !mounted) return;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final found = await revealKeyed(
      context,
      ValueKey('slot-${first.id}'),
      scrollView: _editorList,
    );
    if (!found || !mounted) return;
    SemanticsService.sendAnnouncement(
      View.of(context),
      l10n.programsMarkAllBothMarkedRevealed(
        _slotTitleById(first.id) ?? l10n.programsSlotNoteFallback,
      ),
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  void _showBulkUndoSnackBar({String? message}) {
    final markedSlotIds = _pendingBulkUndoSlotIds;
    final actionTimestamp = _pendingBulkUndoTimestamp;
    final priorStatus = _pendingBulkUndoPriorStatus;
    final wasDirty = _pendingBulkUndoWasDirty;
    final actionEditGeneration = _pendingBulkUndoEditGeneration;
    final actionToken = _pendingBulkUndoActionToken;
    if (markedSlotIds == null ||
        actionTimestamp == null ||
        wasDirty == null ||
        actionEditGeneration == null ||
        actionToken == null ||
        !mounted) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final undoGeneration = ++_bulkUndoGeneration;
    final snackBar = showUndoSnackBar(
      messenger,
      message: message ?? _markedAllPerformedMessage(l10n),
      extraActions: [
        // Not beside a save error, which is about something else.
        if (message == null && _bothMarkedPositions().isNotEmpty)
          TextButton(
            key: const ValueKey('mark-all-review'),
            onPressed: () => unawaited(_reviewBothMarked()),
            child: Text(l10n.programsMarkAllBothMarkedReview),
          ),
      ],
      undoLabel: l10n.commonUndo,
      undoFailedMessage: l10n.commonUndoFailed,
      accessibleNavigation: MediaQuery.accessibleNavigationOf(context),
      onUndo: () {
        if (undoGeneration != _bulkUndoGeneration || _saving) return;
        _bulkUndoGeneration++;
        _bulkUndoSnackBar = null;
        _pendingBulkUndoSlotIds = null;
        _pendingBulkUndoTimestamp = null;
        _pendingBulkUndoPriorStatus = null;
        _pendingBulkUndoWasDirty = null;
        _pendingBulkUndoEditGeneration = null;
        unawaited(
          _undoMarkAllPerformed(
            markedSlotIds,
            actionTimestamp,
            priorStatus: priorStatus,
            actionToken: actionToken,
            wasDirty: wasDirty,
            actionEditGeneration: actionEditGeneration,
          ),
        );
      },
    );
    _bulkUndoSnackBar = snackBar;
    unawaited(
      snackBar.closed.then((_) {
        if (!mounted || _bulkUndoSnackBar != snackBar) return;
        _bulkUndoSnackBar = null;
        _pendingBulkUndoSlotIds = null;
        _pendingBulkUndoTimestamp = null;
        _pendingBulkUndoPriorStatus = null;
        _pendingBulkUndoWasDirty = null;
        _pendingBulkUndoEditGeneration = null;
        _pendingBulkUndoActionToken = null;
        _persistedBulkUndoActionToken = null;
      }),
    );
  }

  Future<void> _undoMarkAllPerformed(
    Set<String> markedSlotIds,
    DateTime actionTimestamp, {
    required ProgramStatus? priorStatus,
    required int actionToken,
    required bool wasDirty,
    required int actionEditGeneration,
  }) async {
    if (!mounted || _saving) return;
    final noInterveningEdit = _editGeneration == actionEditGeneration;
    final canRestoreCleanState =
        !wasDirty && _dirty && _editGeneration == actionEditGeneration;
    final autoCommitWasInFlight = _autoCommitInFlight;
    final autoCommitHadPersisted =
        _autoCommitPersistedGeneration == actionEditGeneration ||
        _persistedBulkUndoActionToken == actionToken;
    setState(() {
      _slots = [
        for (final slot in _slots)
          markedSlotIds.contains(slot.id) && slot.performedAt == actionTimestamp
              ? slot.copyWith(clearPerformedAt: true)
              : slot,
      ];
      // A status changed since the action is the caller's, and stays.
      if (priorStatus != null && _status == ProgramStatus.performed) {
        _status = priorStatus;
      }
    });
    if (autoCommitHadPersisted || autoCommitWasInFlight) {
      _autosaveTimer?.cancel();
      _autoCommitTimer?.cancel();
      final undoEditGeneration = ++_editGeneration;
      await _commitQueueTail;
      if (!mounted) return;
      _autoCommitTimer?.cancel();
      final autoCommitPersisted =
          _autoCommitPersistedGeneration == actionEditGeneration ||
          _persistedBulkUndoActionToken == actionToken;
      if (!autoCommitPersisted) {
        if (canRestoreCleanState) {
          await _clearDraft(waitForCommits: false);
        } else {
          _markDirty();
        }
        return;
      }
      try {
        await _repos.programs.clearPerformedAtIfMatches(
          programId: _existing!.id,
          slotIds: markedSlotIds,
          performedAt: actionTimestamp,
          updatedAt: DateTime.now().toUtc(),
          restoreStatus: priorStatus,
        );
      } catch (error, stackTrace) {
        logCaughtError(
          error,
          stackTrace,
          source: 'program_editor_screen._undoMarkAllPerformed',
        );
        if (mounted) {
          await _restoreEditorAfterUndoFailure(
            noInterveningEdit: noInterveningEdit,
            undoEditGeneration: undoEditGeneration,
          );
          if (!mounted) return;
          _showBulkUndoErrorSnackBar(
            AppLocalizations.of(context).programsUndoPerformedError,
          );
        }
        return;
      }
      try {
        if (!mounted) return;
        if (noInterveningEdit && _editGeneration == undoEditGeneration) {
          final live = await _repos.programs.getById(_existing!.id);
          if (!mounted) return;
          if (live == null) {
            await _showMissingProgramAfterUndo();
            return;
          }
          final editedDuringRead = _editGeneration != undoEditGeneration;
          final restored = editedDuringRead
              ? _mergeUndoProgram(
                  atReadStart: _pendingBulkUndoBaseline ?? _existing!,
                  local:
                      _draftProgram ?? (_pendingBulkUndoBaseline ?? _existing!),
                  live: live,
                  slots: _mergeUndoSlots(
                    atReadStart: (_pendingBulkUndoBaseline ?? _existing!).slots,
                    local: _slots,
                    live: live.slots,
                  ),
                )
              : live;
          _applyProgramToEditor(
            restored,
            payBaseline: _pendingBulkUndoBaseline ?? _existing!,
            venueIdBaseline: (value: live.venueId),
            timesBaseline: ProgramTimes.of(live),
          );
          await _refreshLinkedVenueForId(restored.venueId);
          if (!mounted) return;
          if (editedDuringRead || _editGeneration != undoEditGeneration) {
            _scheduleAutosave();
            _scheduleAutoCommit();
            return;
          }
          await _clearDraft(waitForCommits: false);
          return;
        }
        final liveStillExists = await _refreshPerformedAtForUndo();
        if (!mounted) return;
        if (!liveStillExists) return;
        if (_dirty) {
          _scheduleAutosave();
          _scheduleAutoCommit();
        } else {
          await _clearDraft(waitForCommits: false, resetEditorState: false);
        }
      } catch (error, stackTrace) {
        logCaughtError(
          error,
          stackTrace,
          source: 'program_editor_screen._undoMarkAllPerformed.refresh',
        );
        if (mounted) {
          await _enterUndoRecoveryFailureState();
          if (!mounted) return;
          _showBulkUndoErrorSnackBar(
            AppLocalizations.of(context).programsUndoRefreshError,
          );
        }
      }
    } else if (canRestoreCleanState) {
      _autosaveTimer?.cancel();
      _autoCommitTimer?.cancel();
      _editGeneration++;
      await _commitQueueTail;
      if (!mounted) return;
      await _clearDraft(waitForCommits: false);
    } else {
      _markDirty();
    }
  }

  void _showBulkUndoErrorSnackBar(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.removeCurrentSnackBar();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!messenger.mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(message)));
    });
  }

  // --- Persistence ----------------------------------------------------------

  /// The live program assembled from the current form + slots, used to drive
  /// warning-level validation (`orphaned_alt`) and export (share/copy/PDF).
  /// The currency in effect for the pay field: the chosen one, else the
  /// locale's default.
  String get _effectivePayCurrency => _payCurrency ?? _defaultPayCurrency;

  /// The locale's default currency, cached from [didChangeDependencies] so the
  /// draft capture never reads an inherited widget from a defunct element.
  String _defaultPayCurrency = 'USD';

  void _setPayFrom(Program program) {
    final units = program.payMinorUnits;
    final currency = program.payCurrency;
    if (units == null || currency == null) {
      _payController.clear();
      _payCurrency = null;
    } else {
      _payController.text = formatPayMinorUnits(units, currency);
      _payCurrency = currency;
    }
  }

  /// The pay field's state: empty (no pay), invalid (unparseable text), or a
  /// parsed amount in [_effectivePayCurrency].
  ({int? units, String currency, bool isEmpty, bool isInvalid}) _parsedPay() {
    final currency = _effectivePayCurrency;
    final text = _payController.text.trim();
    if (text.isEmpty) {
      return (units: null, currency: currency, isEmpty: true, isInvalid: false);
    }
    final units = parsePayMinorUnits(text, currency);
    return (
      units: units,
      currency: currency,
      isEmpty: false,
      isInvalid: units == null,
    );
  }

  Program? get _draftProgram =>
      _draftProgramTitled(_titleController.text.trim());

  /// The working copy as a [Program] titled [title], or `null` when it cannot
  /// be one: an empty [title], or an invalid field combination.
  Program? _draftProgramTitled(String title) {
    if (title.isEmpty) return null;
    final now = _existing?.createdAt ?? DateTime.now().toUtc();
    String? nn(TextEditingController c) {
      final v = c.text.trim();
      return v.isEmpty ? null : v;
    }

    try {
      final base =
          _existing ??
          Program(id: 'draft', title: title, createdAt: now, updatedAt: now);
      // Only the ACTIVE venue mode mutates its field; the inactive field rides
      // through untouched so flipping the toggle is lossless (see _save).
      final enriched = VenueEntityModeScope.of(context);
      final venueText = nn(_venueController);
      // An unparseable amount leaves the base's pay untouched: saving is
      // blocked separately (see _save), and an export should not flicker to
      // "no pay" while the person is mid-typing.
      final pay = _parsedPay();
      return _times
          .applyTo(base)
          .copyWith(
            title: title,
            eventDate: _eventDate,
            clearEventDate: _eventDate == null,
            venue: enriched ? null : venueText,
            clearVenue: enriched ? false : venueText == null,
            venueId: enriched ? _venueId : null,
            clearVenueId: enriched ? _venueId == null : false,
            band: nn(_bandController),
            clearBand: nn(_bandController) == null,
            caller: nn(_callerController),
            clearCaller: nn(_callerController) == null,
            dancerLevel: nn(_levelController),
            clearDancerLevel: nn(_levelController) == null,
            notes: _notesController.text,
            status: _status,
            hideAlternates: _hideAlternates,
            dialectName: _dialectName,
            clearDialectName: _dialectName == null,
            payMinorUnits: pay.units,
            payCurrency: pay.units == null ? null : pay.currency,
            clearPay: pay.isEmpty,
            eventRuleIds: _eventRuleIds,
            slots: _renumber(_slots),
          );
    } catch (_) {
      // diagnostics: silent — ProgramEdit construction failed (invalid field combination); returns null, blocking _save.
      return null;
    }
  }

  /// Writes [draft] and returns the program as stored, which every caller
  /// adopts as [_existing] and the working slots. The write can change the
  /// slots: a change of status to Performed stamps them, and only on that
  /// change, so writing back the pre-write copy later would erase the stamps
  /// (GIG-3).
  Future<Program> _persistDraft(Program draft) async {
    final now = DateTime.now().toUtc();
    final existing = _existing;
    // Three-way rule for the link: the draft's venueId differs from the one
    // this editor loaded only if the person changed it (picked, or cleared),
    // and only then is it written. Otherwise the stored value stands, which
    // keeps a link made while the editor was open.
    //
    // The archived state takes the stored value always: nothing in the
    // builder edits it, and the copy this editor loaded can be stale (archived
    // or unarchived elsewhere meanwhile, or by this builder's own Unarchive).
    // The value that counts is read inside the update's own transaction
    // (`keepStoredArchivedAt` below); `before` only fills in the copy.
    final before = existing == null
        ? null
        : await _repos.programs.getById(existing.id, includeDeleted: true);
    var venueId = draft.venueId;
    // A null stored link is a real value (an unlink); only a missing row
    // leaves the draft's.
    if (before != null && venueId == _venueIdBaseline) {
      venueId = before.venueId;
    }
    // The same three-way rule, one time at a time (#2350).
    final sentTimes = ProgramTimes.of(draft);
    final times = before == null
        ? sentTimes
        : ProgramTimes.merge(
            baseline: _timesBaseline,
            local: sentTimes,
            stored: ProgramTimes.of(before),
          );
    // Pay hidden and untouched (#2355): write the pay as stored now, so a
    // change that reached it while this editor was open (sync, another
    // window) is not overwritten by a copy the person cannot see. Once the
    // write lands the input follows it (below), so the adopted result does
    // not read as a pay edit.
    final holdPay = before != null && _payHeldBack;
    final payMinorUnits = holdPay ? before.payMinorUnits : draft.payMinorUnits;
    final payCurrency = holdPay ? before.payCurrency : draft.payCurrency;
    final persisted = Program(
      id: existing?.id ?? uuidV4(),
      title: draft.title,
      eventDate: draft.eventDate,
      venue: draft.venue,
      venueId: venueId,
      band: draft.band,
      caller: draft.caller,
      dancerLevel: draft.dancerLevel,
      notes: draft.notes,
      status: draft.status,
      hideAlternates: draft.hideAlternates,
      dialectName: draft.dialectName,
      payMinorUnits: payMinorUnits,
      payCurrency: payCurrency,
      startMinute: times.start,
      endMinute: times.end,
      lessonMinute: times.lesson,
      arrivalMinute: times.arrival,
      slots: draft.slots,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
      deletedAt: existing?.deletedAt,
      archivedAt: before != null ? before.archivedAt : existing?.archivedAt,
      // Not editable here, so the stored key stands; dropping it would make
      // the next calendar import offer the event again (#2352).
      calendarEventKey: before != null
          ? before.calendarEventKey
          : existing?.calendarEventKey,
      // The calendar import's change tracking and flag (#2354), likewise not
      // edited here. The save's own new updated_at is what marks the program
      // worked on; calendar_written_at keeps the import's stamp.
      calendarEventFingerprint: before != null
          ? before.calendarEventFingerprint
          : existing?.calendarEventFingerprint,
      calendarWrittenAt: before != null
          ? before.calendarWrittenAt
          : existing?.calendarWrittenAt,
      calendarFlag: before != null
          ? before.calendarFlag
          : existing?.calendarFlag,
      // Which calendar it came from (pre-release audit finding E1-01),
      // likewise not edited here: dropping it would stop the import ever
      // comparing the program with its calendar again.
      calendarFeedDigest: before != null
          ? before.calendarFeedDigest
          : existing?.calendarFeedDigest,
      // The Rules picker writes a stored program's rules directly (#2340), so
      // the stored list stands, read inside the write's transaction
      // (`keepStoredEventRuleIds` below); a program not yet stored takes the
      // picker's.
      eventRuleIds: before != null ? before.eventRuleIds : _eventRuleIds,
      provenance: existing?.provenance,
    );
    if (existing != null) {
      // The stored archived state is taken inside the write's transaction, so
      // an Archive or Unarchive that lands after `before` was read survives.
      final stored = await _repos.programs.updateAndReadBack(
        persisted,
        keepStoredArchivedAt: true,
        keepStoredEventRuleIds: true,
      );
      // Still hidden and untouched across the write: show the input what was
      // written. An edit typed in the meantime is left alone.
      if (holdPay && mounted && _payHeldBack) _setPayFrom(stored);
      _adoptStoredVenueId(sent: draft.venueId, stored: stored.venueId);
      _adoptStoredTimes(sent: sentTimes, stored: ProgramTimes.of(stored));
      _adoptStoredEventRuleIds(stored.eventRuleIds);
      return stored;
    }
    await _repos.programs.create(persisted);
    // A rule ticked while the create was in flight went to [_eventRuleIds]
    // only (no program was stored yet), and every later save keeps the
    // stored list: so write what changed since the create read it, on the
    // list as stored now (#2340).
    var sentRules = persisted.eventRuleIds;
    while (!listEquals(_eventRuleIds, sentRules)) {
      final wanted = _eventRuleIds;
      final dropped = {
        for (final id in sentRules)
          if (!wanted.contains(id)) id,
      };
      final added = [
        for (final id in wanted)
          if (!sentRules.contains(id)) id,
      ];
      final ids = await _repos.programs.updateEventRuleIds(
        persisted.id,
        (stored) => [
          for (final id in stored)
            if (!dropped.contains(id)) id,
          for (final id in added)
            if (!stored.contains(id)) id,
        ],
      );
      if (ids == null) break;
      sentRules = wanted;
    }
    final stored = await _repos.programs.getById(persisted.id);
    if (stored == null) {
      throw StateError('program "${persisted.id}" vanished after its create');
    }
    _adoptStoredVenueId(sent: draft.venueId, stored: stored.venueId);
    _adoptStoredTimes(sent: sentTimes, stored: ProgramTimes.of(stored));
    return stored;
  }

  /// Takes the saved times as the new baseline, and each into [_times] unless
  /// the person changed that time while the save was in flight.
  void _adoptStoredTimes({
    required ProgramTimes sent,
    required ProgramTimes stored,
  }) {
    _timesBaseline = stored;
    if (!mounted || sent == stored) return;
    var next = _times;
    for (final field in ProgramTimeField.values) {
      if (_times[field] == sent[field]) {
        next = next.withField(field, stored[field]);
      }
    }
    if (next != _times) setState(() => _times = next);
  }

  /// Takes the saved `venueId` as the new baseline, and into [_venueId] unless
  /// the person picked another venue while the save was in flight.
  void _adoptStoredVenueId({required String? sent, required String? stored}) {
    _venueIdBaseline = stored;
    if (!mounted || _venueId != sent || sent == stored) return;
    setState(() {
      _venueId = stored;
      _linkedVenue = null;
    });
    if (stored != null) unawaited(_refreshLinkedVenue(stored));
  }

  /// Whether a Save started on the Matrix tab is waiting for the Build tab
  /// and its form; further presses until then are the same save (#3074).
  bool _saveViaBuildPending = false;

  /// Completes when the tab switch [_settleOnBuildTab] waits for settles, or
  /// when the editor is disposed first (a disposed [TabController] reports
  /// nothing more).
  Completer<void>? _buildTabSettled;

  /// Save, from either tab (#3074). The Matrix tab is read-only and holds no
  /// form. Build's form is disposed while Matrix shows, unless a focused field
  /// keeps the page alive offstage, where its errors could not be seen. So a
  /// Save there first switches to Build, waits for the switch to settle and
  /// the form to mount, then runs the one [_save] Build runs: its validation
  /// errors show on Build, next to the field. Repeated presses while that is
  /// under way save once.
  Future<void> _saveFromAnyTab() async {
    if (_saveViaBuildPending) return;
    if (!_loaded || _loadError != null || _pickerImporting || _leaving) return;
    final tabs = _tabController;
    if (tabs.index == 0 &&
        !tabs.indexIsChanging &&
        _formKey.currentState != null) {
      await _save();
      return;
    }
    // Back waits while this is under way (see the PopScope), so the save
    // cannot later pop a Discard changes? dialog opened in the meantime.
    setState(() => _saveViaBuildPending = true);
    // [_save] cancels a queued auto-commit; on Matrix it runs only after the
    // switch, which is long enough for that commit to fire first and the
    // explicit save to write a second time. Hold it now, and put it back if
    // the save is abandoned.
    final heldAutoCommit = _autoCommitTimer?.isActive ?? false;
    _autoCommitTimer?.cancel();
    var proceed = false;
    try {
      if (!await _settleOnBuildTab()) return;
      // The frame that builds the Build page mounts its form.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || _formKey.currentState == null) return;
      if (!_loaded || _loadError != null || _pickerImporting || _leaving) {
        return;
      }
      // A menu or dialog opened during the switch is on top: [_save] would
      // pop it instead of the editor.
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
      proceed = true;
    } finally {
      if (mounted) {
        setState(() => _saveViaBuildPending = false);
        if (!proceed && heldAutoCommit) _scheduleAutoCommit();
      } else {
        _saveViaBuildPending = false;
      }
    }
    // [_save] pops the route on success: nothing may follow it here.
    await _save();
  }

  /// Animates to the Build tab and completes once it has settled there: true
  /// on Build, false when the person moved elsewhere first or the editor left.
  ///
  /// It runs the controller's own animation, as a tap on the Build tab does:
  /// [TabBarView] slides its pages for the controller's own animation length
  /// whatever duration [TabController.animateTo] is given, so a shorter one
  /// would settle the controller while the Build page is still off screen.
  Future<bool> _settleOnBuildTab() async {
    final tabs = _tabController;
    if (tabs.index != 0) tabs.animateTo(0);
    if (tabs.indexIsChanging) {
      final settled = _buildTabSettled = Completer<void>();
      void onChange() {
        if (!tabs.indexIsChanging && !settled.isCompleted) settled.complete();
      }

      tabs.addListener(onChange);
      try {
        await settled.future;
      } finally {
        _buildTabSettled = null;
        if (mounted) tabs.removeListener(onChange);
      }
    }
    return mounted && tabs.index == 0;
  }

  /// Moves the focus to the first field of the Build form that shows a
  /// validation error, and brings it into view, once the frame that shows
  /// the message is built. `FormState.validate` does neither (#3074). A dance
  /// preview covering the editor on a wide screen is closed first, so the
  /// field with the focus is one the person can see.
  void _focusFirstInvalidField() {
    if (_previewPane == _PreviewPane.editor) _clearPreview();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final formContext = _formKey.currentContext;
      if (!mounted || formContext == null) return;
      FocusNode? target;
      void findEditable(Element element) {
        if (target != null) return;
        if (element is StatefulElement && element.state is EditableTextState) {
          target = (element.state as EditableTextState).widget.focusNode;
          return;
        }
        element.visitChildren(findEditable);
      }

      var found = false;
      void visit(Element element) {
        if (found) return;
        if (element is StatefulElement &&
            element.state is FormFieldState &&
            (element.state as FormFieldState).hasError) {
          found = true;
          findEditable(element);
          return;
        }
        element.visitChildren(visit);
      }

      (formContext as Element).visitChildren(visit);
      target?.requestFocus();
      // After the focus's own reveal of the caret, so this scroll, which
      // shows the whole field and its message, is the one that stays.
      scrollToFirstInvalidField(context, _formKey);
    });
  }

  Future<void> _save() async {
    // A save racing another leaving action (or itself) would write after the
    // program has left; Archive and Delete save the edits on screen themselves
    // first.
    if (_pickerImporting || _leaving) return;
    if (_parsedPay().isInvalid) {
      // The pay field lives in the collapsed "More details" drawer, whose
      // fields are hidden while it is closed, so an error on one could not be
      // seen: open it and show the error there instead of silently saving
      // without the value.
      _moreDetailsController.expand();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_formKey.currentState?.validate() == false) {
          _focusFirstInvalidField();
        }
      });
      return;
    }
    if (!_formKey.currentState!.validate()) {
      _focusFirstInvalidField();
      return;
    }
    final l10n = AppLocalizations.of(context);
    final restoreBulkUndoOnFailure = _bulkUndoSnackBar != null;
    final saveStartGeneration = _editGeneration;
    _bulkUndoSnackBar?.close();
    _bulkUndoSnackBar = null;
    _autoCommitTimer?.cancel();
    _editGeneration++;
    setState(() => _saving = true);
    try {
      await _commitQueueTail;
      final draft = _draftProgram;
      if (draft == null) {
        _editGeneration = saveStartGeneration;
        if (mounted) {
          setState(() => _saving = false);
          if (restoreBulkUndoOnFailure) _showBulkUndoSnackBar();
        }
        return;
      }
      final persisted = await _persistDraft(draft);
      // Work is committed — drop the autosave draft so it can't resurface.
      await _clearDraft();
      _bulkUndoGeneration++;
      _bulkUndoSnackBar?.close();
      _bulkUndoSnackBar = null;
      _pendingBulkUndoSlotIds = null;
      _pendingBulkUndoTimestamp = null;
      _pendingBulkUndoPriorStatus = null;
      _pendingBulkUndoWasDirty = null;
      _pendingBulkUndoEditGeneration = null;
      _pendingBulkUndoActionToken = null;
      _persistedBulkUndoActionToken = null;
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
        _existing = persisted;
        _slots = persisted.slots;
      });
      final messenger = ScaffoldMessenger.of(context);
      if (widget.isEmbedded) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.programsSavedSnack(persisted.title))),
        );
        widget.onSaved?.call(persisted.id);
      } else {
        messenger.hideCurrentSnackBar();
        Navigator.of(context).pop(persisted.id);
      }
    } catch (error, stackTrace) {
      logCaughtError(error, stackTrace, source: 'program_editor_screen._save');
      if (!mounted) return;
      if (_editGeneration == saveStartGeneration + 1) {
        _editGeneration = saveStartGeneration;
      }
      setState(() => _saving = false);
      if (restoreBulkUndoOnFailure) {
        _showBulkUndoSnackBar(message: l10n.programsSaveError);
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.programsSaveError)));
      }
    }
  }

  Future<void> _duplicate() async {
    if (_pickerImporting || _leaving) return;
    final source = _existing;
    if (source == null) return;
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now().toUtc();
    setState(() => _duplicating = true);
    var replaced = false;
    try {
      final copy = await _repos.programs.duplicate(
        id: source.id,
        newId: uuidV4(),
        newSlotId: uuidV4,
        now: now,
        newTitle: l10n.commonDuplicateTitleSuffix(source.title),
      );
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.programsDuplicatedSnack(copy.title))),
      );
      // The copy carries the same dance slots, so every derived count moved —
      // the views of those counts watch the tables themselves (issue #768).
      if (widget.isEmbedded) {
        widget.onNavigateTo?.call(copy.id);
      } else {
        replaced = true;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<String>(
            builder: (_) => ProgramEditorScreen(
              programId: copy.id,
              callersBoxOnline: widget.callersBoxOnline,
              contraDbOnline: widget.contraDbOnline,
              reimportPicker: widget.reimportPicker,
            ),
          ),
        );
      }
    } finally {
      // Once replaced, this route is leaving, so the actions stay off; a
      // failed or embedded duplicate turns them back on.
      if (!replaced && mounted) setState(() => _duplicating = false);
    }
  }

  Future<void> _delete() async {
    // Both guards: a Delete started while an Archive is still saving would pop
    // twice, the second pop taking the route underneath (or a dialog).
    if (_pickerImporting || _leaving) return;
    final source = _existing;
    if (source == null) return;
    // The title on screen, which a delete saves first (LIFE-14); a blank one
    // keeps the stored title.
    final title = switch (_titleController.text.trim()) {
      '' => source.title,
      final typed => typed,
    };
    // Re-entrancy guard (same pattern as `_saving`): a second tap that lands
    // while the queue tail or the soft-delete is still awaiting would run the
    // whole method again — a second write and a second `pop()`/`onDeleted`,
    // the pop targeting the route *underneath* this one.
    setState(() => _deleting = true);
    var deleted = false;
    try {
      // ROADMAP G.7: optional confirm dialog before the (still-undoable) delete.
      if (!await confirmDeleteProgramIfEnabled(
        context,
        itemLabel: title,
        programId: source.id,
        repositories: _repos,
      )) {
        return;
      }
      if (!mounted) return;
      // Finish any already-started auto-commit before soft-deleting. Otherwise
      // its update could land after the delete and clear the tombstone.
      _autoCommitTimer?.cancel();
      _editGeneration++;
      await _commitQueueTail;
      if (!mounted) return;
      // Save what is on screen first (LIFE-14), so the program in Recently
      // deleted, and the one Undo brings back, is the one being edited rather
      // than its last-saved version. A blank title keeps the stored one, and
      // an amount that does not parse keeps the stored pay, as auto-save does.
      // If that save fails, nothing is deleted: the edits stay on screen.
      final deleting = _dirty ? _draftProgramTitled(title) : null;
      if (deleting != null) {
        try {
          await _persistDraft(deleting);
        } catch (error, stackTrace) {
          logCaughtError(
            error,
            stackTrace,
            source: 'program_editor_screen._delete',
          );
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(AppLocalizations.of(context).programsSaveError),
              ),
            );
          }
          return;
        }
        if (!mounted) return;
      }
      await _repos.programs.softDelete(source.id, at: DateTime.now().toUtc());
      if (!mounted) return;
      // Drop the autosave draft so it can't resurface for a deleted program.
      await _clearDraft();
      if (!mounted) return;
      deleted = true;
      final l10n = AppLocalizations.of(context);
      final messenger = ScaffoldMessenger.of(context);
      final accessibleNavigation = MediaQuery.accessibleNavigationOf(context);
      showUndoSnackBar(
        messenger,
        message: l10n.programsDeletedSnack(title),
        undoLabel: l10n.commonUndo,
        undoFailedMessage: l10n.commonUndoFailed,
        accessibleNavigation: accessibleNavigation,
        onUndo: () async {
          // The restore is the notification: every view of a program watches
          // `programs` itself (issue #768), including this undo's callers,
          // which is why nothing has to be captured before the route pops any
          // more.
          await _repos.programs.restore(source.id, at: DateTime.now().toUtc());
        },
      );
      if (widget.isEmbedded) {
        widget.onDeleted?.call();
      } else {
        Navigator.of(context).pop('deleted');
      }
    } finally {
      // Once the delete has gone through the route is on its way out (or the
      // host is replacing this editor), so the control stays disabled;
      // declined or failed deletes re-enable it.
      if (!deleted && mounted) setState(() => _deleting = false);
    }
  }

  /// Archives the program and leaves the builder the way [_delete] does: it
  /// saves what is on screen first, and the host closes the program
  /// (`'archived'` for a pushed route, [ProgramEditorScreen.onDeleted] when
  /// embedded). No confirmation: archiving loses nothing, and it has an Undo.
  Future<void> _archive() async {
    if (_pickerImporting || _leaving) return;
    final source = _existing;
    if (source == null) return;
    final title = switch (_titleController.text.trim()) {
      '' => source.title,
      final typed => typed,
    };
    setState(() => _archiving = true);
    var left = false;
    try {
      // Finish any started auto-commit first, as [_delete] does, so it cannot
      // land after the archive with an older copy of the program.
      _autoCommitTimer?.cancel();
      _editGeneration++;
      await _commitQueueTail;
      if (!mounted) return;
      final archiving = _dirty ? _draftProgramTitled(title) : null;
      if (archiving != null) {
        try {
          await _persistDraft(archiving);
        } catch (error, stackTrace) {
          logCaughtError(
            error,
            stackTrace,
            source: 'program_editor_screen._archive',
          );
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(AppLocalizations.of(context).programsSaveError),
              ),
            );
          }
          return;
        }
        if (!mounted) return;
      }
      final archived = await _repos.programs.archive(
        source.id,
        at: DateTime.now().toUtc(),
      );
      if (!mounted) return;
      await _clearDraft();
      if (!mounted) return;
      left = true;
      // Announced only when it wrote: `false` means it was archived or
      // deleted elsewhere meanwhile, and the builder leaves either way.
      if (archived) {
        final l10n = AppLocalizations.of(context);
        showUndoSnackBar(
          ScaffoldMessenger.of(context),
          message: l10n.programsArchivedSnack(title),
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
      if (widget.isEmbedded) {
        widget.onDeleted?.call();
      } else {
        Navigator.of(context).pop('archived');
      }
    } finally {
      if (!left && mounted) setState(() => _archiving = false);
    }
  }

  /// Unarchives the program. The builder stays open with its edits; only the
  /// action and this copy's archived state change. A later save reads the
  /// stored archived state ([_persistDraft]), so it cannot undo this.
  Future<void> _unarchive() async {
    if (_pickerImporting || _leaving) return;
    final source = _existing;
    if (source == null) return;
    setState(() => _archiving = true);
    try {
      // A bulk mark's Undo still pending after this write finds the program
      // changed and goes through `_mergeUndoProgram`, which keeps the stored
      // archived state rather than this copy's.
      final unarchived = await _repos.programs.unarchive(
        source.id,
        at: DateTime.now().toUtc(),
      );
      if (!mounted) return;
      // Adopt the write's stamp along with the cleared state, so this copy
      // matches the stored program again (when nothing else changed meanwhile)
      // and Perform's compare-and-replace does not report a change elsewhere.
      // Only these two fields: anything else that changed elsewhere stays a
      // difference, as it should.
      final stored = await _repos.programs.getById(source.id);
      if (!mounted) return;
      final current = _existing;
      if (current != null && current.id == source.id) {
        _existing = current.copyWith(
          clearArchivedAt: stored?.archivedAt == null,
          archivedAt: stored?.archivedAt,
          updatedAt: stored?.updatedAt,
        );
      }
      if (unarchived) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(
                context,
              ).programsUnarchivedSnack(current?.title ?? source.title),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _archiving = false);
    }
  }

  /// Why auto-save is holding a change it cannot store, or `null` when it is
  /// off or has nothing it is holding. [_autoCommit] stores only a program
  /// with a title and a readable pay amount; until then the change stays
  /// unsaved (and the guard on leaving stays), and the page says so on both
  /// tabs (#3120 F32).
  String? _autoSavePausedReason(AppLocalizations l10n) {
    if (!_autoCommitEnabled || !_loaded || _loadError != null || !_dirty) {
      return null;
    }
    if (_titleController.text.trim().isEmpty) {
      return l10n.programsAutoSavePausedNoTitle;
    }
    if (_parsedPay().isInvalid) return l10n.programsAutoSavePausedPay;
    if (_draftProgram == null) return l10n.programsAutoSavePausedInvalid;
    return null;
  }

  // --- Unsaved-changes guard ------------------------------------------------

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    final l10n = AppLocalizations.of(context);
    final choice = await confirmDiscardChanges(
      context,
      title: l10n.programsDiscardTitle,
      message: l10n.programsDiscardBody,
      keepEditingLabel: l10n.programsKeepEditing,
      discardLabel: l10n.programsDiscard,
    );
    return choice == DiscardChangesChoice.discard;
  }

  /// The Build and Matrix tabs (#3152 F-19). Each shows its icon above its
  /// label while the label's line fits under the icon in the fixed 72 dp tab
  /// that Material gives an icon-and-text tab. When it doesn't (from about
  /// 2.3x text), the icons go and each tab grows to fit its label, with the
  /// same 13 dp above and below it as at 1x, so the label is not cut by the
  /// bar or crossed by the selected-tab underline. Without the icons the bar
  /// is 26 dp shorter than an icon-and-label tab of that label, room the
  /// matrix keeps. When a label is wider than its half of the bar, the bar
  /// scrolls and each tab is as wide as its label, rather than fading the
  /// label at the tab's edge.
  TabBar _buildTabBar(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final style =
        TabBarTheme.of(context).labelStyle ?? theme.textTheme.titleSmall;
    final direction = Directionality.of(context);
    final labels = [l10n.programsBuildTab, l10n.programsMatrixTab];
    var lineHeight = 0.0;
    var widest = 0.0;
    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      lineHeight = math.max(lineHeight, painter.height);
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    // Material's icon-and-text tab is 72 dp: a 24 dp icon, its 2 dp margin
    // (Material 3) and the label's line.
    const iconTabHeight = 72.0, iconSize = 24.0, iconMargin = 2.0;
    final withIcons = lineHeight <= iconTabHeight - iconSize - iconMargin;
    // A text-only tab is 46 dp at 1x, 13 dp either side of a 20 dp line.
    const textTabHeight = 46.0, textTabPadding = 26.0;
    final height = withIcons
        ? null
        : math.max(textTabHeight, lineHeight + textTabPadding);
    // The bar is the window's width (the builder is a full-screen route), and
    // a fixed bar gives each tab an equal share less [kTabLabelPadding].
    final share = MediaQuery.sizeOf(context).width / labels.length;
    final scrolls = widest + kTabLabelPadding.horizontal > share;
    return TabBar(
      controller: _tabController,
      isScrollable: scrolls,
      tabAlignment: scrolls ? TabAlignment.start : null,
      tabs: [
        Tab(
          key: const ValueKey('program-build-tab'),
          icon: withIcons ? const Icon(Icons.list_alt_outlined) : null,
          height: height,
          text: labels[0],
        ),
        Tab(
          key: const ValueKey('program-matrix-tab'),
          icon: withIcons ? const Icon(Icons.grid_on_outlined) : null,
          height: height,
          text: labels[1],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    _lookUpDeletedSlotDances();
    final hasPersistedProgram = _existing != null;
    final isPersistedNewRoute = widget.isNew && hasPersistedProgram;
    // Below [AppBreakpoints.compact] Save shows as its icon and, for a saved
    // program, Mark all performed, Duplicate, Archive and Delete fold into
    // [_secondaryActionsMenu]: a "⋮" menu, leaving Export, ⋮ and Save beside
    // the title (a new, unsaved program has no ⋮: its bar holds Export and
    // Save). At 360dp the full row left the title 32dp. The builder is always
    // a full-screen route, so the window width is the bar's width.
    final compact = MediaQuery.sizeOf(context).width < AppBreakpoints.compact;
    final foldsActions = hasPersistedProgram && _loadError == null && compact;
    final tabBar = _buildTabBar(l10n);
    final editor = AwaitablePopScope(
      // Back waits while a leaving action runs: that action pops or replaces
      // this route itself, and a second pop would take the route underneath.
      // It waits too while a Save from Matrix switches to Build, which ends
      // in that save's own pop (#3074).
      canPop:
          !_pickerImporting &&
          !_leaving &&
          !_saveViaBuildPending &&
          !_dirty &&
          !isPersistedNewRoute,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop || _pickerImporting || _leaving || _saveViaBuildPending) {
          return;
        }
        final ok = await _confirmDiscard();
        if (!context.mounted) return;
        if (ok) {
          // User confirmed the discard: drop the autosave draft so it can't
          // resurface, then pop.
          await _clearDraft();
          if (!context.mounted) return;
          Navigator.of(context).pop(isPersistedNewRoute ? _existing?.id : null);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            hasPersistedProgram
                ? l10n.programsBuildProgram
                : l10n.programsNewProgram,
          ),
          bottom: PreferredSize(
            preferredSize: tabBar.preferredSize,
            child: ExcludeFocus(
              excluding: _pickerImporting,
              child: IgnorePointer(ignoring: _pickerImporting, child: tabBar),
            ),
          ),
          actions: [
            if (_draftHealth.failed) const DraftNotSavedMarker(),
            if (_loaded && _loadError == null && _draftProgram != null)
              ExcludeFocus(
                excluding: _pickerImporting,
                child: IgnorePointer(
                  ignoring: _pickerImporting,
                  child: ProgramExportMenu(
                    program: _draftProgram!,
                    titleFor: _titleForDance,
                    venuesById: _exportVenuesById,
                    // Only the stored program has a real id and save stamp.
                    offerCalendarExport: _existing != null && !_dirty,
                    danceFor: _danceById,
                    choreographerFor: (id) =>
                        _createdChoreographers[id] ??
                        _data?.choreographersById[id],
                    authorNamesOverrideFor: _authorNamesOverrideFor,
                    interpreterNamesOverrideFor: _interpreterNamesOverrideFor,
                    tagFor: (id) => _data?.tagFor(id),
                    publishedSourceFor: (id) => _data?.publishedSourceFor(id),
                    customFieldFor: (id) => _data?.customFieldFor(id),
                    difficultyLevelFor: (id) {
                      final dance = _danceById(id);
                      if (dance == null) return null;
                      for (final level in _difficultyLevels) {
                        if (level.id == dance.difficultyLevelId) return level;
                      }
                      for (final level
                          in _data?.levels ?? const <DifficultyLevel>[]) {
                        if (level.id == dance.difficultyLevelId) return level;
                      }
                      return DifficultyLevel.knownForId(
                        dance.difficultyLevelId,
                      );
                    },
                  ),
                ),
              ),
            if (foldsActions)
              _secondaryActionsMenu()
            else if (hasPersistedProgram && _loadError == null) ...[
              if (_slots.any((s) => s.danceId != null))
                IconButton(
                  key: const ValueKey('mark-all-performed'),
                  tooltip: l10n.programsMarkAllPerformedTooltip,
                  icon: const Icon(Icons.done_all),
                  onPressed: _saving || _pickerImporting
                      ? null
                      : _markAllPerformed,
                ),
              IconButton(
                key: const ValueKey('duplicate-program'),
                tooltip: l10n.commonDuplicate,
                icon: const Icon(Icons.copy_all_outlined),
                onPressed: _pickerImporting || _leaving ? null : _duplicate,
              ),
              IconButton(
                key: const ValueKey('archive-program'),
                tooltip: _existing!.isArchived
                    ? l10n.programsUnarchive
                    : l10n.programsArchive,
                icon: Icon(
                  _existing!.isArchived
                      ? Icons.unarchive_outlined
                      : Icons.archive_outlined,
                ),
                onPressed: _pickerImporting || _leaving
                    ? null
                    : (_existing!.isArchived ? _unarchive : _archive),
              ),
              IconButton(
                key: const ValueKey('delete-program'),
                tooltip: l10n.commonDelete,
                icon: const Icon(Icons.delete_outline),
                onPressed: _pickerImporting || _leaving ? null : _delete,
              ),
            ],
            // Save goes last in the top bar, as in every full-screen editor
            // (`docs/design/ux.md`, "Where Save, New and the record's name
            // go"): a floating Save covered the slots. It saves the program,
            // so it shows on both tabs; on the read-only Matrix tab it first
            // switches to Build, where the form is (#3074). Ctrl/Cmd-S follows
            // the same rule.
            if (_loaded && _loadError == null)
              AppBarTextAction(
                key: const ValueKey('save-program'),
                label: l10n.commonSave,
                icon: Icons.check,
                // A phone's bar has no room for the word beside the title.
                maxWidthFraction: compact ? 0 : 0.4,
                onPressed: _pickerImporting || _leaving
                    ? null
                    : () => unawaited(_saveFromAnyTab()),
              ),
          ],
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Rebuilt as the title and pay change, not only when the program
            // first becomes unsaved: emptying the title after that has no
            // other rebuild until auto-save's pause is over.
            ListenableBuilder(
              listenable: Listenable.merge([_titleController, _payController]),
              builder: (context, _) => switch (_autoSavePausedReason(l10n)) {
                final reason? => _AutoSavePausedNotice(message: reason),
                null => const SizedBox.shrink(),
              },
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                physics: _pickerImporting
                    ? const NeverScrollableScrollPhysics()
                    : null,
                children: [_buildBody(), _buildMatrixTab()],
              ),
            ),
          ],
        ),
      ),
    );
    return Actions(
      actions: {
        // Ctrl/Cmd-S, bound app-wide ([appShortcuts]); the same rule as the
        // Save button's, on either tab.
        SaveIntent: CallbackAction<SaveIntent>(
          onInvoke: (_) {
            if (_loaded &&
                _loadError == null &&
                !_pickerImporting &&
                !_leaving) {
              unawaited(_saveFromAnyTab());
            }
            return null;
          },
        ),
      },
      // Holds the focus when nothing inside has it, so Ctrl/Cmd-S reaches the
      // action above as soon as the editor opens. A new program's title field
      // takes the focus itself: an autofocus here would win over it, because
      // the outer one is queued first.
      child: Focus(
        autofocus: !(widget.isNew && !hasPersistedProgram),
        // Only a holder for shortcut keys: as a Tab stop it would cover the
        // whole window and show no focus ring.
        skipTraversal: true,
        child: editor,
      ),
    );
  }

  /// The narrow bar's "⋮" menu: Mark all performed, Duplicate, Archive (or
  /// Unarchive) and Delete, under the keys, labels and enabled rules of the
  /// buttons they replace.
  Widget _secondaryActionsMenu() {
    final l10n = AppLocalizations.of(context);
    final archived = _existing?.isArchived ?? false;
    return PopupMenuButton<void>(
      key: const ValueKey('program-actions-overflow'),
      tooltip: l10n.programsMoreActions,
      icon: const Icon(Icons.more_vert),
      enabled: !_pickerImporting,
      itemBuilder: (context) => [
        if (_slots.any((s) => s.danceId != null))
          PopupMenuItem<void>(
            key: const ValueKey('mark-all-performed'),
            enabled: !_saving && !_pickerImporting,
            onTap: _markAllPerformed,
            child: ListTile(
              leading: const Icon(Icons.done_all),
              title: Text(l10n.programsMarkAllPerformedTooltip),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        PopupMenuItem<void>(
          key: const ValueKey('duplicate-program'),
          enabled: !_pickerImporting && !_leaving,
          onTap: _duplicate,
          child: ListTile(
            leading: const Icon(Icons.copy_all_outlined),
            title: Text(l10n.commonDuplicate),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        PopupMenuItem<void>(
          key: const ValueKey('archive-program'),
          enabled: !_pickerImporting && !_leaving,
          onTap: archived ? _unarchive : _archive,
          child: ListTile(
            leading: Icon(
              archived ? Icons.unarchive_outlined : Icons.archive_outlined,
            ),
            title: Text(
              archived ? l10n.programsUnarchive : l10n.programsArchive,
            ),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        PopupMenuItem<void>(
          key: const ValueKey('delete-program'),
          enabled: !_pickerImporting && !_leaving,
          onTap: _delete,
          child: ListTile(
            leading: const Icon(Icons.delete_outline),
            title: Text(l10n.commonDelete),
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ],
    );
  }

  Widget _buildBody() {
    final l10n = AppLocalizations.of(context);
    if (!_loaded) {
      return Center(
        child: CircularProgressIndicator(semanticsLabel: l10n.programsLoading),
      );
    }
    if (_loadError != null) {
      final message = switch (_loadError) {
        _ProgramLoadError.missing => l10n.programsNoLongerExists,
        _ProgramLoadError.undoRecoveryFailed => l10n.programsUndoRecoveryFailed,
        _ => l10n.programsLoadError,
      };
      // Only a failed read can be retried: a program that is gone, or an undo
      // that could not be recovered, would fail the same way again.
      return LoadErrorView(
        icon: LoadErrorView.errorGlyph(context),
        message: message,
        onRetry: _loadError is _ProgramLoadError ? null : _retryLoad,
        onBack: _loadError is _ProgramLoadError
            ? () => Navigator.of(context).maybePop()
            : null,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // The builder is always a full-screen route, so its own width is the
        // window's.
        final twoPane = constraints.maxWidth >= AppBreakpoints.split;
        Widget editor = ExcludeFocus(
          excluding: _pickerImporting,
          child: IgnorePointer(
            ignoring: _pickerImporting,
            child: _buildEditorColumn(twoPane: twoPane),
          ),
        );
        // Two panes side by side are two traversal groups: Tab finishes the
        // editor (left) before the picker (right), and Shift+Tab reverses,
        // instead of reading-order sorting both panes' controls into shared
        // rows by height. Single-pane layouts keep their one flow.
        if (twoPane) editor = FocusTraversalGroup(child: editor);
        if (!twoPane) {
          if (_previewPane != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _clearPreview();
            });
          }
          // A wide-screen insertion has no banner here; end it rather than
          // let the narrow Add dance sheet insert at a target it never names.
          if (_insertion != null && !_insertionSheetOpen) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && !_insertionSheetOpen) _endInsertionAnnounced();
            });
          }
          return editor;
        }
        final left = _previewPane == _PreviewPane.editor
            ? Stack(
                children: [
                  // Offstage children can still take focus; keep Tab out of
                  // the editor while the preview covers it.
                  ExcludeFocus(child: Offstage(child: editor)),
                  Positioned.fill(child: _buildPreviewPane()),
                ],
              )
            : editor;
        final data = _data;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: left),
            const VerticalDivider(width: 1, thickness: 1),
            if (data != null)
              Expanded(
                child: FocusTraversalGroup(
                  child: ExcludeFocus(
                    excluding: _saving || _pickerImporting,
                    child: IgnorePointer(
                      ignoring: _saving || _pickerImporting,
                      child: Stack(
                        children: [
                          Offstage(
                            offstage: _previewPane == _PreviewPane.picker,
                            child: Column(
                              children: [
                                _buildInsertionBanner(l10n),
                                Expanded(
                                  child: CollectionPicker(
                                    key: const ValueKey('inline-picker'),
                                    data: data,
                                    dialect: _dialect,
                                    suggestionDialectForColumn:
                                        _dialectForSuggestedColumn,
                                    enrichment: _enrichment,
                                    addedDanceCounts: _pickerCounts.value,
                                    programContext: _pickerProgramContext(
                                      _addPosition(),
                                    ),
                                    eventRules: _pickerEventRules(),
                                    confirmAdd: _confirmRepeatedAdd,
                                    onAddDance: _addDanceSlot,
                                    onDanceImported: _rememberImportedDance,
                                    onImportingChanged:
                                        _setPickerImportActivity,
                                    callersBoxOnline: widget.callersBoxOnline,
                                    contraDbOnline: widget.contraDbOnline,
                                    danceOverrides: _createdDances,
                                    choreographerNamesOverride: {
                                      for (final entry
                                          in _createdChoreographers.entries)
                                        entry.key: entry.value.name,
                                    },
                                    enableOnlineSearch: true,
                                    onPreviewDanceStarted: (id) =>
                                        _showSavedPreview(
                                          id,
                                          _PreviewPane.editor,
                                          persistent: false,
                                        ),
                                    onPreviewDanceEnded: _endSavedPreview,
                                    onViewDanceDetails: (id) =>
                                        _showSavedPreview(
                                          id,
                                          _PreviewPane.editor,
                                          persistent: true,
                                        ),
                                    onPreviewOnlineStarted: (result) =>
                                        _showOnlinePreview(
                                          result,
                                          _PreviewPane.editor,
                                          persistent: false,
                                        ),
                                    onPreviewOnlineEnded: _endOnlinePreview,
                                    onViewOnlineDetails: (result) =>
                                        _showOnlinePreview(
                                          result,
                                          _PreviewPane.editor,
                                          persistent: true,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_previewPane == _PreviewPane.picker)
                            Positioned.fill(child: _buildPreviewPane()),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildMatrixTab() {
    final l10n = AppLocalizations.of(context);
    if (!_loaded) {
      return Center(
        child: CircularProgressIndicator(semanticsLabel: l10n.programsLoading),
      );
    }
    if (_loadError != null) {
      final message = switch (_loadError) {
        _ProgramLoadError.missing => l10n.programsNoLongerExists,
        _ProgramLoadError.undoRecoveryFailed => l10n.programsUndoRecoveryFailed,
        _ => l10n.programsLoadError,
      };
      // Only a failed read can be retried: a program that is gone, or an undo
      // that could not be recovered, would fail the same way again.
      return LoadErrorView(
        icon: LoadErrorView.errorGlyph(context),
        message: message,
        onRetry: _loadError is _ProgramLoadError ? null : _retryLoad,
        onBack: _loadError is _ProgramLoadError
            ? () => Navigator.of(context).maybePop()
            : null,
      );
    }

    final data = _data;
    if (data == null) return const SizedBox.shrink();

    // Rows = dance slots in program order (flat). Free-text-only slots are
    // omitted. A dance in Recently deleted keeps its figures, marked as
    // deleted in its title (GIG-11); a slot whose dance resolves to nothing
    // renders a tombstone row so the gap is still visible in the matrix.
    // Per-row sections are derived from the full ordered slot list (including the break and any
    // free-text slots) so the ordinal badge reflects every break position.
    final now = DateTime.now();
    final sectionsForSlots = Program.sectionsForSlots(_slots);
    // A primary and its alternates are one choice for a single position, so
    // the matrix must not treat them as consecutive dances. Groups come from
    // the full slot list (a free-text primary can own a dance alternate).
    final alternateGroupsForSlots = Program.alternateGroupsForSlots(_slots);
    final rows = <Dance>[];
    final rowSections = <int?>[];
    final rowAlternateGroups = <int>[];
    final altDanceIds = <String>{};
    final altRowIndices = <int>{};
    var omittedFreeText = 0;
    for (var i = 0; i < _slots.length; i++) {
      final slot = _slots[i];
      final danceId = slot.danceId;
      if (danceId == null) {
        omittedFreeText++;
        continue;
      }
      final resolved = _danceById(danceId);
      final dance = resolved == null
          ? Dance(
              id: danceId,
              title: l10n.programsDeletedDanceFallback,
              createdAt: now,
              updatedAt: now,
            )
          : resolved.isDeleted
          ? resolved.copyWith(title: _slotTitleForDance(danceId))
          : resolved;
      rows.add(dance);
      rowSections.add(sectionsForSlots[i]);
      rowAlternateGroups.add(alternateGroupsForSlots[i]);
      if (slot.isAlt) {
        altDanceIds.add(danceId);
        altRowIndices.add(rows.length - 1);
      }
    }

    final matrix = buildProgramMatrix(
      rows,
      taxonomy: data.taxonomy,
      sections: rowSections,
      alternateGroups: rowAlternateGroups,
      collisionMode: _matrixExactBeatCollision
          ? MatrixCollisionMode.exactBeats
          : MatrixCollisionMode.phrase,
      config: _matrixColumnConfig,
      userFigures: UserFiguresScope.shownCatalogOf(context),
    );
    final dialects = _matrixDialects(matrix);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xs,
            AppSpacing.xs,
            AppSpacing.xs,
            0,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              // Toggles show their state in the glyph and to assistive
              // technology (`isSelected`), not only in the tooltip (UX7-3d).
              IconButton(
                key: const ValueKey('program-matrix-toggle-alternates'),
                isSelected: _showMatrixAlternates,
                icon: const Icon(Icons.straight),
                selectedIcon: const Icon(Icons.alt_route),
                tooltip: _showMatrixAlternates
                    ? l10n.programsMatrixHideAlternatesSemantic
                    : l10n.programsMatrixShowAlternatesSemantic,
                onPressed: () {
                  setState(
                    () => _showMatrixAlternates = !_showMatrixAlternates,
                  );
                },
              ),
              IconButton(
                key: const ValueKey('program-matrix-toggle-phrases'),
                isSelected: _showMatrixPhrases,
                icon: const Icon(Icons.category_outlined),
                selectedIcon: const Icon(Icons.text_fields),
                tooltip: _showMatrixPhrases
                    ? l10n.programsMatrixHidePhrasesSemantic
                    : l10n.programsMatrixShowPhrasesSemantic,
                onPressed: () {
                  setState(() => _showMatrixPhrases = !_showMatrixPhrases);
                },
              ),
              IconButton(
                key: const ValueKey('program-matrix-reset-hidden-columns'),
                icon: const Icon(Icons.visibility),
                tooltip: l10n.programsMatrixShowAllColumnsSemantic,
                onPressed:
                    matrix.columns.any(
                      (c) => _hiddenMatrixColumns.contains(c.moveId),
                    )
                    ? () => setState(_hiddenMatrixColumns.clear)
                    : null,
              ),
              IconButton(
                key: const ValueKey('program-matrix-export-pdf'),
                icon: const Icon(Icons.picture_as_pdf_outlined),
                tooltip: l10n.exportMatrixPdfTooltip,
                onPressed: matrix.isEmpty
                    ? null
                    : () => _exportMatrixPdf(
                        matrix,
                        data.taxonomy,
                        omittedFreeText,
                      ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ProgramMatrixTable(
            key: const ValueKey('program-matrix-table'),
            matrix: matrix,
            taxonomy: data.taxonomy,
            dialect: _dialect,
            config: _matrixColumnConfig,
            omittedFreeTextCount: omittedFreeText,
            altDanceIds: altDanceIds,
            altRowIndices: altRowIndices,
            showAlternates: _showMatrixAlternates,
            showPhrases: _showMatrixPhrases,
            hiddenColumns: _hiddenMatrixColumns,
            onHideColumn: (id) => setState(() => _hiddenMatrixColumns.add(id)),
            dialectForColumn: (column) =>
                dialects.columns[column.moveId] ?? _dialect,
            formationLabelBuilder: (row) => formationDisplayLabel(
              l10n,
              row.formation,
              FigureRenderer(shippedTaxonomies.anyForm),
              dialects.rows[row.danceId] ?? _dialect,
              canonicalizeDiscouragedTerms: CanonicalDiscouragedTermsScope.of(
                context,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _exportMatrixPdf(
    ProgramMatrix matrix,
    Taxonomy taxonomy,
    int omittedFreeTextCount,
  ) async {
    // Resolve every context- and state-dependent value up front: the layouter's
    // `onLayout` callback can run after further internal awaits (font loading)
    // or more than once, so a BuildContext read inside it can observe a
    // different value than at tap time, or a disposed element. Mirrors
    // DanceExportActions.exportPdf and
    // program_export_menu.dart._exportPdf (issue #1434).
    final messenger = ScaffoldMessenger.of(context);
    final localizations = MaterialLocalizations.of(context);
    final l10n = AppLocalizations.of(context);
    final dateSetting = DateFormatScope.of(context);
    final canonicalizeDiscouragedTerms = CanonicalDiscouragedTermsScope.of(
      context,
    );
    final dialect = _dialect;
    final (columns: dialectForColumnId, rows: dialectForRow) = _matrixDialects(
      matrix,
    );
    final config = _matrixColumnConfig;
    final eventDate = _eventDate;
    // The dance's start and end beside the date, as the set list prints them
    // (#2350); the lesson and Arrive by stay off this one-line header.
    final times = danceTimesText(
      startMinute: _times.start,
      endMinute: _times.end,
      formatTime: (m) =>
          formatTimeOfDay(m, l10n, use24Hour: use24HourClockOf(context)),
      labels: programExportLabels(l10n),
    );
    final title = _titleController.text.trim();
    // Prefer a linked venue's sanitized display label over free text. The
    // linked-record precedence matches the set-list export and screen.
    final venue = resolveSanitizedVenueLabelParts(
      _venueId,
      _venueController.text,
      _exportVenuesById,
    );
    final layoutPdf = widget.pdfLayouter ?? Printing.layoutPdf;
    await guardExport(
      messenger,
      l10n.exportSetListError,
      () => layoutPdf(
        name: programPdfJobName(
          title,
          fallback: l10n.exportMatrixPdfFilename,
          suffix: l10n.exportMatrixPdfFilename,
          eventDate: eventDate,
        ),
        onLayout: (format) => buildProgramMatrixPdf(
          matrix,
          taxonomy: taxonomy,
          dialect: dialect,
          programTitle: title,
          eventDate: eventDate,
          times: times,
          venue: venue,
          omittedFreeTextCount: omittedFreeTextCount,
          formatDate: (d) =>
              formatEventDate(d, dateSetting, localizations, l10n),
          labels: programMatrixExportLabels(l10n),
          dialectForColumn: (column) =>
              dialectForColumnId[column.moveId] ?? dialect,
          formatFormation: (row) => formationDisplayLabel(
            l10n,
            row.formation,
            FigureRenderer(shippedTaxonomies.anyForm),
            dialectForRow[row.danceId] ?? dialect,
            canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
          ),
          config: config,
          pageFormat: format,
        ),
      ),
      source: 'program_editor_screen._exportMatrixPdf',
    );
  }

  /// The loaded venue records needed to resolve this program's linked venue on
  /// export. A program links at most one venue, so only [_linkedVenue] (kept in
  /// sync with the current selection) need be threaded through — no full
  /// `venues.listAll()` load is required.
  Map<String, Venue> get _exportVenuesById => {
    ?_linkedVenue?.id: ?_linkedVenue,
  };

  Widget _buildEditorColumn({required bool twoPane}) {
    final l10n = AppLocalizations.of(context);
    final draft = _draftProgram;
    final warnings = draft?.validate() ?? const <ValidationIssue>[];
    final rulesOn = EventRulesEnabledScope.of(context);
    _updateEventRules(enabled: rulesOn);
    final ruleCheck = rulesOn
        ? (_eventRules?.check ?? EventRuleCheck.empty)
        : EventRuleCheck.empty;

    return Form(
      key: _formKey,
      child: ListView(
        key: _editorList,
        keyboardDismissBehavior: textEntryKeyboardDismiss(),
        // Nothing floats over the slots, so the bottom inset is an ordinary
        // section gap.
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        children: [
          _buildMetadataSection(),
          const SizedBox(height: 24),
          if (warnings.isNotEmpty) ...[
            _ProgramWarningsCard(warnings: warnings),
            const SizedBox(height: 12),
          ],
          if (ruleCheck.broken.isNotEmpty ||
              ruleCheck.needingAttention.isNotEmpty) ...[
            EventRulesStrip(check: ruleCheck, slotTitle: _slotTitleById),
            const SizedBox(height: 12),
          ],
          // Wraps rather than overflows: a count naming notes ("12 danses ·
          // 2 notes") no longer fits beside the heading at large text.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            children: [
              Text(
                l10n.programsSlotsLabel,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                programCountLabel(l10n, _slots),
                key: const ValueKey('program-slots-dance-count'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            l10n.programsSlotsHelper,
            key: const ValueKey('program-slots-helper'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!twoPane)
                OutlinedButton.icon(
                  key: const ValueKey('add-dance-slot'),
                  onPressed: _openPickerSheet,
                  icon: const Icon(Icons.library_music_outlined),
                  label: Text(l10n.programsAddDanceButton),
                ),
              OutlinedButton.icon(
                key: const ValueKey('add-free-text-slot'),
                onPressed: _addFreeTextSlot,
                icon: const Icon(Icons.notes_outlined),
                label: Text(l10n.programsAddNoteBreakButton),
              ),
              OutlinedButton.icon(
                key: const ValueKey('insert-break-slot'),
                onPressed: _insertBreakSlot,
                icon: const Icon(Icons.free_breakfast_outlined),
                label: Text(l10n.programsInsertBreakButton),
              ),
              if (rulesOn)
                OutlinedButton.icon(
                  key: const ValueKey('program-rules'),
                  onPressed: _openRulesPicker,
                  icon: const Icon(Icons.rule),
                  label: Text(
                    l10n.programsRulesButton(
                      _eventRules?.countedRules(_eventRuleIds) ??
                          _eventRuleIds.length,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ProgramSlotListEditor(
            slots: _slots,
            danceTitles: _slotTitleForDance,
            isDeletedDance: (id) => _danceById(id)?.isDeleted ?? false,
            canRestoreDance: (id) => switch (_danceById(id)) {
              final dance? => canRestoreSlotDance(dance),
              null => false,
            },
            onRestoreDeletedDance: _restoreDeletedSlotDance,
            formationFor: _formationForDance,
            mixerFor: _mixerForDance,
            // A dance in Recently deleted names no form and makes no mix, as
            // on the program's page and in Perform.
            formFor: (id) => switch (_danceById(id)) {
              final dance? when !dance.isDeleted => dance.form,
              _ => null,
            },
            dialect: _dialect,
            dialectFor: _dialectForSlotDance,
            canonicalizeDiscouragedTerms: CanonicalDiscouragedTermsScope.of(
              context,
            ),
            onReorder: _reorderSlots,
            onSlotChanged: _updateSlot,
            onPromoteAlternate: _promoteAlternate,
            onRemove: _removeSlot,
            onCreateDance: _createDanceFromSlot,
            reservedPerformedAt: _pendingBulkUndoTimestamp,
            onPickReplacementDance: _data == null
                ? null
                : _pickReplacementDance,
            onFillPlaceholder: _data == null ? null : _fillPlaceholder,
            onAddDanceAt: _data == null
                ? null
                : (index, {required after}) =>
                      _startInsertion(index, after: after, twoPane: twoPane),
            insertionTargetSlotIds: _insertionTargetSlotIds,
            ruleMarkers: rulesOn
                ? eventRuleSlotMarkers(l10n, ruleCheck)
                : const {},
            markRepeatedDances:
                RepeatedDanceScope.of(context) == RepeatedDanceHandling.mark,
            onPreviewDanceStarted: twoPane
                ? (id) => _showSavedPreview(
                    id,
                    _PreviewPane.picker,
                    persistent: false,
                  )
                : _openSavedPreviewSheet,
            onPreviewDanceEnded: twoPane ? _endSavedPreview : null,
            onViewDanceDetails: twoPane
                ? (id) => _showSavedPreview(
                    id,
                    _PreviewPane.picker,
                    persistent: true,
                  )
                : _openSavedPreviewSheet,
          ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  /// Where the next dance added lands, for Suggested (#2344): the place a
  /// pending insertion lands ([Program.insertSlotAtGroupBoundary], the rule
  /// [_addDanceSlot] adds with), or the end of the program.
  SuggestionPosition _addPosition() {
    final insertion = _insertion;
    final index = _insertionIndex;
    if (insertion == null || index == null) {
      return SuggestionPosition.atEnd(List.unmodifiable(_slots));
    }
    return SuggestionPosition.inserting(_slots, index, after: insertion.after);
  }

  /// The program's applied event rules, for the builder's pickers to mark the
  /// dances under **Suggested** that would break one where the dance will go
  /// (#2345), or null when the program applies none. The pickers check only
  /// while Event rules is on ([CollectionPicker.eventRules]), through the
  /// rule checker, which shares its search context; they check again when
  /// the rule ids change, or what the rules read
  /// ([ProgramEventRulesController.readsRevision]).
  PickerEventRules? _pickerEventRules() {
    final controller = _eventRules;
    final ruleIds = _eventRuleIds;
    if (controller == null || ruleIds.isEmpty) return null;
    return PickerEventRules(
      check: (position, candidateIds) =>
          controller.checkCandidates(position, candidateIds, ruleIds: ruleIds),
      revision: Object.hash(Object.hashAll(ruleIds), controller.readsRevision),
    );
  }

  /// The program, as the builder's pickers need it (history-filters Q3,
  /// #2343, #2344): its id, its venue as calling history keys it, and
  /// [position], where the chosen dance will go, which Suggested ranks for:
  /// the end, the place a pending add before or after a slot lands
  /// ([_addPosition]), or the slot **Replace…** fills.
  PickerProgramContext _pickerProgramContext(SuggestionPosition? position) {
    final typed = _venueController.text.trim();
    final venueId = _venueId;
    return PickerProgramContext(
      programId: _existing?.id ?? widget.programId,
      venueId: venueId,
      venue: typed.isEmpty ? null : typed,
      // As the venue hint names it; with no name to show, the picker falls
      // back to the hint's own words.
      venueLabel: venueId != null
          ? (_linkedVenue?.displayName ?? (typed.isEmpty ? null : typed))
          : (typed.isEmpty ? null : typed),
      position: position,
    );
  }

  /// The narrow-screen dance picker sheet. With [insertion] (#2339) it is
  /// titled with the target and closes on the first dance chosen, which lands
  /// there; closing it without a pick ends the insertion. Without one it stays
  /// open so callers can add several dances, each at the end.
  Future<void> _openPickerSheet({_SlotInsertion? insertion}) async {
    final data = _data;
    if (data == null) {
      if (insertion != null) setState(() => _insertion = null);
      return;
    }
    final l10n = AppLocalizations.of(context);
    // The sheet is modal, so the target cannot change while it is open.
    final targetTitle = insertion == null ? null : _insertionTargetTitle(l10n);
    final sheetTitle = switch (insertion) {
      _ when targetTitle == null => l10n.programsAddADanceSheetTitle,
      _SlotInsertion(after: true) => l10n.programsAddAfterSheetTitle(
        targetTitle,
      ),
      _ => l10n.programsAddBeforeSheetTitle(targetTitle),
    };
    // Drop focus from the Title field first. The sheet route remembers the
    // focused node and hands focus back on close, which reopens the keyboard
    // over the Slots list and the "Added" snackbar; with nothing focused there
    // is nothing to restore.
    FocusManager.instance.primaryFocus?.unfocus();
    final importing = ValueNotifier(false);
    final importOwners = <Object>{};
    var importingDisposed = false;
    void onImportingChanged(Object owner, bool active) {
      if (active) {
        importOwners.add(owner);
      } else {
        importOwners.remove(owner);
      }
      _setPickerImportActivity(owner, active);
      if (!importingDisposed && importing.value != importOwners.isNotEmpty) {
        importing.value = importOwners.isNotEmpty;
      }
    }

    if (insertion != null) _insertionSheetOpen = true;
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        isDismissible: false,
        enableDrag: false,
        builder: (sheetContext) {
          return ValueListenableBuilder<bool>(
            valueListenable: importing,
            builder: (context, isImporting, _) => PopScope(
              canPop: !isImporting,
              child: DraggableScrollableSheet(
                expand: false,
                initialChildSize: 0.85,
                maxChildSize: 0.95,
                builder: (context, scrollController) {
                  return Column(
                    children: [
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              sheetTitle,
                              key: const ValueKey('picker-sheet-title'),
                              style: Theme.of(context).textTheme.titleMedium,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            key: const ValueKey('picker-sheet-close'),
                            tooltip: l10n.commonClose,
                            icon: const Icon(Icons.close),
                            onPressed: isImporting
                                ? null
                                : () => Navigator.of(sheetContext).pop(),
                          ),
                        ],
                      ),
                      Expanded(
                        // The rule checker too: a modal route does not
                        // rebuild with the builder, and its rules or what
                        // they read can change while it is open (#2345).
                        child: ListenableBuilder(
                          listenable: Listenable.merge([
                            _pickerCounts,
                            ?_eventRules,
                          ]),
                          builder: (context, _) => CollectionPicker(
                            key: const ValueKey('sheet-picker'),
                            data: data,
                            dialect: _dialect,
                            suggestionDialectForColumn:
                                _dialectForSuggestedColumn,
                            enrichment: _enrichment,
                            scrollController: scrollController,
                            addedDanceCounts: _pickerCounts.value,
                            // The sheet is modal: [insertion] is the pending
                            // one, or null for adds at the end.
                            programContext: _pickerProgramContext(
                              _addPosition(),
                            ),
                            eventRules: _pickerEventRules(),
                            // Keep the sheet open so callers can add several
                            // dances, unless this sheet is for one insertion.
                            confirmAdd: _confirmRepeatedAdd,
                            onAddDance: insertion == null
                                ? _addDanceSlot
                                : (danceId) {
                                    _addDanceSlot(danceId);
                                    if (sheetContext.mounted) {
                                      Navigator.of(sheetContext).pop();
                                    }
                                  },
                            onDanceImported: _rememberImportedDance,
                            onImportingChanged: onImportingChanged,
                            callersBoxOnline: widget.callersBoxOnline,
                            contraDbOnline: widget.contraDbOnline,
                            danceOverrides: _createdDances,
                            choreographerNamesOverride: {
                              for (final entry
                                  in _createdChoreographers.entries)
                                entry.key: entry.value.name,
                            },
                            enableOnlineSearch: true,
                            onPreviewDanceStarted: (id) =>
                                _openSavedPreviewSheet(id),
                            onViewDanceDetails: (id) =>
                                _openSavedPreviewSheet(id),
                            onPreviewOnlineStarted: (result) =>
                                _openOnlinePreviewSheet(result),
                            onViewOnlineDetails: (result) =>
                                _openOnlinePreviewSheet(result),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          );
        },
        sheetAnimationStyle: AppMotion.styleFor(context),
      );
    } finally {
      importingDisposed = true;
      importing.dispose();
      if (insertion != null) {
        _insertionSheetOpen = false;
        // Closed without choosing a dance: the next add goes to the end.
        if (mounted && identical(_insertion, insertion)) {
          setState(() => _insertion = null);
        }
      }
    }
  }

  /// Opens a picker sheet that resolves to the id of the dance the user
  /// tapped, or `null` if they closed it without picking one (issue #964).
  /// Passed to [ProgramSlotListEditor.onPickReplacementDance], which the slot
  /// edit dialog calls from its own [AlertDialog] — there is no nested
  /// [Navigator] anywhere under `app/lib` (verified: `grep -rln "Navigator("
  /// app/lib` returns no hits), so this sheet lands on the same root stack,
  /// on top of the open dialog, exactly like [PerformAdjustSheet] already
  /// nests its own insert-a-dance sheet inside its enclosing sheet.
  ///
  /// Unlike [_openPickerSheet] this pops on the **first** tap: replacing a
  /// slot's dance is a single choice, not an open-ended add session.
  ///
  /// Its picker ranks Suggested for [slot]'s place, with [slot] itself left
  /// out ([SuggestionPosition.replacing], #2344), so its saved dance is not a
  /// neighbour. [slot]'s `danceId` is the dance the edit dialog shows (an
  /// earlier pick in the dialog, else the saved dance); the picker leaves it
  /// out of the list ([CollectionPicker.excludedDanceIds]). Online rows are
  /// not filtered (their local id is unknown until import); one that
  /// resolves to that dance hands it back, which leaves the dialog as it
  /// was. A slot no longer in the program (it cannot leave while the modal
  /// dialog is open) gets no position, so no Suggested.
  ///
  /// With [fill] (#2338) it is **Fill**'s sheet: titled with the placeholder's
  /// label, and opening with the placeholder's saved search in its panels or,
  /// when that cannot be used whole, unfiltered under a notice saying why.
  Future<String?> _pickReplacementDance(ProgramSlot slot) async {
    if (_dancePickerBusy) return null;
    _dancePickerBusy = true;
    try {
      return await _showDancePickerSheet(slot);
    } finally {
      _dancePickerBusy = false;
    }
  }

  /// The sheet behind [_pickReplacementDance] and [_fillPlaceholder]; callers
  /// hold [_dancePickerBusy] around it.
  Future<String?> _showDancePickerSheet(
    ProgramSlot slot, {
    PlaceholderFillStart? fill,
  }) async {
    // The sheet route would hand focus back to a focused field on close.
    FocusManager.instance.primaryFocus?.unfocus();
    final data = _data;
    if (data == null) return null;
    final l10n = AppLocalizations.of(context);
    final slotIndex = _slots.indexWhere((s) => s.id == slot.id);
    final programContext = _pickerProgramContext(
      slotIndex < 0
          ? null
          : SuggestionPosition.replacing(List.unmodifiable(_slots), slotIndex),
    );
    final importing = ValueNotifier(false);
    final importOwners = <Object>{};
    var importingDisposed = false;
    String? selectedDanceId;
    BuildContext? activeSheetContext;
    void onImportingChanged(Object owner, bool active) {
      if (active) {
        importOwners.add(owner);
      } else {
        importOwners.remove(owner);
      }
      _setPickerImportActivity(owner, active);
      if (!importingDisposed && importing.value != importOwners.isNotEmpty) {
        importing.value = importOwners.isNotEmpty;
      }
    }

    try {
      final result = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        isDismissible: false,
        enableDrag: false,
        builder: (sheetContext) {
          activeSheetContext = sheetContext;
          return ValueListenableBuilder<bool>(
            valueListenable: importing,
            builder: (context, isImporting, _) => PopScope(
              canPop: !isImporting,
              child: DraggableScrollableSheet(
                expand: false,
                initialChildSize: 0.85,
                maxChildSize: 0.95,
                builder: (context, scrollController) {
                  return Column(
                    children: [
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              fill == null
                                  ? l10n.programsReplaceDanceSheetTitle
                                  : l10n.programsFillSheetTitle(
                                      slot.text ?? '',
                                    ),
                              key: const ValueKey('replace-picker-sheet-title'),
                              style: Theme.of(context).textTheme.titleMedium,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            key: const ValueKey('replace-picker-sheet-close'),
                            tooltip: l10n.commonClose,
                            icon: const Icon(Icons.close),
                            onPressed: isImporting
                                ? null
                                : () => Navigator.of(sheetContext).pop(),
                          ),
                        ],
                      ),
                      Expanded(
                        // The rule checker too, as in the add sheet.
                        child: ListenableBuilder(
                          listenable: Listenable.merge([
                            _pickerCounts,
                            ?_eventRules,
                          ]),
                          builder: (context, _) => CollectionPicker(
                            key: const ValueKey('replace-picker'),
                            data: data,
                            dialect: _dialect,
                            suggestionDialectForColumn:
                                _dialectForSuggestedColumn,
                            enrichment: _enrichment,
                            scrollController: scrollController,
                            addedDanceCounts: _pickerCounts.value,
                            programContext: programContext,
                            eventRules: _pickerEventRules(),
                            excludedDanceIds: {?slot.danceId},
                            rowAction: PickerRowAction.replace,
                            // Held by the sheet, so the picker applies it once
                            // however often it rebuilds.
                            panelState: fill?.request,
                            header: fill?.notice,
                            enableOnlineSearch: true,
                            onDanceImported: _rememberImportedDance,
                            onImportingChanged: onImportingChanged,
                            callersBoxOnline: widget.callersBoxOnline,
                            contraDbOnline: widget.contraDbOnline,
                            danceOverrides: _createdDances,
                            choreographerNamesOverride: {
                              for (final entry
                                  in _createdChoreographers.entries)
                                entry.key: entry.value.name,
                            },
                            confirmAdd: (danceId) =>
                                _confirmRepeatedAdd(danceId, replacing: slot),
                            onAddDance: (danceId) {
                              selectedDanceId = danceId;
                              final sheetContext = activeSheetContext;
                              if (sheetContext?.mounted ?? false) {
                                Navigator.of(sheetContext!).pop(danceId);
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          );
        },
        sheetAnimationStyle: AppMotion.styleFor(context),
      );
      return result ?? selectedDanceId;
    } finally {
      importingDisposed = true;
      importing.dispose();
    }
  }

  /// **Fill** on the unfilled placeholder at [index] (#2338): opens the
  /// one-pick picker sheet with the placeholder's saved search loaded
  /// ([preparePlaceholderFill]), and turns the slot into an ordinary dance
  /// slot with the dance chosen: its label (the slot's text) and its saved
  /// search go, as a note's text goes when Replace… gives it a dance, and the
  /// rest of the slot stays.
  Future<void> _fillPlaceholder(int index) async {
    final data = _data;
    if (data == null || index < 0 || index >= _slots.length) return;
    final slot = _slots[index];
    if (!slot.isPlaceholder) return;
    // One picker at a time: the saved search is read before the sheet opens,
    // so a quick second tap would otherwise open a second sheet.
    if (_dancePickerBusy) return;
    _dancePickerBusy = true;
    final String? danceId;
    try {
      final fill = await preparePlaceholderFill(
        context,
        slot: slot,
        data: data,
        dialect: _dialect,
        enrichment: _enrichment,
        programId: _existing?.id ?? widget.programId,
      );
      if (fill == null || !mounted) return;
      danceId = await _showDancePickerSheet(slot, fill: fill);
    } finally {
      _dancePickerBusy = false;
    }
    if (danceId == null || !mounted) return;
    // Find the slot again rather than trust [index], and fill it only while it
    // is still an unfilled placeholder: if it was removed, or became a dance
    // meanwhile (an edit, or a sync merge), the pick is dropped.
    final at = _slots.indexWhere((s) => s.id == slot.id);
    if (at < 0) return;
    final filled = filledPlaceholderSlot(_slots[at], danceId);
    if (filled == null) return;
    _updateSlot(at, filled);
    final l10n = AppLocalizations.of(context);
    SemanticsService.sendAnnouncement(
      View.of(context),
      l10n.programsReplacedDanceAnnounce(
        _danceById(danceId)?.title ?? l10n.programsDeletedDanceFallback,
      ),
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  /// Builds the venue editor for the active venue entity mode.
  ///
  /// SIMPLE (default): the free-text venue field, unchanged. If the program is
  /// also linked to a saved venue (`venueId`), a read-only hint shows the
  /// linked venue name so the link isn't silently hidden — the free text above
  /// is what this mode edits and persists (the link rides through untouched).
  ///
  /// ENRICHED: a [VenuePicker] that selects/creates a saved venue. If the
  /// program has legacy free-text but no link yet, that text is shown with an
  /// invitation to link a venue below; the typed text is preserved.
  Widget _buildVenueField(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final enriched = VenueEntityModeScope.of(context);
    if (!enriched) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            key: const ValueKey('program-venue'),
            controller: _venueController,
            textInputAction: TextInputAction.next,
            onChanged: (_) => _markDirty(),
            decoration: InputDecoration(
              labelText: l10n.programsVenueLabel,
              hintText: l10n.programsVenueHint,
              border: const OutlineInputBorder(),
            ),
          ),
          if (_venueId != null)
            Padding(
              key: const ValueKey('program-venue-linked-hint'),
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Row(
                children: [
                  Icon(Icons.link, size: 16, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.programsVenueLinkedHint(
                        _linkedVenue?.displayName ??
                            l10n.programsVenueLinkedHintFallbackName,
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    }
    final legacyText = _venueController.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (legacyText.isNotEmpty && _venueId == null)
          Padding(
            key: const ValueKey('program-venue-legacy-text'),
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 16,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.programsVenueLegacyTextHint(legacyText),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        Text(l10n.programsVenueLabel, style: theme.textTheme.labelLarge),
        const SizedBox(height: 4),
        VenuePicker(
          key: const ValueKey('program-venue-picker'),
          selectedVenueId: _venueId,
          programId: _existing?.id ?? widget.programId,
          onChanged: _onVenueLinkChanged,
        ),
      ],
    );
  }

  Widget _buildMetadataSection() {
    final l10n = AppLocalizations.of(context);
    final hasPersistedProgram = _existing != null;
    final dateLabel = _eventDate == null
        ? l10n.programsNoDateSet
        : formatEventDate(
            _eventDate!,
            DateFormatScope.of(context),
            MaterialLocalizations.of(context),
            l10n,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          key: const ValueKey('program-title'),
          controller: _titleController,
          // Re-checks itself as Pay does, so a cleared title says why the
          // program is not saving before Save is pressed (#3120 F32).
          autovalidateMode: AutovalidateMode.onUserInteraction,
          autofocus: widget.isNew && !hasPersistedProgram,
          textInputAction: TextInputAction.next,
          onChanged: (_) => _markDirty(),
          decoration: InputDecoration(
            labelText: l10n.programsTitleLabel,
            hintText: l10n.programsTitleHint,
            border: const OutlineInputBorder(),
          ),
          validator: (value) => (value == null || value.trim().isEmpty)
              ? l10n.programsTitleRequired
              : null,
        ),
        const SizedBox(height: 16),
        InputDecorator(
          decoration: InputDecoration(
            labelText: l10n.programsEventDateLabel,
            border: const OutlineInputBorder(),
          ),
          // The date and its buttons share a line when they fit, and the
          // buttons drop below the date when they don't (#3152 F-17): a Row
          // with the date Expanded left it a few letters a line beside a
          // button that cannot shrink, at large text or in a long locale.
          // With one line, spaceBetween puts the buttons at the end, as the
          // Row did; alone on their own line, it puts them at the start.
          child: Wrap(
            key: const ValueKey('event-date-layout'),
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(dateLabel),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Flexible, so a label wider than the field wraps inside
                  // the button rather than running past the field's edge.
                  Flexible(
                    child: TextButton.icon(
                      key: const ValueKey('pick-event-date'),
                      onPressed: _pickEventDate,
                      icon: const Icon(Icons.calendar_today_outlined, size: 18),
                      label: Text(
                        _eventDate == null
                            ? l10n.programsSetDate
                            : l10n.programsChangeDate,
                      ),
                    ),
                  ),
                  if (_eventDate != null)
                    IconButton(
                      key: const ValueKey('clear-event-date'),
                      tooltip: l10n.programsClearEventDate,
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        setState(() {
                          _eventDate = null;
                        });
                        _markDirty();
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _buildMoreDetails(l10n),
      ],
    );
  }

  /// The four optional times (#2350): start and end, the beginner lesson and
  /// when the caller needs to arrive. They sit in More details with the other
  /// event details, after the dancer level, so the builder's top stays short
  /// on a phone. Two to a row where there is room. When
  /// the linked venue records its usual time, that free text is shown beneath
  /// as a hint; it is never parsed into the fields, and nothing here writes to
  /// the venue.
  Widget _buildTimesSection(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final venueTime = _venueId == null ? null : _linkedVenue?.time?.trim();
    final fields = [
      for (final field in ProgramTimeField.values) _buildTimeField(l10n, field),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            // Two to a row only where each still fits its label, value and
            // buttons at the current text size.
            final twoUp = MediaQuery.textScalerOf(context).scale(520);
            if (constraints.maxWidth < twoUp) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < fields.length; i++) ...[
                    if (i > 0) const SizedBox(height: AppSpacing.sm),
                    fields[i],
                  ],
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < fields.length; i += 2) ...[
                  if (i > 0) const SizedBox(height: AppSpacing.sm),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: fields[i]),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(child: fields[i + 1]),
                    ],
                  ),
                ],
              ],
            );
          },
        ),
        if (venueTime != null && venueTime.isNotEmpty)
          Padding(
            key: const ValueKey('program-venue-time-hint'),
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 16,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.programsVenueUsualTimeHint(venueTime),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildTimeField(AppLocalizations l10n, ProgramTimeField field) {
    final label = programTimeFieldLabel(l10n, field);
    final minute = _times[field];
    final next = field == ProgramTimeField.end && _times.endsNextDay;
    return InputDecorator(
      key: ValueKey('program-time-${field.name}'),
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        helperText: next ? l10n.programsTimeNextDay : null,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              minute == null
                  ? l10n.programsNoTimeSet
                  : formatTimeOfDay(
                      minute,
                      l10n,
                      use24Hour: use24HourClockOf(context),
                    ),
              key: ValueKey('program-time-${field.name}-value'),
            ),
          ),
          TextButton(
            key: ValueKey('pick-program-time-${field.name}'),
            onPressed: () => _pickTime(field),
            child: Text(
              minute == null ? l10n.programsSetTime : l10n.programsChangeTime,
              semanticsLabel: minute == null
                  ? l10n.programsSetTimeFor(label)
                  : l10n.programsChangeTimeFor(label),
            ),
          ),
          if (minute != null)
            IconButton(
              key: ValueKey('clear-program-time-${field.name}'),
              tooltip: l10n.programsClearTime(label),
              icon: const Icon(Icons.clear),
              onPressed: () {
                setState(() => _times = _times.withField(field, null));
                _markDirty();
              },
            ),
        ],
      ),
    );
  }

  Widget _buildMoreDetails(AppLocalizations l10n) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final sectionShape = RoundedRectangleBorder(
      borderRadius: AppShapes.borderRadiusMedium,
      side: BorderSide(color: colorScheme.outlineVariant),
    );
    return ExpansionTile(
      key: const ValueKey('program-more-details-tile'),
      controller: _moreDetailsController,
      leading: Icon(Icons.tune, color: colorScheme.primary),
      title: Text(
        l10n.danceEditorMoreDetailsTitle,
        style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
      initiallyExpanded: false,
      maintainState: true,
      // No filled background, like the dance editor's panels.
      shape: sectionShape,
      collapsedShape: sectionShape,
      tilePadding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      childrenPadding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeFocusWhenCollapsed(
          controller: _moreDetailsController,
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildVenueField(l10n),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                key: const ValueKey('program-band'),
                controller: _bandController,
                textInputAction: TextInputAction.next,
                onChanged: (_) => _markDirty(),
                decoration: InputDecoration(
                  labelText: l10n.programsBandLabel,
                  hintText: l10n.programsBandHint,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                key: const ValueKey('program-caller'),
                controller: _callerController,
                textInputAction: TextInputAction.next,
                onChanged: (_) => _markDirty(),
                decoration: InputDecoration(
                  labelText: l10n.programsCallerLabel,
                  hintText: l10n.programsCallerHint,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                key: const ValueKey('program-dancer-level'),
                controller: _levelController,
                textInputAction: TextInputAction.next,
                onChanged: (_) => _markDirty(),
                decoration: InputDecoration(
                  labelText: l10n.programsDancerLevelLabel,
                  hintText: l10n.programsDancerLevelHint,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _buildTimesSection(l10n),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                key: const ValueKey('program-notes'),
                controller: _notesController,
                minLines: 3,
                maxLines: 6,
                onChanged: (_) => _markDirty(),
                decoration: InputDecoration(
                  labelText: l10n.programsNotesLabel,
                  alignLabelWithHint: true,
                  border: const OutlineInputBorder(),
                ),
              ),
              // Hidden by Show pay (#2355), except once it holds an amount
              // that does not parse: that blocks saving, so the person must
              // be able to see and fix it, and it stays shown while they do.
              if (_showPay || _revealHiddenPay()) ...[
                const SizedBox(height: AppSpacing.md),
                _buildPayField(l10n),
              ],
              const SizedBox(height: AppSpacing.md),
              AppDropdownField<ProgramStatus>(
                key: const ValueKey('program-status'),
                value: _status,
                decoration: InputDecoration(
                  labelText: l10n.programsStatusFieldLabel,
                  // GIG-12: say what Performed writes, and that Mark all performed
                  // sets it while that setting is on.
                  helperText: MarkAllSetsStatusScope.of(context)
                      ? l10n.programsStatusHelperMarkAllSetsStatus
                      : l10n.programsStatusHelper,
                  helperMaxLines: 4,
                  border: const OutlineInputBorder(),
                ),
                // Each status shows its icon, in the menu and in the closed field.
                entries: [
                  for (final status in ProgramStatus.values)
                    AppDropdownEntry(
                      value: status,
                      label: programStatusPresentation(status, l10n).label,
                      leadingIcon: Icon(
                        programStatusPresentation(status, l10n).icon,
                      ),
                    ),
                ],
                onChanged: (value) {
                  setState(() {
                    _status = value;
                  });
                  _markDirty();
                },
              ),
              const SizedBox(height: AppSpacing.md),
              _buildDialectField(l10n),
              const SizedBox(height: AppSpacing.xs),
              SwitchListTile(
                key: const ValueKey('program-hide-alternates'),
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.programsHideAlternatesTitle),
                subtitle: Text(l10n.programsHideAlternatesSubtitle),
                value: _hideAlternates,
                onChanged: (value) {
                  setState(() {
                    _hideAlternates = value;
                  });
                  _markDirty();
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Whether [_buildPayField] shows while Show pay is off: from the first
  /// build that finds an unparseable amount, for the rest of this editor's
  /// life, so the field does not vanish as the amount is corrected.
  bool _hiddenPayRevealed = false;

  bool _revealHiddenPay() =>
      _hiddenPayRevealed = _hiddenPayRevealed || _parsedPay().isInvalid;

  /// Pay amount plus currency selector (issue #1418). The amount is a plain
  /// decimal in the selected currency; invalid text shows an error and blocks
  /// saving (see [_save]).
  Widget _buildPayField(AppLocalizations l10n) {
    final current = _effectivePayCurrency;
    final choices = payCurrencyChoices(current);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextFormField(
            key: const ValueKey('program-pay'),
            controller: _payController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.next,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            onChanged: (_) => _markDirty(),
            validator: (value) =>
                (value == null ||
                    value.trim().isEmpty ||
                    parsePayMinorUnits(value, _effectivePayCurrency) != null)
                ? null
                : l10n.programsPayInvalid,
            decoration: InputDecoration(
              labelText: l10n.programsPayLabel,
              hintText: l10n.programsPayHint,
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        AppDropdownField<String>(
          key: const ValueKey('program-pay-currency'),
          value: current,
          // Currency codes: typing one is quicker than scrolling for it.
          filterable: true,
          // As wide as a code, at any text size, so the code is never cut
          // off; the amount takes the rest of the row.
          fillWidth: false,
          decoration: InputDecoration(
            labelText: l10n.programsPayCurrencyLabel,
            border: const OutlineInputBorder(),
          ),
          entries: [
            for (final code in choices)
              AppDropdownEntry(
                key: ValueKey('program-pay-currency-option:$code'),
                value: code,
                label: code,
              ),
          ],
          onChanged: (code) {
            setState(() => _payCurrency = code);
            _markDirty();
          },
        ),
      ],
    );
  }

  /// The picker for [_dialectName]: "use app dialect" plus every dialect name
  /// in any form's library ([programDialectNames]), nothing typed freehand. A stored name that no longer matches
  /// a dialect (renamed, deleted, or not synced here yet) stays visible as
  /// "unavailable" instead of silently reading as "use app dialect", which is
  /// what Perform does with it (issue #1554).
  Widget _buildDialectField(AppLocalizations l10n) {
    final library = DialectLibraryScope.maybeOf(context);
    final stored = _dialectName;
    final resolved = library == null
        ? null
        : resolveProgramDialectInAnyForm(stored, library);
    final unavailable = stored != null && resolved == null;
    final value = unavailable ? stored : resolved?.name;
    // The field follows [value], including a change from outside the picker
    // (draft restore, Undo merge).
    return AppDropdownField<String?>(
      key: const ValueKey('program-dialect'),
      value: value,
      // The user's dialects: a list that grows.
      filterable: true,
      decoration: InputDecoration(
        labelText: l10n.programsDialectFieldLabel,
        helperText: l10n.programsDialectHelper,
        helperMaxLines: 3,
        border: const OutlineInputBorder(),
      ),
      entries: [
        AppDropdownEntry<String?>(
          key: const ValueKey('program-dialect-use-app'),
          value: null,
          label: l10n.programsDialectUseApp,
        ),
        for (final name
            in library == null
                ? const <String>[]
                : programDialectNames(library))
          AppDropdownEntry<String?>(
            key: ValueKey('program-dialect-option:$name'),
            value: name,
            label: name,
          ),
        if (unavailable)
          AppDropdownEntry<String?>(
            key: const ValueKey('program-dialect-unavailable'),
            value: stored,
            label: l10n.programsDialectUnavailable(stored),
          ),
      ],
      onChanged: (name) {
        setState(() => _dialectName = name);
        _markDirty();
      },
    );
  }

  /// Opens the platform's Material time picker for [field], starting from its
  /// current time, or 7:30 pm ([kDefaultPickerMinute]) for an unset one.
  Future<void> _pickTime(ProgramTimeField field) async {
    final current = _times[field] ?? kDefaultPickerMinute;
    final picked = await showAppTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
      helpText: programTimeFieldLabel(AppLocalizations.of(context), field),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _times = _times.withField(field, picked.hour * 60 + picked.minute);
    });
    _markDirty();
  }

  Future<void> _pickEventDate() async {
    final now = DateTime.now();
    final stored = _eventDate;
    final initial = stored == null
        ? now
        : DateTime(stored.year, stored.month, stored.day);
    // The date picker follows the platform locale's first day of week; a
    // configurable first-day-of-week preference is a future item (ROADMAP G.8).
    final picked = await showAppDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null) {
      setState(() {
        _eventDate = DateTime.utc(picked.year, picked.month, picked.day);
      });
      _markDirty();
    }
  }
}

/// Non-blocking warnings card surfacing `Program.validate()` issues (e.g.
/// `orphaned_alt`) with icon+text.
class _ProgramWarningsCard extends StatelessWidget {
  const _ProgramWarningsCard({required this.warnings});

  final List<ValidationIssue> warnings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return NoticeCard(
      key: const ValueKey('program-warnings-card'),
      kind: NoticeKind.warning,
      title: l10n.programsWarningCount(warnings.length),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final w in warnings)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xxxs),
              child: Semantics(
                liveRegion: true,
                child: Text(validationIssueMessage(l10n, w)),
              ),
            ),
        ],
      ),
    );
  }
}

/// Dialog for adding a free-text slot (a waltz, an announcement). Owns its
/// [TextEditingController] so it is disposed only after the dialog is gone,
/// avoiding "controller used after dispose" during the exit animation.
class _FreeTextSlotDialog extends StatefulWidget {
  const _FreeTextSlotDialog();

  @override
  State<_FreeTextSlotDialog> createState() => _FreeTextSlotDialogState();
}

class _FreeTextSlotDialogState extends State<_FreeTextSlotDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DirtyDialogGuard(
      listenable: _controller,
      isDirty: () => _controller.text.isNotEmpty,
      child: AlertDialog(
        title: Text(l10n.programsAddNoteBreakDialogTitle),
        content: TextField(
          key: const ValueKey('free-text-slot-input'),
          controller: _controller,
          autofocus: true,
          decoration: InputDecoration(
            labelText: l10n.programsFreeTextLabel,
            hintText: l10n.programsFreeTextHint,
            border: const OutlineInputBorder(),
          ),
          onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: const ValueKey('free-text-slot-add'),
            onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
            child: Text(l10n.commonAdd),
          ),
        ],
      ),
    );
  }
}

/// A line above both tabs saying auto-save is holding a change and why
/// (#3120 F32). Announced as it appears, so a screen reader hears that
/// leaving will ask about the change.
class _AutoSavePausedNotice extends StatelessWidget {
  const _AutoSavePausedNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return Semantics(
      key: const ValueKey('program-autosave-paused'),
      container: true,
      liveRegion: true,
      label: message,
      child: ExcludeSemantics(
        child: ColoredBox(
          color: theme.colorScheme.surfaceContainerHighest,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.pause_circle_outline, size: 20, color: color),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    message,
                    style: theme.textTheme.bodyMedium?.copyWith(color: color),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
