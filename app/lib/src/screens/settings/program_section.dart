// Part of the Settings screen, split by section. The Program section gathers
// the program-facing preferences — venues, the programming matrix, Perform
// mode, and calling history — that previously lived under General (issue #935).
import 'package:compendium_core/compendium_core.dart'
    show CallingHistoryTracking;
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import 'calendar_settings_tiles.dart';
import 'event_rules_screen.dart';
import 'matrix_column_editor_screen.dart';
import 'perform_swap_defaults_screen.dart';
import 'settings_keys.dart';
import '../../data/event_rules_scope.dart';
import '../../data/mark_all_sets_status_scope.dart';
import '../../data/matrix_collision_mode_scope.dart';
import '../../data/program_auto_commit_scope.dart';
import '../../data/persisted_preference.dart';
import '../../data/repeated_dance_scope.dart';
import '../../data/repositories_scope.dart';
import '../../data/set_list_share_scope.dart';
import '../../data/require_event_date_for_history_scope.dart';
import '../../data/calling_history_tracking_scope.dart';
import '../../data/require_performed_for_history_scope.dart';
import '../../data/show_performed_toggles_scope.dart';
import '../../data/show_program_pay_scope.dart';
import '../../data/track_history_for_all_callers_scope.dart';
import '../../data/venue_call_count_scope.dart';
import '../../data/venue_entity_mode_scope.dart';
import '../../theme/keyboard_dismiss.dart';
import '../../widgets/link_typed_venues_offer.dart';
import '../../widgets/section_header.dart';
import '../../widgets/settings_dropdown_row.dart';
import '../venue_manager_screen.dart';
import '../../widgets/app_dropdown_field.dart';

/// The Program settings section: preferences that shape how programs are built,
/// checked, and performed — the reusable-venues toggle plus the venue manager,
/// the programming-matrix collision mode, the Perform toggles (auto-size,
/// timer, caller notes, exit confirmation), and the calling-history rules.
/// Owns the auto-size lazy read and its load-race guard.
///
/// This is the home later phases attach the matrix column editor to (issue
/// #935). Every moved toggle keeps its original widget key and semantics — only
/// its location changed, not its behaviour.
class ProgramSection extends StatefulWidget {
  const ProgramSection({super.key});

  @override
  State<ProgramSection> createState() => _ProgramSectionState();
}

class _ProgramSectionState extends State<ProgramSection> {
  /// Auto-size Perform cards (ROADMAP G.1). Loaded from settings on first build;
  /// defaults on until loaded. `null` = not yet loaded.
  bool? _autoSizePerform;
  bool _autoSizeRequested = false;
  bool _autoSizeUserSet = false;
  bool? _showIndividualPerformTimer;
  bool _showIndividualPerformTimerRequested = false;
  bool _showIndividualPerformTimerUserSet = false;
  bool? _confirmPerformExit;
  bool _confirmPerformExitRequested = false;
  bool _confirmPerformExitUserSet = false;
  bool? _showProgramSlotCallerNotes;
  bool _showProgramSlotCallerNotesRequested = false;
  bool _showProgramSlotCallerNotesUserSet = false;

  /// Lazily loads the persisted auto-size preference the first time this section
  /// is built (avoids reading settings in `initState`). A late read must not
  /// clobber a selection the user made before it resolved.
  void _ensureAutoSizeLoaded(BuildContext context) {
    if (_autoSizeRequested) return;
    _autoSizeRequested = true;
    final repos = RepositoriesScope.of(context);
    repos.settings
        .get(kAutoSizePerformKey)
        .then((value) {
          // Don't overwrite a selection the user made before the read resolved.
          if (!mounted || _autoSizeUserSet) return;
          setState(
            () => _autoSizePerform = value is bool
                ? value
                : kAutoSizePerformDefault,
          );
        })
        .catchError((_) {
          // diagnostics: silent — auto-size setting read failed; falls back to on-by-default.
          if (!mounted || _autoSizeUserSet) return;
          setState(() => _autoSizePerform = kAutoSizePerformDefault);
        });
  }

  Future<void> _onAutoSizeChanged(bool value) async {
    setState(() {
      _autoSizeUserSet = true;
      _autoSizePerform = value;
    });
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kAutoSizePerformKey, value);
  }

  void _ensureIndividualTimerLoaded(BuildContext context) {
    if (_showIndividualPerformTimerRequested) return;
    _showIndividualPerformTimerRequested = true;
    final repos = RepositoriesScope.of(context);
    repos.settings
        .get(kShowIndividualPerformTimerKey)
        .then((value) {
          if (!mounted || _showIndividualPerformTimerUserSet) return;
          setState(
            () => _showIndividualPerformTimer = value is bool ? value : true,
          );
        })
        .catchError((_) {
          // diagnostics: silent — use the default-on setting behavior.
          if (!mounted || _showIndividualPerformTimerUserSet) return;
          setState(() => _showIndividualPerformTimer = true);
        });
  }

  Future<void> _onIndividualTimerChanged(bool value) async {
    setState(() {
      _showIndividualPerformTimerUserSet = true;
      _showIndividualPerformTimer = value;
    });
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kShowIndividualPerformTimerKey, value);
  }

  /// "Confirm before leaving Perform": read lazily like
  /// the toggles above; a late read never overwrites the user's own flip.
  void _ensureConfirmPerformExitLoaded(BuildContext context) {
    if (_confirmPerformExitRequested) return;
    _confirmPerformExitRequested = true;
    final repos = RepositoriesScope.of(context);
    repos.settings
        .get(kConfirmPerformExitKey)
        .then((value) {
          if (!mounted || _confirmPerformExitUserSet) return;
          setState(
            () => _confirmPerformExit = value is bool
                ? value
                : kConfirmPerformExitDefault,
          );
        })
        .catchError((_) {
          // diagnostics: silent — use the default-on setting behavior.
          if (!mounted || _confirmPerformExitUserSet) return;
          setState(() => _confirmPerformExit = kConfirmPerformExitDefault);
        });
  }

  Future<void> _onConfirmPerformExitChanged(bool value) async {
    setState(() {
      _confirmPerformExitUserSet = true;
      _confirmPerformExit = value;
    });
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kConfirmPerformExitKey, value);
  }

  void _ensureProgramSlotCallerNotesLoaded(BuildContext context) {
    if (_showProgramSlotCallerNotesRequested) return;
    _showProgramSlotCallerNotesRequested = true;
    final repos = RepositoriesScope.of(context);
    repos.settings
        .get(kShowProgramSlotCallerNotesKey)
        .then((value) {
          if (!mounted || _showProgramSlotCallerNotesUserSet) return;
          setState(
            () => _showProgramSlotCallerNotes = value is bool ? value : true,
          );
        })
        .catchError((_) {
          // diagnostics: silent — use the default-on setting behavior.
          if (!mounted || _showProgramSlotCallerNotesUserSet) return;
          setState(() => _showProgramSlotCallerNotes = true);
        });
  }

  Future<void> _onProgramSlotCallerNotesChanged(bool value) async {
    setState(() {
      _showProgramSlotCallerNotesUserSet = true;
      _showProgramSlotCallerNotes = value;
    });
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kShowProgramSlotCallerNotesKey, value);
  }

  // Auto-commit and the venue call count are live app preferences: read their
  // scopes in [build] (so a backup restore shows through) and flip the scope's
  // notifier first, then persist.
  Future<void> _onAutoCommitChanged(bool value) async {
    final scoped = ProgramAutoCommitScope.maybeOf(context);
    if (scoped != null) {
      ProgramAutoCommitScope.notifierOf(context).value = value;
    }
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kAutoCommitProgramChangesKey, value);
  }

  Future<void> _onRepeatedDancesChanged(RepeatedDanceHandling value) async {
    RepeatedDanceScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kRepeatedDanceHandlingKey, value.name);
  }

  Future<void> _onVenueCallCountChanged(int value) async {
    VenueCallCountScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kVenueCallCountKey, value);
  }

  /// Opens the venue manager (browse/create/edit/delete reusable venues).
  Future<void> _onManageVenues() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const VenueManagerScreen()));
  }

  Future<void> _onVenueEntityModeChanged(bool value) async {
    // Same instant-notifier-then-persist pattern: flip the live notifier so an
    // open program editor swaps its venue field/picker immediately, then
    // persist in the background. The toggle is entry/display-mode only — both
    // Program.venue and Program.venueId persist independently, so flipping it
    // never clears the other mode's value.
    VenueEntityModeScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kVenueEntityModeKey, value);
    // GIG-7 = (b): when records are turned on, offer to link older programs
    // whose typed venue matches an existing record. Turning it off offers
    // nothing: the typed text was never cleared.
    if (!value || !mounted) return;
    final venues = await repos.venues.listAll();
    if (!mounted) return;
    await offerToLinkTypedVenues(context, venues: venues);
  }

  Future<void> _onMatrixExactBeatCollisionChanged(bool value) async {
    // Same instant-notifier-then-persist pattern: flip the live notifier so an
    // open program's Matrix tab re-evaluates its same-figure collision check
    // immediately (issue #962), then persist in the background.
    MatrixCollisionModeScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kMatrixExactBeatCollisionKey, value);
  }

  Future<void> _onRequirePerformedForHistoryChanged(bool value) async {
    // Same instant-notifier-then-persist pattern as dialect/theme: flip the
    // live notifier so every dependent (including an open dance-detail screen)
    // rebuilds immediately, then persist in the background.
    RequirePerformedForHistoryScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kRequirePerformedForHistoryKey, value);
  }

  Future<void> _onShowPerformedTogglesChanged(bool value) async {
    // Same instant-notifier-then-persist pattern: flip the live notifier so an
    // open program view adds or drops its row toggles immediately, then persist.
    ShowPerformedTogglesScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kShowPerformedTogglesKey, value);
  }

  Future<void> _onShowProgramPayChanged(bool value) async {
    // Instant-notifier-then-persist: an open editor or summary shows or hides
    // pay immediately. Display-only: no program is read or written here.
    ShowProgramPayScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kShowProgramPayKey, value);
  }

  Future<void> _onMarkAllSetsStatusChanged(bool value) async {
    // Same instant-notifier-then-persist pattern: an open program editor's
    // status helper text follows the flip immediately, then persist.
    MarkAllSetsStatusScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kMarkAllSetsStatusKey, value);
  }

  Future<void> _onRequireEventDateForHistoryChanged(bool value) async {
    // Same instant-notifier-then-persist pattern as "Require mark performed":
    // every surface reading calling history follows the flip immediately.
    RequireEventDateForHistoryScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kRequireEventDateForHistoryKey, value);
  }

  Future<void> _onRecencyRequireEventDateChanged(bool value) async {
    // Same instant-notifier-then-persist pattern as the other history settings.
    RecencyRequireEventDateScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kRecencyRequireEventDateKey, value);
  }

  Future<void> _onRecencyRequirePerformedChanged(bool value) async {
    // Same instant-notifier-then-persist pattern as the other history settings.
    RecencyRequirePerformedScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kRecencyRequirePerformedKey, value);
  }

  Future<void> _onHistoryOrderIgnoreUndatedChanged(bool value) async {
    // Same instant-notifier-then-persist pattern as the other history settings.
    HistoryOrderIgnoreUndatedScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kHistoryOrderIgnoreUndatedKey, value);
  }

  Future<void> _onHistoryOrderIgnoreUnperformedChanged(bool value) async {
    // Same instant-notifier-then-persist pattern as the other history settings.
    HistoryOrderIgnoreUnperformedScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(
      repos.settings,
      kHistoryOrderIgnoreUnperformedKey,
      value,
    );
  }

  Future<void> _onTrackHistoryForAllCallersChanged(bool value) async {
    // Same instant-notifier-then-persist pattern: flip the live notifier so
    // every dependent (an open Collection list or dance-detail screen)
    // re-derives its scoped calling history/counts immediately, then persist.
    TrackHistoryForAllCallersScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kTrackHistoryForAllCallersKey, value);
  }

  // The Sharing toggles are live app preferences: flip the scope's notifier
  // first, then persist (the same pattern as the history toggles above).
  Future<void> _onShareSetListTitleChanged(bool value) async {
    ShareSetListTitleScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kShareSetListIncludeTitleKey, value);
  }

  Future<void> _onShareSetListCallerBandChanged(bool value) async {
    ShareSetListCallerBandScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(
      repos.settings,
      kShareSetListIncludeCallerBandKey,
      value,
    );
  }

  Future<void> _onShareSetListDateVenueChanged(bool value) async {
    ShareSetListDateVenueScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(
      repos.settings,
      kShareSetListIncludeDateVenueKey,
      value,
    );
  }

  Future<void> _onConfigureMatrixColumns() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const MatrixColumnEditorScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    _ensureAutoSizeLoaded(context);
    _ensureIndividualTimerLoaded(context);
    _ensureConfirmPerformExitLoaded(context);
    _ensureProgramSlotCallerNotesLoaded(context);
    final setListShare = SetListShareOptions.of(context);
    return _ProgramView(
      setListShare: setListShare,
      onShareSetListTitleChanged: _onShareSetListTitleChanged,
      onShareSetListCallerBandChanged: _onShareSetListCallerBandChanged,
      onShareSetListDateVenueChanged: _onShareSetListDateVenueChanged,
      venueEntityMode: VenueEntityModeScope.of(context),
      onVenueEntityModeChanged: _onVenueEntityModeChanged,
      onManageVenues: _onManageVenues,
      matrixExactBeatCollision: MatrixCollisionModeScope.of(context),
      onMatrixExactBeatCollisionChanged: _onMatrixExactBeatCollisionChanged,
      onConfigureMatrixColumns: _onConfigureMatrixColumns,
      autoSizePerform: _autoSizePerform ?? kAutoSizePerformDefault,
      onAutoSizeChanged: _onAutoSizeChanged,
      showIndividualPerformTimer: _showIndividualPerformTimer ?? true,
      onShowIndividualPerformTimerChanged: _onIndividualTimerChanged,
      confirmPerformExit: _confirmPerformExit ?? kConfirmPerformExitDefault,
      onConfirmPerformExitChanged: _onConfirmPerformExitChanged,
      showProgramSlotCallerNotes: _showProgramSlotCallerNotes ?? true,
      onShowProgramSlotCallerNotesChanged: _onProgramSlotCallerNotesChanged,
      autoCommitProgramChanges: ProgramAutoCommitScope.of(context),
      onAutoCommitChanged: _onAutoCommitChanged,
      showProgramPay: ShowProgramPayScope.of(context),
      onShowProgramPayChanged: _onShowProgramPayChanged,
      requirePerformedForHistory: RequirePerformedForHistoryScope.of(context),
      onRequirePerformedForHistoryChanged: _onRequirePerformedForHistoryChanged,
      showPerformedToggles: ShowPerformedTogglesScope.of(context),
      onShowPerformedTogglesChanged: _onShowPerformedTogglesChanged,
      markAllSetsStatus: MarkAllSetsStatusScope.of(context),
      onMarkAllSetsStatusChanged: _onMarkAllSetsStatusChanged,
      requireEventDateForHistory: RequireEventDateForHistoryScope.of(context),
      onRequireEventDateForHistoryChanged: _onRequireEventDateForHistoryChanged,
      trackHistoryForAllCallers: TrackHistoryForAllCallersScope.of(context),
      onTrackHistoryForAllCallersChanged: _onTrackHistoryForAllCallersChanged,
      repeatedDances: RepeatedDanceScope.of(context),
      onRepeatedDancesChanged: _onRepeatedDancesChanged,
      venueCallCount: VenueCallCountScope.of(context),
      onVenueCallCountChanged: _onVenueCallCountChanged,
      tracking: callingHistoryTrackingOf(context),
      onRecencyRequireEventDateChanged: _onRecencyRequireEventDateChanged,
      onRecencyRequirePerformedChanged: _onRecencyRequirePerformedChanged,
      onHistoryOrderIgnoreUndatedChanged: _onHistoryOrderIgnoreUndatedChanged,
      onHistoryOrderIgnoreUnperformedChanged:
          _onHistoryOrderIgnoreUnperformedChanged,
    );
  }
}

/// The Program section's controls, grouped by subsection (Venues, Programs,
/// Sharing, Perform mode, the three Calling history groups, Calendar). Pure
/// presentation — its parent owns the
/// notifiers and persistence.
class _ProgramView extends StatelessWidget {
  const _ProgramView({
    required this.setListShare,
    required this.onShareSetListTitleChanged,
    required this.onShareSetListCallerBandChanged,
    required this.onShareSetListDateVenueChanged,
    required this.venueEntityMode,
    required this.onVenueEntityModeChanged,
    required this.onManageVenues,
    required this.matrixExactBeatCollision,
    required this.onMatrixExactBeatCollisionChanged,
    required this.onConfigureMatrixColumns,
    required this.autoSizePerform,
    required this.onAutoSizeChanged,
    required this.showIndividualPerformTimer,
    required this.onShowIndividualPerformTimerChanged,
    required this.confirmPerformExit,
    required this.onConfirmPerformExitChanged,
    required this.showProgramSlotCallerNotes,
    required this.onShowProgramSlotCallerNotesChanged,
    required this.autoCommitProgramChanges,
    required this.onAutoCommitChanged,
    required this.showProgramPay,
    required this.onShowProgramPayChanged,
    required this.requirePerformedForHistory,
    required this.onRequirePerformedForHistoryChanged,
    required this.showPerformedToggles,
    required this.onShowPerformedTogglesChanged,
    required this.markAllSetsStatus,
    required this.onMarkAllSetsStatusChanged,
    required this.requireEventDateForHistory,
    required this.onRequireEventDateForHistoryChanged,
    required this.trackHistoryForAllCallers,
    required this.onTrackHistoryForAllCallersChanged,
    required this.repeatedDances,
    required this.onRepeatedDancesChanged,
    required this.venueCallCount,
    required this.onVenueCallCountChanged,
    required this.tracking,
    required this.onRecencyRequireEventDateChanged,
    required this.onRecencyRequirePerformedChanged,
    required this.onHistoryOrderIgnoreUndatedChanged,
    required this.onHistoryOrderIgnoreUnperformedChanged,
  });

  /// The Sharing toggles: what a shared or copied set list includes. They
  /// never affect the `.ccshare` / JSON bundle.
  final SetListShareOptions setListShare;
  final ValueChanged<bool> onShareSetListTitleChanged;
  final ValueChanged<bool> onShareSetListCallerBandChanged;
  final ValueChanged<bool> onShareSetListDateVenueChanged;

  final bool venueEntityMode;
  final ValueChanged<bool> onVenueEntityModeChanged;

  /// Opens the venue manager screen.
  final Future<void> Function() onManageVenues;

  /// The Programs "flag exact beat overlap only" matrix-collision toggle
  /// (issue #962). On by default.
  final bool matrixExactBeatCollision;
  final ValueChanged<bool> onMatrixExactBeatCollisionChanged;

  /// Opens the program-matrix column editor screen (issue #935).
  final Future<void> Function() onConfigureMatrixColumns;

  final bool autoSizePerform;
  final ValueChanged<bool> onAutoSizeChanged;
  final bool showIndividualPerformTimer;
  final ValueChanged<bool> onShowIndividualPerformTimerChanged;

  /// Whether leaving Perform asks first. On by default.
  final bool confirmPerformExit;
  final ValueChanged<bool> onConfirmPerformExitChanged;
  final bool showProgramSlotCallerNotes;
  final ValueChanged<bool> onShowProgramSlotCallerNotesChanged;
  final bool autoCommitProgramChanges;
  final ValueChanged<bool> onAutoCommitChanged;

  /// The Programs "Show pay" toggle (issue #2355). On by default; off hides
  /// pay in the editor and summary without touching stored pay.
  final bool showProgramPay;
  final ValueChanged<bool> onShowProgramPayChanged;

  final bool requirePerformedForHistory;
  final ValueChanged<bool> onRequirePerformedForHistoryChanged;
  final bool showPerformedToggles;
  final ValueChanged<bool> onShowPerformedTogglesChanged;

  /// Whether Mark all performed also sets the program's status (GIG-12). On
  /// by default.
  final bool markAllSetsStatus;
  final ValueChanged<bool> onMarkAllSetsStatusChanged;
  final bool requireEventDateForHistory;
  final ValueChanged<bool> onRequireEventDateForHistoryChanged;
  final bool trackHistoryForAllCallers;
  final ValueChanged<bool> onTrackHistoryForAllCallersChanged;
  final RepeatedDanceHandling repeatedDances;
  final ValueChanged<RepeatedDanceHandling> onRepeatedDancesChanged;
  final int venueCallCount;
  final ValueChanged<int> onVenueCallCountChanged;

  /// The resolved recency and history-order toggles, shown under the "how to
  /// date and sort" header so the settings above it (which decide what
  /// counts) read apart from these four (which only date and order).
  final CallingHistoryTracking tracking;
  final ValueChanged<bool> onRecencyRequireEventDateChanged;
  final ValueChanged<bool> onRecencyRequirePerformedChanged;
  final ValueChanged<bool> onHistoryOrderIgnoreUndatedChanged;
  final ValueChanged<bool> onHistoryOrderIgnoreUnperformedChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListView(
      keyboardDismissBehavior: textEntryKeyboardDismiss(),
      children: [
        SectionHeader(title: l10n.settingsGeneralVenuesHeader),
        SwitchListTile(
          key: const ValueKey('general-venue-entity-mode'),
          value: venueEntityMode,
          onChanged: onVenueEntityModeChanged,
          title: Text(l10n.settingsGeneralVenueEntityModeTitle),
          subtitle: Text(l10n.settingsGeneralVenueEntityModeSubtitle),
          isThreeLine: true,
        ),
        ListTile(
          key: const ValueKey('general-manage-venues'),
          leading: const Icon(Icons.place_outlined),
          title: Text(l10n.settingsGeneralManageVenuesTitle),
          subtitle: Text(l10n.settingsGeneralManageVenuesSubtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: onManageVenues,
        ),
        SectionHeader(title: l10n.settingsGeneralProgramsHeader),
        SwitchListTile(
          key: const ValueKey('general-matrix-exact-beat-collision'),
          value: matrixExactBeatCollision,
          onChanged: onMatrixExactBeatCollisionChanged,
          title: Text(l10n.settingsGeneralMatrixExactCollisionTitle),
          subtitle: Text(l10n.settingsGeneralMatrixExactCollisionSubtitle),
          isThreeLine: true,
        ),
        SwitchListTile(
          key: const ValueKey('settings-auto-commit-program-changes'),
          value: autoCommitProgramChanges,
          onChanged: onAutoCommitChanged,
          title: Text(l10n.settingsProgramAutoCommitTitle),
          subtitle: Text(l10n.settingsProgramAutoCommitSubtitle),
          isThreeLine: true,
        ),
        SwitchListTile(
          key: const ValueKey('settings-show-program-pay'),
          value: showProgramPay,
          onChanged: onShowProgramPayChanged,
          title: Text(l10n.settingsProgramShowPayTitle),
          subtitle: Text(l10n.settingsProgramShowPaySubtitle),
          isThreeLine: true,
        ),
        SettingsDropdownRow(
          tileKey: const ValueKey('settings-repeated-dances'),
          title: l10n.settingsProgramRepeatedDancesTitle,
          subtitle: Text(l10n.settingsProgramRepeatedDancesSubtitle),
          isThreeLine: true,
          dropdownBuilder: (expanded, label) =>
              AppDropdownField<RepeatedDanceHandling>(
                key: const ValueKey('program-repeated-dances'),
                compact: true,
                semanticLabel: label,
                fillWidth: expanded,
                value: repeatedDances,
                onChanged: onRepeatedDancesChanged,
                entries: [
                  for (final handling in RepeatedDanceHandling.values)
                    AppDropdownEntry(
                      value: handling,
                      label: switch (handling) {
                        RepeatedDanceHandling.ask =>
                          l10n.settingsProgramRepeatedDancesAsk,
                        RepeatedDanceHandling.mark =>
                          l10n.settingsProgramRepeatedDancesMark,
                        RepeatedDanceHandling.add =>
                          l10n.settingsProgramRepeatedDancesAdd,
                      },
                    ),
                ],
              ),
        ),
        ListTile(
          key: const ValueKey('program-configure-matrix-columns'),
          leading: const Icon(Icons.view_column_outlined),
          title: Text(l10n.settingsMatrixColumnsHeader),
          subtitle: Text(l10n.settingsMatrixColumnsSubtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: onConfigureMatrixColumns,
        ),
        // Event rules (#2340): a link to the same manager as Settings ▸
        // Experimental, only while the feature is on. The switch stays there.
        if (EventRulesEnabledScope.of(context))
          ListTile(
            key: const ValueKey('program-manage-event-rules'),
            leading: const Icon(Icons.rule),
            title: Text(l10n.eventRulesManageTitle),
            subtitle: Text(l10n.eventRulesManageSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const EventRulesScreen()),
            ),
          ),
        SectionHeader(title: l10n.settingsSharingHeader),
        SwitchListTile(
          key: const ValueKey('settings-share-set-list-title'),
          value: setListShare.includeTitle,
          onChanged: onShareSetListTitleChanged,
          title: Text(l10n.settingsSharingTitleTitle),
          subtitle: Text(l10n.settingsSharingSubtitle),
          isThreeLine: true,
        ),
        SwitchListTile(
          key: const ValueKey('settings-share-set-list-caller-band'),
          value: setListShare.includeCallerBand,
          onChanged: onShareSetListCallerBandChanged,
          title: Text(l10n.settingsSharingCallerBandTitle),
          subtitle: Text(l10n.settingsSharingSubtitle),
          isThreeLine: true,
        ),
        SwitchListTile(
          key: const ValueKey('settings-share-set-list-date-venue'),
          value: setListShare.includeDateVenue,
          onChanged: onShareSetListDateVenueChanged,
          title: Text(l10n.settingsSharingDateVenueTitle),
          subtitle: Text(l10n.settingsSharingSubtitle),
          isThreeLine: true,
        ),
        SectionHeader(title: l10n.settingsGeneralPerformanceHeader),
        SwitchListTile(
          key: const ValueKey('settings-auto-size-perform'),
          title: Text(l10n.settingsGeneralAutoSizePerformTitle),
          subtitle: Text(l10n.settingsGeneralAutoSizePerformSubtitle),
          value: autoSizePerform,
          onChanged: onAutoSizeChanged,
        ),
        SwitchListTile(
          key: const ValueKey('settings-show-individual-perform-timer'),
          title: Text(l10n.settingsShowIndividualPerformTimerTitle),
          subtitle: Text(l10n.settingsShowIndividualPerformTimerSubtitle),
          value: showIndividualPerformTimer,
          onChanged: onShowIndividualPerformTimerChanged,
        ),
        SwitchListTile(
          key: const ValueKey('settings-show-program-slot-caller-notes'),
          title: Text(l10n.settingsShowProgramSlotCallerNotesTitle),
          subtitle: Text(l10n.settingsShowProgramSlotCallerNotesSubtitle),
          value: showProgramSlotCallerNotes,
          onChanged: onShowProgramSlotCallerNotesChanged,
        ),
        SwitchListTile(
          key: const ValueKey('settings-confirm-perform-exit'),
          title: Text(l10n.settingsConfirmPerformExitTitle),
          subtitle: Text(l10n.settingsConfirmPerformExitSubtitle),
          value: confirmPerformExit,
          onChanged: onConfirmPerformExitChanged,
        ),
        ListTile(
          key: const ValueKey('settings-perform-swap-defaults'),
          leading: const Icon(Icons.swap_horiz),
          title: Text(l10n.settingsPerformSwapTitle),
          subtitle: Text(l10n.settingsPerformSwapSubtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const PerformSwapDefaultsScreen(),
            ),
          ),
        ),
        // Calling history (#3116): three groups, so each heading describes
        // every row under it. What counts decides inclusion; the dating group
        // never changes a count; the last group acts on a program's own view.
        // Keys, defaults and search ids are unchanged by the regroup.
        SectionHeader(title: l10n.settingsCallingHistoryWhatCountsHeader),
        SwitchListTile(
          key: const ValueKey('general-require-performed-for-history'),
          value: requirePerformedForHistory,
          onChanged: onRequirePerformedForHistoryChanged,
          title: Text(l10n.settingsGeneralRequirePerformedForHistoryTitle),
          subtitle: Text(
            l10n.settingsGeneralRequirePerformedForHistorySubtitle,
          ),
          isThreeLine: true,
        ),
        SwitchListTile(
          key: const ValueKey('general-require-event-date-for-history'),
          value: requireEventDateForHistory,
          onChanged: onRequireEventDateForHistoryChanged,
          title: Text(l10n.settingsGeneralRequireEventDateForHistoryTitle),
          subtitle: Text(
            l10n.settingsGeneralRequireEventDateForHistorySubtitle,
          ),
          isThreeLine: true,
        ),
        SwitchListTile(
          key: const ValueKey('general-track-history-for-all-callers'),
          value: trackHistoryForAllCallers,
          onChanged: onTrackHistoryForAllCallersChanged,
          title: Text(l10n.settingsGeneralTrackHistoryForAllCallersTitle),
          subtitle: Text(l10n.settingsGeneralTrackHistoryForAllCallersSubtitle),
          isThreeLine: true,
        ),
        SectionHeader(title: l10n.settingsCallingHistoryDateSortHeader),
        SwitchListTile(
          key: const ValueKey('general-recency-require-event-date'),
          value: tracking.recencyRequireEventDate,
          onChanged: onRecencyRequireEventDateChanged,
          title: Text(l10n.settingsRecencyRequireEventDateTitle),
          subtitle: Text(l10n.settingsRecencyRequireEventDateSubtitle),
          isThreeLine: true,
        ),
        SwitchListTile(
          key: const ValueKey('general-recency-require-performed'),
          value: tracking.recencyRequirePerformed,
          onChanged: onRecencyRequirePerformedChanged,
          title: Text(l10n.settingsRecencyRequirePerformedTitle),
          subtitle: Text(l10n.settingsRecencyRequirePerformedSubtitle),
          isThreeLine: true,
        ),
        SwitchListTile(
          key: const ValueKey('general-history-order-ignore-undated'),
          value: tracking.orderIgnoreUndated,
          onChanged: onHistoryOrderIgnoreUndatedChanged,
          title: Text(l10n.settingsHistoryOrderIgnoreUndatedTitle),
          subtitle: Text(l10n.settingsHistoryOrderIgnoreUndatedSubtitle),
          isThreeLine: true,
        ),
        SwitchListTile(
          key: const ValueKey('general-history-order-ignore-unperformed'),
          value: tracking.orderIgnoreUnperformed,
          onChanged: onHistoryOrderIgnoreUnperformedChanged,
          title: Text(l10n.settingsHistoryOrderIgnoreUnperformedTitle),
          subtitle: Text(l10n.settingsHistoryOrderIgnoreUnperformedSubtitle),
          isThreeLine: true,
        ),
        SettingsDropdownRow(
          tileKey: const ValueKey('general-venue-call-count'),
          title: l10n.settingsProgramVenueCallCountTitle,
          subtitle: Text(l10n.settingsProgramVenueCallCountSubtitle),
          isThreeLine: true,
          dropdownBuilder: (expanded, label) => AppDropdownField<int>(
            key: const ValueKey('program-venue-call-count'),
            compact: true,
            semanticLabel: label,
            fillWidth: expanded,
            value: venueCallCount,
            onChanged: onVenueCallCountChanged,
            entries: [
              for (var count = 0; count <= kVenueCallCountMax; count++)
                AppDropdownEntry(
                  value: count,
                  label: l10n.settingsProgramVenueCallCountOption(count),
                ),
            ],
          ),
        ),
        SectionHeader(title: l10n.settingsCallingHistoryProgramControlsHeader),
        SwitchListTile(
          key: const ValueKey('general-show-performed-toggles'),
          value: showPerformedToggles,
          onChanged: onShowPerformedTogglesChanged,
          title: Text(l10n.settingsGeneralShowPerformedTogglesTitle),
          subtitle: Text(l10n.settingsGeneralShowPerformedTogglesSubtitle),
          isThreeLine: true,
        ),
        SwitchListTile(
          key: const ValueKey('general-mark-all-sets-status'),
          value: markAllSetsStatus,
          onChanged: onMarkAllSetsStatusChanged,
          title: Text(l10n.settingsGeneralMarkAllSetsStatusTitle),
          subtitle: Text(l10n.settingsGeneralMarkAllSetsStatusSubtitle),
          isThreeLine: true,
        ),
        // Settings ▸ Program ▸ Calendar (#2352), last so the sections above
        // keep their places. Reads and writes its own keys.
        const CalendarSettingsTiles(),
      ],
    );
  }
}
