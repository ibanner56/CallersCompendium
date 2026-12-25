import 'dart:async';
import 'dart:math' as math;

import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../diagnostics/error_log.dart';
import '../data/active_dialect_scope.dart';
import '../data/canonical_discouraged_terms_scope.dart';
import '../data/dialect_library_scope.dart';
import '../data/perform_text_scale.dart';
import '../data/program_dialect.dart';
import '../data/repositories_scope.dart';
import '../editor/program_slot_rebase.dart';
import '../../l10n/app_localizations.dart';
import '../search/collection_data.dart';
import '../theme/app_motion.dart';
import '../utils/undo_snack_bar.dart';
import '../widgets/colour_dance_theme.dart';
import '../widgets/dialect_quick_switch.dart';
import '../widgets/tap_tempo_metronome.dart';
import '../utils/slot_dance_title.dart';
import 'perform_a11y_prefs.dart';
import 'perform_adjust_sheet.dart';
import 'perform_card.dart';
import 'perform_elapsed_clock.dart';
import 'perform_exit.dart';
import 'perform_full_screen.dart';
import 'perform_wakelock.dart';
import 'perform_walkthrough_overlay.dart';
import 'settings_screen.dart'
    show
        kAutoSizePerformDefault,
        kAutoSizePerformKey,
        kConfirmPerformExitDefault,
        kShowProgramSlotCallerNotesKey;
import '../theme/app_breakpoints.dart';
import '../theme/app_theme_extension.dart';
import '../theme/app_spacing.dart';
import '../theme/app_shapes.dart';
import '../theme/state_fills.dart';

/// Full-screen, large-print Perform mode for a whole [Program]
/// (`docs/design/ux.md` §5; ROADMAP 5.2 — program navigation).
///
/// Walks the program's ordered *groups* ([Program.grouped]) — a primary slot
/// plus its trailing alternates count as one navigable position. Each slot
/// renders via the shared [PerformCard] (dance-backed slot) or [PerformTextCard]
/// (free-text-only slot), so this view stays identical to the single-dance
/// Perform view. Navigation is available via on-screen prev/next buttons, giant
/// edge hit zones, the keyboard (arrows / page keys), and a jump-to-slot
/// overview. When a group has alternates, a one-tap control swaps which member
/// is shown. Exit is a deliberate close button back to the program's summary.
///
/// The explicit manual text size ([PerformSizeControls]) is shared across slots;
/// adjustments made from auto-fit belong only to that dance in this open route.
/// Canonical wording is one of the choices in the dialect
/// quick-switch, so Perform has no separate canonical toggle. This view is
/// read-only: no destructive actions are reachable.
///
/// Exit is guarded (issue #434): by default a single stray tap on the close
/// control (or a system back) can no longer drop the caller out mid-set — it
/// asks for a deliberate confirmation first, unless the caller turned that off
/// in Settings. The live position + running clock are handed
/// back through [onExit] on every teardown so the launching screen can resume
/// Perform exactly where the caller left off.

/// What a slot shows, for telling whether a resumed slot still shows what it
/// did when Perform was left (#3084): the dance it references, or for a slot
/// without a dance its text (a break, a note, a purged dance's title) and
/// placeholder search. The slot list editor keeps a slot's id when its dance
/// is replaced, so the id alone does not say the card is the same. A dance
/// slot's caller note is not part of it: editing the note leaves the dance,
/// and its timing, in place.
typedef PerformSlotContent = ({
  String? danceId,
  String? text,
  String? placeholderSearchId,
});

/// The [PerformSlotContent] of [slot].
PerformSlotContent performSlotContent(ProgramSlot slot) => slot.danceId != null
    ? (danceId: slot.danceId, text: null, placeholderSearchId: null)
    : (
        danceId: null,
        text: slot.text,
        placeholderSearchId: slot.placeholderSearchId,
      );

/// Snapshot of a Perform session's resumable state (issue #434). Purely a UI
/// concern (never persisted to the domain model, per ADR-001): the launching
/// screen, or for the Programs summary the Programs shell
/// ([PerformResumeStore]), holds the latest snapshot in memory so a re-entry
/// restores the caller's place and clock instead of resetting to slot 1 with
/// a fresh timer.
///
/// A re-entry returns to the exact card that was showing (#3084): the slot is
/// found again by [slotId], so an alternate comes back as that alternate, and
/// a reorder made in between cannot move the caller onto another slot. When
/// that slot now shows something else ([slotContent]) or is gone, the slot
/// timer and mark start afresh and the program clock carries on.
@immutable
class PerformResumeState {
  const PerformResumeState({
    required this.groupIndex,
    required this.elapsedSeconds,
    required this.slotStartSeconds,
    required this.paused,
    this.walkthroughEndedAtSlotSeconds,
    this.walkthroughEndedSlotId,
    this.slotId,
    this.slotContent,
    this.primarySlotId,
  });

  /// Navigable group index that was on screen. Used to place the caller only
  /// when [slotId] is absent, or as the fallback position when that slot and
  /// its group's primary have both gone.
  final int groupIndex;

  /// Program-clock seconds elapsed when the view was left.
  final int elapsedSeconds;

  /// Program-clock second at which the current group was entered; the per-slot
  /// elapsed resumes as `elapsedSeconds - slotStartSeconds`.
  final int slotStartSeconds;

  /// Whether the timers were paused when the view was left.
  final bool paused;

  /// Slot-elapsed second at which the caller marked the current slot's
  /// walkthrough as ended (issue #1659), or `null` when unmarked. Session-only,
  /// like the rest of this snapshot: never written to the domain model.
  final int? walkthroughEndedAtSlotSeconds;

  /// Id of the slot (the selected alternate, not just its group) that
  /// [walkthroughEndedAtSlotSeconds] belongs to. The mark is applied only to
  /// the slot with this id, so it never lands on another slot: a resume
  /// without [slotId] places the caller by group index and may open another
  /// member of the group, and an edit made in between can move or remove the
  /// slot. A slot whose dance was replaced drops the mark too ([slotContent]).
  final String? walkthroughEndedSlotId;

  /// Id of the slot that was on screen: the alternate being shown, not just
  /// its group (#3084).
  final String? slotId;

  /// What [slotId] showed when the view was left ([performSlotContent]).
  final PerformSlotContent? slotContent;

  /// Id of the primary of the group that was on screen, so a re-entry can
  /// fall back to that group when the alternate shown has been removed.
  final String? primarySlotId;

  @override
  bool operator ==(Object other) =>
      other is PerformResumeState &&
      other.groupIndex == groupIndex &&
      other.elapsedSeconds == elapsedSeconds &&
      other.slotStartSeconds == slotStartSeconds &&
      other.paused == paused &&
      other.walkthroughEndedAtSlotSeconds == walkthroughEndedAtSlotSeconds &&
      other.walkthroughEndedSlotId == walkthroughEndedSlotId &&
      other.slotId == slotId &&
      other.slotContent == slotContent &&
      other.primarySlotId == primarySlotId;

  @override
  int get hashCode => Object.hash(
    groupIndex,
    elapsedSeconds,
    slotStartSeconds,
    paused,
    walkthroughEndedAtSlotSeconds,
    walkthroughEndedSlotId,
    slotId,
    slotContent,
    primarySlotId,
  );
}

/// The latest [PerformResumeState] of each program, by program id, for a
/// holder that outlives the screen launching Perform (GIG-14).
///
/// The wide Programs summary pane is rebuilt whenever the window crosses the
/// split breakpoint, for example when a tablet is rotated, while Perform,
/// on the root navigator, carries on. A resume state kept in that pane would
/// be lost with it, so the Programs shell keeps them here instead, and drops a
/// program's state when that program is closed.
class PerformResumeStore {
  final Map<String, PerformResumeState> _states = {};

  /// The resume state saved for [programId], or `null` when there is none.
  PerformResumeState? operator [](String programId) => _states[programId];

  /// Saves [state] as the resume state for [programId].
  void operator []=(String programId, PerformResumeState state) =>
      _states[programId] = state;

  /// Drops the resume state saved for [programId], when that program is
  /// closed, so the next Perform of it starts fresh.
  void forget(String programId) => _states.remove(programId);
}

class PerformProgramScreen extends StatefulWidget {
  const PerformProgramScreen({
    super.key,
    required this.program,
    required this.data,
    required this.renderer,
    this.difficultyLevels = const [],
    this.danceOverrides = const {},
    this.authorNameOverrides = const {},
    this.initialGroup = 0,
    this.initialElapsedSeconds = 0,
    this.initialSlotStartSeconds = 0,
    this.initialPaused = false,
    this.initialWalkthroughEndedAtSlotSeconds,
    this.initialWalkthroughEndedSlotId,
    this.initialSlotId,
    this.initialSlotContent,
    this.initialPrimarySlotId,
    this.onExit,
    this.afterExitMessenger,
    this.onProgramChanged,
    this.restoreIfUnchanged,
  });

  final Program program;
  final CollectionData data;
  final FigureRenderer renderer;
  final List<DifficultyLevel> difficultyLevels;

  /// Freshly imported or created dances that may not yet be present in the
  /// opening screen's collection snapshot.
  final Map<String, Dance> danceOverrides;

  /// Fresh author and interpreter names paired with [danceOverrides].
  final Map<String, String> authorNameOverrides;

  /// Group index to open at (defaults to the first group). When
  /// [initialSlotId] is set, that slot decides where Perform opens, and this
  /// is only the fallback position if the slot has gone.
  final int initialGroup;

  /// Seconds already on the program clock when this view opens. Lets a re-entry
  /// resume the running clock (issue #434) rather than resetting to zero.
  final int initialElapsedSeconds;

  /// Program-clock second at which the [initialGroup] slot was entered; seeds
  /// the per-slot elapsed on a resume so it continues rather than restarting.
  final int initialSlotStartSeconds;

  /// Whether the timers open paused (preserved across a re-entry).
  final bool initialPaused;

  /// Slot-elapsed second of the manual "walkthrough ended" mark on the slot
  /// shown on entry, preserved across a re-entry (issue #1659).
  final int? initialWalkthroughEndedAtSlotSeconds;

  /// Slot id the [initialWalkthroughEndedAtSlotSeconds] mark belongs to; the
  /// mark is applied only when that slot is the one shown on entry (issue
  /// #1659), and dropped otherwise.
  final String? initialWalkthroughEndedSlotId;

  /// Slot to open on, by id, on a resume (#3084): the exact card that was
  /// showing, alternate included, wherever it now sits in the program.
  /// [initialSlotStartSeconds] and the mark apply only while that slot still
  /// shows [initialSlotContent]; when it shows something else, or is gone,
  /// the slot timing starts afresh and the card says why.
  final String? initialSlotId;

  /// What [initialSlotId] showed when Perform was left ([performSlotContent]).
  final PerformSlotContent? initialSlotContent;

  /// Primary of the group [initialSlotId] was in, the fallback when that slot
  /// (an alternate) has been removed but its group remains.
  final String? initialPrimarySlotId;

  /// Called as the view is torn down — via the guarded close control, a system
  /// back, or any other pop — with the live position + clock (issue #434). The
  /// launching screen stores this so re-entering Perform resumes where the
  /// caller left off. Fires from [State.dispose] so *every* exit path is
  /// covered, not just the confirmed close button.
  final void Function(PerformResumeState state)? onExit;

  /// The messenger of the screen Perform was opened from. Perform's Undo
  /// prompt is shown on the root messenger, which can outlive this screen
  /// (PRF-03), but a screen with a messenger of its own (the Programs summary
  /// pane of the wide layout) has a Scaffold the root messenger's prompt does
  /// not know about, so the prompt covered that pane's buttons. When Perform
  /// closes with its prompt still showing, the prompt moves here, to the
  /// Scaffold that lifts its own buttons clear. Where this is null, is the
  /// messenger the prompt is already on, or has gone by then (the user left
  /// Perform for somewhere else), the prompt stays where it is.
  final ScaffoldMessengerState? afterExitMessenger;

  /// Persists an in-event adjustment (`docs/design/ux.md` §5). Called with the
  /// program as Perform showed it [before] the adjustment and the new
  /// [Program] — a fresh `updatedAt` — after every reorder / insert / note /
  /// mark-performed edit made from the "adjust" sheet, and after its Undo.
  /// When null (e.g. an unsaved draft with no owner to persist through),
  /// adjustments stay in-view only. The screen always updates its own live
  /// state first, so the reading view reflects the change regardless.
  ///
  /// The owner writes only the change from [before] to [updated], and as a
  /// compare-and-replace (GIG-6, `writePerformAdjustment`). When the stored
  /// program had changed since Perform's copy was taken, for example by
  /// Device Sync, it returns what Perform should show instead
  /// ([PerformAdjustmentResult]): the newer program with the adjustment
  /// applied, or, when the owner refused to merge the adjustment onto it,
  /// the newer program as stored. Perform then shows it and tells the
  /// caller. Otherwise it returns `null`.
  final Future<PerformAdjustmentResult?> Function(
    Program before,
    Program updated,
  )?
  onProgramChanged;

  /// Performs the "Program adjusted" Undo once this screen has closed:
  /// reverses the change from [previous] to [adjusted] only if the owner's
  /// program is still exactly what that adjustment left, and returns whether
  /// it did.
  ///
  /// That Undo reverses only the adjustment's own change, so a change from
  /// elsewhere that the adjustment was written on top of (GIG-6) stays. The
  /// prompt can outlive this screen
  /// (indefinitely with accessible navigation), and by the time it is tapped
  /// the program may have been edited elsewhere; reversing the change then
  /// could overwrite that edit. The
  /// check and the restore must therefore be one atomic step on the owner's
  /// side (for a stored program, [ProgramRepository.replaceIfUnchanged]), so
  /// that no write can land between them (flows-1). When this returns false,
  /// throws, or is null, the Undo is refused with a "no longer available"
  /// message. While this screen is open the Undo is applied directly through
  /// [onProgramChanged], without asking.
  final Future<bool> Function(Program previous, Program adjusted)?
  restoreIfUnchanged;

  @override
  State<PerformProgramScreen> createState() => _PerformProgramScreenState();
}

class _PerformProgramScreenState extends State<PerformProgramScreen>
    with WidgetsBindingObserver, PerformWakelockMixin, PerformFullScreenMixin {
  /// The live working copy of the program. In-event adjustments mutate this and
  /// persist through [PerformProgramScreen.onProgramChanged]; navigation and
  /// grouping recompute from it so the reading view reflects edits immediately.
  late Program _program = widget.program;

  /// The latest [PerformProgramScreen.onProgramChanged] write, so an Undo
  /// after exit checks the stored program only once that write has landed.
  Future<void> _pendingPersist = Future<void>.value();

  /// The adjustment whose Undo prompt [_undoPrompt] is showing: the program
  /// before it and after it. Cleared once that Undo runs or its prompt
  /// closes, so a later notice that the program changed elsewhere does not
  /// offer it again.
  ({Program previous, Program updated})? _undoable;
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _undoPrompt;

  /// The messenger [_undoPrompt] is on, and what shows the same prompt on
  /// another ([PerformProgramScreen.afterExitMessenger]); read after this
  /// screen has gone, so it keeps what it needs rather than a context.
  ScaffoldMessengerState? _undoMessenger;
  void Function(ScaffoldMessengerState messenger)? _showUndoPromptOn;

  /// Where a message after Perform's exit is shown: the messenger of the
  /// screen Perform was opened from when it is still there ([fallback], the
  /// one captured while mounted, otherwise), so it comes in above that
  /// screen's buttons rather than over them.
  ScaffoldMessengerState _messengerAfterExit(ScaffoldMessengerState fallback) {
    final opener = widget.afterExitMessenger;
    return opener != null && opener.mounted ? opener : fallback;
  }

  /// Cached navigable groups. [Program.grouped] walks the whole slot list and
  /// allocates a fresh unmodifiable list on every call, and the build/helpers
  /// read the groups several times per frame — so we recompute this only when
  /// [_program] actually changes (in [_applyProgram]) rather than on each read.
  late List<ProgramSlotGroup> _groups = _program.grouped;

  /// Selected member within each group, indexing `[primary, ...alternates]`.
  /// Rebuilt to match the group count whenever [_program] changes structurally.
  late List<int> _selectedMember = List<int>.filled(_groups.length, 0);

  final FocusNode _focusNode = FocusNode(debugLabel: 'perform-program');

  /// Set in [_restorePlace].
  late int _groupIndex;

  /// Manual large-print text scale, applied when auto-size is off. Persisted
  /// across sessions (issue #449) and restored on entry so a caller's chosen
  /// size survives app relaunch instead of resetting to the default.
  double _textScale = kPerformDefaultScale;

  /// Each form's in-memory choice, discarded when this Perform screen closes.
  /// Names are resolved live so library edits cannot leave stale dialects.
  final Map<DanceForm, String> _sessionDialectNames = {};

  /// Whether the on-demand walkthrough overlay is currently shown for the active
  /// slot (issue #370). Session-scoped, default OFF, and NOT persisted across
  /// restarts (consistent with the #373 toggle decision). It shows the *active*
  /// dance-slot's walkthrough; free-text-only slots have none.
  bool _showWalkthrough = false;

  /// Scroll position of the open walkthrough overlay, driven by the arrow and
  /// page keys while it is open (see the body's `CallbackShortcuts`).
  final ScrollController _walkthroughScroll = ScrollController();

  /// The size identity of the card the walkthrough was opened on, when that
  /// card was auto-fitting then. A−/A+ while the walkthrough is open size the
  /// card and the walkthrough together; closing it puts that card back to its
  /// automatic fit (#3117 F7, the maintainer's decision of 2026-12-18).
  Object? _walkthroughFitIdentity;

  /// The size identity of the card the open walkthrough belongs to, so a
  /// program edit that keeps the slot but changes its dance closes it.
  Object? _walkthroughCard;

  void _toggleWalkthrough() {
    setState(() {
      if (_showWalkthrough) {
        _closeWalkthrough();
        return;
      }
      _showWalkthrough = true;
      final slot = _currentSlot;
      final identity = _sizeIdentity(slot);
      _walkthroughCard = identity;
      _walkthroughFitIdentity =
          _autoSize && !slot.isBreak && _sizes.overrideFor(identity) == null
          ? identity
          : null;
    });
    if (!_showWalkthrough) return;
    // Opened from the app bar with the keyboard, focus would stay on the
    // toolbar button, outside the body whose keys change slot and close the
    // walkthrough. Bring it back, as single-dance Perform does.
    _focusNode.requestFocus();
  }

  /// Escape closes the walkthrough first ([PerformEscapeIntent]; #3130), and
  /// keeps the slot, as its close button does.
  @override
  bool closePerformOverlay() {
    if (!_showWalkthrough || _groups.isEmpty) return false;
    if (!_slotHasWalkthrough(_currentSlot)) return false;
    _toggleWalkthrough();
    return true;
  }

  /// Whether [slot]'s dance has a walkthrough to show: what offers the toggle
  /// and draws the overlay while [_showWalkthrough] is on.
  bool _slotHasWalkthrough(ProgramSlot slot) =>
      _danceForSlot(slot)?.walkthrough.trim().isNotEmpty ?? false;

  /// Closes the walkthrough, for its close controls and for every move to
  /// another card ([_resetSlotTimer]), so it never reopens on the next card
  /// that has one (#3117 F6). Call inside `setState`.
  void _closeWalkthrough() {
    _showWalkthrough = false;
    _walkthroughCard = null;
    final identity = _walkthroughFitIdentity;
    _walkthroughFitIdentity = null;
    if (identity != null && _autoSize) _sizes.fitFor(identity);
  }

  /// Scroll position of the card, when it overflows (auto-size off, or a
  /// dance too long to fit even at the smallest auto-size). Each slot gets a
  /// fresh scroll view, keyed on the slot in [build], so a slot always opens
  /// at its top; nothing is kept in page storage either.
  final ScrollController _cardScroll = ScrollController(
    keepScrollOffset: false,
  );

  /// ↓ and Page Down (PLAT-10): scroll an overflowing card on, and move to the
  /// next slot only once its end is showing. A page-turner pedal sends these
  /// keys, so the pedal reads to the end of a long card before it turns the
  /// page. → always moves straight on.
  void _scrollCardOrGoNext() {
    if (!_scrollCard(1)) _goNext();
  }

  /// ↑ and Page Up: the mirror of [_scrollCardOrGoNext], scrolling back to the
  /// card's top before moving to the previous slot. ← always moves straight
  /// back.
  void _scrollCardOrGoPrev() {
    if (!_scrollCard(-1)) _goPrev();
  }

  /// Scrolls the card most of a viewport in [direction], for the arrow and the
  /// page keys alike: a pedal that sends arrows should not need ten presses
  /// to reach the end. Returns false, scrolling nothing, when the card is
  /// already at that end or does not scroll.
  bool _scrollCard(int direction) => scrollPerformBy(_cardScroll, direction);

  /// ↓/↑ and Page Down/Page Up while the walkthrough is open: read it (a
  /// short step for the arrows, most of a viewport for the Page keys), and
  /// once its end (or top) is showing, change slot, which closes it (#3117
  /// F6). That is how the same keys treat a long card (PLAT-10), so a pedal
  /// reads a long walkthrough through and then turns the page. Focus stays on
  /// the screen's own node while the overlay is open, so the framework's
  /// default scroll action never sees the overlay's scroll view.
  void _readWalkthroughOrMove(int direction, {bool page = false}) {
    if (scrollPerformBy(
      _walkthroughScroll,
      direction,
      step: page ? null : 64.0,
    )) {
      return;
    }
    direction > 0 ? _goNext() : _goPrev();
  }

  /// Resolves the dance backing [slot], or `null` for a free-text-only slot or
  /// an unresolved dance id (purged, or soft-deleted and not pre-resolved by
  /// [resolveDeletedSlotDances]).
  Dance? _danceForSlot(ProgramSlot slot) => slot.danceId == null
      ? null
      : widget.danceOverrides[slot.danceId] ??
            widget.data.dancesById[slot.danceId];

  /// Whether the program's dances are of more than one form, when each card
  /// names its dance's form, as the builder and summary rows do (ADR-006 S5).
  /// A dance in Recently deleted counts for nothing, as in
  /// `programSlotForms`.
  bool get _mixesForms =>
      {
        for (final slot in _program.slots)
          if (_danceForSlot(slot) case final dance? when !dance.isDeleted)
            dance.form,
      }.length >
      1;

  /// Auto-size the card to fit the viewport (ROADMAP G.1). Initialised from the
  /// General setting (on by default) in [didChangeDependencies]; recomputes per
  /// slot as the shown dance/slot changes.
  bool _autoSize = kAutoSizePerformDefault;

  /// Guards the one-shot settings load in [didChangeDependencies] (auto-size
  /// plus the persisted Perform a11y prefs) so it runs exactly once.
  bool _prefsLoaded = false;

  /// Persisted Perform a11y prefs store (issue #449), created once the
  /// [RepositoriesScope] is available in [didChangeDependencies].
  PerformA11yPrefsStore? _a11yPrefs;

  /// Set once the user changes auto-size in-view (toggle or A-/A+). Guards the
  /// async settings load from overwriting an in-session choice if the read
  /// completes after the user has already acted.
  bool _autoSizeUserSet = false;

  /// Per-pref equivalents of [_autoSizeUserSet]: once the caller changes a pref
  /// in-view, the async restore must not clobber that fresh choice.
  bool _textScaleUserSet = false;
  bool _stageModeUserSet = false;

  /// Whether per-slot caller notes are shown above dance titles in program
  /// Perform. Defaults on and is persisted as a Program setting.
  bool? _showProgramSlotCallerNotes;

  /// Ephemeral, in-view timing state (`docs/ROADMAP.md` §5.2). Timing is a
  /// display-only aid for the caller during an event: never persisted and never
  /// written back to the program (that is 5.3 territory).
  ///
  /// The running program clock and the per-slot elapsed both derive from
  /// [_clock], which measures elapsed time rather than counting timer ticks
  /// (post-audit integrity-6), so time the app spends suspended in the
  /// background or asleep, or ticks lost to jank, still count. [_timer] only
  /// refreshes [_elapsed] from [_clock] about once a second, and
  /// [didChangeAppLifecycleState] refreshes it as soon as the app resumes.
  /// `package:clock` is what keeps this deterministic under
  /// `tester.pump(Duration(...))`: `fake_async` controls it in tests.
  ///
  /// Elapsed lives in a [ValueNotifier] rather than plain state so the per-second
  /// refresh rebuilds only the timing line (via a [ValueListenableBuilder] in
  /// [_buildTimingLine]) — not the whole card/figures, which would otherwise
  /// re-run `deriveSections`/`renderSummary` for every figure each second.
  late final PerformElapsedClock _clock = PerformElapsedClock(
    initialSeconds: widget.initialElapsedSeconds,
    paused: widget.initialPaused,
  );
  Timer? _timer;
  late final ValueNotifier<int> _elapsed = ValueNotifier<int>(
    widget.initialElapsedSeconds,
  );

  /// Re-reads [_clock] into [_elapsed] and schedules the next refresh for when
  /// the displayed second turns over. No timer is kept while paused.
  void _refreshElapsed() {
    _timer?.cancel();
    _timer = null;
    _elapsed.value = _clock.seconds;
    if (_clock.isRunning) {
      _timer = Timer(_clock.untilNextSecond, () {
        if (mounted) _refreshElapsed();
      });
    }
  }

  /// Value of [_elapsed] when the current group was entered; the per-slot
  /// elapsed is the difference. Reset to "now" on every navigation.
  /// Set in [_restorePlace].
  late int _slotStartSeconds;
  late bool _paused = widget.initialPaused;

  /// Slot-elapsed second at which the caller tapped the dance-start button
  /// (issue #1659), or `null` while unmarked. Session-only UI state (ADR-001):
  /// never persisted, handed back through [PerformResumeState]. Follows the
  /// per-slot timer exactly — [_resetSlotTimer] clears it. Set in
  /// [_restorePlace].
  late int? _walkthroughEndedAt;

  /// Why the card on screen did not resume as it was left (#3084), shown on
  /// the card and announced once. Cleared when the caller moves to another
  /// card ([_resetSlotTimer]); never handed back through [onExit], so it does
  /// not return on a later resume.
  _ResumeNotice? _resumeNotice;

  /// Scrolls the resume notice when, at large text, it is taller than its
  /// share of the card area.
  final ScrollController _resumeNoticeScroll = ScrollController();

  /// Lets a keyboard user reach the resume notice and scroll it, while it
  /// scrolls at all ([_resumeNoticeScrolls]). Switch and screen-reader users
  /// get the scroll view's own scroll actions.
  final FocusNode _resumeNoticeFocus = FocusNode(
    debugLabel: 'perform-resume-notice',
  );

  /// Whether the resume notice is taller than its space, so it scrolls; only
  /// then is it a focus stop.
  bool _resumeNoticeScrolls = false;
  bool _resumeNoticeFocused = false;

  /// ↑/↓ and Page Up/Page Down scroll the focused resume notice, and are kept
  /// from the screen even at either end, so reading the notice can never move
  /// the caller to another card; ← and → still move, and Tab leaves it.
  KeyEventResult _onResumeNoticeKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final direction =
        key == LogicalKeyboardKey.arrowDown ||
            key == LogicalKeyboardKey.pageDown
        ? 1
        : key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.pageUp
        ? -1
        : 0;
    if (direction == 0) return KeyEventResult.ignored;
    final page =
        key == LogicalKeyboardKey.pageDown || key == LogicalKeyboardKey.pageUp;
    scrollPerformBy(_resumeNoticeScroll, direction, step: page ? null : 64.0);
    return KeyEventResult.handled;
  }

  /// Where a resume opens (#3084). With [PerformProgramScreen.initialSlotId],
  /// the slot is found by id, as [_applyProgram] finds it after an edit made
  /// while Perform is open, so a reorder, or the same dance in another slot,
  /// cannot misplace the caller; an alternate comes back as that alternate.
  /// The slot timing and mark are restored only while the slot still shows
  /// what it did. When it shows another dance, or is gone, they start
  /// afresh, the program clock carries on, and [_resumeNotice] says so.
  /// Without a slot id, the group index alone places the caller.
  void _restorePlace() {
    _groupIndex = widget.initialGroup.clamp(
      0,
      _groups.isEmpty ? 0 : _groups.length - 1,
    );
    _slotStartSeconds = widget.initialSlotStartSeconds;
    final slotId = widget.initialSlotId;
    if (slotId == null || _groups.isEmpty) {
      _walkthroughEndedAt = _restoredWalkthroughMark();
      return;
    }
    final found = _locateSlot(slotId);
    if (found != null) {
      _groupIndex = found.group;
      _selectedMember[found.group] = found.member;
      final content = widget.initialSlotContent;
      if (content == null || performSlotContent(_currentSlot) == content) {
        _walkthroughEndedAt = _restoredWalkthroughMark();
        return;
      }
      _resumeNotice = _currentSlot.danceId != null
          ? _ResumeNotice.danceChanged
          : _ResumeNotice.slotChanged;
    } else {
      final primaryId = widget.initialPrimarySlotId;
      final group = primaryId == null ? null : _locateSlot(primaryId);
      if (group != null) {
        _groupIndex = group.group;
        _selectedMember[group.group] = group.member;
      }
      _resumeNotice = _ResumeNotice.slotRemoved;
    }
    // Fresh slot timing on the program clock as it stands; no mark.
    _slotStartSeconds = _clock.seconds;
    _walkthroughEndedAt = null;
  }

  /// The group and member holding the slot with [slotId], or `null` when no
  /// slot has it.
  ({int group, int member})? _locateSlot(String slotId) {
    for (var gi = 0; gi < _groups.length; gi++) {
      final mi = _membersOf(_groups[gi]).indexWhere((s) => s.id == slotId);
      if (mi >= 0) return (group: gi, member: mi);
    }
    return null;
  }

  /// The resumed mark, or `null` when the slot now on screen is not the one it
  /// was set on (edits between entries can move or remove the slot, or a
  /// resume without a slot id can open on another member of the group).
  /// [_restorePlace] also drops it when the slot now shows another dance.
  int? _restoredWalkthroughMark() {
    final seconds = widget.initialWalkthroughEndedAtSlotSeconds;
    final slotId = widget.initialWalkthroughEndedSlotId;
    if (seconds == null || slotId == null || _groups.isEmpty) return null;
    return _currentSlot.id == slotId ? seconds : null;
  }

  /// Dark-stage high-contrast theme, on by default (`docs/design/ux.md` §5).
  /// Persisted across sessions (issue #449) and restored on entry.
  bool _stageMode = true;

  /// Auto-fit scale cache shared across all slots (ROADMAP G.1). Owned here —
  /// *above* the per-slot dance/free-text card-type switch in [_buildCard] — so
  /// it survives that switch: navigating dance → free-text → dance disposes the
  /// card's `_FitToHeight` state, but the remembered fit lives on here, so the
  /// return visit reuses it instead of flashing a re-grow from the minimum.
  final PerformFitScaleCache _fitScaleCache = PerformFitScaleCache();
  final PerformSizeSession _sizes = PerformSizeSession();

  Object _sizeIdentity(ProgramSlot slot) =>
      slot.danceId == null ? ('slot', slot.id) : ('dance', slot.danceId);

  @override
  void initState() {
    super.initState();
    _restorePlace();
    if (_resumeNotice != null) {
      // Announced once, when the card first shows; the notice itself stays on
      // the card without needing a tap.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _resumeNotice == null) return;
        SemanticsService.sendAnnouncement(
          View.of(context),
          _resumeNoticeText(AppLocalizations.of(context)),
          Directionality.maybeOf(context) ?? TextDirection.ltr,
        );
      });
    }
    // Sets the notifier only — the [ValueListenableBuilder] in the timing
    // line rebuilds the clock text without rebuilding the card/figures.
    _refreshElapsed();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // Timers may not have fired while the app was away; show the full
    // interval now rather than at the next refresh.
    if (state == AppLifecycleState.resumed && mounted) _refreshElapsed();
  }

  @override
  void dispose() {
    // Hand the live position + clock back so the launching screen can resume
    // Perform where the caller left off (issue #434). Done here — before the
    // notifier is torn down — so it fires for every exit path (guarded close
    // control, system back, or the route being popped some other way).
    widget.onExit?.call(
      PerformResumeState(
        groupIndex: _groupIndex,
        elapsedSeconds: _clock.seconds,
        slotStartSeconds: _slotStartSeconds,
        paused: _paused,
        walkthroughEndedAtSlotSeconds: _walkthroughEndedAt,
        walkthroughEndedSlotId: _walkthroughEndedAt == null || _groups.isEmpty
            ? null
            : _currentSlot.id,
        slotId: _groups.isEmpty ? null : _currentSlot.id,
        slotContent: _groups.isEmpty ? null : performSlotContent(_currentSlot),
        primarySlotId: _groups.isEmpty ? null : _groups[_groupIndex].primary.id,
      ),
    );
    _moveUndoPromptAfterExit();
    _timer?.cancel();
    _elapsed.dispose();
    _focusNode.dispose();
    _walkthroughScroll.dispose();
    _cardScroll.dispose();
    _resumeNoticeScroll.dispose();
    _resumeNoticeFocus.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prefsLoaded) return;
    _prefsLoaded = true;
    final settings = RepositoriesScope.of(context).settings;
    settings
        .get(kAutoSizePerformKey)
        .then((v) {
          // Don't clobber an in-view choice the user made before the read resolved.
          if (!mounted || _autoSizeUserSet) return;
          final enabled = v is bool ? v : kAutoSizePerformDefault;
          if (enabled != _autoSize) setState(() => _autoSize = enabled);
        })
        .catchError((_) {
          // diagnostics: silent — auto-size pref read failed; keeps on-by-default value.
        });
    _a11yPrefs = PerformA11yPrefsStore(settings);
    _a11yPrefs!
        .load()
        .then((prefs) {
          if (!mounted) return;
          // Apply each restored pref unless the caller already changed it
          // in-view before the async read resolved.
          setState(() {
            if (!_textScaleUserSet) _textScale = prefs.textScale;
            if (!_stageModeUserSet) _stageMode = prefs.stageMode;
          });
        })
        .catchError((_) {
          // diagnostics: silent — a11y prefs load/parse failed; keeps defaults.
        });
    loadConfirmPerformExit(context).then((value) {
      if (mounted && value != _confirmExit) {
        setState(() => _confirmExit = value);
      }
    });
    settings
        .get(kShowProgramSlotCallerNotesKey)
        .then((v) {
          if (!mounted) return;
          final enabled = v is bool ? v : true;
          setState(() => _showProgramSlotCallerNotes = enabled);
        })
        .catchError((_) {
          if (mounted) {
            // diagnostics: silent — caller-note pref read failed; default on.
            setState(() => _showProgramSlotCallerNotes = true);
          }
        });
  }

  void _persistTextScale() {
    _a11yPrefs
        ?.saveTextScale(_textScale)
        .catchError(
          (_) {},
        ); // diagnostics: silent — text-scale persist failed; best-effort.
  }

  void _persistStageMode() {
    _a11yPrefs
        ?.saveStageMode(_stageMode)
        .catchError(
          (_) {},
        ); // diagnostics: silent — stage-mode persist failed; best-effort.
  }

  /// Marks the current group as freshly entered, zeroing the per-slot elapsed.
  /// Every move to another card comes through here, so it also clears the
  /// resume notice, which belongs to the card it was shown on.
  void _resetSlotTimer() {
    _refreshElapsed();
    _slotStartSeconds = _elapsed.value;
    _walkthroughEndedAt = null;
    _dropResumeNotice();
    _closeWalkthrough();
  }

  /// Removes the resume notice. If it had keyboard focus, focus goes back to
  /// the screen, whose keys move between slots; otherwise it could fall to a
  /// toolbar button outside them.
  void _dropResumeNotice() {
    if (_resumeNotice == null) return;
    _resumeNotice = null;
    _resumeNoticeFocused = false;
    if (_resumeNoticeFocus.hasFocus) _focusNode.requestFocus();
  }

  /// Marks the walkthrough as ended (dance started) at the current slot-elapsed
  /// second, or clears the mark (issue #1659). While paused the clock is frozen,
  /// so the mark records the frozen value.
  void _toggleDanceStart() => setState(() {
    _refreshElapsed();
    _walkthroughEndedAt = _walkthroughEndedAt == null
        ? _slotElapsedFrom(_elapsed.value)
        : null;
  });

  void _togglePause() => setState(() {
    _paused = !_paused;
    _paused ? _clock.pause() : _clock.resume();
    _refreshElapsed();
  });

  // Re-entrancy guard (issue #666, parity with #612): true while the exit
  // confirmation dialog is showing.
  bool _exitDialogShowing = false;

  /// Whether leaving asks first. Starts at the default (ask) and is replaced
  /// by the stored setting once it loads, so an exit attempted before the
  /// read resolves is still guarded.
  bool _confirmExit = kConfirmPerformExitDefault;

  /// Keys the Scaffold, which sits below [PerformStageTheme]: its context is
  /// the one dialogs and sheets are opened from, so the exit dialog and the
  /// metronome, jump and adjust sheets render in the stage theme rather than
  /// the app theme.
  final GlobalKey _stageKey = GlobalKey(debugLabel: 'perform-program-stage');

  /// A context inside the stage theme, for [showDialog] and
  /// [showModalBottomSheet]; falls back to this State's context before the
  /// first build.
  BuildContext get _stageContext => _stageKey.currentContext ?? context;

  /// Guards leaving Perform (issue #434). A single stray tap on the close
  /// control — or a system back / predictive-back gesture — must not drop the
  /// caller out mid-set, so by default we require a deliberate confirmation
  /// first ([showPerformExitDialog], shared with [PerformDanceScreen]). The
  /// dialog is fully accessible: keyed, labelled Cancel/Exit buttons with the
  /// confirm autofocused so keyboard users can Enter to confirm. Position and
  /// clock are preserved regardless (via [dispose] → [PerformProgramScreen.onExit]),
  /// so confirming resumes on re-entry rather than losing the place — which is
  /// why the caller may turn the confirmation off in Settings ([_confirmExit],
  /// making the close control and Back leave at once.
  ///
  /// [_exitDialogShowing] prevents re-entrancy (issue #666, parity with
  /// #612): without it, rapid taps on the close button (or repeated back
  /// gestures while the dialog is up) could stack multiple confirmation
  /// dialogs, letting a second confirm pop an extra screen. Only one dialog
  /// may be in flight at a time, and the flag is always cleared in `finally`
  /// so a later exit attempt isn't permanently blocked even if the dialog
  /// throws.
  Future<void> _confirmAndExit() async {
    final navigator = Navigator.of(context);
    if (!_confirmExit) {
      // A direct pop (not `maybePop`) so it bypasses the PopScope in
      // [_guardExit] rather than re-entering this method.
      navigator.pop();
      return;
    }
    if (_exitDialogShowing) return;
    _exitDialogShowing = true;
    try {
      final confirmed = await showPerformExitDialog(
        _stageContext,
        body: AppLocalizations.of(context).performExitBody,
      );
      // A direct pop (not `maybePop`) so it bypasses the PopScope in
      // [_guardExit] rather than re-triggering the confirmation.
      if (confirmed) navigator.pop();
    } finally {
      _exitDialogShowing = false;
    }
  }

  /// Wraps a Perform scaffold so an implicit pop (system back / predictive-back
  /// gesture) is intercepted and routed through the same [_confirmAndExit]
  /// confirmation as the close control (issue #434), while the confirmation is
  /// on. Applied to *both* the
  /// populated and empty-state builds so a single tap / back never drops the
  /// caller out — the guard's contract holds regardless of slot count.
  Widget _guardExit({required Widget child}) {
    return PopScope(
      // With the confirmation turned off, Perform pops like any route, so
      // gesture-driven back (the iOS edge swipe, which a non-poppable route
      // disables) leaves at once too.
      canPop: !_confirmExit,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _confirmAndExit();
      },
      child: child,
    );
  }

  int _slotElapsedFrom(int elapsed) => elapsed - _slotStartSeconds;

  /// `H:MM:SS` once past an hour, otherwise `MM:SS`.
  static String _formatDuration(int totalSeconds) {
    final seconds = totalSeconds % 60;
    final minutes = (totalSeconds ~/ 60) % 60;
    final hours = totalSeconds ~/ 3600;
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      final mm = minutes.toString().padLeft(2, '0');
      return '$hours:$mm:$ss';
    }
    return '$minutes:$ss';
  }

  void _decreaseTextSize() {
    if (_autoSize && !_currentSlot.isBreak) {
      setState(() {
        _autoSizeUserSet = true;
        _sizes.adjust(-1);
      });
      return;
    }
    setState(() {
      _autoSizeUserSet = true;
      _textScaleUserSet = true;
      _textScale = (_textScale - kPerformScaleStep).clamp(
        kPerformMinScale,
        double.infinity,
      );
    });
    _persistTextScale();
  }

  void _increaseTextSize() {
    if (_autoSize && !_currentSlot.isBreak) {
      setState(() {
        _autoSizeUserSet = true;
        _sizes.adjust(1);
      });
      return;
    }
    setState(() {
      _autoSizeUserSet = true;
      _textScaleUserSet = true;
      _textScale += kPerformScaleStep;
    });
    _persistTextScale();
  }

  bool get _hasPrev => _groupIndex > 0;
  bool get _hasNext => _groupIndex < _groups.length - 1;

  void _goPrev() {
    if (!_hasPrev) return;
    setState(() {
      _groupIndex--;
      _resetSlotTimer();
    });
    _announcePosition();
  }

  void _goNext() {
    if (!_hasNext) return;
    setState(() {
      _groupIndex++;
      _resetSlotTimer();
    });
    _announcePosition();
  }

  void _announcePosition() {
    if (!mounted) return;
    SemanticsService.sendAnnouncement(
      View.of(context),
      _positionLabel(AppLocalizations.of(context)),
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  /// The position as a screen reader hears it: "Slot 2 of 9", or while an
  /// alternate shows "Slot 2 of 9 · alternate 2 of 2" (#3084). Each group
  /// remembers the member it showed, so coming back to a slot can show an
  /// alternate again; the announcement then names it, as the footer does.
  String _positionLabel(AppLocalizations l10n) {
    final members = _membersOf(_groups[_groupIndex]);
    final member = _selectedMember[_groupIndex].clamp(0, members.length - 1);
    return member == 0
        ? l10n.performSlotPosition(_groupIndex + 1, _groups.length)
        : l10n.performSlotPositionAlternate(
            _groupIndex + 1,
            _groups.length,
            member,
            members.length - 1,
          );
  }

  List<ProgramSlot> _membersOf(ProgramSlotGroup group) => [
    group.primary,
    ...group.alternates,
  ];

  void _swapAlternate() {
    final members = _membersOf(_groups[_groupIndex]);
    if (members.length < 2) return;
    setState(() {
      _selectedMember[_groupIndex] =
          (_selectedMember[_groupIndex] + 1) % members.length;
      _resetSlotTimer();
    });
    final slot = members[_selectedMember[_groupIndex]];
    final l10n = AppLocalizations.of(context);
    SemanticsService.sendAnnouncement(
      View.of(context),
      l10n.performShowingSlot(_slotLabel(l10n, slot, markDeleted: true)),
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  /// Display label for a slot: the dance title when it resolves (suffixed with
  /// the deleted marker when [markDeleted] and the dance is soft-deleted), "Dance
  /// unavailable" for a dance id that resolves to nothing, otherwise its free
  /// text (or a neutral fallback).
  String _slotLabel(
    AppLocalizations l10n,
    ProgramSlot slot, {
    bool convert = true,
    bool markDeleted = false,
  }) {
    if (slot.danceId != null) {
      final dance = _danceForSlot(slot);
      if (dance == null) return l10n.programsDanceUnavailable;
      return slotDanceTitle(l10n, dance, markDeleted: markDeleted);
    }
    if (slot.isBreak) return l10n.programsBreakSlotLabel;
    final rawText = slot.text?.trim();
    final text =
        rawText == null ||
            (slot.danceId == null && slot.isPurgedDance != false) ||
            !convert ||
            !CanonicalDiscouragedTermsScope.of(context)
        ? rawText
        : widget.renderer.renderFreeTextWithCanonicalDiscouragedTerms(
            rawText,
            // A slot of text alone has no dance, so no form: contra's.
            _effectiveDialect(context, DanceForm.contra, strict: false),
          );
    if (text != null && text.isNotEmpty) return text;
    return l10n.performUntitledSlot;
  }

  /// [dialect], with lark and robin for the roles when [dance]'s
  /// choreographer asked for them (`dialectForDance`).
  Dialect _danceDialect(Dance dance, Dialect dialect) => dialectForDance(
    dialect,
    title: dance.title,
    authorNames: _authorNamesFor(dance),
  );

  List<String> _authorNamesFor(Dance dance) => _namesFor(dance.authorIds);

  /// The names of [dance]'s interpreters, resolved as its authors' are.
  List<String> _interpreterNamesFor(Dance dance) =>
      _namesFor(dance.interpreterIds);

  List<String> _namesFor(List<String> ids) => [
    for (final id in ids)
      if (widget.authorNameOverrides[id] ?? widget.data.choreographerNames[id]
          case final String name)
        name,
  ];

  Future<void> _openMetronomeSheet() {
    return showModalBottomSheet<void>(
      context: _stageContext,
      showDragHandle: true,
      builder: (_) => const SafeArea(child: TapTempoMetronome()),
      sheetAnimationStyle: AppMotion.styleFor(context),
    );
  }

  Future<void> _openJumpSheet() async {
    final target = await showModalBottomSheet<int>(
      context: _stageContext,
      showDragHandle: true,
      builder: (sheetContext) {
        final l10n = AppLocalizations.of(sheetContext);
        // The set-list numbers (GIG-10): dances only, so a break takes none
        // and the last number is the program's dance count.
        final numbers = Program.danceNumbersForSlots([
          for (final group in _groups) group.primary,
        ]);
        return SafeArea(
          child: ListView.builder(
            key: const ValueKey('perform-jump-list'),
            shrinkWrap: true,
            itemCount: _groups.length,
            itemBuilder: (context, index) {
              final group = _groups[index];
              final members = _membersOf(group);
              // Landing on a slot shows the card it last showed (#3084), so a
              // remembered alternate is named here: the row says what it
              // opens, under the planned dance's title and number (#3117 F8).
              final member = _selectedMember[index].clamp(
                0,
                members.length - 1,
              );
              final subtitle = member > 0
                  ? l10n.performJumpOpensAlternate(
                      member,
                      members.length - 1,
                      _slotLabel(l10n, members[member], markDeleted: true),
                    )
                  : members.length > 1
                  ? l10n.performAlternatesCount(members.length - 1)
                  : null;
              return ListTile(
                key: ValueKey('perform-jump-slot-$index'),
                leading: CircleAvatar(
                  child: numbers[index] == null
                      ? const Icon(Icons.horizontal_rule)
                      : Text('${numbers[index]}'),
                ),
                title: Text(_slotLabel(l10n, group.primary, markDeleted: true)),
                subtitle: subtitle == null ? null : Text(subtitle),
                selected: index == _groupIndex,
                onTap: () => Navigator.of(sheetContext).pop(index),
              );
            },
          ),
        );
      },
      sheetAnimationStyle: AppMotion.styleFor(context),
    );
    if (target != null && mounted) {
      setState(() {
        _groupIndex = target;
        _resetSlotTimer();
      });
      _announcePosition();
    }
  }

  /// The slot currently on screen (the selected member of the current group).
  ProgramSlot get _currentSlot {
    final members = _membersOf(_groups[_groupIndex]);
    return members[_selectedMember[_groupIndex].clamp(0, members.length - 1)];
  }

  /// Swaps in an edited [updated] program: recomputes grouping, keeps the view
  /// on the exact slot that was on screen (by id — the selected alternate too,
  /// not just its primary) so the caller keeps reading the same dance after a
  /// reorder/insert, and, unless [persist] is false, persists via
  /// [PerformProgramScreen.onProgramChanged].
  ///
  /// The per-slot timer keeps running while that slot is still on screen; it
  /// only resets when the previously visible slot is gone (e.g. removed), so
  /// timing (a 5.2 feature) is undisturbed by edits that leave it in place.
  void _applyProgram(Program updated, {String? announce, bool persist = true}) {
    final before = _program;
    final prevSlotId = _groups.isEmpty ? null : _currentSlot.id;
    setState(() {
      _program = updated;
      _groups = _program.grouped;
      _selectedMember = List<int>.filled(_groups.length, 0);
      final maxIndex = _groups.isEmpty ? 0 : _groups.length - 1;
      final found = prevSlotId == null ? null : _locateSlot(prevSlotId);
      if (found != null) {
        _groupIndex = found.group;
        _selectedMember[found.group] = found.member;
        // The same slot with another dance on it (a swap) is another card.
        if (_showWalkthrough &&
            _sizeIdentity(_currentSlot) != _walkthroughCard) {
          _closeWalkthrough();
        }
      } else {
        _groupIndex = _groupIndex.clamp(0, maxIndex);
        _resetSlotTimer();
      }
    });
    if (announce != null && mounted) {
      SemanticsService.sendAnnouncement(
        View.of(context),
        announce,
        Directionality.maybeOf(context) ?? TextDirection.ltr,
      );
    }
    final onChanged = widget.onProgramChanged;
    if (persist && onChanged != null) {
      // Read now: a refusal can arrive after this screen has closed.
      final messenger = ScaffoldMessenger.maybeOf(context);
      final refusedMessage = AppLocalizations.of(context).performSwapRefused;
      final write = onChanged(before, updated);
      _pendingPersist = write;
      unawaited(
        write.then((result) {
          if (result == null) return;
          if (result.refused) {
            _showRefused(
              updated,
              result.program,
              messenger: messenger,
              message: refusedMessage,
            );
          } else {
            _showNewerProgram(updated, result.program);
          }
        }),
      );
    }
  }

  /// Shows [newer], the stored program with the adjustment that produced
  /// [adjusted] applied, after that adjustment's write found the program had
  /// changed since Perform's copy was taken (GIG-6), and tells the caller.
  /// Adjustments made while the write was in flight stay applied on top.
  void _showNewerProgram(Program adjusted, Program newer) {
    if (!mounted) return;
    final shown = identical(_program, adjusted)
        ? newer
        : newer.copyWith(
            slots: renumberSlots(
              rebaseSlotEdits(
                before: adjusted.slots,
                after: _program.slots,
                onto: newer.slots,
              ),
            ),
          );
    // Already stored: the owner wrote it.
    _applyProgram(shown, persist: false);
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final message = l10n.performProgramChangedElsewhere;
    if (_undoable case final undoable?) {
      _showUndoPrompt(
        messenger,
        message: message,
        previous: undoable.previous,
        updated: undoable.updated,
      );
    } else {
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            key: const ValueKey('perform-program-changed-elsewhere'),
            content: Text(message),
          ),
        );
    }
  }

  /// Tells the caller that the owner refused to write the adjustment that
  /// produced [adjusted] ([PerformAdjustmentResult.refused]): another device
  /// changed the slots it touched, so it was not merged. [newer] is the
  /// program as stored, without it. Adjustments made since stay on screen,
  /// applied to [newer], until their own writes land or are refused in turn.
  ///
  /// No Undo is offered any more: the one showing may be this adjustment's,
  /// or a later one's built on it. After Perform has closed, the "Program
  /// adjusted" prompt is taken down and the message shown on [messenger].
  void _showRefused(
    Program adjusted,
    Program newer, {
    required ScaffoldMessengerState? messenger,
    required String message,
  }) {
    _undoable = null;
    final prompt = _undoPrompt;
    _undoPrompt = null;
    if (!mounted) {
      if (messenger == null || !messenger.mounted) return;
      // The root messenger is shared with the screen Perform was opened
      // from: take down only Perform's own prompt, and queue the message
      // behind whatever else is showing, on that screen's own messenger
      // where it has one, so it is not over that screen's buttons.
      prompt?.close();
      _messengerAfterExit(messenger).showSnackBar(
        SnackBar(
          key: const ValueKey('perform-swap-refused'),
          content: Text(message),
        ),
      );
      return;
    }
    final shown = identical(_program, adjusted)
        ? newer
        : newer.copyWith(
            slots: renumberSlots(
              rebaseSlotEdits(
                before: adjusted.slots,
                after: _program.slots,
                onto: newer.slots,
              ),
            ),
          );
    _applyProgram(shown, persist: false);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey('perform-swap-refused'),
          content: Text(message),
        ),
      );
  }

  /// Applies [updated] and offers a one-tap SnackBar undo restoring the
  /// pre-edit program (the app-wide undo pattern), persisting either way.
  void _applyWithUndo(
    Program updated, {
    required String message,
    required String announce,
  }) {
    final previous = _program;
    _undoable = (previous: previous, updated: updated);
    _applyProgram(updated, announce: announce);
    if (!mounted) return;
    _showUndoPrompt(
      ScaffoldMessenger.of(context),
      message: message,
      previous: previous,
      updated: updated,
    );
  }

  /// Offers the Undo of the adjustment that turned [previous] into [updated].
  void _showUndoPrompt(
    ScaffoldMessengerState messenger, {
    required String message,
    required Program previous,
    required Program updated,
  }) {
    final l10n = AppLocalizations.of(context);
    final accessible = MediaQuery.accessibleNavigationOf(context);
    _presentUndoPrompt(
      messenger,
      message: message,
      previous: previous,
      updated: updated,
      l10n: l10n,
      accessible: accessible,
    );
  }

  /// [_showUndoPrompt] with what it read from the context passed in, so the
  /// prompt can be shown again on another messenger after this screen has
  /// closed ([_showUndoPromptOn]).
  void _presentUndoPrompt(
    ScaffoldMessengerState messenger, {
    required String message,
    required Program previous,
    required Program updated,
    required AppLocalizations l10n,
    required bool accessible,
  }) {
    final unavailableMessage = l10n.performUndoNoLongerAvailable;
    final prompt = _undoPrompt = showUndoSnackBar(
      messenger,
      key: const ValueKey('perform-adjusted-undo'),
      message: message,
      undoLabel: l10n.commonUndo,
      undoFailedMessage: l10n.commonUndoFailed,
      accessibleNavigation: accessible,
      onUndo: () {
        // Pressed: this prompt is going out and is not shown again by an
        // exit that comes while it does ([_moveUndoPromptAfterExit]).
        _undoPrompt = null;
        // The snackbar lives on the app-root messenger, so it can outlive this
        // screen (PRF-03). After unmount there is no view to update, and the
        // program may have been edited since, so leave `setState`/`context`
        // alone and restore only if nothing changed (flows-1).
        if (!mounted) {
          if (widget.onProgramChanged == null) return;
          unawaited(
            _undoAfterExit(
              messenger: _messengerAfterExit(messenger),
              pendingPersist: _pendingPersist,
              previous: previous,
              adjusted: updated,
              restoreIfUnchanged: widget.restoreIfUnchanged,
              unavailableMessage: unavailableMessage,
            ),
          );
          return;
        }
        if (identical(_undoable?.updated, updated)) _undoable = null;
        // Undo only the adjustment's own change: a newer program shown since
        // (see [_showNewerProgram]) keeps what changed elsewhere.
        _applyProgram(
          _program.copyWith(
            slots: renumberSlots(
              rebaseSlotEdits(
                before: updated.slots,
                after: previous.slots,
                onto: _program.slots,
              ),
            ),
            updatedAt: DateTime.now().toUtc(),
          ),
          announce: l10n.performAdjustmentUndone,
        );
      },
    );
    _undoMessenger = messenger;
    _showUndoPromptOn = (target) => _presentUndoPrompt(
      target,
      message: message,
      previous: previous,
      updated: updated,
      l10n: l10n,
      accessible: accessible,
    );
    unawaited(
      prompt.closed.then((_) {
        if (!identical(_undoPrompt, prompt)) return;
        _undoPrompt = null;
        _undoable = null;
      }),
    );
  }

  /// Perform has closed with its Undo prompt still showing: move it to the
  /// messenger of the screen Perform was opened from
  /// ([PerformProgramScreen.afterExitMessenger]) when that is another
  /// messenger and still there, so the prompt is shown by the Scaffold that
  /// holds that screen's buttons and lifts them. A prompt closed since, or
  /// one whose screen has gone (the user left Perform for somewhere else),
  /// is left alone: it stays on the root messenger, as before. The prompt
  /// starts its time again on the new messenger.
  void _moveUndoPromptAfterExit() {
    final target = widget.afterExitMessenger;
    final prompt = _undoPrompt;
    final show = _showUndoPromptOn;
    if (target == null || prompt == null || show == null) return;
    if (identical(target, _undoMessenger)) return;
    // After this frame: closing and showing snackbars rebuilds scaffolds,
    // which the tree being torn down does not allow.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!target.mounted || !identical(_undoPrompt, prompt)) return;
      prompt.close();
      show(target);
    });
  }

  /// The "Program adjusted" Undo once Perform has closed: asks the owner to
  /// restore [previous] atomically if the program is still what [adjusted]
  /// left; otherwise leaves the program alone and says the undo is no longer
  /// available. Uses only values captured while mounted.
  static Future<void> _undoAfterExit({
    required ScaffoldMessengerState messenger,
    required Future<void> pendingPersist,
    required Program previous,
    required Program adjusted,
    required Future<bool> Function(Program previous, Program adjusted)?
    restoreIfUnchanged,
    required String unavailableMessage,
  }) async {
    var restored = false;
    try {
      // The adjustment's own write must land before the stored copy is
      // compared with it.
      await pendingPersist;
      restored =
          restoreIfUnchanged != null &&
          await restoreIfUnchanged(previous, adjusted);
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'perform_program_screen._undoAfterExit',
      );
    }
    if (restored) return;
    // Same idiom as the program screens' failed-undo message: replace the
    // spent prompt, then show the message on the next frame. A SnackBar is a
    // live region, so screen readers announce it.
    if (!messenger.mounted) return;
    messenger
      ..clearSnackBars()
      ..removeCurrentSnackBar();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!messenger.mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(unavailableMessage)));
    });
  }

  /// An ad-hoc note typed in the Adjust sheet and not yet added, shown again
  /// the next time the sheet opens. Kept in memory for the life of this
  /// screen only, never persisted; `''` once the note is added or the field is
  /// emptied (or holds only spaces).
  String _adjustNoteDraft = '';

  /// Opens the non-destructive "adjust" sheet (`docs/design/ux.md` §5) over the
  /// reading view. The sheet edits a working copy (reorder remaining slots,
  /// insert a dance from quick-search, add an ad-hoc note, mark the current slot
  /// performed) and hands back the edited program however it closes — Done,
  /// swipe down, barrier tap or Back; we then apply it live with undo. A sheet
  /// closed with no edits is a no-op.
  Future<void> _openAdjustSheet() async {
    // Build the picker's search enrichment from the full saved-dialect library
    // (presets + custom) so its search resolves saved-dialect vocabulary
    // regardless of the active dialect — parity with the main Collection
    // search. Passed as a param so it crosses the modal navigator boundary
    // (mirrors how `dialect` is threaded). A non-listening snapshot read: this
    // handler only needs the library's current state, not a rebuild dependency.
    final library = DialectLibraryScope.maybeControllerOf(context);
    final enrichment = SearchEnrichment.fromDialects(
      library?.all ?? const <Dialect>[],
    );
    // The sheet reports every edit as it happens (null once the edits cancel
    // out); [latest] keeps the last report so a sheet dismissed without Done
    // (swipe down, barrier tap, Back) still commits its edits rather than
    // discarding them. They
    // are applied with the same undo as Done, so keeping them is cheap to
    // reverse, while losing reorders made mid-gig is not.
    Program? latest;
    final opened = _program;
    final returned = await showModalBottomSheet<Program>(
      context: _stageContext,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => PerformAdjustSheet(
        onEdited: (program) => latest = program,
        noteDraft: _adjustNoteDraft,
        onNoteDraftChanged: (text) => _adjustNoteDraft = text,
        program: opened,
        currentGroupIndex: _groupIndex,
        currentSlotId: _currentSlot.id,
        data: widget.data,
        danceOverrides: widget.danceOverrides,
        authorNameOverrides: widget.authorNameOverrides,
        // The picker reads a query in the form of the dance on screen.
        dialect: _effectiveDialect(
          context,
          _danceForSlot(_currentSlot)?.form ?? DanceForm.contra,
        ),
        enrichment: enrichment,
        dialectForForm: (form) => _effectiveDialect(context, form),
      ),
      sheetAnimationStyle: AppMotion.styleFor(context),
    );
    final edited = returned ?? latest;
    if (edited == null || !mounted) return;
    // The program shown may have changed while the sheet was open (a newer
    // program from another device, or a refused adjustment taken back). The
    // sheet edited the program it opened with, so apply only its own edits,
    // onto the program now shown: applying [edited] whole would bring back
    // what was taken back and undo what came from elsewhere.
    // The same check the owner makes against the stored program
    // ([performAdjustmentStillApplies]) is made here against the program
    // shown: once rebased, the owner sees only the rebased edit, and could not
    // tell that, say, a performed mark made on one dance would land on
    // another.
    var adjusted = edited;
    if (!identical(_program, opened)) {
      final slots = renumberSlots(
        rebaseSlotEdits(
          before: opened.slots,
          after: edited.slots,
          onto: _program.slots,
        ),
      );
      // Already as shown (as the owner treats a write with nothing to do).
      if (listEquals(slots, renumberSlots(_program.slots))) return;
      if (!performAdjustmentStillApplies(
        before: opened.slots,
        after: edited.slots,
        onto: _program.slots,
      )) {
        // Nothing was applied or sent, so an Undo still on offer is an
        // earlier, saved adjustment's: offer it again with the message.
        final messenger = ScaffoldMessenger.of(context);
        final message = AppLocalizations.of(context).performSwapRefused;
        if (_undoable case final undoable?) {
          _showUndoPrompt(
            messenger,
            message: message,
            previous: undoable.previous,
            updated: undoable.updated,
          );
        } else {
          messenger
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(
                key: const ValueKey('perform-swap-refused'),
                content: Text(message),
              ),
            );
        }
        return;
      }
      adjusted = _program.copyWith(
        slots: slots,
        updatedAt: DateTime.now().toUtc(),
      );
    }
    final l10n = AppLocalizations.of(context);
    _applyWithUndo(
      adjusted,
      message: l10n.performProgramAdjustedSnack,
      announce: l10n.performProgramAdjustedAnnounce,
    );
  }

  @override
  Widget build(BuildContext context) {
    return buildPerformFullScreenShortcuts(
      child: LayoutBuilder(
        builder: (context, constraints) => _buildContent(
          context,
          // Collapse the AppBar's secondary actions into an overflow menu on
          // narrow widths (issue #433). LayoutBuilder reflects the actual
          // laid-out width even where MediaQuery does not (e.g. setSurfaceSize
          // in widget tests).
          wide: constraints.maxWidth >= AppBreakpoints.compact,
        ),
      ),
    );
  }

  /// The program's own dialect for a dance of [form], or `null` when it has
  /// none or its name does not resolve among [form]'s dialects. A program
  /// names its dialect, and each form has its own dialects, so the name is
  /// looked up in the library of the form of the dance on screen
  /// (`resolveProgramDialect`). Without a session pick, a `null` means Perform
  /// follows that form's active dialect.
  /// Listens to the library, so renaming or deleting the dialect while
  /// Perform is open takes effect live.
  Dialect? _programDialect(BuildContext context, DanceForm form) {
    final library = DialectLibraryScope.maybeOf(context);
    if (library == null) return null;
    return resolveProgramDialect(_program.dialectName, library.forForm(form));
  }

  /// The dialect Perform renders a dance of [form] with: the session pick,
  /// else the program's dialect, else [form]'s active dialect. The session
  /// pick and the program's dialect are names, each looked up among [form]'s
  /// dialects.
  /// [strict] keeps the existing `ActiveDialectScope.of` behaviour (throws
  /// without the scope) for the call sites that had it.
  Dialect _effectiveDialect(
    BuildContext context,
    DanceForm form, {
    bool strict = true,
  }) {
    final library = DialectLibraryScope.maybeOf(context)?.forForm(form);
    if (library != null) {
      final selected =
          resolveProgramDialect(_sessionDialectNames[form], library) ??
          _programDialect(context, form);
      if (selected != null) return selected;
    }
    return strict
        ? ActiveDialectScope.of(context).forForm(form)
        : (ActiveDialectScope.maybeOf(context) ?? DialectsByForm.defaults)
              .forForm(form);
  }

  /// The program title's type: the AppBar's usual `titleLarge` metrics, with no
  /// colour, so the AppBar's own foreground colour (from whichever theme is
  /// active) applies.
  TextStyle _programTitleStyle(BuildContext context) {
    final base = Theme.of(context).textTheme.titleLarge;
    return TextStyle(
      fontSize: base?.fontSize ?? 22,
      height: base?.height ?? 1.27,
      fontWeight: base?.fontWeight,
      letterSpacing: base?.letterSpacing,
    );
  }

  /// The title's text scaler: the system's, capped like the footer at
  /// [kPerformChromeMaxTextScale].
  TextScaler _chromeScaler(BuildContext context) => MediaQuery.textScalerOf(
    context,
  ).clamp(maxScaleFactor: kPerformChromeMaxTextScale);

  /// Tall enough for two lines of the program title, and never shorter than
  /// the standard toolbar. At the default text size two lines fit the standard
  /// toolbar exactly, so it grows only with a larger text setting.
  double _toolbarHeight(BuildContext context) {
    final style = _programTitleStyle(context);
    final line = _chromeScaler(context).scale(style.fontSize!) * style.height!;
    return math.max(kToolbarHeight, 2 * line);
  }

  /// The program title in the AppBar. It wraps onto a second line rather than
  /// truncating after a dozen characters on a phone (a 390 pt
  /// screen showed only "Glen Echo Fr…"), and ellipsizes only beyond that.
  Widget _buildProgramTitle(BuildContext context) {
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: _chromeScaler(context)),
      child: Text(
        widget.program.title,
        key: const ValueKey('perform-program-title'),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        softWrap: true,
        style: _programTitleStyle(context),
      ),
    );
  }

  Widget _buildContent(BuildContext context, {required bool wide}) {
    final l10n = AppLocalizations.of(context);
    if (_groups.isEmpty) {
      // Defensive: the entry point hides the affordance for an empty program,
      // so this should not normally be reached. The exit is still guarded so a
      // directly constructed empty screen honors the same contract (#434).
      return PerformStageTheme(
        enabled: _stageMode,
        child: _guardExit(
          child: Scaffold(
            key: _stageKey,
            appBar: AppBar(
              leading: IconButton(
                key: const ValueKey('perform-program-exit'),
                tooltip: l10n.performExitTooltip,
                icon: const Icon(Icons.close),
                onPressed: _confirmAndExit,
              ),
              toolbarHeight: _toolbarHeight(context),
              title: _buildProgramTitle(context),
            ),
            body: Center(child: Text(l10n.performNoSlots)),
          ),
        ),
      );
    }

    final group = _groups[_groupIndex];
    final members = _membersOf(group);
    final hasAlternates = members.length > 1;
    final memberIndex = _selectedMember[_groupIndex].clamp(
      0,
      members.length - 1,
    );
    final slot = members[memberIndex];
    final sizeIdentity = _sizeIdentity(slot);
    _sizes.select(sizeIdentity);
    final usesAutoSize = _autoSize && !slot.isBreak;
    final fitting =
        _autoSize && (slot.isBreak || _sizes.overrideFor(sizeIdentity) == null);
    final canIncrease = !usesAutoSize || _sizes.current != null;
    final canDecrease = usesAutoSize
        ? _sizes.current != null &&
              _sizes.current!.scale > _sizes.current!.minimum + 1e-9
        : _textScale - kPerformScaleStep >= kPerformMinScale - 1e-9;
    void setFit(bool value) => setState(() {
      _autoSizeUserSet = true;
      _autoSize = value;
      if (value) {
        _sizes.fit();
        // From here the card is auto-sizing, so a size chosen while the
        // walkthrough stays open is undone when it closes (#3117 F7).
        if (_showWalkthrough) _walkthroughFitIdentity = sizeIdentity;
      }
    });
    final activeDance = _danceForSlot(slot);
    final hasWalkthrough = _slotHasWalkthrough(slot);
    // The dance on screen reads in its own form's dialect; a slot of text
    // alone, with no dance, in contra's.
    final form = activeDance?.form ?? DanceForm.contra;
    final dialect = _effectiveDialect(context, form);
    final fitSlots = _program.slots.where((slot) => !slot.isBreak).toList();

    return ColourDanceTheme(
      title: _slotLabel(l10n, slot),
      child: PerformStageTheme(
        enabled: _stageMode,
        child: _guardExit(
          child: Scaffold(
            key: _stageKey,
            appBar: AppBar(
              leading: IconButton(
                key: const ValueKey('perform-program-exit'),
                tooltip: l10n.performExitTooltip,
                icon: const Icon(Icons.close),
                onPressed: _confirmAndExit,
              ),
              toolbarHeight: _toolbarHeight(context),
              title: _buildProgramTitle(context),
              // Responsive AppBar actions (issue #433): the full set shows
              // inline on tablets/large windows; on narrow phones the secondary
              // controls collapse into a "More actions" overflow so the toolbar
              // can't RenderFlex-overflow at 360–430px. The stage-mode toggle
              // (and the per-gig dialect quick-switch) stay inline.
              actions: buildPerformAppBarActions(
                wide: wide,
                leadingPrimary: DialectQuickSwitch(
                  form: form,
                  selectedName: dialect.name,
                  onSelected: (name) =>
                      setState(() => _sessionDialectNames[form] = name),
                ),
                secondaryInline: [
                  IconButton(
                    key: const ValueKey('perform-adjust'),
                    tooltip: l10n.performAdjustProgram,
                    icon: const Icon(Icons.tune),
                    onPressed: _openAdjustSheet,
                  ),
                  IconButton(
                    key: const ValueKey('perform-jump'),
                    tooltip: l10n.performJumpToSlot,
                    icon: const Icon(Icons.list),
                    onPressed: _openJumpSheet,
                  ),
                  IconButton(
                    key: const ValueKey('perform-metronome'),
                    tooltip: l10n.performTapTempo,
                    icon: const Icon(Icons.av_timer),
                    onPressed: _openMetronomeSheet,
                  ),
                  if (hasWalkthrough)
                    IconButton(
                      key: const ValueKey('perform-walkthrough-toggle'),
                      tooltip: l10n.performShowWalkthrough,
                      isSelected: _showWalkthrough,
                      icon: const Icon(Icons.menu_book_outlined),
                      selectedIcon: const Icon(Icons.menu_book),
                      onPressed: _toggleWalkthrough,
                    ),
                  if (hasAlternates)
                    IconButton(
                      key: const ValueKey('perform-alt-swap'),
                      tooltip: l10n.performShowAlternate,
                      icon: const Icon(Icons.swap_horiz),
                      onPressed: _swapAlternate,
                    ),
                  ...performFullScreenInlineActions,
                  PerformSizeControls(
                    canDecrease: canDecrease,
                    canIncrease: canIncrease,
                    onDecrease: _decreaseTextSize,
                    onIncrease: _increaseTextSize,
                  ),
                  PerformAutoSizeToggle(autoSizeOn: fitting, onChanged: setFit),
                ],
                overflowActions: [
                  PerformMenuAction(
                    menuKey: const ValueKey('perform-adjust-menu'),
                    icon: Icons.tune,
                    label: l10n.performAdjustProgram,
                    onSelected: _openAdjustSheet,
                  ),
                  PerformMenuAction(
                    menuKey: const ValueKey('perform-jump-menu'),
                    icon: Icons.list,
                    label: l10n.performJumpToSlot,
                    onSelected: _openJumpSheet,
                  ),
                  PerformMenuAction(
                    menuKey: const ValueKey('perform-metronome-menu'),
                    icon: Icons.av_timer,
                    label: l10n.performTapTempo,
                    onSelected: _openMetronomeSheet,
                  ),
                  if (hasWalkthrough)
                    PerformMenuAction(
                      menuKey: const ValueKey(
                        'perform-walkthrough-toggle-menu',
                      ),
                      icon: Icons.menu_book,
                      label: l10n.performShowWalkthrough,
                      toggledOn: _showWalkthrough,
                      onSelected: _toggleWalkthrough,
                    ),
                  if (hasAlternates)
                    PerformMenuAction(
                      menuKey: const ValueKey('perform-alt-swap-menu'),
                      icon: Icons.swap_horiz,
                      label: l10n.performShowAlternate,
                      onSelected: _swapAlternate,
                    ),
                  ...performFullScreenMenuActions,
                  PerformMenuAction(
                    menuKey: const ValueKey('decrease-text-size-menu'),
                    icon: Icons.text_decrease,
                    label: l10n.performDecreaseTextSize,
                    onSelected: _decreaseTextSize,
                    enabled: canDecrease,
                  ),
                  PerformMenuAction(
                    menuKey: const ValueKey('increase-text-size-menu'),
                    icon: Icons.text_increase,
                    label: l10n.performIncreaseTextSize,
                    onSelected: _increaseTextSize,
                    enabled: canIncrease,
                  ),
                  PerformMenuAction(
                    menuKey: const ValueKey('perform-autosize-toggle-menu'),
                    icon: Icons.fit_screen,
                    label: l10n.performAutoSizeMenuLabel,
                    toggledOn: fitting,
                    onSelected: () => setFit(!fitting),
                  ),
                ],
                trailingPrimary: PerformStageToggle(
                  stageOn: _stageMode,
                  onChanged: (value) {
                    setState(() {
                      _stageModeUserSet = true;
                      _stageMode = value;
                    });
                    _persistStageMode();
                  },
                ),
              ),
            ),
            body: CallbackShortcuts(
              // While the walkthrough overlay is open, the slot keys still
              // change slot, closing it, as the footer buttons do (#3117 F6);
              // taps on the card, the edge zones included, only close it. The vertical keys first read the
              // walkthrough to its end, as they read a long card; ←/→ change
              // slot at once (bound, too, at the first and last slot: left
              // unbound they would reach the framework's default scroll
              // action, which asserts when the card and the overlay both hold
              // a scroll position). Escape closes the overlay wherever the
              // focus is in the view, toolbar included
              // ([closePerformOverlay]).
              bindings: _showWalkthrough && hasWalkthrough
                  ? <ShortcutActivator, VoidCallback>{
                      const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                          _readWalkthroughOrMove(1),
                      const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                          _readWalkthroughOrMove(-1),
                      const SingleActivator(LogicalKeyboardKey.pageDown): () =>
                          _readWalkthroughOrMove(1, page: true),
                      const SingleActivator(LogicalKeyboardKey.pageUp): () =>
                          _readWalkthroughOrMove(-1, page: true),
                      const SingleActivator(LogicalKeyboardKey.arrowRight):
                          _goNext,
                      const SingleActivator(LogicalKeyboardKey.arrowLeft):
                          _goPrev,
                    }
                  : <ShortcutActivator, VoidCallback>{
                      const SingleActivator(LogicalKeyboardKey.arrowRight):
                          _goNext,
                      const SingleActivator(LogicalKeyboardKey.arrowDown):
                          _scrollCardOrGoNext,
                      const SingleActivator(LogicalKeyboardKey.pageDown):
                          _scrollCardOrGoNext,
                      const SingleActivator(LogicalKeyboardKey.arrowLeft):
                          _goPrev,
                      const SingleActivator(LogicalKeyboardKey.arrowUp):
                          _scrollCardOrGoPrev,
                      const SingleActivator(LogicalKeyboardKey.pageUp):
                          _scrollCardOrGoPrev,
                    },
              child: Focus(
                focusNode: _focusNode,
                autofocus: true,
                child: SafeArea(
                  child: Stack(
                    children: [
                      if (_autoSize)
                        Positioned.fill(
                          child: PerformFitPrewarm(
                            count: fitSlots.length,
                            revision: (
                              _program,
                              ActiveDialectScope.of(context),
                              dialect,
                              _showProgramSlotCallerNotes,
                              widget.danceOverrides,
                              widget.data,
                              Object.hashAll([
                                for (final form in DanceForm.values)
                                  _effectiveDialect(context, form),
                              ]),
                            ),
                            builder: (index, onReady) {
                              final pending = fitSlots[index];
                              return _buildCard(
                                pending,
                                _effectiveDialect(
                                  context,
                                  _danceForSlot(pending)?.form ??
                                      DanceForm.contra,
                                ),
                                prewarm: true,
                                onReady: onReady,
                              );
                            },
                          ),
                        ),
                      Positioned.fill(
                        child: LayoutBuilder(
                          builder: (context, constraints) => Column(
                            children: [
                              if (_resumeNotice != null)
                                ConstrainedBox(
                                  // Never more than this share of the card
                                  // area, so at large text the card stays
                                  // readable; a longer notice scrolls
                                  // within it.
                                  constraints: BoxConstraints(
                                    maxHeight:
                                        constraints.maxHeight *
                                        _resumeNoticeMaxShare,
                                  ),
                                  child: Builder(builder: _buildResumeNotice),
                                ),
                              Expanded(
                                child: KeyedSubtree(
                                  key: ValueKey(('perform-card', slot.id)),
                                  child: _buildCard(slot, dialect),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      ..._buildEdgeZones(),
                      // The walkthrough overlay sits ABOVE the edge hit zones:
                      // while it is open no tap reaches the layer beneath it,
                      // so a tap outside its panel, on an edge too, only
                      // closes it; the keys still change slot (the
                      // maintainer's decision of 2026-12-18, superseding F6's
                      // edge taps:
                      // https://github.com/ibanner56/CallersCompendium/issues/3117#issuecomment-7853425501). It is a sibling of the card —
                      // never routed through its `_FitToHeight` — so it can't
                      // shrink the notation (#370).
                      if (_showWalkthrough && hasWalkthrough)
                        Positioned.fill(
                          child: PerformWalkthroughOverlay(
                            walkthrough: activeDance!.walkthrough,
                            renderer: widget.renderer,
                            dialect: _danceDialect(activeDance, dialect),
                            onClose: _toggleWalkthrough,
                            textScale: usesAutoSize
                                ? _sizes.current?.scale ??
                                      _sizes.overrideFor(sizeIdentity) ??
                                      1.0
                                : _textScale,
                            scrollController: _walkthroughScroll,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            bottomNavigationBar: _buildFooter(slot),
          ),
        ),
      ),
    );
  }

  /// Giant edge hit zones (>=44pt) for touch/mouse. Accessibility and keyboard
  /// use go through the prev/next buttons, so these are excluded from
  /// semantics to avoid double-announcing. The open walkthrough's barrier
  /// covers them.
  List<Widget> _buildEdgeZones() => [
    Positioned(
      left: 0,
      top: 0,
      bottom: 0,
      width: kPerformEdgeZoneWidth,
      child: ExcludeSemantics(
        child: GestureDetector(
          key: const ValueKey('perform-edge-prev'),
          behavior: HitTestBehavior.translucent,
          onTap: _hasPrev ? _goPrev : null,
        ),
      ),
    ),
    Positioned(
      right: 0,
      top: 0,
      bottom: 0,
      width: kPerformEdgeZoneWidth,
      child: ExcludeSemantics(
        child: GestureDetector(
          key: const ValueKey('perform-edge-next'),
          behavior: HitTestBehavior.translucent,
          onTap: _hasNext ? _goNext : null,
        ),
      ),
    ),
  ];

  /// The program footer: pause, previous, the position and timing readout,
  /// next. It is chrome, so it follows the system text size only up to
  /// [kPerformChromeMaxTextScale]: at an accessibility
  /// size it no longer grows to triple height and squeezes the card the caller
  /// is reading.
  Widget _buildFooter(ProgramSlot slot) {
    final l10n = AppLocalizations.of(context);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: kPerformChromeMaxTextScale,
      child: Builder(
        builder: (context) => BottomAppBar(
          // Grow with the (capped) system text size (A11Y-01): the fixed
          // 80 px bar cannot hold the position + timing lines at large
          // scales. With the dance-start toggle showing, never shorter than
          // the toggle and its wrapped caption, so a font or translation
          // that wraps the caption onto one more line grows the bar rather
          // than overflowing it. With the app's fonts that is never more
          // than the text-size rule asks for.
          height: math.max(
            math.max(80.0, MediaQuery.textScalerOf(context).scale(80)),
            _hasSeparateWalkthrough(slot)
                ? _danceStartHeight(context) + 2 * AppSpacing.xs
                : 0,
          ),
          // 8 px above and below rather than Material's 12, so the
          // dance-start toggle's "Timing only" caption fits under its 44 px
          // target (#3130) without a taller bar. Everything else in the
          // row is centred, so it sits where it did.
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            children: [
              _buildPauseButton(),
              IconButton(
                key: const ValueKey('perform-prev'),
                tooltip: l10n.performPreviousSlot,
                icon: const Icon(Icons.chevron_left),
                onPressed: _hasPrev ? _goPrev : null,
              ),
              Expanded(
                child: Center(
                  child: Builder(
                    // Resolve the text style from a context *below*
                    // [PerformStageTheme] so the labels pick up the stage
                    // theme's on-surface color (readable on the dark
                    // BottomAppBar) when stage mode is on, rather than the
                    // outer ambient theme.
                    builder: (context) {
                      final textTheme = Theme.of(context).textTheme;
                      // Each line scales down to the available width on its
                      // own, so a long timing line (labels, planned minutes)
                      // on a narrow phone never shrinks the position above
                      // it. The outer FittedBox is only the fallback for a
                      // height beyond the capped bar; the width it would
                      // otherwise leave unbounded is pinned to the slot's.
                      final readout = LayoutBuilder(
                        builder: (context, constraints) => FittedBox(
                          fit: BoxFit.scaleDown,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: constraints.maxWidth,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildPosition(l10n, textTheme),
                                const SizedBox(height: 2),
                                _buildTimingLine(slot, textTheme),
                              ],
                            ),
                          ),
                        ),
                      );
                      if (!_hasSeparateWalkthrough(slot)) {
                        return readout;
                      }
                      // The dance-start toggle sits *outside* both
                      // [FittedBox]es (this one and the one inside
                      // [_buildTimingLine]) so the readout's narrow-phone
                      // scale-down (issue #433) can never shrink it below
                      // its 44px tap target (issue #1659).
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(child: readout),
                          const SizedBox(width: 4),
                          _buildDanceStartButton(context),
                        ],
                      );
                    },
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('perform-next'),
                tooltip: l10n.performNextSlot,
                icon: const Icon(Icons.chevron_right),
                onPressed: _hasNext ? _goNext : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The footer's position line: "Slot 2 of 9", naming the alternate while
  /// one is showing ("Slot 2 of 9 · alternate 2 of 2", #3084) so a temporary
  /// Show alternate is never mistaken for the planned dance. At a large text
  /// size on a narrow phone the line scales down to fit, as the timing line
  /// under it does (the maintainer's decision, 2026-12-17).
  Widget _buildPosition(AppLocalizations l10n, TextTheme textTheme) =>
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          _positionLabel(l10n),
          key: const ValueKey('perform-position'),
          style: textTheme.titleMedium,
        ),
      );

  /// The text of [_resumeNotice], naming the slot as the footer does.
  String _resumeNoticeText(AppLocalizations l10n) {
    final slot = _groupIndex + 1;
    return switch (_resumeNotice!) {
      _ResumeNotice.danceChanged => l10n.performResumeDanceChanged(slot),
      _ResumeNotice.slotChanged => l10n.performResumeSlotChanged(slot),
      _ResumeNotice.slotRemoved => l10n.performResumeSlotRemoved(slot),
    };
  }

  /// The largest share of the card area the resume notice may take before it
  /// scrolls within itself.
  static const double _resumeNoticeMaxShare = 0.4;

  /// Why the card did not resume as it was left (#3084): inline above the
  /// card, with nothing to dismiss, until the caller moves on. Announced once
  /// from [initState]; here it is ordinary text a screen reader can reach.
  /// At large text it can outgrow its share of the card area
  /// ([_resumeNoticeMaxShare]); it then scrolls, with its scrollbar showing.
  /// [context] sits below the stage theme so the colours follow it.
  Widget _buildResumeNotice(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final ext = AppThemeExtension.of(context);
    // The app's keyboard focus ring, drawn just outside the banner with a gap,
    // so it reads against the surface round the banner whatever the banner's
    // own colour. Its space is kept when unfocused, so focus moves nothing.
    final ring = ext.focusRingWidth;
    // The ring's width plus the gap inside it.
    final outset = ring + AppSpacing.xxxs;
    final colors = performResumeNoticeColors(scheme);
    final banner = DecoratedBox(
      key: const ValueKey('perform-resume-notice'),
      decoration: BoxDecoration(
        color: colors.fill,
        border: Border.all(color: colors.border),
        borderRadius: AppShapes.borderRadiusMedium,
      ),
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (notification) {
          final scrolls = notification.metrics.maxScrollExtent > 0;
          if (scrolls != _resumeNoticeScrolls) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              setState(() => _resumeNoticeScrolls = scrolls);
              // It fits again (a rotation, say): no longer a focus stop.
              if (!scrolls && _resumeNoticeFocus.hasFocus) {
                _focusNode.requestFocus();
              }
            });
          }
          return false;
        },
        child: Scrollbar(
          controller: _resumeNoticeScroll,
          thumbVisibility: true,
          child: SingleChildScrollView(
            controller: _resumeNoticeScroll,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: colors.foreground),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    _resumeNoticeText(AppLocalizations.of(context)),
                    style: textTheme.bodyLarge?.copyWith(
                      color: colors.foreground,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md - outset,
        AppSpacing.xs - outset,
        AppSpacing.md - outset,
        0,
      ),
      child: Focus(
        focusNode: _resumeNoticeFocus,
        canRequestFocus: _resumeNoticeScrolls,
        skipTraversal: !_resumeNoticeScrolls,
        onKeyEvent: _onResumeNoticeKey,
        onFocusChange: (focused) =>
            setState(() => _resumeNoticeFocused = focused),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(
              AppShapes.radiusMedium + outset,
            ),
            border: Border.all(
              color: _resumeNoticeFocused ? ext.focusRing : Colors.transparent,
              width: ring,
            ),
          ),
          // The border is drawn inside this box: pad by its width and the
          // gap, so the banner sits where it would without the ring.
          child: Padding(padding: EdgeInsets.all(outset), child: banner),
        ),
      ),
    );
  }

  /// Pause/resume for the ephemeral timers. A single AT node carrying button
  /// role, name, tap action, and toggled (paused) state — same pattern as the
  /// stage toggle — so a caller who gets interrupted can freeze the clock.
  Widget _buildPauseButton() {
    final l10n = AppLocalizations.of(context);
    final tooltip = _paused
        ? l10n.performResumeTimers
        : l10n.performPauseTimers;
    return MergeSemantics(
      child: Semantics(
        toggled: _paused,
        child: IconButton(
          key: const ValueKey('perform-timer-pause'),
          tooltip: tooltip,
          isSelected: _paused,
          icon: const Icon(Icons.pause),
          selectedIcon: const Icon(Icons.play_arrow),
          onPressed: _togglePause,
        ),
      ),
    );
  }

  /// Whether [slot] has a separate walkthrough duration, which is what offers
  /// the dance-start toggle (issue #1659). Zero minutes is "no walkthrough",
  /// matching the automatic walkthrough-complete cue's own gate.
  static bool _hasSeparateWalkthrough(ProgramSlot slot) =>
      (slot.walkthroughMinutes ?? 0) > 0;

  /// The caption's widest line: one line at the usual size, wrapping at a
  /// large one rather than taking the readout's width.
  static const double _danceStartCaptionMaxWidth = 88;

  /// The height [_buildDanceStartButton] lays out to under [context]'s text
  /// size: the 44 px target and the caption as it wraps. The caption is
  /// measured as its [Text] draws it: the ambient [DefaultTextStyle] merged
  /// with the caption's style, bold when the platform asks for bold text
  /// ([MediaQuery.boldTextOf]), and in the app's locale.
  double _danceStartHeight(BuildContext context) {
    final ambient = DefaultTextStyle.of(context);
    var style = ambient.style.merge(Theme.of(context).textTheme.labelSmall);
    if (MediaQuery.boldTextOf(context)) {
      style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    final painter = TextPainter(
      text: TextSpan(
        text: AppLocalizations.of(context).performDanceStartCaption,
        style: style,
      ),
      textAlign: TextAlign.center,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      textHeightBehavior: ambient.textHeightBehavior,
      locale: Localizations.maybeLocaleOf(context),
    )..layout(maxWidth: _danceStartCaptionMaxWidth);
    final height = painter.height;
    painter.dispose();
    return 44 + height;
  }

  /// Icon-only, 44px round toggle that marks the walkthrough as ended and the
  /// dance as started (issue #1659). Pressed state is never colour-only: the
  /// glyph goes outlined → filled, the tooltip/label flips, and the state is
  /// exposed as toggled — same single-node pattern as [_buildPauseButton].
  /// [context] must sit below the stage theme so the colours follow it.
  ///
  /// A "Timing only" caption under it says the mark changes nothing but this
  /// slot's timing cues (#3130). A screen reader hears it as the button's hint,
  /// after its name (the tooltip), on the button's one stop; the visible text
  /// is excluded so it is not a second stop. It wraps, never truncates, within
  /// a fixed width. It is wider than the button, so on a narrow phone the
  /// readout beside it scales down to make room.
  Widget _buildDanceStartButton(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final marked = _walkthroughEndedAt != null;
    return MergeSemantics(
      child: Semantics(
        toggled: marked,
        hint: l10n.performDanceStartCaption,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: const ValueKey('perform-dance-start'),
              tooltip: marked
                  ? l10n.performDanceStartUsed
                  : l10n.performDanceStartUnused,
              isSelected: marked,
              icon: const Icon(Icons.music_note_outlined),
              selectedIcon: const Icon(Icons.music_note),
              style:
                  IconButton.styleFrom(
                    fixedSize: const Size(44, 44),
                    minimumSize: const Size(44, 44),
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: const CircleBorder(),
                    foregroundColor: marked
                        ? scheme.onTertiary
                        : scheme.onSurface,
                    backgroundColor: marked
                        ? scheme.tertiary
                        : Colors.transparent,
                    side: marked ? null : BorderSide(color: scheme.outline),
                  ).copyWith(
                    overlayColor: (marked
                        ? StateFills.solid(
                            scheme,
                            background: scheme.tertiary,
                            text: scheme.onTertiary,
                          ).overlay
                        : IconButtonTheme.of(context).style?.overlayColor),
                  ),
              onPressed: _toggleDanceStart,
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: _danceStartCaptionMaxWidth,
              ),
              child: ExcludeSemantics(
                child: Text(
                  l10n.performDanceStartCaption,
                  key: const ValueKey('perform-dance-start-caption'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The running program clock, per-slot elapsed, and (when present) the
  /// split planned slot timing with walkthrough-transition and over-run cues.
  ///
  /// Only this line rebuilds on each per-second refresh: a [ValueListenableBuilder] listens
  /// to [_elapsed] so the clock/elapsed text updates without rebuilding the
  /// card/figures (which would re-run `deriveSections`/`renderSummary` per
  /// figure every second).
  ///
  /// AT reading is deliberately *on demand*: the whole line is one
  /// [Semantics] node with a composed [label] that a screen reader voices when
  /// focused, wrapping [ExcludeSemantics] visuals. A per-second live region
  /// would spam AT, so the value is read at focus time instead of on every tick.
  Widget _buildTimingLine(ProgramSlot slot, TextTheme textTheme) {
    final l10n = AppLocalizations.of(context);
    final walkthroughMinutes = slot.walkthroughMinutes;
    final danceMinutes = slot.danceMinutes;
    final plannedTotalMinutes = slot.plannedTotalMinutes;
    final style = textTheme.bodyMedium;
    // The labels read as captions to the times beside them.
    final labelStyle = textTheme.labelMedium;

    return ValueListenableBuilder<int>(
      valueListenable: _elapsed,
      builder: (context, elapsed, _) {
        final slotElapsed = _slotElapsedFrom(elapsed);
        // A manual dance-start mark (issue #1659) replaces the clock-derived
        // thresholds for this slot only: "walkthrough complete" follows the
        // mark and "over" is measured from the mark plus the dance minutes.
        // Unmarked slots keep exactly the elapsed-time rules.
        final mark = _walkthroughEndedAt;
        final isOver =
            danceMinutes != null &&
            (mark == null
                ? slotElapsed > ((walkthroughMinutes ?? 0) + danceMinutes) * 60
                : slotElapsed > mark + danceMinutes * 60);
        final walkthroughComplete =
            !isOver &&
            (mark != null ||
                (walkthroughMinutes != null &&
                    walkthroughMinutes > 0 &&
                    slotElapsed > walkthroughMinutes * 60));
        // Expected-vs-actual: the slot time the walkthrough ended at against
        // its planned minutes.
        final plannedWalkthroughSeconds = (walkthroughMinutes ?? 0) * 60;
        final markDelta = mark == null ? 0 : mark - plannedWalkthroughSeconds;
        final markDirection = markDelta > 0
            ? 'over'
            : markDelta < 0
            ? 'under'
            : 'on';

        final label = l10n.performTimingSemantic(
          _formatDuration(elapsed),
          _formatDuration(slotElapsed),
          plannedTotalMinutes != null ? 'yes' : 'no',
          plannedTotalMinutes ?? 0,
          walkthroughMinutes ?? 0,
          danceMinutes ?? 0,
          walkthroughComplete ? 'yes' : 'no',
          isOver ? 'yes' : 'no',
          _paused ? 'yes' : 'no',
          mark != null ? 'yes' : 'no',
          _formatDuration(mark ?? 0),
          markDirection,
          _formatDuration(markDelta.abs()),
        );

        return Semantics(
          label: label,
          child: ExcludeSemantics(
            // On a phone the readout is much wider than its slot in the bottom
            // bar: at 390 dp it scales to under half its size (measured in a
            // widget test with the bundled fonts and a "3 + 5" split), so it
            // scales down to fit rather than RenderFlex-overflow (issue #433).
            // It renders at natural size at 900 dp. Keep the split short
            // ([AppLocalizations.performPlannedSplit]): each added word costs
            // phone legibility here.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Each clock carries a short visible label: two bare "0:04"
                  // readouts gave no hint which timed the evening and which
                  // the dance. The words match the semantic label above
                  // ("Program time …, slot time …"), and replace the generic
                  // timer icon, which said only that these are clocks.
                  Text(
                    l10n.performProgramClockLabel,
                    key: const ValueKey('perform-clock-label'),
                    style: labelStyle,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _formatDuration(elapsed),
                    key: const ValueKey('perform-clock'),
                    style: style,
                  ),
                  Text('  ·  ', style: style),
                  Text(
                    l10n.performSlotClockLabel,
                    key: const ValueKey('perform-slot-elapsed-label'),
                    style: labelStyle,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _formatDuration(slotElapsed),
                    key: const ValueKey('perform-slot-elapsed'),
                    style: style,
                  ),
                  if (plannedTotalMinutes != null) ...[
                    Text('  ·  ', style: style),
                    Text(
                      l10n.performPlannedSplit(
                        plannedTotalMinutes,
                        walkthroughMinutes ?? 0,
                        danceMinutes ?? 0,
                      ),
                      key: const ValueKey('perform-planned'),
                      style: style,
                    ),
                    if (mark != null) ...[
                      Text('  ·  ', style: style),
                      Text(
                        l10n.performWalkthroughActual(
                          _formatDuration(mark),
                          markDirection,
                          _formatDuration(markDelta.abs()),
                        ),
                        key: const ValueKey('perform-walkthrough-actual'),
                        style: style,
                      ),
                    ],
                    if (walkthroughComplete) ...[
                      const SizedBox(width: 4),
                      const Icon(Icons.directions_run, size: 16),
                      Text(
                        l10n.performWalkthroughCompleteSuffix,
                        key: const ValueKey('perform-walkthrough-complete'),
                        style: style,
                      ),
                    ],
                    if (isOver) ...[
                      const SizedBox(width: 4),
                      const Icon(Icons.timelapse, size: 16),
                      Text(
                        l10n.performOverSuffix,
                        key: const ValueKey('perform-over'),
                        style: style,
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCard(
    ProgramSlot slot,
    Dialect dialect, {
    bool prewarm = false,
    ValueChanged<PerformScale>? onReady,
  }) {
    final identity = _sizeIdentity(slot);
    final override = prewarm ? null : _sizes.overrideFor(identity);
    void report(PerformScale? value) {
      if (prewarm) {
        if (value != null) onReady?.call(value);
      } else if (mounted && _sizes.report(identity, value)) {
        setState(() {});
      }
    }

    if (slot.isBreak) {
      return PerformBreakCard(
        textScale: _textScale,
        scrollController: _cardScroll,
      );
    }
    if (slot.danceId != null) {
      var dance = _danceForSlot(slot);
      if (dance != null) {
        // From the dance's own title, before a deleted mark is added to it.
        // A figure the dance borrows from another form is named by that
        // form's active dialect, even when the program or the session picks
        // this one by name (ADR-010 §4.7; the maintainer's decision of
        // 13 December 2026, §9 step 2).
        final danceDialect = _danceDialect(
          dance,
          (ActiveDialectScope.maybeOf(context) ?? DialectsByForm.defaults)
              .wordingWith(dialect, dance.form),
        );
        // A soft-deleted dance keeps its figures but says so in its title.
        if (dance.isDeleted) {
          dance = dance.copyWith(
            title: slotDanceTitle(
              AppLocalizations.of(context),
              dance,
              markDeleted: true,
            ),
          );
        }
        return PerformCard(
          dance: dance,
          callerNote: _showProgramSlotCallerNotes == true ? slot.text : null,
          renderer: widget.renderer,
          dialect: danceDialect,
          // The slot's note is the program's, not the dance's: it keeps the
          // reader's dialect, as the summary and exports do.
          callerNoteDialect: dialect,
          textScale: _textScale,
          autoSize: prewarm || _autoSize,
          scaleOverride: override,
          onScaleChanged: report,
          authorNames: _authorNamesFor(dance),
          interpreterNames: _interpreterNamesFor(dance),
          difficultyLevel: _difficultyLevelFor(dance),
          fitScaleCache: _fitScaleCache,
          scrollController: prewarm ? null : _cardScroll,
          // A dance in Recently deleted names no form, as in the builder.
          showForm: _mixesForms && !dance.isDeleted,
          // Disabled while the overlay is open, so only one control opens or
          // closes it at a time without the card's height changing. Focus
          // returns to the body, as the single-dance screen does.
          walkthroughOpen: _showWalkthrough,
          edgeInset: kPerformEdgeZoneWidth,
          onShowWalkthrough: () {
            _toggleWalkthrough();
            _focusNode.requestFocus();
          },
        );
      }
    }
    // Free-text-only slot (or an unresolved dance id): a simple large-print
    // text card with no figures. An unresolved id headlines "Dance unavailable";
    // the caller's note rides underneath only when the display preference is on.
    final l10n = AppLocalizations.of(context);
    final note = slot.text?.trim();
    return PerformTextCard(
      text: slot.danceId == null
          ? _slotLabel(l10n, slot, convert: false)
          : [
              l10n.programsDanceUnavailable,
              if (_showProgramSlotCallerNotes == true &&
                  note != null &&
                  note.isNotEmpty)
                note,
            ].join('\n'),
      textScale: _textScale,
      renderer: widget.renderer,
      dialect: dialect,
      // A slot without a dance id can represent a purged dance title, so keep
      // that tombstone lossless. A non-null unresolved id carries caller prose.
      canonicalizeDiscouragedTerms:
          (slot.danceId != null || slot.isPurgedDance == false) &&
          CanonicalDiscouragedTermsScope.of(context),
      autoSize: prewarm || _autoSize,
      scaleOverride: override,
      onScaleChanged: report,
      fitScaleCache: _fitScaleCache,
      scrollController: prewarm ? null : _cardScroll,
    );
  }

  DifficultyLevel? _difficultyLevelFor(Dance dance) {
    for (final level in widget.difficultyLevels) {
      if (level.id == dance.difficultyLevelId) return level;
    }
    for (final level in widget.data.levels) {
      if (level.id == dance.difficultyLevelId) return level;
    }
    return null;
  }
}

/// The colours of the Perform resume notice in [scheme] (#3084): the
/// banner's [fill], the [foreground] of its text and info icon, and the
/// 1 dp [border] that marks its edge on the card area in palettes whose fill
/// is close to their surface. A test holds the foreground to AA text
/// contrast on the fill, and the border to 3:1 against the surface, in every
/// built-in palette and the stage theme.
({Color fill, Color foreground, Color border}) performResumeNoticeColors(
  ColorScheme scheme,
) => (
  fill: scheme.secondaryContainer,
  foreground: scheme.onSecondaryContainer,
  border: scheme.outline,
);

/// Why a resumed card did not come back as it was left (#3084).
enum _ResumeNotice {
  /// The slot is still there but references another dance.
  danceChanged,

  /// The slot is still there, without a dance, but its text changed.
  slotChanged,

  /// The slot is gone; Perform opened the nearest surviving position.
  slotRemoved,
}

/// What [resolveDeletedSlotDances] resolved for Perform's override parameters.
class DeletedSlotDances {
  const DeletedSlotDances({
    required this.dances,
    required this.authorNames,
    this.lookupFailed = false,
  });

  /// For [PerformProgramScreen.danceOverrides].
  final Map<String, Dance> dances;

  /// For [PerformProgramScreen.authorNameOverrides]: names of the authors and
  /// interpreters of [dances], including choreographers that are soft-deleted
  /// themselves.
  final Map<String, String> authorNames;

  /// Whether the dance read failed, so [dances] is empty because nothing was
  /// read rather than because every id was purged.
  final bool lookupFailed;
}

/// Soft-deleted dances behind [slots], keyed by id, with the names of their
/// authors and interpreters, for [PerformProgramScreen.danceOverrides] and
/// [PerformProgramScreen.authorNameOverrides]. [CollectionData] excludes
/// deleted dances, so without this a slot whose dance sits in Recently deleted
/// would lose its figures mid-program; and it excludes deleted choreographers,
/// so a deleted dance's deleted author or interpreter would lose their credit
/// line. Ids already in [data] are not duplicated, and purged ids are absent
/// from the result. People already named by [data] are left to it.
///
/// Every program surface that resolves a slot's dance uses this, so a trashed
/// dance reads the same in Perform, the builder's slot list and matrix
/// (GIG-11). The summary, which loads its dances by id rather than from
/// [CollectionData], reads them with the same `includeDeleted` lookup.
///
/// Never throws: Perform opened without this lookup before CS-06, and a caller
/// mid-gig must still reach it. A failed dance read gives no overrides (the
/// pre-CS-06 behaviour); a failed author read keeps the dances without the
/// extra names. Either failure is logged.
Future<DeletedSlotDances> resolveDeletedSlotDances(
  DanceRepository dances,
  ChoreographerRepository choreographers,
  Iterable<ProgramSlot> slots,
  CollectionData data,
) async {
  const source = 'perform_program_screen.resolveDeletedSlotDances';
  final resolved = <String, Dance>{};
  final attempted = <String>{};
  try {
    for (final slot in slots) {
      final id = slot.danceId;
      if (id == null || data.dancesById.containsKey(id)) continue;
      if (!attempted.add(id)) continue;
      final dance = await dances.getById(
        id,
        includeDeleted: true,
        includeDeletedAuthors: true,
      );
      if (dance != null) resolved[id] = dance;
    }
  } on Object catch (e, st) {
    logCaughtError(e, st, source: source);
    return const DeletedSlotDances(
      dances: {},
      authorNames: {},
      lookupFailed: true,
    );
  }
  final authorNames = <String, String>{};
  final missingAuthors = {
    for (final dance in resolved.values)
      for (final id in [...dance.authorIds, ...dance.interpreterIds])
        if (!data.choreographerNames.containsKey(id)) id,
  };
  if (missingAuthors.isNotEmpty) {
    try {
      for (final c in await choreographers.listAll(includeDeleted: true)) {
        if (missingAuthors.contains(c.id)) authorNames[c.id] = c.name;
      }
    } on Object catch (e, st) {
      logCaughtError(e, st, source: source);
      authorNames.clear();
    }
  }
  return DeletedSlotDances(dances: resolved, authorNames: authorNames);
}

/// What the owner did with a Perform adjustment when the stored program had
/// changed since Perform's copy was taken
/// ([PerformProgramScreen.onProgramChanged]).
@immutable
class PerformAdjustmentResult {
  /// The adjustment was written onto [program], the newer stored program,
  /// which now holds it.
  const PerformAdjustmentResult.newer(this.program) : refused = false;

  /// The adjustment was not written: merging it onto [program], the newer
  /// stored program, could credit the wrong dance
  /// (`performAdjustmentStillApplies`).
  const PerformAdjustmentResult.refused(this.program) : refused = true;

  final Program program;
  final bool refused;
}
