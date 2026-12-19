import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../data/active_dialect_scope.dart';
import '../data/dialect_library_scope.dart';
import '../data/program_dialect.dart';
import '../data/repositories_scope.dart';
import '../data/perform_text_scale.dart';
import '../../l10n/app_localizations.dart';
import '../theme/app_motion.dart';
import '../widgets/colour_dance_theme.dart';
import '../widgets/dialect_quick_switch.dart';
import '../widgets/tap_tempo_metronome.dart';
import 'perform_a11y_prefs.dart';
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
        kShowIndividualPerformTimerKey;
import '../theme/app_breakpoints.dart';

/// Full-screen, large-print Perform mode for a single [Dance]
/// (`docs/design/ux.md` §5; ROADMAP 5.1). Entered explicitly from the dance
/// detail screen and exits back to it.
///
/// The large-print card body is the shared [PerformCard], so this single-dance
/// view and the program-mode Perform view render identically. Text size is
/// controlled in-view via [PerformSizeControls] with a large default and no
/// practical upper bound (a sensible lower bound is enforced). The active
/// dialect starts from [ActiveDialectScope]; quick-switch choices apply only
/// until this Perform screen closes. Canonical wording is one of those choices,
/// so Perform has no separate canonical toggle.
class PerformDanceScreen extends StatefulWidget {
  const PerformDanceScreen({
    super.key,
    required this.dance,
    required this.renderer,
    this.authorNames = const [],
    this.interpreterNames = const [],
    this.difficultyLevel,
  });

  final Dance dance;
  final FigureRenderer renderer;
  final DifficultyLevel? difficultyLevel;

  /// Resolved author display names (the detail screen already resolves these
  /// from choreographer ids). Rendered under the title with the composed year.
  final List<String> authorNames;

  /// Resolved names of the dance's interpreters, shown on their own line under
  /// the authors.
  final List<String> interpreterNames;

  @override
  State<PerformDanceScreen> createState() => _PerformDanceScreenState();
}

class _PerformDanceScreenState extends State<PerformDanceScreen>
    with WidgetsBindingObserver, PerformWakelockMixin, PerformFullScreenMixin {
  /// Manual large-print text scale, applied when auto-size is off. Persisted
  /// across sessions (issue #449) and restored on entry so a caller's chosen
  /// size survives app relaunch instead of resetting to the default.
  double _textScale = kPerformDefaultScale;
  final PerformSizeSession _sizes = PerformSizeSession();
  String? _sessionDialectName;

  /// Auto-size the card to fit the viewport (ROADMAP G.1). Initialised from the
  /// General setting (on by default) in [didChangeDependencies]; mutable in-view
  /// via the auto-fit toggle and the A-/A+ controls without writing back to the
  /// global setting.
  bool _autoSize = kAutoSizePerformDefault;

  /// Guards the one-shot settings load in [didChangeDependencies] (auto-size
  /// plus the persisted Perform a11y prefs) so it runs exactly once.
  bool _prefsLoaded = false;

  /// Persisted Perform a11y prefs store (issue #449), created once the
  /// [RepositoriesScope] is available in [didChangeDependencies].
  PerformA11yPrefsStore? _a11yPrefs;

  /// Set once the user changes auto-size in-view (toggle or A-/A+). Guards the
  /// async settings load from overwriting an in-session choice if the read
  /// completes after the user has already acted (a real race on slow first DB
  /// opens).
  bool _autoSizeUserSet = false;

  /// Per-pref equivalents of [_autoSizeUserSet]: once the caller changes a pref
  /// in-view, the async restore must not clobber that fresh choice.
  bool _textScaleUserSet = false;
  bool _stageModeUserSet = false;

  /// Individual Perform timing is display-only and starts only after the
  /// persisted visibility preference has resolved. `null` is the loading state.
  ///
  /// The readout derives from [_clock], which measures elapsed time rather
  /// than counting timer ticks (post-audit integrity-6), so time spent
  /// suspended in the background or asleep still counts. [_timer] only
  /// refreshes [_elapsed] about once a second, and [didChangeAppLifecycleState]
  /// refreshes it as soon as the app resumes.
  bool? _showIndividualPerformTimer;
  PerformElapsedClock? _clock;
  Timer? _timer;
  ValueNotifier<int>? _elapsed;
  bool _paused = false;

  /// Dark-stage high-contrast theme, on by default (`docs/design/ux.md` §5).
  /// Persisted across sessions (issue #449) and restored on entry.
  bool _stageMode = true;

  /// Whether the on-demand walkthrough overlay is currently shown (issue #370).
  /// Session-scoped and default OFF — the walkthrough must never cover the
  /// notation unless the caller asks for it — and deliberately NOT persisted
  /// across app restarts (consistent with the #373 toggle decision).
  bool _showWalkthrough = false;

  /// Whether the card was auto-fitting when the walkthrough opened. A−/A+
  /// while it is open size the card and the walkthrough together; closing it
  /// puts the card back to its automatic fit (#3117 F7, the maintainer's
  /// decision of 2026-12-18).
  bool _walkthroughOpenedFitting = false;

  void _toggleWalkthrough() {
    setState(() {
      _showWalkthrough = !_showWalkthrough;
      if (_showWalkthrough) {
        _walkthroughOpenedFitting =
            _autoSize && _sizes.overrideFor(widget.dance.id) == null;
      } else {
        if (_walkthroughOpenedFitting && _autoSize) {
          _sizes.fitFor(widget.dance.id);
        }
        _walkthroughOpenedFitting = false;
      }
    });
    // Opened from the app bar with the keyboard, focus would stay on the
    // toolbar button, outside the body that handles the scroll keys. Bring it
    // back so the arrow and Page keys reach the card or the walkthrough.
    _bodyFocus.requestFocus();
  }

  /// Escape closes the walkthrough first ([PerformEscapeIntent]; #3130), as
  /// it does in program Perform.
  @override
  bool closePerformOverlay() {
    if (!_showWalkthrough || !_hasWalkthrough) return false;
    _toggleWalkthrough();
    return true;
  }

  /// The body's focus, which the arrow and Page keys are handled under.
  final FocusNode _bodyFocus = FocusNode(debugLabel: 'perform-dance-body');

  /// Scroll position of the card when it overflows (auto-size off, or a dance
  /// too long to fit even at the smallest auto-size), driven by the arrow and
  /// Page keys. Unlike program Perform, there is no next slot to move on to,
  /// so the keys only scroll (PLAT-10).
  final ScrollController _cardScroll = ScrollController(
    keepScrollOffset: false,
  );

  /// The open walkthrough overlay's scroll position, for the same keys while
  /// it is showing.
  final ScrollController _walkthroughScroll = ScrollController();

  /// ↓/↑ and Page Down/Page Up. With the walkthrough open they read it
  /// (arrows a short step, Page keys most of a viewport); otherwise they
  /// scroll the card. Both stop at the ends.
  void _scrollKey(int direction, {bool page = false}) {
    if (_showWalkthrough && _hasWalkthrough) {
      scrollPerformBy(_walkthroughScroll, direction, step: page ? null : 64.0);
    } else {
      scrollPerformBy(_cardScroll, direction);
    }
  }

  /// Whether the current dance has a non-empty walkthrough to show. The toggle
  /// and overlay are suppressed entirely when it is empty, so the caller never
  /// sees a dead control.
  bool get _hasWalkthrough => widget.dance.walkthrough.trim().isNotEmpty;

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
    loadConfirmPerformExit(context).then((value) {
      if (mounted && value != _confirmExit) {
        setState(() => _confirmExit = value);
      }
    });
    settings
        .get(kShowIndividualPerformTimerKey)
        .then(_resolveIndividualTimerPreference)
        .catchError(
          (_) => _resolveIndividualTimerPreference(null),
        ); // diagnostics: silent — use the default-on timer behavior.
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
  }

  void _resolveIndividualTimerPreference(Object? stored) {
    if (!mounted || _showIndividualPerformTimer != null) return;
    final enabled = stored is bool ? stored : true;
    if (enabled) _startIndividualTimer();
    setState(() => _showIndividualPerformTimer = enabled);
  }

  void _startIndividualTimer() {
    if (_clock != null) return;
    _clock = PerformElapsedClock(paused: _paused);
    _elapsed = ValueNotifier<int>(0);
    _refreshElapsed();
  }

  /// Re-reads [_clock] into [_elapsed] and schedules the next refresh for when
  /// the displayed second turns over. No timer is kept while paused.
  void _refreshElapsed() {
    final clock = _clock;
    final elapsed = _elapsed;
    if (clock == null || elapsed == null) return;
    _timer?.cancel();
    _timer = null;
    elapsed.value = clock.seconds;
    if (clock.isRunning) {
      _timer = Timer(clock.untilNextSecond, () {
        if (mounted) _refreshElapsed();
      });
    }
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
    _timer?.cancel();
    _elapsed?.dispose();
    _cardScroll.dispose();
    _walkthroughScroll.dispose();
    _bodyFocus.dispose();
    super.dispose();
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

  void _toggleIndividualTimerPause() => setState(() {
    _paused = !_paused;
    _paused ? _clock?.pause() : _clock?.resume();
    _refreshElapsed();
  });

  void _decreaseTextSize() {
    if (_autoSize) {
      setState(() {
        _autoSizeUserSet = true;
        _sizes.adjust(-1);
      });
      return;
    }
    setState(() {
      _autoSizeUserSet = true;
      _textScaleUserSet = true;
      _autoSize = false;
      _textScale = (_textScale - kPerformScaleStep).clamp(
        kPerformMinScale,
        double.infinity,
      );
    });
    _persistTextScale();
  }

  void _increaseTextSize() {
    if (_autoSize) {
      setState(() {
        _autoSizeUserSet = true;
        _sizes.adjust(1);
      });
      return;
    }
    setState(() {
      _autoSizeUserSet = true;
      _textScaleUserSet = true;
      _autoSize = false;
      _textScale += kPerformScaleStep;
    });
    _persistTextScale();
  }

  Future<void> _openMetronomeSheet() {
    return showModalBottomSheet<void>(
      context: _stageContext,
      showDragHandle: true,
      builder: (_) => const SafeArea(child: TapTempoMetronome()),
      sheetAnimationStyle: AppMotion.styleFor(context),
    );
  }

  /// Guards leaving Perform (issue #612, sibling of #434). A single stray tap
  /// on the close control — or a system back / predictive-back gesture — must
  /// not drop the caller out mid-dance, so by default we require a deliberate
  /// confirmation first. Mirrors [PerformProgramScreen]'s guard exactly,
  /// sharing [showPerformExitDialog] so the two Perform surfaces stay
  /// consistent. The caller can turn the confirmation off in Settings
  /// ([_confirmExit]); the close control and Back then
  /// leave at once.
  ///
  /// [_exitDialogShowing] prevents re-entrancy: without it, rapid taps on the
  /// close button (or repeated back gestures while the dialog is up) could
  /// stack multiple confirmation dialogs, letting a second confirm pop an
  /// extra screen. Only one dialog may be in flight at a time, and the flag
  /// is always cleared in `finally` so a later exit attempt isn't
  /// permanently blocked even if the dialog throws.
  bool _exitDialogShowing = false;

  /// Whether leaving asks first. Starts at the default (ask) and is replaced
  /// by the stored setting once it loads, so an exit attempted before the
  /// read resolves is still guarded.
  bool _confirmExit = kConfirmPerformExitDefault;

  /// Keys the Scaffold, which sits below [PerformStageTheme]: its context is
  /// the one dialogs and sheets are opened from, so they render in the stage
  /// theme rather than the app theme.
  final GlobalKey _stageKey = GlobalKey(debugLabel: 'perform-dance-stage');

  /// A context inside the stage theme, for [showDialog] and
  /// [showModalBottomSheet]; falls back to this State's context before the
  /// first build.
  BuildContext get _stageContext => _stageKey.currentContext ?? context;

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
        body: AppLocalizations.of(context).performDanceExitBody,
      );
      // A direct pop (not `maybePop`) so it bypasses the PopScope in
      // [_guardExit] rather than re-triggering the confirmation.
      if (confirmed) navigator.pop();
    } finally {
      _exitDialogShowing = false;
    }
  }

  /// Wraps the Perform scaffold so an implicit pop (system back /
  /// predictive-back gesture) is intercepted and routed through the same
  /// [_confirmAndExit] confirmation as the close control (issue #612), while
  /// the confirmation is on.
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

  static String _formatDuration(int totalSeconds) {
    final seconds = totalSeconds % 60;
    final minutes = (totalSeconds ~/ 60) % 60;
    final hours = totalSeconds ~/ 3600;
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:$ss';
    }
    return '$minutes:$ss';
  }

  Widget _buildIndividualPauseButton() {
    final l10n = AppLocalizations.of(context);
    final tooltip = _paused
        ? l10n.performResumeTimers
        : l10n.performPauseTimers;
    return MergeSemantics(
      child: Semantics(
        toggled: _paused,
        child: IconButton(
          key: const ValueKey('perform-individual-timer-pause'),
          tooltip: tooltip,
          isSelected: _paused,
          icon: const Icon(Icons.pause),
          selectedIcon: const Icon(Icons.play_arrow),
          onPressed: _toggleIndividualTimerPause,
        ),
      ),
    );
  }

  Widget _buildIndividualTimingLine(TextTheme textTheme) {
    final l10n = AppLocalizations.of(context);
    final style = textTheme.bodyMedium;
    return ValueListenableBuilder<int>(
      valueListenable: _elapsed!,
      builder: (context, elapsed, _) {
        final label = l10n.performIndividualTimingSemantic(
          _formatDuration(elapsed),
          _paused ? 'yes' : 'no',
        );
        return Semantics(
          label: label,
          child: ExcludeSemantics(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.timer_outlined, size: 16),
                  const SizedBox(width: 4),
                  Text(
                    _formatDuration(elapsed),
                    key: const ValueKey('perform-individual-elapsed'),
                    style: style,
                  ),
                ],
              ),
            ),
          ),
        );
      },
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

  Widget _buildContent(BuildContext context, {required bool wide}) {
    final l10n = AppLocalizations.of(context);
    final activeDialects = ActiveDialectScope.of(context);
    final library = DialectLibraryScope.maybeOf(
      context,
    )?.forForm(widget.dance.form);
    final selectedDialect =
        (library == null
            ? null
            : resolveProgramDialect(_sessionDialectName, library)) ??
        activeDialects.forDance(widget.dance);
    // Lark and robin when the dance's choreographer asked for them.
    final dialect = dialectForDance(
      activeDialects.wordingWith(selectedDialect, widget.dance.form),
      title: widget.dance.title,
      authorNames: widget.authorNames,
    );
    _sizes.select(widget.dance.id);
    final fitting = _autoSize && _sizes.overrideFor(widget.dance.id) == null;
    final canIncrease = !_autoSize || _sizes.current != null;
    final canDecrease = _autoSize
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
        if (_showWalkthrough) _walkthroughOpenedFitting = true;
      }
    });

    return ColourDanceTheme(
      title: widget.dance.title,
      child: PerformStageTheme(
        enabled: _stageMode,
        child: _guardExit(
          child: Scaffold(
            key: _stageKey,
            appBar: AppBar(
              leading: IconButton(
                key: const ValueKey('exit-perform'),
                tooltip: l10n.performExitTooltip,
                icon: const Icon(Icons.close),
                onPressed: _confirmAndExit,
              ),
              title: Text(l10n.performTitle),
              // Responsive AppBar actions (issue #433): full set inline on
              // tablets/large windows; secondary controls collapse into a "More
              // actions" overflow on narrow phones so the toolbar can't overflow.
              // The stage-mode toggle and per-gig dialect quick-switch stay inline.
              actions: buildPerformAppBarActions(
                wide: wide,
                leadingPrimary: DialectQuickSwitch(
                  form: widget.dance.form,
                  selectedName: selectedDialect.name,
                  onSelected: (name) =>
                      setState(() => _sessionDialectName = name),
                ),
                secondaryInline: [
                  if (_hasWalkthrough)
                    IconButton(
                      key: const ValueKey('perform-walkthrough-toggle'),
                      tooltip: l10n.performShowWalkthrough,
                      isSelected: _showWalkthrough,
                      icon: const Icon(Icons.menu_book_outlined),
                      selectedIcon: const Icon(Icons.menu_book),
                      onPressed: _toggleWalkthrough,
                    ),
                  IconButton(
                    key: const ValueKey('perform-metronome'),
                    tooltip: l10n.performTapTempo,
                    icon: const Icon(Icons.av_timer),
                    onPressed: _openMetronomeSheet,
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
                  if (_hasWalkthrough)
                    PerformMenuAction(
                      menuKey: const ValueKey(
                        'perform-walkthrough-toggle-menu',
                      ),
                      icon: Icons.menu_book,
                      label: l10n.performShowWalkthrough,
                      toggledOn: _showWalkthrough,
                      onSelected: _toggleWalkthrough,
                    ),
                  PerformMenuAction(
                    menuKey: const ValueKey('perform-metronome-menu'),
                    icon: Icons.av_timer,
                    label: l10n.performTapTempo,
                    onSelected: _openMetronomeSheet,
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
            // Holds focus inside the view, so its keys (full screen and
            // Escape, from [buildPerformFullScreenShortcuts]) work before the
            // caller has clicked anything.
            // The arrow and Page keys scroll the card, or the walkthrough while
            // it is open. ←/→ are consumed then, as in program Perform, so the
            // framework's default scroll action never meets two scroll views.
            body: CallbackShortcuts(
              bindings: <ShortcutActivator, VoidCallback>{
                const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                    _scrollKey(1),
                const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                    _scrollKey(-1),
                const SingleActivator(LogicalKeyboardKey.pageDown): () =>
                    _scrollKey(1, page: true),
                const SingleActivator(LogicalKeyboardKey.pageUp): () =>
                    _scrollKey(-1, page: true),
                if (_showWalkthrough && _hasWalkthrough) ...{
                  const SingleActivator(LogicalKeyboardKey.arrowRight): () {},
                  const SingleActivator(LogicalKeyboardKey.arrowLeft): () {},
                },
              },
              child: Focus(
                focusNode: _bodyFocus,
                autofocus: true,
                child: SafeArea(
                  // Expanded to the body, so the walkthrough panel sits at the
                  // foot of the screen and has the screen's height to grow
                  // into, at the card's text size (#3117 F7), however short
                  // the card is.
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      PerformCard(
                        dance: widget.dance,
                        renderer: widget.renderer,
                        dialect: dialect,
                        textScale: _textScale,
                        autoSize: _autoSize,
                        scaleOverride: _sizes.overrideFor(widget.dance.id),
                        onScaleChanged: (value) {
                          if (mounted &&
                              _sizes.report(widget.dance.id, value)) {
                            setState(() {});
                          }
                        },
                        authorNames: widget.authorNames,
                        interpreterNames: widget.interpreterNames,
                        difficultyLevel: widget.difficultyLevel,
                        scrollController: _cardScroll,
                        walkthroughOpen: _showWalkthrough,
                        onShowWalkthrough: _toggleWalkthrough,
                      ),
                      // The walkthrough overlay is a sibling of the card — never a
                      // child routed through its `_FitToHeight` measurement — so
                      // showing it can't shrink or compete with the notation (#370).
                      if (_showWalkthrough && _hasWalkthrough)
                        Positioned.fill(
                          child: PerformWalkthroughOverlay(
                            walkthrough: widget.dance.walkthrough,
                            renderer: widget.renderer,
                            dialect: dialect,
                            onClose: _toggleWalkthrough,
                            textScale: _autoSize
                                ? _sizes.current?.scale ??
                                      _sizes.overrideFor(widget.dance.id) ??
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
            bottomNavigationBar: _showIndividualPerformTimer == true
                ? BottomAppBar(
                    child: Row(
                      children: [
                        _buildIndividualPauseButton(),
                        Expanded(
                          child: Center(
                            child: Builder(
                              builder: (context) => _buildIndividualTimingLine(
                                Theme.of(context).textTheme,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 48),
                      ],
                    ),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}
