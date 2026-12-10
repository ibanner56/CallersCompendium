import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../widgets/brand_mark.dart';
import '../widgets/empty_state.dart';
import 'perform_program_screen.dart' show PerformResumeStore;
import '../data/program_templates.dart' show ProgramTemplateChoice;
import 'program_editor_screen.dart';
import 'program_summary_screen.dart';
import 'programs_list_screen.dart';
import '../theme/app_breakpoints.dart';
import '../utils/app_scaffold_messenger.dart';

/// Responsive Programs shell (`docs/design/ux.md` §4), mirroring
/// [CollectionShell].
///
/// **Breakpoint: [AppBreakpoints.split] (900 px) of window width**, the same
/// for every destination, so the rail beside this shell does not move it.
/// - **Narrow (below 900 px):** [ProgramsListScreen] with push-navigation to the
///   read-focused [ProgramSummaryScreen] (a Perform-first summary), which in
///   turn opens the full-screen [ProgramEditorScreen] builder route on Edit.
/// - **Wide (from 900 px):** master-detail [Row] — a fixed 400 px list pane and a
///   lightweight **summary** pane for the selected program. Building/editing
///   opens the **full-screen** builder route (not embedded) so the builder's
///   slots | picker two-pane gets the full content width.
class ProgramsShell extends StatefulWidget {
  const ProgramsShell({super.key, this.isActive = true});

  /// Whether Programs is the app shell's current destination, handed to
  /// [ProgramsListScreen.isActive]: leaving Programs hides archived programs
  /// again.
  final bool isActive;

  static const double listPaneWidth = 400;

  @override
  State<ProgramsShell> createState() => _ProgramsShellState();
}

class _ProgramsShellState extends State<ProgramsShell> {
  String? _selectedProgramId;

  /// Identifies the single logical [ProgramsListScreen] across both
  /// [LayoutBuilder] branches (`_buildSplitPane` vs the narrow branch below).
  ///
  /// Those branches place the list at structurally different tree positions
  /// (bare vs nested in `Row > SizedBox > ScaffoldMessenger`), so without a
  /// stable key Flutter treats a breakpoint crossing as removing one Element
  /// and inserting a different one — discarding the list's State (its sort
  /// choice, in particular) even though it is logically the same screen
  /// (issue #895). A [GlobalKey] on the same widget in both branches makes
  /// Flutter *move* the existing Element (and its State) to the new position
  /// instead, the same way [CollectionShell] already keys its detail-pane
  /// [ScaffoldMessenger] (`collection_shell.dart:116`).
  final _listKey = GlobalKey();

  /// Perform's place and clock for each open program (GIG-14). The summary
  /// pane that launches Perform is rebuilt on every breakpoint crossing while
  /// Perform stays open on top, so the place is kept here, keyed by program
  /// id, and dropped when the program is closed: another program selected,
  /// the program deleted or archived, the program hidden from the list (see
  /// [ProgramsListScreen.onSelectedProgramHidden]), or the narrow summary
  /// left.
  final _performResume = PerformResumeStore();

  /// Selects [id] (or nothing), closing the program selected before.
  void _select(String? id) {
    final previous = _selectedProgramId;
    if (previous != null && previous != id) _performResume.forget(previous);
    setState(() => _selectedProgramId = id);
  }

  void _onSelectProgram(String id) => _select(id);

  /// Opens the full-screen builder route and refreshes the browse panes on
  /// return.
  Future<void> _openBuilder(
    BuildContext context, {
    String? programId,
    ProgramTemplateChoice templateChoice =
        const ProgramTemplateChoice.useDefault(),
  }) async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ProgramEditorScreen(
          programId: programId,
          templateChoice: templateChoice,
        ),
      ),
    );
    if (!mounted) return;
    // No refresh request: both panes are stream-driven (issue #768), so the
    // builder's own write is what reloads them. Only the selection changes
    // here, and that is this shell's state rather than either pane's data.
    // Archive leaves the builder the way Delete does, and closes the program.
    if (result == 'deleted' || result == 'archived') {
      _select(null);
    } else if (result != null) {
      _select(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (AppBreakpoints.showsSplit(context, constraints.maxWidth)) {
          return _buildSplitPane();
        }
        // Narrow: single-pane list. Tapping a program pushes the read-focused
        // [ProgramSummaryScreen] (not the edit builder), mirroring the dance
        // side's narrow list → [DanceDetailScreen] flow.
        //
        // A phone once had no refresh channel here at all, so an imported
        // program never appeared until restart (issue #768). It needs none now:
        // the list subscribes to its own data, which is a channel that cannot
        // be forgotten at a call site.
        return ProgramsListScreen(
          key: _listKey,
          performResumeStore: _performResume,
          isActive: widget.isActive,
        );
      },
    );
  }

  Widget _buildSplitPane() {
    final selectedId = _selectedProgramId;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: ProgramsShell.listPaneWidth,
          child: AppScaffoldMessenger(
            child: ProgramsListScreen(
              key: _listKey,
              onSelectProgram: _onSelectProgram,
              onCreateProgram: (choice) =>
                  _openBuilder(context, templateChoice: choice),
              selectedProgramId: _selectedProgramId,
              performResumeStore: _performResume,
              isActive: widget.isActive,
              onSelectedProgramHidden: () => _select(null),
            ),
          ),
        ),
        const VerticalDivider(width: 1, thickness: 1),
        Expanded(
          child: AppScaffoldMessenger(
            child: selectedId != null
                ? ProgramSummaryPane(
                    key: ValueKey('summary-$selectedId'),
                    programId: selectedId,
                    performResumeStore: _performResume,
                    onOpenBuilder: () =>
                        _openBuilder(context, programId: selectedId),
                    onDeleted: () => _select(null),
                    onNavigateTo: _select,
                  )
                : const _EmptyEditorPane(),
          ),
        ),
      ],
    );
  }
}

class _EmptyEditorPane extends StatelessWidget {
  const _EmptyEditorPane();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: EmptyState(
        // The brand mark, as on the Collection's twin of this pane: the one
        // quiet touch of the brand on a screen that is otherwise only a hint.
        icon: BrandMark(
          size: 64,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        title: l10n.programsSelectTitle,
        body: l10n.programsSelectBody,
      ),
    );
  }
}
