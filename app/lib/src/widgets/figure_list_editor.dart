import 'package:compendium_core/compendium_core.dart';
import '../theme/app_spacing.dart';
import 'dashed_border.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import 'dart:async';
import 'dart:math' as math;

import '../../l10n/app_localizations.dart';
import '../data/user_figures_scope.dart';
import '../data/unread_lines_review.dart' show LessonKept, keepLesson;
import '../data/wording_lessons_controller.dart' show LessonUses;
import '../data/wording_lessons_scope.dart';
import '../data/aggressive_beats_update_scope.dart';
import '../data/reduce_motion_scope.dart';
import '../data/tune_count_labels.dart';
import '../data/capitalize_figures_scope.dart';
import '../data/decimal_turns_scope.dart';
import '../editor/figure_draft.dart';
import '../editor/figure_entry_controller.dart';
import '../editor/line_reading.dart';
import '../editor/pending_move_text_controller.dart';
import '../editor/user_figure_draft.dart';
import '../glossary/custom_figures.dart';
import '../screens/explain_line_screen.dart'
    show ExplainLineScreen, ExplainedLine, lessonKeptMessage;
import '../search/facet_labels.dart';
import 'bar_timing.dart';
import 'emphasis_text.dart';
import 'figure_count.dart';
import 'compound_argument_editor.dart';
import 'container_title_length_limit.dart';
import 'figure_line_view.dart';
import 'figure_param_editors.dart';
import 'import_gap_badge.dart';
import 'line_reading_dialog.dart';
import 'lingo_text_editing_controller.dart';
import 'borrowed_figures_scope.dart';
import 'move_autocomplete.dart';
import 'synced_text_limit.dart';
import 'figure_table.dart' show figureTableLineStyles;
import 'unread_line_notice.dart';
import 'user_figure_use_editor.dart';
import '../theme/app_motion.dart';
import '../theme/app_shapes.dart';
import '../theme/app_typography.dart';
import '../theme/state_fills.dart';

/// Move id of the "stand still" figure, a placeholder in the starting figures
/// some callers saved and in dances begun from them. Activating
/// such a figure opens its editor with the Move field cleared so the caller
/// can type over the placeholder immediately, without first deleting the
/// "stand still" text. Only the editing field is blanked — the stored draft
/// keeps its move/params until a real move is chosen, so nothing is lost if
/// the editor is collapsed as-is.
const String _standStillMove = standStillMove;

/// Editable, keyboard-first figure list for the dance editor (`docs/design/
/// ux.md` §3, roadmap 3.3b + 3.3c). Adopts a collapse-to-sentence accordion:
/// each figure rests as a single glanceable summary row (rendered sentence +
/// beats + section label + progression marker); tapping (or Enter/Space on a
/// focused row) reveals the heavy editor inline beneath it — a type-ahead move
/// picker plus per-parameter editors, a compact progression toggle, and an
/// on-demand note with live lingo-line styling. At most one figure is expanded
/// at a time (opening another commits + collapses the previous one).
///
/// Reordering is supported via four affordances (WCAG 2.5.7):
///  - drag handle (pointer/touch),
///  - move-up / move-down in the per-row overflow (`⋮`) menu (keyboard/AT),
///  - Alt+ArrowUp / Alt+ArrowDown on a focused collapsed row (keyboard/AT),
///  - cut and paste (keyboard/AT, multi-step).
class FigureListEditor extends StatefulWidget {
  const FigureListEditor({
    super.key,
    required this.drafts,
    required this.taxonomy,
    required this.phraseStructure,
    required this.onChanged,
    required this.onAdd,
    required this.onDelete,
    this.onReorder,
    this.onDuplicate,
    this.dialect,
    this.mixer = false,
    this.formationShape,
    this.formationDetailOf,
    this.meterOf,
    this.barTimingOf,
    this.moveParamDefaults,
    this.onAddFromText,
    this.nextOpenPlace,
    this.figureEntryController,
    this.pendingMoveTextController,
    this.onReplaceWithFreeText,
    this.onReplaceWithReadings,
    this.onReplaceWithShorthand,
    this.isOwnShorthandToken,
    this.shorthandMappings,
    this.snippetLibraryDefaultFor,
    this.onSnippetCommitted,
    this.showWordingOverride = false,
    this.requireStatedParams = false,
    this.canonicalizeDiscouragedTerms = false,
    this.onGroupWithNext,
    this.onGroupWithNextAsModifier,
    this.onGroupWithNextAsSequence,
    this.onCollapseMeanwhileGroup,
    this.onConvertToMeanwhile,
    this.onConvertToModifier,
    this.onConvertToSequence,
    this.onUngroupContainer,
    this.onAddMeanwhile,
    this.onAddModifier,
    this.onAddSequence,
    this.onAddLine,
    this.onMakeLine,
    this.onSetUncounted,
    this.allowAdding = true,
    this.allowDuplicating = true,
    this.showPhraseStructure = true,
    this.freeForm = false,
    this.allowModifierSelection = true,
    this.allowNestedContainerSelection = true,
    this.allowCustom = true,
    this.allowProgression = true,
    this.compoundOptions,
    this.resolveCompound,
    this.userFigureOptions,
    this.keyPrefix = 'figure',
  });

  final List<FigureDraft> drafts;
  final Taxonomy taxonomy;
  final PhraseStructure phraseStructure;

  /// The dance's formation shape, which free-text entry reads a ring's size
  /// from (an English "circle half way" is two places in a duple minor,
  /// three in a triple minor; ADR-006 §7.3), and which decides whether the
  /// figure editor offers the four-face-four relationships (#2907; see
  /// [offerableDancerSets]). Null where there is no dance.
  final FormationShape? formationShape;

  /// The dance's formation detail as it stands now, which tells free-text
  /// entry a longways set described as "Becket" is a ring of four. Null where
  /// there is no dance.
  final String Function()? formationDetailOf;

  /// The dance's tune meter as it stands now ("3/2"), which free-text entry
  /// counts an English line's bar range by (`1-4 partners set` is 8 beats in
  /// 2/2, 12 in 3/2). Read when a line is entered, so an edit to the meter
  /// field counts at once. Null where there is no dance.
  final String Function()? meterOf;

  /// How free-text entry counts an English line's bar range where the dance's
  /// phrases differ in beats per bar (#2303), or null where one count of
  /// bars serves ([meterOf]). Read when a line is entered. The range counts
  /// from where the line is placed: after the rows Save writes as figures,
  /// or in place of the row it replaces ([figureStartBeat]).
  final BarTiming? Function()? barTimingOf;

  /// Dialect used for lingo-line styling (discouraged + role terms).
  /// Defaults to [Dialect.larksRobins] when `null` (has the standard
  /// discouraged-term list).
  final Dialect? dialect;

  /// Whether the enclosing dance is a mixer (issue #732).
  ///
  /// Forwarded to each [FigureParamEditor] so that dancer-set/pair dropdowns
  /// suppress the partner-series tokens except when the stored value is already
  /// one of them (see [offerableDancerSets]). Defaults to `false`.
  ///
  /// This is a deliberate implementation choice for callers that have no dance
  /// in context (e.g. the collection-wide defaults editor in
  /// `defaults_section.dart`): the default `false` means partner-series tokens
  /// are not offered, which is correct because a collection-wide default is
  /// applied to every new figure regardless of dance type, and seeding it with
  /// a mixer-specific token would be wrong for the large majority of dances.
  final bool mixer;

  /// Per-move parameter overrides applied when INSERTING a move (ROADMAP DD.3),
  /// keyed by move id then param key. When a move is selected (or a custom
  /// figure created), any override values for params present in that move's
  /// schema are overlaid on top of the taxonomy's `MoveDef` defaults — the user
  /// can still edit the row afterward. `null` (the default) or an absent
  /// move/param falls through to the pure taxonomy defaults (today's behavior).
  final Map<String, Map<String, Object?>>? moveParamDefaults;

  /// Called after any in-place edit to a draft (parent re-renders + revalidates).
  final VoidCallback onChanged;

  /// Appends a blank draft, whose Move box the list then opens.
  final VoidCallback onAdd;
  final ValueChanged<FigureDraft> onDelete;

  /// Optional: duplicate [draft], inserting a clone (fresh id, copied
  /// move/params/note/progression) right after it. When `null` the Duplicate
  /// overflow-menu item is hidden, so existing callers stay source-compatible.
  final ValueChanged<FigureDraft>? onDuplicate;

  /// Called when the user reorders figures. Uses pre-adjusted indices matching
  /// Flutter's [ReorderableListView.onReorderItem] semantics:
  /// ```dart
  /// final item = list.removeAt(oldIndex);
  /// list.insert(newIndex, item); // newIndex already adjusted
  /// ```
  /// `null` disables the inner reorderable list, which is used for nested
  /// container editors whose parent owns the ordering controls.
  final void Function(int oldIndex, int newIndex)? onReorder;

  /// Opens the **Add figures from text** sheet (#2326) and resolves to the
  /// rows it added (none when it was closed without adding). Null (the default) offers no such entry in the Add menu.
  final Future<List<FigureDraft>> Function()? onAddFromText;

  /// The row that a figure added now takes the place of, which Add figure opens
  /// instead of adding one: a stand still a new dance started with
  /// ([FigureDraft.isOpenPlace]). Null when there is none, or for a list whose
  /// stand stills are figures, as the starting figures in Settings are.
  final FigureDraft? Function()? nextOpenPlace;

  /// Asked by the screen to open a figure's Move box, or start a new figure,
  /// as the caller moves on from the dance's Title. Null (the default) leaves
  /// that to taps and the Add button.
  final FigureEntryController? figureEntryController;

  /// Told whether a row's Move box holds text that leaving it would apply,
  /// and able to settle it (AUTH-1), so the screen can count that text as
  /// unsaved and apply it on Save. Null (the default) gives the list one of
  /// its own, which still settles the box when another row opens or this one
  /// closes.
  final PendingMoveTextController? pendingMoveTextController;

  /// Replaces the row [draft] with the figure(s) parsed from a line typed into
  /// its Move box, in its place. Providing it gives the list free-text entry
  /// (issue #419): Enter on Move-box text that names no option, or is a
  /// shorthand ([MoveAutocomplete.onCustomSubmitted]), routes the line through the shared core parser ([parseFreeTextFigureEntry]) to here (#1177,
  /// decision D2) instead of making a stated custom figure. That is how a line
  /// is typed into the row Add opens ([onAdd], [nextOpenPlace]), as into any other row.
  /// A single typed line may yield more than one figure when it is a
  /// `;`-compound. Returns the number of figures accepted; 0 leaves the row as
  /// it was, and the line becomes a stated custom figure as it does in a list
  /// without free-text entry. Null (the default) keeps that behaviour always.
  final int Function(FigureDraft draft, List<Figure> figures)?
  onReplaceWithFreeText;

  /// [onReplaceWithFreeText] for a list whose rows know the line they were read
  /// from ([FigureDraft.readFrom]): they say why they are the figures they are,
  /// for the caller to correct, and ask about a line the app could not read
  /// (ADR-015). Replaces each row with the figures of its reading, as one edit;
  /// rows with the same reading, which one line became, are replaced together.
  /// Returns the number of figures accepted, or 0 to leave every row as it was.
  /// Used in place of [onReplaceWithFreeText]; null, no row says or asks.
  final int Function(Map<FigureDraft, LineReading> readings)?
  onReplaceWithReadings;

  /// Offered each line typed into the Move box of the row [draft] before it is
  /// parsed (#709, #1847): when the line is a shorthand for one of the user's
  /// own figures, a compound or (#1023) a new figure, that can be used (with or
  /// without a leading or trailing beat count, #1861), or a `;` list with one
  /// as a clause (#1866), it puts that shorthand's rows in the row's place, so
  /// the old row is replaced as a parsed line replaces it, and returns how many
  /// rows replaced it. A line it declines (0) is parsed and replaces the row as
  /// usual (#1177). Only used with free-text entry ([onReplaceWithFreeText]);
  /// null offers none.
  final int Function(FigureDraft draft, String line)? onReplaceWithShorthand;

  /// Whether [token] is a shorthand for one of the user's own figures, a
  /// compound or a new figure, that the Move box should take as a shorthand
  /// on Enter (see [MoveAutocomplete.submitsAsText]); [shorthandMappings] answers for the
  /// plain ones. Null: none.
  final bool Function(String token)? isOwnShorthandToken;

  /// User-defined shorthand → figure(s) mappings (issue #420) consulted
  /// during free-text entry before the parser (after
  /// [onReplaceWithShorthand], whose caller lets a figure shorthand with
  /// the same token win): a typed line matching a shorthand token (whole
  /// line, or one `;` clause, case-insensitive, with an optional leading or
  /// trailing beat count split off; see [parseFreeTextFigureEntry]) expands to
  /// the mapped figures instead of being parsed. `null` (the default) disables shorthand expansion, preserving the
  /// pure #419 parse behavior. Only relevant with free-text entry
  /// ([onReplaceWithFreeText]).
  final ShorthandMappings? shorthandMappings;

  /// Resolves the GLOBAL walkthrough-snippet library default for a figure draft
  /// (#411) — the text stored for the draft's figure signature, ignoring any
  /// per-dance override. `null` (the default) hides the per-figure walkthrough
  /// snippet affordance entirely (e.g. no snippet-library scope in the tree).
  final String? Function(FigureDraft draft)? snippetLibraryDefaultFor;

  /// Invoked when the user commits a per-figure walkthrough snippet edit (the
  /// field loses focus). The parent runs the learn-on-first-entry /
  /// divergence-prompt flow (#411) and may update [draft.walkthroughOverride]
  /// and/or the global library. Only wired when [snippetLibraryDefaultFor] is.
  final void Function(FigureDraft draft)? onSnippetCommitted;

  /// Whether this dance-scoped editor should expose the per-figure display
  /// wording override. Disabled for reusable defaults and shorthand mappings,
  /// where a per-dance value would be misleading.
  final bool showWordingOverride;

  /// Whether a figure entered here must state every param that requires it
  /// before its container saves (taxonomy v40: a pass by's or pass through's
  /// who and where), so each such figure says so under its fields. Only the
  /// dance editor refuses the save; elsewhere nothing would enforce it.
  final bool requireStatedParams;

  /// Enables canonical discouraged-term wording only for read-only,
  /// dance-scoped summaries. Settings editors leave this disabled so their
  /// collapsed previews match the literal editable values.
  final bool canonicalizeDiscouragedTerms;

  /// Groups [draft] with the figure immediately after it into a **meanwhile**
  /// group (#590/#593): the caller replaces both top-level entries with one
  /// group draft whose sides are the two originals. `null` (the default)
  /// hides the "Group with next" row-menu affordance entirely, mirroring
  /// [onDuplicate] — existing callers stay source-compatible.
  final ValueChanged<FigureDraft>? onGroupWithNext;

  /// Groups [draft] with the following row as a modifier container.
  final ValueChanged<FigureDraft>? onGroupWithNextAsModifier;

  /// Groups [draft] with the following row as a sequence container. Offered
  /// only while the two rows' counts together fit in the phrase of
  /// [phraseStructure] the first row starts in.
  final ValueChanged<FigureDraft>? onGroupWithNextAsSequence;

  /// Collapses a meanwhile group back to a plain figure (#593): called when a
  /// 2-side group has one of its sides removed, leaving [remainingSide]. The
  /// caller replaces [groupDraft]'s top-level list slot with [remainingSide].
  /// `null` hides the remove-side affordance's collapse behavior (only
  /// relevant when [onGroupWithNext] is also wired, since that's the only way
  /// a group is created).
  final void Function(FigureDraft groupDraft, FigureDraft remainingSide)?
  onCollapseMeanwhileGroup;
  final ValueChanged<FigureDraft>? onConvertToMeanwhile;
  final ValueChanged<FigureDraft>? onConvertToModifier;
  final ValueChanged<FigureDraft>? onConvertToSequence;
  final ValueChanged<FigureDraft>? onUngroupContainer;

  /// Adds a new meanwhile container draft through the list-level Add menu and
  /// returns the inserted draft's id. When `null`, the existing single Add
  /// button is retained.
  final Future<String?> Function()? onAddMeanwhile;

  /// Adds a new modifier container through the list-level Add menu.
  final Future<String?> Function()? onAddModifier;

  /// Adds a new sequence container through the list-level Add menu.
  final Future<String?> Function()? onAddSequence;

  /// Appends a blank heading, comment or diagram and returns its row's id
  /// (ADR-014). Wired only where the rows are a dance's own list: no group,
  /// shorthand, compound or default figure can hold such a line.
  final Future<String?> Function(FigureLineKind kind)? onAddLine;

  /// Makes a free-text row a heading or a comment (ADR-014 §7). Wired where
  /// [onAddLine] is, and for the same reason.
  final void Function(FigureDraft draft, FigureLineKind kind)? onMakeLine;

  /// Leaves rows out of the dance's count, or counts them again (ADR-014 §5).
  /// Wired where [onAddLine] is: only a dance's own rows have a place in a
  /// count. The field for a row's own phrase label goes with it, except in a
  /// [freeForm] dance, which shows none.
  final void Function(Iterable<FigureDraft> rows, {required bool uncounted})?
  onSetUncounted;

  /// Whether list-level insertion affordances are available.
  final bool allowAdding;

  /// Whether row-level duplicate affordances are available.
  final bool allowDuplicating;

  /// Whether phrase labels and the beat summary are shown.
  final bool showPhraseStructure;

  /// Whether the dance is free-form patter (ADR-007 §8.1): no phrase labels,
  /// and a beat summary of the total alone, with nothing to measure it
  /// against. [phraseStructure] is then [PhraseStructure.unphrased], so a
  /// sequence has no phrase to fit.
  final bool freeForm;

  /// Whether ordinary figure editors offer the structural `modifier` and
  /// `sequence` options. Settings lists whose persistence accepts ordinary
  /// figures only disable this affordance.
  final bool allowModifierSelection;

  /// Whether text that names no move becomes a custom figure. The compound
  /// editor (#709) turns it off: a compound's parts must be taxonomy figures,
  /// whose slots it can fill.
  final bool allowCustom;

  /// Whether a figure can be marked as where the dance progresses. A line that
  /// is explained turns it off (ADR-015): that says where a figure stands in its
  /// dance, not what it is.
  final bool allowProgression;

  /// The user's own compound figures a top-level row's move picker offers
  /// (#709); picking one turns the row into a [FigureDraft.compound]
  /// placeholder. Null or empty offers none. Only the dance editor sets it, and
  /// only while Custom Figures is on: the nested container editors never
  /// receive it, so no placeholder can become a meanwhile side or a modifier
  /// child.
  final List<UserGlossaryEntry>? compoundOptions;

  /// Looks a placeholder row's compound up as it is now, to edit its
  /// arguments and show what it expands to. Null in every editor that cannot
  /// hold a placeholder.
  final CompoundResolver? resolveCompound;

  /// The user's own new figures (#1023) a row's move picker offers, in a
  /// meanwhile side or modifier child too (maintainer decision 11): picking
  /// one makes the row a use of it. Null or empty offers none; only the dance
  /// editor sets it, and only while Custom Figures is on.
  final List<UserGlossaryEntry>? userFigureOptions;

  /// Whether ordinary children may be converted into a container of another
  /// kind than their parent. Nested editors at the maximum depth disable this
  /// so the selector cannot create a third structural level.
  final bool allowNestedContainerSelection;

  /// Prefix for widget keys when multiple editors share one screen.
  final String keyPrefix;

  @override
  State<FigureListEditor> createState() => _FigureListEditorState();
}

/// How a line that waits to be explained reads now, from [lessons]: the
/// reading, if the caller's lessons give one by now, and the app's guess at the
/// figures, if it has one.
typedef _WaitingLine = ({
  LearnedWordings lessons,

  /// What the beats of the line's bars depend on.
  (BarTiming?, String?, int) bars,

  /// What the line reads as, or null while no lesson reads it. It may need none,
  /// once the remark that ends it is kept as a note.
  ResolvedLine? read,
  LearnedReading? guess,
});

/// How a side that waits to be explained reads now ([_WaitingLine]), in a group
/// that states [groupBeats]. The [figure] is [guess]'s, where a lesson reads it.
typedef _WaitingSide = ({
  LearnedWordings lessons,
  int groupBeats,
  Figure? figure,
  LearnedReading? guess,
});

/// What a row asks about: the line of the reading, or that of one of its sides.
typedef _Asked = (LineReading, String?);

extension on _WaitingLine {
  bool get hasGuess => guess != null || read != null;
}

class _FigureListEditorState extends State<FigureListEditor> {
  /// The id of the draft currently "cut" (awaiting a paste destination), or
  /// `null` when no cut is in progress.
  String? _cutDraftId;

  /// Id of the currently expanded (editing) draft, or `null` when every figure
  /// is collapsed. Tracked by id — never index — so reorders and deletions
  /// can't misroute the open editor to the wrong figure.
  String? _openDraftId;

  /// Set when the Add flow needs the freshly-appended figure to auto-expand +
  /// focus its Move field after the parent rebuilds with the new draft.
  bool _openLastAfterAdd = false;
  final Set<String> _pendingMeanwhileDraftIds = {};

  /// Serves the Move boxes when the screen passes no
  /// [FigureListEditor.pendingMoveTextController] and no list encloses this
  /// one.
  PendingMoveTextController? _ownPendingMoveText;

  /// The screen's controller; else, for the list a group draws for a group
  /// inside it, the enclosing list's, so Save and Back reach its Move boxes
  /// too; else this list's own.
  PendingMoveTextController get _pendingMoveText =>
      widget.pendingMoveTextController ??
      PendingMoveTextScope.maybeOf(context) ??
      (_ownPendingMoveText ??= PendingMoveTextController());

  /// Per-row focus nodes (keyed by draft id) so the collapsed summary is
  /// keyboard-focusable, can receive Enter/Space/Alt+Arrow, and can be
  /// re-focused after collapse/delete/reorder.
  final Map<String, FocusNode> _rowFocusNodes = {};

  /// Focus target of last resort after deleting the final figure.
  final FocusNode _addButtonFocusNode = FocusNode(debugLabel: 'figure-add');

  /// First item of the Add menu. Opening the menu does not move focus
  /// into the menu, so without this a keyboard user's Down/Tab/Enter land on
  /// the page behind it (#1821).
  final FocusNode _addMenuFirstItemFocusNode = FocusNode(
    debugLabel: 'figure-add-menu-first',
  );

  /// What was last worked out for each line that waits to be explained.
  final _waitingLines = Expando<_WaitingLine>();

  /// The same for each side, by its line.
  final _waitingSides = Expando<Map<String, _WaitingSide>>();

  Dialect get _dialect => widget.dialect ?? Dialect.larksRobins;
  AppLocalizations get _l10n => AppLocalizations.of(context);

  ValueKey<String> _key(String suffix) =>
      ValueKey('${widget.keyPrefix}-$suffix');

  FocusNode _rowFocusNode(String id) => _rowFocusNodes.putIfAbsent(
    id,
    () => FocusNode(debugLabel: 'figure-row-$id'),
  );

  @override
  void initState() {
    super.initState();
    widget.figureEntryController?.attach(_startFigureEntry);
  }

  @override
  void didUpdateWidget(FigureListEditor old) {
    super.didUpdateWidget(old);
    if (old.figureEntryController != widget.figureEntryController) {
      old.figureEntryController?.detach(_startFigureEntry);
      widget.figureEntryController?.attach(_startFigureEntry);
    }
    final ids = widget.drafts.map((d) => d.id).toSet();

    // Auto-open + focus the figure the Add flow just appended.
    if (_openLastAfterAdd) {
      _openLastAfterAdd = false;
      if (widget.drafts.isNotEmpty) {
        final newId = widget.drafts.last.id;
        _openDraftId = newId;
        _ensureVisibleSoon(newId);
        _announce(
          _l10n.danceEditorAddedFigureChooseMove(
            _figureNumber(widget.drafts.length - 1),
          ),
        );
      }
    }

    // Collapse the editor if its draft was removed externally.
    if (_openDraftId != null && !ids.contains(_openDraftId)) {
      _openDraftId = null;
    }

    // Drop focus nodes for drafts that no longer exist.
    final stale = _rowFocusNodes.keys.where((k) => !ids.contains(k)).toList();
    for (final k in stale) {
      _rowFocusNodes.remove(k)?.dispose();
    }

    _openPendingContainerDraft(rebuild: false);
  }

  @override
  void dispose() {
    for (final node in _rowFocusNodes.values) {
      node.dispose();
    }
    _addButtonFocusNode.dispose();
    _addMenuFirstItemFocusNode.dispose();
    widget.figureEntryController?.detach(_startFigureEntry);
    _ownPendingMoveText?.dispose();
    super.dispose();
  }

  /// The number of the row at [index] among the figures, headings, comments
  /// and diagrams not counted ([FigureSteps.stepNumber]).
  int _figureNumber(int index) =>
      widget.drafts.take(index + 1).where((draft) => !draft.isLine).length;

  void _announce(String message) {
    if (!mounted) return;
    SemanticsService.sendAnnouncement(
      View.of(context),
      message,
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  void _ensureVisibleSoon(String id) {
    // Respect "Reduce motion" (ROADMAP G.7): jump instantly when it's on.
    final reduceMotion = ReduceMotionScope.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _rowFocusNodes[id]?.context;
      if (ctx != null && ctx.mounted) {
        Scrollable.ensureVisible(
          ctx,
          duration: reduceMotion ? Duration.zero : AppMotion.short,
          alignment: 0.1,
        );
      }
    });
  }

  // --- Cut / paste ----------------------------------------------------------
  void _startCut(String draftId) => setState(() => _cutDraftId = draftId);
  void _cancelCut() => setState(() => _cutDraftId = null);

  /// Moves the cut draft to just before [beforeIndex] (in the original list).
  /// Uses pre-adjusted semantics for the [widget.onReorder] call.
  void _paste(int beforeIndex) {
    final cutId = _cutDraftId;
    if (cutId == null) return;
    final onReorder = widget.onReorder;
    if (onReorder == null) return;
    final cutIndex = widget.drafts.indexWhere((d) => d.id == cutId);
    if (cutIndex == -1) {
      setState(() => _cutDraftId = null);
      return;
    }
    setState(() => _cutDraftId = null);
    // After removing the cut item, the insertion point shifts down by one if
    // beforeIndex is after the cut item.
    final finalPos = beforeIndex > cutIndex ? beforeIndex - 1 : beforeIndex;
    final isLine = widget.drafts[cutIndex].isLine;
    onReorder(cutIndex, finalPos);
    _announce(
      isLine
          ? _l10n.danceEditorFigureMovedAnnouncement(
              finalPos + 1,
              widget.drafts.length,
            )
          : _l10n.danceEditorFigurePastedAnnouncement(finalPos + 1),
    );
  }

  // --- Reorder --------------------------------------------------------------
  /// Reorders using pre-adjusted (`onReorderItem`) semantics and announces the
  /// new position. When [refocus] is set the moved row regains focus so
  /// keyboard users can chain Alt+Arrow / menu moves.
  void _reorder(int oldIndex, int newIndex, {bool refocus = false}) {
    if (oldIndex < 0 || oldIndex >= widget.drafts.length) return;
    final onReorder = widget.onReorder;
    if (onReorder == null) return;
    final movedId = widget.drafts[oldIndex].id;
    onReorder(oldIndex, newIndex);
    _announce(
      _l10n.danceEditorFigureMovedAnnouncement(
        newIndex + 1,
        widget.drafts.length,
      ),
    );
    if (refocus) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _rowFocusNode(movedId).requestFocus(),
      );
    }
  }

  // --- Accordion ------------------------------------------------------------
  void _openDraft(String id) {
    // Opening a row closes the open one, and its Move box with it: settle the
    // box first, as leaving it does, since a tap does not always take focus.
    _pendingMoveText.settle();
    setState(() => _openDraftId = id);
    // Focus lands on the Move field via MoveAutocomplete.autofocus when the
    // editor mounts, but only for a blank or `stand_still` draft (genuine new
    // entry); opening an already-set figure leaves focus alone so the caller can
    // adjust its params. We intentionally do NOT scroll the list into view on
    // expand: the tapped/activated row is already visible, and an animated
    // viewport jump on every open is disorienting. (The Add flow still scrolls
    // its freshly-appended figure into view via _ensureVisibleSoon.)
    final i = widget.drafts.indexWhere((d) => d.id == id);
    if (i != -1) {
      final name = _figureDisplayName(
        widget.drafts[i],
        widget.taxonomy,
        _l10n,
        _dialect,
        UserFiguresScope.catalogOf(context),
      );
      _announce(switch (widget.drafts[i].lineKind) {
        null => _l10n.danceEditorEditingFigureAnnouncement(
          _figureNumber(i),
          name,
        ),
        final kind => _l10n.danceEditorEditingLineAnnouncement(
          kind.name,
          widget.drafts[i].lineText.trim().isEmpty ? 'no' : 'yes',
          name,
        ),
      });
    }
  }

  void _closeDraft(String id) {
    _pendingMoveText.settle();
    final i = widget.drafts.indexWhere((d) => d.id == id);
    if (_openDraftId == id) setState(() => _openDraftId = null);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _rowFocusNode(id).requestFocus(),
    );
    if (i != -1) {
      _announce(switch (widget.drafts[i].lineKind) {
        null => _l10n.danceEditorCollapsedFigureAnnouncement(_figureNumber(i)),
        final kind => _l10n.danceEditorCollapsedLineAnnouncement(kind.name),
      });
    }
  }

  void _toggleDraft(String id) =>
      _openDraftId == id ? _closeDraft(id) : _openDraft(id);

  /// Ctrl/Cmd+Enter: commit the current editor (edits are already live) and
  /// open the next figure's editor — or add a new figure when at the end.
  void _commitAndOpenNext(String id) {
    final i = widget.drafts.indexWhere((d) => d.id == id);
    if (i == -1) return;
    // The next row is the one after this row as it stands: settling the Move
    // box can apply a shorthand that replaces this row with several.
    final nextId = i < widget.drafts.length - 1
        ? widget.drafts[i + 1].id
        : null;
    _pendingMoveText.settle();
    if (nextId != null) {
      _openDraft(nextId);
    } else {
      _addFigure();
    }
  }

  /// Opens [draft]'s editor, whose Move box takes focus for a figure still to
  /// fill, and brings it into view; with null, starts a new figure as Add
  /// does ([FigureEntryController]). Returns whether it did.
  bool _startFigureEntry(FigureDraft? draft) {
    if (draft == null) {
      if (!widget.allowAdding) return false;
      _addFigure();
      return true;
    }
    if (!widget.drafts.contains(draft)) return false;
    _ensureVisibleSoon(draft.id);
    if (_openDraftId == draft.id) {
      // Already open, so its Move box, which takes focus only as its editor
      // mounts, would not take it again: close the editor and open it anew
      // on the next frame.
      _pendingMoveText.settle();
      setState(() => _openDraftId = null);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.drafts.contains(draft)) _openDraft(draft.id);
      });
      return true;
    }
    _openDraft(draft.id);
    return true;
  }

  void _addFigure() {
    if (!widget.allowAdding) return;
    // The new row opens in place of the open one.
    _pendingMoveText.settle();
    if (widget.nextOpenPlace?.call() case final place?) {
      _startFigureEntry(place);
      return;
    }
    _openLastAfterAdd = true;
    widget.onAdd();
  }

  /// Opens the **Add figures from text** sheet (#2326) and, when it added
  /// rows, announces how many and brings the last of them into view.
  Future<void> _addFromText(
    Future<List<FigureDraft>> Function() onAddFromText,
  ) async {
    if (!widget.allowAdding) return;
    // A Move box with text in it is settled first, as any other Add does.
    _pendingMoveText.settle();
    final added = await onAddFromText();
    if (!mounted || added.isEmpty) return;
    final lines = added.where((draft) => draft.isLine).length;
    _announce(
      [
        if (added.length > lines)
          _l10n.danceEditorFreeTextFinishedAnnouncement(added.length - lines),
        if (lines > 0) _l10n.danceEditorTextLinesAddedAnnouncement(lines),
      ].join(' '),
    );
    // The menu item that opened the sheet has gone, so focus goes to the last
    // row added, as it goes to a new row from the other Add entries.
    final lastId = added.last.id;
    _ensureVisibleSoon(lastId);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _rowFocusNodes[lastId]?.requestFocus();
    });
  }

  Future<void> _addContainer(Future<String?> Function()? onAdd) async {
    if (!widget.allowAdding || onAdd == null) return;
    final draftId = await onAdd();
    if (!mounted || draftId == null) return;
    _pendingMeanwhileDraftIds.add(draftId);
    _openPendingContainerDraft(rebuild: true);
  }

  /// Opens the container or line an Add-menu entry just inserted, once it is in
  /// [FigureListEditor.drafts], and announces it by its kind.
  void _openPendingContainerDraft({required bool rebuild}) {
    final ready = _pendingMeanwhileDraftIds
        .where((id) => widget.drafts.any((draft) => draft.id == id))
        .toList();
    if (ready.isEmpty) return;
    final draftId = ready.last;
    _pendingMeanwhileDraftIds.removeAll(ready);

    void openDraft() => _openDraftId = draftId;
    if (rebuild) {
      setState(openDraft);
    } else {
      openDraft();
    }
    _ensureVisibleSoon(draftId);
    final added = widget.drafts.firstWhere((draft) => draft.id == draftId);
    if (added.lineKind case final kind?) {
      _announce(_l10n.danceEditorAddedLineAnnouncement(kind.name));
      return;
    }
    _announce(switch (added.containerKind) {
      modifierMove => _l10n.danceEditorAddedModifierAnnouncement,
      sequenceMove => _l10n.danceEditorAddedSequenceAnnouncement,
      _ => _l10n.danceEditorAddedMeanwhileAnnouncement,
    });
  }

  Widget _buildAddAffordance(BuildContext context, {required bool empty}) {
    if (!widget.allowAdding) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final onAddMeanwhile = widget.onAddMeanwhile;
    final onAddModifier = widget.onAddModifier;
    final onAddSequence = widget.onAddSequence;
    final onAddLine = widget.onAddLine;
    final addButton = empty
        ? FilledButton.icon(
            focusNode: _addButtonFocusNode,
            onPressed: _addFigure,
            icon: const Icon(Icons.add),
            label: Text(l10n.danceEditorAddFirstFigure),
          )
        : TextButton.icon(
            focusNode: _addButtonFocusNode,
            onPressed: _addFigure,
            icon: const Icon(Icons.add),
            label: Text(l10n.danceEditorAddFigure),
          );
    final onAddFromText = widget.onAddFromText;
    if (onAddMeanwhile == null &&
        onAddModifier == null &&
        onAddSequence == null &&
        onAddLine == null &&
        onAddFromText == null) {
      return KeyedSubtree(key: _key('add'), child: addButton);
    }

    return MenuAnchor(
      key: _key('add'),
      onOpen: () => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _addMenuFirstItemFocusNode.requestFocus();
      }),
      builder: (context, controller, child) => empty
          ? FilledButton.icon(
              focusNode: _addButtonFocusNode,
              onPressed: () =>
                  controller.isOpen ? controller.close() : controller.open(),
              icon: const Icon(Icons.add),
              label: Text(l10n.danceEditorAddFirstFigure),
            )
          : TextButton.icon(
              focusNode: _addButtonFocusNode,
              onPressed: () =>
                  controller.isOpen ? controller.close() : controller.open(),
              icon: const Icon(Icons.add),
              label: Text(l10n.danceEditorAddFigure),
            ),
      menuChildren: [
        MenuItemButton(
          key: _key('add-figure'),
          focusNode: _addMenuFirstItemFocusNode,
          onPressed: _addFigure,
          child: Text(l10n.danceEditorAddFigure),
        ),
        if (onAddFromText != null)
          MenuItemButton(
            key: _key('add-from-text'),
            onPressed: () => _addFromText(onAddFromText),
            child: Text(l10n.danceEditorAddFiguresFromText),
          ),
        if (onAddMeanwhile != null)
          MenuItemButton(
            key: _key('add-meanwhile'),
            onPressed: () => _addContainer(onAddMeanwhile),
            child: Text(l10n.danceEditorAddMeanwhile),
          ),
        if (onAddModifier != null)
          MenuItemButton(
            key: _key('add-modifier'),
            onPressed: () => _addContainer(onAddModifier),
            child: Text(l10n.danceEditorAddModifier),
          ),
        if (onAddSequence != null)
          MenuItemButton(
            key: _key('add-sequence'),
            onPressed: () => _addContainer(onAddSequence),
            child: Text(l10n.danceEditorAddSequence),
          ),
        if (onAddLine != null)
          for (final kind in FigureLineKind.values)
            MenuItemButton(
              key: _key('add-${kind.name}'),
              onPressed: () => _addContainer(() => onAddLine(kind)),
              child: Text(switch (kind) {
                FigureLineKind.heading => l10n.danceEditorAddHeading,
                FigureLineKind.comment => l10n.danceEditorAddComment,
                FigureLineKind.diagram => l10n.danceEditorAddDiagram,
              }),
            ),
      ],
    );
  }

  /// The line that [draft] asks about ([UnreadLineNotice]): one it holds as
  /// text, since the app could not read it, and that the caller has neither
  /// changed nor chosen to leave.
  LineReading? _unreadLineOf(FigureDraft draft) {
    final reading = draft.readFrom?.reading;
    return reading != null &&
            draft.move == customMove &&
            draft.customOrigin == CustomOrigin.importGap &&
            !reading.isLeftAsText &&
            BorrowedFiguresScope.danceFormReadOf(context) != null &&
            WordingLessonsScope.maybeReadOf(context) != null &&
            hasLessonWords(reading.line)
        ? reading
        : null;
  }

  /// The sides of [draft] that it asks about ([UnreadLineNotice]): those of a
  /// meanwhile, read from a line, that the app could not read and that the caller has
  /// neither changed nor chosen to leave. Their lines have canonical role words.
  List<UnreadSide> _unreadSidesOf(FigureDraft draft) {
    final reading = draft.readFrom?.reading;
    if (reading == null ||
        reading.isLeftAsText ||
        draft.meanwhileSides == null ||
        BorrowedFiguresScope.danceFormReadOf(context) == null ||
        WordingLessonsScope.maybeReadOf(context) == null) {
      return const [];
    }
    final group = _figureOf(draft);
    return [
      if (group != null &&
          group.subFigures.length == draft.meanwhileSides!.length)
        for (final unread in unreadSidesOf(group))
          if (!reading.sidesLeftAsText.contains(unread.line) &&
              hasLessonWords(unread.line))
            unread,
    ];
  }

  /// [draft] as it is saved, with canonical role words.
  Figure? _figureOf(FigureDraft draft) {
    final figure = draft.toFigure(
      canonicalizeNote: (note) => canonicalizeText(note, _dialect),
    );
    if (figure == null || !figure.isMeanwhile) {
      return figure == null ? null : _inCanonicalWords(figure);
    }
    return figure.copyWith(
      params: {
        ...figure.params,
        'figures': [...figure.subFigures.map(_inCanonicalWords)],
      },
    );
  }

  Figure _inCanonicalWords(Figure figure) => switch (figure.params['text']) {
    final String text when figure.isCustom => figure.copyWith(
      params: {...figure.params, 'text': canonicalizeText(text, _dialect)},
    ),
    _ => figure,
  };

  /// The row of [reading]'s line that asks about its side [side], or null.
  FigureDraft? _rowAsking(LineReading reading, String side) => _rowsOf(reading)
      .where((row) => _unreadSidesOf(row).any((unread) => unread.line == side))
      .firstOrNull;

  /// How [side], the line of one that [draft] asks about, reads by now: as a
  /// lesson reads it, if one does and the group can have that, and the app's guess.
  _WaitingSide _waitingSide(FigureDraft draft, String side) {
    final lessons = WordingLessonsScope.maybeReadOf(
      context,
    )!.wordingsFor(BorrowedFiguresScope.danceFormReadOf(context)!);
    final groupBeats = draft.beatsTouched ? draft.beats : 0;
    final known = _waitingSides[draft.readFrom!.reading] ??= {};
    final last = known[side];
    if (last != null &&
        identical(last.lessons, lessons) &&
        last.groupBeats == groupBeats) {
      return last;
    }
    final shown = _shown(side);
    final learned = _readLine(widget.drafts.indexOf(draft), shown).learned;
    return known[side] = (
      lessons: lessons,
      groupBeats: groupBeats,
      figure: learned == null
          ? null
          : figureOfSide(
              learned.figures,
              groupBeats: groupBeats,
              taxonomy: widget.taxonomy,
            ),
      guess:
          learned ??
          (_isShorthandWithCount(shown)
              ? null
              : lessons.candidates(side).firstOrNull),
    );
  }

  /// What [draft], a meanwhile, was read from, now that [sides] of it are what the
  /// lines [lines] mean: with what the caller has changed in it since, and nothing of
  /// its own that goes on by itself ([FigureDraft.carryLineExtras]). Any other figure
  /// of the line keeps the reading it has.
  LineReading _readingWithSides(
    FigureDraft draft,
    Map<int, Figure> sides, {
    required Iterable<String> lines,
    Iterable<String> lessonIds = const [],
  }) {
    final from = draft.readFrom!;
    final reading = from.reading;
    var group = withSides(_withoutDerivedBeats(draft), sides);
    // They can last longer than the line says.
    if (group.beats > 0 &&
        sides.values.any((side) => side.beats > group.beats)) {
      group = group.copyWith(params: {...group.params, 'beats': 0});
    }
    return LineReading(
        typed: reading.typed,
        line: reading.line,
        figures: [
          group.withoutStepMarks.copyWith(
            note: canonicalizeText(
              splitRowNote(draft.note, from).read,
              _dialect,
            ),
            wordingOverride: null,
            walkthroughOverride: null,
          ),
        ],
        taughtSides: {
          0: {
            // The rows may be in another order by now, or one of them gone.
            ...?reading.taughtSides[reading.asPlaced.indexWhere(
              (placed) => withoutOwnWords(placed) == from.figure,
            )],
            ...sides.keys,
          },
        },
        hasReason: false,
        isPartly: reading.isPartly || reading.figures.length > 1,
        kind: LearnedReadingKind.parts,
        lessonIds: {...reading.lessonIds, ...lessonIds}.toList(),
        lessonLines: {...reading.lessonLines, ...lines}.toList(),
      )
      ..sidesLeftAsText.addAll(reading.sidesLeftAsText)
      ..hasUnkeptSide = reading.hasUnkeptSide;
  }

  /// [draft], a meanwhile, as a figure without a count that only its sides give it,
  /// and without those of its sides that only their moves or the app give them.
  Figure _withoutDerivedBeats(FigureDraft draft) {
    final group = _figureOf(draft)!;
    final reading = draft.readFrom!.reading;
    Set<(Object?, int)> texts(List<Figure> figures) => {
      for (final figure in figures)
        for (final side in figure.subFigures)
          if (side.isCustom)
            (_inCanonicalWords(side).params['text'], side.beats),
    };
    // Text has a count as it is placed, though its line states none.
    final given = texts(reading.asPlaced).difference(texts(reading.figures));
    return group.copyWith(
      params: {
        ...group.params,
        if (!draft.beatsTouched) 'beats': 0,
        'figures': List<Figure>.unmodifiable([
          for (final (i, side) in group.subFigures.indexed)
            side.isContainer ||
                    draft.meanwhileSides![i].beatsTouched &&
                        !given.contains((side.params['text'], side.beats))
                ? side
                : side.copyWith(params: {...side.params}..remove('beats')),
        ]),
      },
    );
  }

  /// What the rows ask about that can be read by now, or with [read] false cannot:
  /// each line, and each side with the line it is in.
  Set<_Asked> _asked({required bool read}) => {
    for (final draft in widget.drafts)
      if (_unreadLineOf(draft) case final reading?) ...{
        if ((_waitingLine(reading).read != null) == read) (reading, null),
      } else
        for (final (side: _, :line) in _unreadSidesOf(draft))
          if ((_waitingSide(draft, line).figure != null) == read)
            (draft.readFrom!.reading, line),
  };

  /// How [reading]'s line, which waits to be explained, reads by now.
  _WaitingLine _waitingLine(LineReading reading) {
    final lessons = WordingLessonsScope.maybeReadOf(
      context,
    )!.wordingsFor(BorrowedFiguresScope.danceFormReadOf(context)!);
    final last = _waitingLines[reading];
    final index = _indexOf(reading);
    final timing = widget.barTimingOf?.call();
    final bars = (
      timing,
      widget.meterOf?.call(),
      timing == null || index == -1 ? 0 : _startBeatOf(index),
    );
    if (last != null && identical(last.lessons, lessons) && last.bars == bars) {
      return last;
    }
    final read = index == -1
        ? null
        : _readLine(index, reading.shownIn(_dialect));
    final learned = read?.learned;
    final isRead =
        learned != null ||
        read != null &&
            WordingLessonsScope.maybeReadOf(context)!.keepRemarks.value &&
            !leavesLineUnread(read.figures);
    return _waitingLines[reading] = (
      lessons: lessons,
      bars: bars,
      read: isRead ? read : null,
      // A suggestion knows nothing of a shorthand that the line has for one of
      // its figures.
      guess:
          learned ??
          (splitTopLevel(
                reading.shownIn(_dialect),
                ';',
              ).any(_isShorthandWithCount)
              ? null
              : lessons.candidates(reading.line).firstOrNull),
    );
  }

  /// The place of the first row that [reading]'s line became, or -1. Found by the
  /// line, since undoing an edit or changing the dialect puts other drafts in the
  /// list.
  int _indexOf(LineReading reading) => widget.drafts.indexWhere(
    (draft) => identical(draft.readFrom?.reading, reading),
  );

  /// [announcement] of the rows from [index] on, and what the first is asked,
  /// when it is a line the app could not read.
  String _withUnread(String announcement, int index) {
    final draft = widget.drafts[index];
    if (_unreadLineOf(draft) case final reading?) {
      return '$announcement ${UnreadLineNotice.message(_l10n, hasGuess: _waitingLine(reading).hasGuess)}';
    }
    final side = _unreadSidesOf(draft).firstOrNull?.line;
    return side == null
        ? announcement
        : '$announcement ${UnreadLineNotice.message(_l10n, side: _shown(side), hasGuess: _waitingSide(draft, side).guess != null)}';
  }

  /// The beats that the app takes the unread [line] at [index] to state in a way
  /// that only its own reader knows, in the bars that the dance has now, or null.
  int? _countOf(int index, String line) => countInReading(
    line,
    _builtInReading(index, line, splitCounts: false),
    bars: _barsOf(index, line),
  )?.beats;

  /// The beats of the bars that [line] starts with at [index], or null.
  int? _barsOf(int index, String line) {
    if (BorrowedFiguresScope.danceFormReadOf(context) != DanceForm.ecd) {
      return null;
    }
    final timing = widget.barTimingOf?.call();
    return ecdBarBeats(
      line,
      meter: widget.meterOf?.call(),
      timing: timing,
      startBeat: timing == null ? 0 : _startBeatOf(index),
    );
  }

  /// The beat at which the row at [index] starts.
  int _startBeatOf(int index) => figureStartBeat(
    widget.drafts.take(index),
    structure: widget.phraseStructure,
    replacing: widget.drafts[index],
  );

  /// What [draft] says it was read from: nothing for a row that holds its line as
  /// text, or when a row of its line has become something that no line can be taught
  /// to mean. Correcting the line would leave that one out.
  LineReading? _readingOf(FigureDraft draft) {
    final reading = draft.readFrom?.reading;
    if (reading == null ||
        !reading.hasReason ||
        widget.onReplaceWithReadings == null ||
        BorrowedFiguresScope.danceFormReadOf(context) == null ||
        WordingLessonsScope.maybeReadOf(context) == null) {
      return null;
    }
    return _rowsOf(reading).every(
          (row) => switch (row.toFigure()) {
            final figure? => isForLesson(figure, widget.taxonomy),
            null => false,
          },
        )
        ? reading
        : null;
  }

  /// The rows that [reading]'s line became, as far as they are still here. Found
  /// by the line, since undoing an edit or changing the dialect puts other drafts
  /// in the list.
  List<FigureDraft> _rowsOf(LineReading reading) => [
    for (final draft in widget.drafts)
      if (identical(draft.readFrom?.reading, reading)) draft,
  ];

  String _shown(String text) =>
      FigureRenderer(widget.taxonomy).renderFreeText(text, _dialect);

  /// Says why the line of the row [id] became the figures it did, and lets the
  /// caller correct them.
  Future<void> _showReading(String id) async {
    // A move typed in the row's box is entered first, and may change the row.
    _pendingMoveText.settle();
    final draft = widget.drafts.where((draft) => draft.id == id).firstOrNull;
    final reading = draft == null ? null : _readingOf(draft);
    if (draft == null || reading == null) return;
    final form = BorrowedFiguresScope.danceFormReadOf(context);
    final lessons = WordingLessonsScope.maybeReadOf(context);
    if (form == null || lessons == null) return;
    final correct = await showLineReading(
      context,
      reading: reading,
      isChanged: draft.isChangedSinceRead,
      pieces: lessons
          .wordingsFor(form)
          .explain(reading.line, reading.figures, dialect: Dialect.canonical),
      taxonomy: widget.taxonomy,
      dialect: _dialect,
    );
    if (!correct || !mounted) return;
    await _explainLine(
      reading,
      toCorrect: [
        for (final row in _rowsOf(reading))
          if (row.toFigure(
                canonicalizeNote: (note) => canonicalizeText(note, _dialect),
              )
              case final figure?)
            // As the row is now, but without what the caller wrote in its note,
            // or for its wording: that is about this dance.
            withoutOwnWords(figure, notes: true).copyWith(
              note: canonicalizeText(
                splitRowNote(row.note, row.readFrom!).read,
                _dialect,
              ),
            ),
      ],
    );
  }

  /// Asks which figure the line of [reading] is, puts the answer in its place,
  /// and keeps it as a lesson (ADR-015). The other lines that wait and can be
  /// read now are then read too. With figures [toCorrect], the line was read as
  /// those, and the caller says what is wrong with them.
  ///
  /// With [side], the line of one that the row asks about ([_unreadSidesOf]), it is
  /// only that one.
  Future<void> _explainLine(
    LineReading reading, {
    String? side,
    List<Figure>? toCorrect,
  }) async {
    final borrowed = BorrowedFiguresScope.maybeOf(context);
    final lessons = WordingLessonsScope.maybeReadOf(context);
    if (borrowed == null || lessons == null) return;
    final form = borrowed.danceForm;
    final messenger = ScaffoldMessenger.of(context);
    final l10n = _l10n;
    final text = side ?? reading.line;
    final line = side == null ? reading.shownIn(_dialect) : _shown(side);
    final index = _indexOf(reading);
    final asking = side == null ? null : _rowAsking(reading, side);
    if (side != null && asking == null) return;
    final waiting = toCorrect == null && side == null
        ? _waitingLine(reading)
        : null;
    final guess = side == null
        ? waiting?.guess
        : _waitingSide(asking!, side).guess;
    final timing = context
        .getInheritedWidgetOfExactType<BarTimingScope>()
        ?.timing;
    final count = index == -1 || side != null ? null : _countOf(index, line);
    final startBeat = timing == null || index == -1 ? 0 : _startBeatOf(index);
    final rule = lessons.lessonFor(text, form);
    // Those that can be read before this answer, which the caller may have undone.
    final readable = _asked(read: true);
    final answer = await Navigator.of(context).push<ExplainedLine>(
      MaterialPageRoute(
        builder: (_) => ExplainLineScreen(
          line: line,
          form: form,
          dialect: _dialect,
          wordingDialect: borrowed.wordingDialect,
          mixer: widget.mixer,
          formationShape: widget.formationShape,
          moveParamDefaults: widget.moveParamDefaults,
          guess:
              toCorrect ?? guess?.figures ?? waiting?.read?.figures ?? const [],
          guessTaught: toCorrect == null
              ? guess?.taught ?? const {}
              : {for (final (i, _) in toCorrect.indexed) i},
          leftOpen: guess?.unstated ?? const [],
          isCorrection: toCorrect != null,
          isSide: side != null,
          isExisting: rule != null,
          exactOnly: rule?.exactOnly ?? false,
          count: count,
          timing: timing,
          startBeat: startBeat,
          lessons: lessons.lessonsFor(form),
        ),
      ),
    );
    if (answer == null) return;
    final others = {
      if (mounted)
        for (final other in {..._asked(read: true), ..._asked(read: false)})
          if (other != (reading, side) && !readable.contains(other)) other,
    };
    var placed = 0;
    final answered = <FigureDraft, LineReading>{};
    final rows = mounted ? _rowsOf(reading) : const <FigureDraft>[];
    if (side != null && rows.isNotEmpty) {
      Figure? lasting(int beats) => figureOfSide(
        answer.figures,
        groupBeats: beats,
        taxonomy: widget.taxonomy,
      );
      for (final row in rows) {
        final figure =
            (row.beatsTouched ? lasting(row.beats) : null) ?? lasting(0);
        final sides = {
          if (figure != null)
            for (final unread in _unreadSidesOf(row))
              if (unread.line == side) unread.side: figure,
        };
        if (sides.isNotEmpty) {
          answered[row] = _readingWithSides(row, sides, lines: [side]);
        }
      }
    } else if (rows.isNotEmpty) {
      final whole = LineReading(
        typed: reading.typed,
        line: reading.line,
        figures: answer.figures,
        taught: {for (final (i, _) in answer.figures.indexed) i},
        // It comes from a rule once there is one.
        hasReason: false,
        kind: LearnedReadingKind.exact,
        lessonLines: [reading.line],
      );
      for (final row in rows) {
        answered[row] = whole;
      }
    }
    if (answered.isNotEmpty) {
      placed = widget.onReplaceWithReadings?.call(answered) ?? 0;
      if (placed > 0) {
        final index = _indexOf(answered.values.first);
        _afterRowReplaced(widget.drafts[index], index, placed, left: false);
        // The other sides are those of the new rows, or of one left as it is.
        others.addAll({
          for (final (of, line) in others)
            if (of == reading)
              for (final read in answered.values) (read, line),
        });
      }
    }
    // The rows with this very line are read again with this answer.
    final uses = lessons.uses();
    final kept = await keepLesson(
      lessons,
      text: text,
      figures: answer.figures,
      form: form,
      exactOnly: answer.exactOnly,
      isCorrection: toCorrect != null,
    );
    var read = 0;
    for (final read in answered.values) {
      if (kept != LessonKept.kept) {
        read.hasUnkeptSide = side != null;
      } else {
        read.giveReasonOfSides();
      }
    }
    if (mounted) {
      setState(() {});
      read = _readWaitingLines(others, uses);
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          [
            lessonKeptMessage(l10n, kept, line, isPlaced: placed > 0),
            if (read > 0) l10n.unreadLinesAlsoRead(read),
          ].join(' '),
        ),
      ),
    );
  }

  /// Puts the figures of those [asked] that can be read by now in the place of
  /// their rows, or of their sides, and returns how many lines that is. It is an edit of its own, so
  /// that undoing it leaves the answer that led to it. The lessons that read them
  /// are kept as [uses].
  int _readWaitingLines(Set<_Asked> asked, LessonUses uses) {
    final readings = <FigureDraft, LineReading>{};
    final learned = <LearnedReading>[];
    var count = 0;
    for (final (index, draft) in widget.drafts.indexed) {
      final reading = _unreadLineOf(draft);
      if (reading == null) {
        final sides = <int, Figure>{};
        final guesses = <LearnedReading>[];
        for (final (:side, :line) in _unreadSidesOf(draft)) {
          if (!asked.contains((draft.readFrom!.reading, line))) continue;
          final waiting = _waitingSide(draft, line);
          if (waiting case (
            :final figure?,
            :final guess?,
            lessons: _,
            groupBeats: _,
          )) {
            sides[side] = figure;
            guesses.add(guess);
          }
        }
        if (sides.isEmpty) continue;
        final ids = {for (final guess in guesses) ...guess.lessonIds};
        readings[draft] = _readingWithSides(
          draft,
          sides,
          lessonIds: ids,
          lines: [
            for (final lesson in WordingLessonsScope.maybeReadOf(
              context,
            )!.lessonsFor(BorrowedFiguresScope.danceFormReadOf(context)!))
              if (ids.contains(lesson.id)) lesson.text,
          ],
        )..giveReasonOfSides();
        learned.addAll(guesses);
        count += guesses.length;
        continue;
      }
      if (!asked.contains((reading, null))) continue;
      final read = _waitingLine(reading).read;
      if (read == null) continue;
      readings[draft] = _readingFor(index, reading.shownIn(_dialect), read);
      learned.addAll([?read.learned]);
      count++;
    }
    final placed = widget.onReplaceWithReadings?.call(readings) ?? 0;
    if (placed <= 0) return 0;
    learned.forEach(uses.add);
    unawaited(uses.save());
    return count;
  }

  /// Keeps that the lessons [ids] read a line that is a row now.
  void _markUsed(Iterable<String> ids) {
    final lessons = WordingLessonsScope.maybeReadOf(context);
    if (lessons != null) unawaited(lessons.markUsed(ids));
  }

  void _skipUnread(FigureDraft draft, LineReading reading, {String? side}) {
    setState(() {
      if (side == null) {
        reading.isLeftAsText = true;
      } else {
        reading.sidesLeftAsText.add(side);
      }
    });
    _rowFocusNode(draft.id).requestFocus();
  }

  /// Replaces [draft] with the figure(s) parsed from [line], typed into its
  /// Move box and naming no move (#1177). Returns false when nothing was
  /// replaced, so the caller makes the line a stated custom figure instead.
  bool _replaceWithFreeText(
    FigureDraft draft,
    String line, {
    required bool left,
  }) {
    final onReplace = widget.onReplaceWithFreeText;
    if (onReplace == null) return false;
    final index = widget.drafts.indexOf(draft);
    if (index == -1) return false;
    final read = _readLine(index, line);
    // A shorthand for a compound or one of the user's figures is offered the
    // line first, since it is not a [Figure] the parser returns. But the caller
    // has said what all of a line means that has a lesson of its own, so there
    // only a shorthand for the whole line comes before it.
    final isExplained =
        read.learned?.kind == LearnedReadingKind.exact &&
        !_isOwnShorthand(line);
    final shorthandRows = isExplained
        ? 0
        : widget.onReplaceWithShorthand?.call(draft, line) ?? 0;
    if (shorthandRows > 0) {
      _afterRowReplaced(draft, index, shorthandRows, left: left);
      return true;
    }
    if (read.figures.isEmpty) return false;
    final onReplaceWithReadings = widget.onReplaceWithReadings;
    final acceptedCount = onReplaceWithReadings == null
        ? onReplace(draft, read.figures)
        : onReplaceWithReadings({draft: _readingFor(index, line, read)});
    if (acceptedCount <= 0) return false;
    _markUsed(read.learned?.lessonIds ?? const []);
    _afterRowReplaced(draft, index, acceptedCount, left: left);
    return true;
  }

  /// What the rows of [line], typed into the row at [index] and [read], were
  /// read from ([lineReadingOf]), or for a line the app could not read, what its
  /// row asks about.
  LineReading _readingFor(int index, String line, ResolvedLine read) {
    final form = BorrowedFiguresScope.danceFormReadOf(context);
    return lineReadingOf(
      line,
      read,
      taxonomy: widget.taxonomy,
      dialect: _dialect,
      lessons: form == null
          ? const []
          : WordingLessonsScope.maybeReadOf(context)?.lessonsFor(form) ??
                const [],
      withoutShorthands: widget.shorthandMappings == null
          ? null
          : () => _readLine(index, line, shorthands: false).figures,
    );
  }

  /// What the app itself reads [line] as at [index]. A line the dance's own
  /// figures leave unrecognized is read with its lending forms' grammars
  /// (ADR-010 §4.4).
  List<Figure> _builtInReading(
    int index,
    String line, {
    required bool splitCounts,
    bool shorthands = true,
  }) {
    final timing = widget.barTimingOf?.call();
    return parseFreeTextFigureEntry(
      line,
      taxonomy: BorrowedFiguresScope.entryTaxonomyReadOf(
        context,
        widget.taxonomy,
      ),
      danceForm: BorrowedFiguresScope.danceFormReadOf(context),
      shorthands: shorthands ? widget.shorthandMappings : null,
      splitCounts: splitCounts,
      dialect: _dialect,
      formationShape: widget.formationShape,
      formationDetail: widget.formationDetailOf?.call(),
      meter: widget.meterOf?.call(),
      timing: timing,
      startBeat: timing == null ? 0 : _startBeatOf(index),
    );
  }

  /// What [line] reads as, typed into the row at [index]: as the app reads it,
  /// and as the lines that the caller has explained say (ADR-015). Without the
  /// caller's [shorthands] too, to tell whether it has any.
  ResolvedLine _readLine(int index, String line, {bool shorthands = true}) {
    final form = BorrowedFiguresScope.danceFormReadOf(context);
    // The reader would take the words of such a shorthand for the app's own.
    bool hasCounted(String line) => anyCountedFigure(
      line,
      (words) => widget.isOwnShorthandToken?.call(words) ?? false,
    );
    bool hasOwn(String line) =>
        hasCounted(line) || splitTopLevel(line, ';').any(_isOwnShorthand);
    final splitCounts = !hasCounted(line);
    final inParts = !hasOwn(line);
    final bare = withoutRemark(line);
    List<Figure> builtIn(String line) => _builtInReading(
      index,
      line,
      splitCounts: splitCounts,
      shorthands: shorthands,
    );
    final lessons = WordingLessonsScope.maybeReadOf(context);
    return form == null || lessons == null
        ? (figures: builtIn(line), learned: null)
        : lessons
              .wordingsFor(form)
              .resolve(
                line,
                builtIn: builtIn,
                barsOf: (line) => _barsOf(index, line),
                shorthands: shorthands ? widget.shorthandMappings : null,
                dialect: _dialect,
                splitCounts: splitCounts,
                inParts: inParts,
                mayKeepRemark: bare == null || !hasOwn(bare),
              );
  }

  /// Whether [text] is one of the user's shorthands of any kind, with a count or
  /// without.
  bool _isShorthandWithCount(String text) =>
      _isShorthandToken(text) ||
      _isShorthandToken(splitShorthandCount(text)?.text ?? text);

  /// Whether [line] is a shorthand for a compound or one of the user's figures,
  /// with a count or without.
  bool _isOwnShorthand(String line) {
    final isToken = widget.isOwnShorthandToken;
    return isToken != null &&
        (isToken(line) || isToken(splitShorthandCount(line)?.text ?? line));
  }

  /// Whether all of [line], typed into [draft]'s Move box, reads as figures
  /// ([MoveAutocomplete.readsAsLine]).
  bool _readsAsLine(FigureDraft draft, String line) {
    final index = widget.drafts.indexOf(draft);
    if (index == -1) return false;
    bool isRead(Figure figure) =>
        figure.note == null &&
        (figure.isContainer
            ? figure.subFigures.every(isRead)
            : !figure.isCustom);
    final figures = _readLine(index, line).figures;
    return figures.isNotEmpty && figures.every(isRead);
  }

  /// Whether a Move box's [text] is one of the user's shorthands, of any
  /// kind (AUTH-8).
  bool _isShorthandToken(String text) =>
      widget.shorthandMappings?.resolve(text) != null ||
      (widget.isOwnShorthandToken?.call(text) ?? false);

  /// Settles the editor after [draft], at [index], was replaced by
  /// [acceptedCount] rows. They arrive collapsed, with focus on the first of
  /// them, when Enter submitted the row's text. When leaving the box did
  /// ([left]), the first, which has the replaced row's id, stays open as the row
  /// was: a mouse button pressed in the row leaves the box, and what it is on (the
  /// row's header, **Add note**) should still be there when the button comes up. A
  /// first figure whose editor is of another kind, as a group's or one of the
  /// user's own figures', keeps only the header.
  void _afterRowReplaced(
    FigureDraft draft,
    int index,
    int acceptedCount, {
    required bool left,
  }) {
    if (!left && _openDraftId == draft.id) {
      setState(() => _openDraftId = null);
    }
    // Nothing was replaced when the row was still empty, as a new one is.
    final wasEmpty = draft.move == null && !draft.isCompoundPlaceholder;
    _announce(
      _withUnread(
        wasEmpty
            ? _l10n.danceEditorFreeTextFinishedAnnouncement(acceptedCount)
            : _l10n.danceEditorFreeTextRowReplacedAnnouncement(acceptedCount),
        index,
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || index >= widget.drafts.length) return;
      // A row replaced because its Move box lost focus (AUTH-1) leaves focus
      // where the caller moved it. Focus that fell back to a scope went with
      // the replaced row, and comes to its replacement.
      final focused = FocusManager.instance.primaryFocus;
      if (focused != null && focused is! FocusScopeNode) return;
      _rowFocusNode(widget.drafts[index].id).requestFocus();
    });
  }

  void _deleteDraft(int index) {
    final drafts = widget.drafts;
    if (index < 0 || index >= drafts.length) return;
    final deleted = drafts[index];
    // Resolve the post-delete focus target BEFORE the list mutates: the next
    // row, else the previous, else the Add button when the list empties.
    String? focusTargetId;
    if (drafts.length > 1) {
      focusTargetId = index < drafts.length - 1
          ? drafts[index + 1].id
          : drafts[index - 1].id;
    }
    if (_openDraftId == deleted.id) _openDraftId = null;
    final announcement = switch (deleted.lineKind) {
      null => _l10n.danceEditorDeletedFigureAnnouncement(_figureNumber(index)),
      final kind => _l10n.danceEditorDeletedLineAnnouncement(kind.name),
    };
    widget.onDelete(deleted);
    _announce(announcement);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (focusTargetId != null) {
        _rowFocusNode(focusTargetId).requestFocus();
      } else {
        _addButtonFocusNode.requestFocus();
      }
    });
  }

  void _duplicate(int index) {
    final onDuplicate = widget.onDuplicate;
    if (!widget.allowDuplicating || onDuplicate == null) return;
    if (index < 0 || index >= widget.drafts.length) return;
    final draft = widget.drafts[index];
    final announcement = switch (draft.lineKind) {
      null => _l10n.danceEditorDuplicatedFigureAnnouncement(
        _figureNumber(index),
      ),
      final kind => _l10n.danceEditorDuplicatedLineAnnouncement(kind.name),
    };
    onDuplicate(draft);
    _announce(announcement);
  }

  void _makeLine(FigureDraft draft, FigureLineKind kind) {
    widget.onMakeLine!(draft, kind);
    _announce(_l10n.danceEditorMadeLineAnnouncement(kind.name));
    _rowFocusNode(draft.id).requestFocus();
  }

  /// The figures the menu of row [index] leaves out of the count or counts
  /// again (ADR-014 §5): the row itself; for a heading, those under it to the
  /// next heading; for a comment, those under it to the next heading or comment.
  /// Empty where there is nothing to act on, as for a diagram.
  List<FigureDraft> _passageAt(int index) {
    final drafts = widget.drafts;
    final row = drafts[index];
    if (!row.isLine) return [row];
    if (row.lineKind == FigureLineKind.diagram) return const [];
    return [
      ...drafts
          .skip(index + 1)
          .takeWhile(
            (d) =>
                d.lineKind != FigureLineKind.heading &&
                (d.lineKind != FigureLineKind.comment ||
                    row.lineKind == FigureLineKind.heading),
          )
          .where((d) => !d.isLine),
    ];
  }

  void _setUncounted(
    FigureDraft row,
    List<FigureDraft> passage, {
    required bool uncounted,
  }) {
    // An empty row takes the mark, but isn't a figure yet.
    final changed = passage.where((d) => d.uncounted != uncounted).toList();
    final figures = changed.where((d) => d.savesAsFigure).length;
    final count = figures == 0 ? changed.length : figures;
    widget.onSetUncounted!(passage, uncounted: uncounted);
    _announce(
      uncounted
          ? _l10n.danceEditorLeftOutAnnouncement(count)
          : _l10n.danceEditorCountedAnnouncement(count),
    );
    _rowFocusNode(row.id).requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    // A row that asks about its line shows what the lessons make of it.
    WordingLessonsScope.maybeOf(context);
    return PendingMoveTextScope(
      controller: _pendingMoveText,
      child: Builder(builder: _buildList),
    );
  }

  Widget _buildList(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final drafts = widget.drafts;
    final dialect = _dialect;

    // Validate cut draft still exists (may have been deleted externally).
    if (_cutDraftId != null && !drafts.any((d) => d.id == _cutDraftId)) {
      _cutDraftId = null;
    }

    if (drafts.isEmpty) {
      // Teaching empty state: placeholder text paired with a primary action
      // that behaves exactly like Add (and keeps the `figure-add` key).
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Text(
              l10n.danceFiguresEmpty,
              style: theme.textTheme.bodyMedium,
            ),
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: _buildAddAffordance(context, empty: true),
          ),
        ],
      );
    }

    // Derive a phrase label per move-bearing draft or structural container by
    // walking the rows as deriveSections does ([walkDraft]), mirroring
    // phraseHeadings while keeping the draft↔row map.
    // `sectionStart` marks the first figure of each section so the label gutter
    // only prints at section boundaries (like figure_table.dart's headers),
    // while the keyed label widget stays present on every row.
    // Where each row starts ([FigureStartScope]): the phrase a sequence there
    // must fit, and the bars of a tune whose phrases differ in beats per bar.
    // The rows of a nested editor start where the group they are in does.
    final starts = <String, int>{};
    final start = FigureStartScope.startOf(context);
    final walk = TuneWalk(widget.freeForm ? null : widget.phraseStructure);
    final places = [for (final draft in drafts) walkDraft(walk, draft)];
    for (final (i, draft) in drafts.indexed) {
      starts[draft.id] = start + places[i].beat;
    }
    final labels = <String, String?>{};
    final sectionStart = <String, bool>{};
    var totalBeats = 0;
    var placedCount = 0;
    var hasHeading = false;
    final headings = PhraseHeadingWalk();
    if (widget.showPhraseStructure) {
      for (final (i, draft) in drafts.indexed) {
        // Only rows Save writes count ([FigureDraft.savesAsFigure]); counting
        // the others would put a figure the saved dance lacks into the Total.
        if (!draft.savesAsFigure || draft.isLine) {
          labels[draft.id] = null;
          sectionStart[draft.id] = false;
          if (draft.lineKind case final kind? when draft.savesAsFigure) {
            headings.line(kind);
            hasHeading |= kind == FigureLineKind.heading;
          }
          continue;
        }
        final label = widget.freeForm
            ? null
            : places[i].labelAt(places[i].beat, draft.firstBeats);
        labels[draft.id] = label;
        sectionStart[draft.id] =
            headings.step(label ?? '', uncounted: draft.uncounted) != null;
        // The row shows only the first label of a combination that goes on into
        // another phrase, so the next row shows its own, whichever it is.
        if (phraseLabelsOf(draft, places[i]).length > 1) {
          headings.step('', uncounted: draft.uncounted);
        }
        totalBeats += draft.countedBeats;
        // Headings alone are no dance that is short of beats, so lines aren't
        // counted here.
        placedCount++;
      }
    }

    final cutName = _cutDraftId == null
        ? null
        : _figureDisplayName(
            drafts.firstWhere(
              (d) => d.id == _cutDraftId,
              orElse: () => FigureDraft(),
            ),
            widget.taxonomy,
            l10n,
            dialect,
            UserFiguresScope.catalogOf(context),
          );

    // The most a sequence starting at [draft] may hold: the phrase it starts
    // in.
    int sequenceBeatLimit(FigureDraft draft) =>
        widget.phraseStructure.phraseBeatsAt(starts[draft.id]!);
    // Resolves a "group with next as [kind]" action for row [i]: null (menu
    // item hidden) when there is no next row or the two cannot form [kind].
    VoidCallback? groupWithNext(
      ValueChanged<FigureDraft>? action,
      String kind,
      int i,
    ) =>
        action == null ||
            i == drafts.length - 1 ||
            !FigureDraft.canGroup(
              kind,
              drafts[i],
              drafts[i + 1],
              sequenceBeatLimit: sequenceBeatLimit(drafts[i]),
            )
        ? null
        : () => action(drafts[i]);
    VoidCallback? convertTo(
      ValueChanged<FigureDraft>? action,
      String kind,
      FigureDraft draft,
    ) =>
        action == null ||
            !draft.canConvertContainerTo(
              kind,
              sequenceBeatLimit: sequenceBeatLimit(draft),
            )
        ? null
        : () => action(draft);

    ({bool uncounted, VoidCallback apply})? setUncounted(int i) {
      if (widget.onSetUncounted == null) return null;
      final passage = _passageAt(i);
      if (passage.isEmpty) return null;
      // Counts them again only once all are left out, so the first use on a
      // passage half marked finishes it. An empty row says nothing beside a
      // figure.
      final figures = passage.where((d) => d.savesAsFigure);
      final uncounted = !(figures.isEmpty ? passage : figures).every(
        (d) => d.uncounted,
      );
      return (
        uncounted: uncounted,
        apply: () => _setUncounted(drafts[i], passage, uncounted: uncounted),
      );
    }

    _FigureDraftCard buildCard(int i, {required bool draggable}) {
      final draft = drafts[i];
      final isCutCard = draft.id == _cutDraftId;
      final unread = _unreadLineOf(draft);
      // One at a time: the next is asked about once this one is answered.
      final side = _unreadSidesOf(draft).firstOrNull?.line;
      final reading = _readingOf(draft);
      return _FigureDraftCard(
        key: _key('card-${draft.id}'),
        index: i,
        totalCount: drafts.length,
        figureNumber: _figureNumber(i),
        figureCount: _figureNumber(drafts.length - 1),
        draft: draft,
        startBeat: starts[draft.id]!,
        label: labels[draft.id],
        showLabel: sectionStart[draft.id] ?? false,
        taxonomy: widget.taxonomy,
        dialect: dialect,
        canonicalizeDiscouragedTerms: widget.canonicalizeDiscouragedTerms,
        mixer: widget.mixer,
        formationShape: widget.formationShape,
        moveParamDefaults: widget.moveParamDefaults,
        isCut: isCutCard,
        draggable: draggable,
        isOpen: _openDraftId == draft.id,
        phraseStructure: widget.phraseStructure,
        rowFocusNode: _rowFocusNode(draft.id),
        notice: side != null
            ? UnreadLineNotice(
                key: _key('unread-${draft.id}'),
                side: _shown(side),
                hasGuess: _waitingSide(draft, side).guess != null,
                onChoose: () =>
                    _explainLine(draft.readFrom!.reading, side: side),
                onSkip: () =>
                    _skipUnread(draft, draft.readFrom!.reading, side: side),
              )
            : unread == null
            ? null
            : UnreadLineNotice(
                key: _key('unread-${draft.id}'),
                hasGuess: _waitingLine(unread).hasGuess,
                onChoose: () => _explainLine(unread),
                onSkip: () => _skipUnread(draft, unread),
              ),
        whyTooltip: reading == null
            ? null
            : '${_l10n.lineReadingTitle}\n'
                  '${lineReadingReason(_l10n, reading, _shown, isChanged: draft.isChangedSinceRead)}',
        onWhy: reading == null ? null : () => _showReading(draft.id),
        allowModifierSelection: widget.allowModifierSelection,
        allowNestedContainerSelection: widget.allowNestedContainerSelection,
        allowCustom: widget.allowCustom,
        allowProgression: widget.allowProgression,
        compoundOptions: widget.compoundOptions,
        resolveCompound: widget.resolveCompound,
        userFigureOptions: widget.userFigureOptions,
        onSubmitUnmatchedText: widget.onReplaceWithFreeText != null
            ? (line, {required left}) =>
                  _replaceWithFreeText(draft, line, left: left)
            : null,
        isShorthandToken: widget.onReplaceWithFreeText != null
            ? _isShorthandToken
            : null,
        readsAsLine: widget.onReplaceWithFreeText != null
            ? (line) => _readsAsLine(draft, line)
            : null,
        onChanged: widget.onChanged,
        onActivate: () => _toggleDraft(draft.id),
        onClose: () => _closeDraft(draft.id),
        onCommitNext: () => _commitAndOpenNext(draft.id),
        onDelete: () => _deleteDraft(i),
        onDuplicate: widget.onDuplicate == null || !widget.allowDuplicating
            ? null
            : () => _duplicate(i),
        onMoveUp: widget.onReorder == null || i == 0
            ? null
            : () => _reorder(i, i - 1, refocus: true),
        onMoveDown: widget.onReorder == null || i == drafts.length - 1
            ? null
            : () => _reorder(i, i + 1, refocus: true),
        onCut: widget.onReorder == null || isCutCard
            ? null
            : () => _startCut(draft.id),
        snippetLibraryDefaultFor: widget.snippetLibraryDefaultFor,
        onSnippetCommitted: widget.onSnippetCommitted,
        showWordingOverride: widget.showWordingOverride,
        requireStatedParams: widget.requireStatedParams,
        onGroupWithNext: groupWithNext(
          widget.onGroupWithNext,
          meanwhileMove,
          i,
        ),
        onGroupWithNextAsModifier: groupWithNext(
          widget.onGroupWithNextAsModifier,
          modifierMove,
          i,
        ),
        onGroupWithNextAsSequence: groupWithNext(
          widget.onGroupWithNextAsSequence,
          sequenceMove,
          i,
        ),
        onCollapseMeanwhileGroup: widget.onCollapseMeanwhileGroup,
        onConvertToMeanwhile: convertTo(
          widget.onConvertToMeanwhile,
          meanwhileMove,
          draft,
        ),
        onConvertToModifier: convertTo(
          widget.onConvertToModifier,
          modifierMove,
          draft,
        ),
        onConvertToSequence: convertTo(
          widget.onConvertToSequence,
          sequenceMove,
          draft,
        ),
        onMakeLine: widget.onMakeLine == null || !draft.isFreeTextStep
            ? null
            : (kind) => _makeLine(draft, kind),
        onSetUncounted: setUncounted(i),
        showPhraseLabelField: widget.onSetUncounted != null && !widget.freeForm,
        onUngroupContainer:
            widget.onUngroupContainer == null || !draft.isContainerDraft
            ? null
            : () => widget.onUngroupContainer!(draft),
        keyPrefix: widget.keyPrefix,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Cut-in-progress banner.
        if (_cutDraftId != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
            child: Row(
              children: [
                Icon(
                  Icons.content_cut,
                  size: 16,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.danceEditorCutBanner(cutName ?? '—'),
                    key: const ValueKey('cut-banner'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
                TextButton(
                  key: const ValueKey('cut-cancel'),
                  onPressed: _cancelCut,
                  child: Text(l10n.commonCancel),
                ),
              ],
            ),
          ),
        // -------------------------------------------------------------------
        // Figure list.  Two modes:
        //
        //  • Normal (no cut active): ReorderableListView so drag-to-reorder
        //    works.  Exactly one child per draft, so ReorderableDragStartListener
        //    indices stay 1:1 with drafts[].
        //
        //  • Cut active: plain Column with paste buttons interleaved between
        //    cards.  Drag is disabled during cut/paste to avoid index skew
        //    (a paste button inserted into a ReorderableListView would shift
        //    every drag-handle index beyond it — reviewer comment #4).
        // -------------------------------------------------------------------
        if (_cutDraftId == null && widget.onReorder != null)
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderItem: (oldIndex, newIndex) => _reorder(oldIndex, newIndex),
            children: [
              for (var i = 0; i < drafts.length; i++)
                buildCard(i, draggable: true),
            ],
          )
        else if (_cutDraftId != null)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Paste-at-top affordance.
              if (drafts.isNotEmpty)
                _PasteButton(
                  key: const ValueKey('paste-top'),
                  semanticsLabel: l10n.danceEditorPasteBeforeFirstFigure,
                  onPaste: () => _paste(0),
                ),
              for (var i = 0; i < drafts.length; i++) ...[
                buildCard(i, draggable: false),
                // Paste-after-this-card affordance (skip for the cut figure
                // itself — pasting adjacent to the source is a no-op).
                if (drafts[i].id != _cutDraftId)
                  _PasteButton(
                    key: ValueKey('paste-after-${drafts[i].id}'),
                    semanticsLabel: l10n.danceEditorPasteAfterFigure(
                      _figureDisplayName(
                        drafts[i],
                        widget.taxonomy,
                        l10n,
                        dialect,
                        UserFiguresScope.catalogOf(context),
                      ),
                    ),
                    onPaste: () => _paste(i + 1),
                  ),
              ],
            ],
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < drafts.length; i++)
                buildCard(i, draggable: false),
            ],
          ),
        const SizedBox(height: 8),
        // A Wrap, so the add button's label wraps, and the paste button
        // moves below it, rather than overflowing a narrow screen with
        // large text (pre-release audit finding B-12).
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _buildAddAffordance(context, empty: false),
            if (_cutDraftId != null)
              Padding(
                padding: const EdgeInsets.only(left: AppSpacing.xs),
                child: _PasteButton(
                  key: const ValueKey('paste-end'),
                  semanticsLabel: l10n.danceEditorPasteAtEndOfFigureList,
                  onPaste: () => _paste(drafts.length),
                ),
              ),
          ],
        ),
        if (widget.showPhraseStructure && placedCount > 0)
          _BeatSummary(
            totalBeats: totalBeats,
            leftOut: walk.leftOut,
            count: widget.freeForm
                ? null
                : TuneCount(
                    totalBeats,
                    widget.phraseStructure,
                    hasHeading: hasHeading,
                    moved: walk.moved,
                    leftOut: walk.leftOut,
                  ),
            keyPrefix: widget.keyPrefix,
          ),
      ],
    );
  }
}

/// Short display name for a draft (for accessibility labels and cut banner).
/// Returns raw text — callers are responsible for any quoting they need.
String _figureDisplayName(
  FigureDraft draft,
  Taxonomy taxonomy,
  AppLocalizations l10n,
  Dialect dialect,
  UserFigureCatalog userFigures,
) {
  if (draft.compound case final compound?) {
    return FigureRenderer(taxonomy).renderFreeText(compound.name, dialect);
  }
  final sides = draft.meanwhileSides;
  if (sides != null) return l10n.danceEditorMeanwhileGroupLabel(sides.length);
  final modifiers = draft.modifierFigures;
  if (modifiers != null) {
    return l10n.danceEditorModifierGroupLabel(modifiers.length);
  }
  final steps = draft.sequenceFigures;
  if (steps != null) return l10n.danceEditorSequenceGroupLabel(steps.length);
  final move = draft.move;
  if (move == null) return l10n.danceEditorEmptyFigureName;
  if (draft.lineKind case final kind?) {
    final words = draft.lineText.trim();
    return words.isEmpty
        ? l10n.danceLineKind(kind.name)
        : words.replaceAll(RegExp(r'\s+'), ' ');
  }
  if (move == customMove) {
    final text = draft.params['text'] as String?;
    if (text == null || text.isEmpty) return l10n.danceEditorCustomFigureName;
    // A use of one of the user's own figures (#1023) reads as the row's
    // summary does, from the figure as it is now; its stored line is the
    // fallback when the figure can't render it.
    final figure = isUserFigureDraft(draft) ? draft.toFigure() : null;
    return figure == null
        ? text
        : FigureRenderer(
            taxonomy,
            userFigures: userFigures,
          ).render(figure, dialect);
  }
  final alias = taxonomy.aliases[move];
  final def = taxonomy.resolve(move);
  return alias?.displayName ?? def?.displayName ?? move;
}
// ---------------------------------------------------------------------------
// Small helper: paste affordance button
// ---------------------------------------------------------------------------

/// A compact button indicating where a cut figure will be inserted.
class _PasteButton extends StatelessWidget {
  const _PasteButton({
    super.key,
    required this.semanticsLabel,
    required this.onPaste,
  });

  final String semanticsLabel;
  final VoidCallback onPaste;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticsLabel,
      button: true,
      child: TextButton.icon(
        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
        onPressed: onPaste,
        icon: const Icon(Icons.content_paste, size: 16),
        label: Text(AppLocalizations.of(context).danceEditorPasteHere),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// _FigureDraftCard
// ---------------------------------------------------------------------------

/// One figure in the list. At rest it is a single glanceable summary row
/// (rendered sentence + beats + section label + progression marker + a ⋮
/// overflow menu). Tapping/activating the row expands a full inline editor
/// beneath the summary (the accordion is coordinated by the parent so only one
/// card is open at a time). Live edits are applied immediately via [onChanged],
/// so collapsing is a commit — never a discard.
class _FigureDraftCard extends StatefulWidget {
  const _FigureDraftCard({
    super.key,
    required this.index,
    required this.totalCount,
    required this.figureNumber,
    required this.figureCount,
    required this.draft,
    required this.label,
    required this.showLabel,
    this.startBeat = 0,
    required this.taxonomy,
    required this.dialect,
    this.mixer = false,
    this.formationShape,
    this.moveParamDefaults,
    required this.isCut,
    required this.draggable,
    required this.isOpen,
    required this.rowFocusNode,
    this.notice,
    this.whyTooltip,
    this.onWhy,
    this.onSubmitUnmatchedText,
    this.isShorthandToken,
    this.readsAsLine,
    required this.onChanged,
    required this.onActivate,
    required this.onClose,
    required this.onCommitNext,
    required this.onDelete,
    this.onDuplicate,
    this.onMoveUp,
    this.onMoveDown,
    this.onCut,
    this.snippetLibraryDefaultFor,
    this.onSnippetCommitted,
    this.showWordingOverride = false,
    this.requireStatedParams = false,
    this.canonicalizeDiscouragedTerms = false,
    this.allowModifierSelection = true,
    this.allowNestedContainerSelection = true,
    this.allowCustom = true,
    this.allowProgression = true,
    this.compoundOptions,
    this.resolveCompound,
    this.userFigureOptions,
    this.onGroupWithNext,
    this.onGroupWithNextAsModifier,
    this.onGroupWithNextAsSequence,
    this.onCollapseMeanwhileGroup,
    this.onConvertToMeanwhile,
    this.onConvertToModifier,
    this.onConvertToSequence,
    this.onMakeLine,
    this.onSetUncounted,
    this.showPhraseLabelField = false,
    this.onUngroupContainer,
    this.phraseStructure = PhraseStructure.standard,
    this.keyPrefix = 'figure',
  });

  final int index;
  final int totalCount;

  /// Which of the list's [figureCount] figures this row is, headings, comments
  /// and diagrams not counted.
  final int figureNumber;
  final int figureCount;
  final FigureDraft draft;

  /// Phrase label (A1/A2/…) for this figure, or null for an empty draft.
  final String? label;

  /// Whether this row starts a new section — the label gutter only prints text
  /// on section boundaries, but the keyed `figure-$index-label` widget is
  /// present on every row.
  final bool showLabel;

  /// Where the figure starts, from which a tune whose phrases differ in beats
  /// per bar reads its count in bars ([FigureStartScope]).
  final int startBeat;

  final Taxonomy taxonomy;
  final Dialect dialect;

  /// See [FigureListEditor.mixer].
  final bool mixer;

  /// The dance's formation (#2907): the four-face-four relationships
  /// ([ParamVocab.fourFaceFourRelationships]) are offered only in a
  /// four-face-four or three-face-three, as [mixer] gates the partner series.
  final FormationShape? formationShape;
  final bool canonicalizeDiscouragedTerms;

  /// Per-move insert-time param overrides (ROADMAP DD.3); see
  /// [FigureListEditor.moveParamDefaults]. Null = pure taxonomy defaults.
  final Map<String, Map<String, Object?>>? moveParamDefaults;

  final bool isCut;

  /// Whether to show the drag-handle widget. False during cut/paste mode
  /// because drag indices would be misaligned with the plain-Column layout.
  final bool draggable;

  /// Whether the inline editor is expanded for this figure.
  final bool isOpen;

  /// Focus node for the collapsed summary row (keyboard focus + focus ring).
  final FocusNode rowFocusNode;

  /// Shown under the summary row, open or not.
  final Widget? notice;

  /// Why the row is the figure it is, for one read from a typed line, and what
  /// shows more of it (ADR-015). Null for any other row.
  final String? whyTooltip;
  final VoidCallback? onWhy;

  /// Offered text entered in the Move box that takes no option, before it
  /// becomes a stated custom figure; true means it replaced this row (#1177).
  /// See [FigureListEditor.onReplaceWithFreeText].
  final bool Function(String line, {required bool left})? onSubmitUnmatchedText;

  /// Whether Move-box text is a shorthand, sent to [onSubmitUnmatchedText]
  /// on Enter. Null in a list that reads no lines: shorthands only work with it.
  final bool Function(String text)? isShorthandToken;

  /// Whether all of the Move-box text reads as a line
  /// ([MoveAutocomplete.readsAsLine]). Null in a list that reads no lines.
  final bool Function(String line)? readsAsLine;

  final VoidCallback onChanged;

  /// Toggles the accordion open/closed for this figure.
  final VoidCallback onActivate;

  /// Commits + collapses this figure (Escape / Done).
  final VoidCallback onClose;

  /// Ctrl/Cmd+Enter: commit + open the next figure (or add one at the end).
  final VoidCallback onCommitNext;

  final VoidCallback onDelete;

  /// Null hides the Duplicate menu item (parent didn't wire onDuplicate).
  final VoidCallback? onDuplicate;

  /// Null when this figure is already at the top.
  final VoidCallback? onMoveUp;

  /// Null when this figure is already at the bottom.
  final VoidCallback? onMoveDown;

  /// Null when this figure is already the cut figure.
  final VoidCallback? onCut;

  /// Resolves the global snippet-library default for this figure (#411); `null`
  /// hides the walkthrough-snippet affordance. See [FigureListEditor].
  final String? Function(FigureDraft draft)? snippetLibraryDefaultFor;

  /// Commit hook for a per-figure snippet edit (field blur). See
  /// [FigureListEditor.onSnippetCommitted].
  final void Function(FigureDraft draft)? onSnippetCommitted;

  final bool showWordingOverride;
  final bool requireStatedParams;
  final bool allowModifierSelection;
  final bool allowNestedContainerSelection;

  /// See [FigureListEditor.allowCustom].
  final bool allowCustom;

  /// See [FigureListEditor.allowProgression].
  final bool allowProgression;

  /// See [FigureListEditor.compoundOptions].
  final List<UserGlossaryEntry>? compoundOptions;

  /// See [FigureListEditor.userFigureOptions].
  final List<UserGlossaryEntry>? userFigureOptions;

  /// See [FigureListEditor.resolveCompound].
  final CompoundResolver? resolveCompound;

  /// Resolved "group with next" action for THIS row (#590/#593), already
  /// accounting for adjacency/flat-only conditions (see
  /// [FigureListEditor.onGroupWithNext]). `null` hides the menu item.
  final VoidCallback? onGroupWithNext;

  final VoidCallback? onGroupWithNextAsModifier;
  final VoidCallback? onGroupWithNextAsSequence;

  /// Collapses [draft] (when it `isMeanwhileGroup`) back to a plain figure.
  /// See [FigureListEditor.onCollapseMeanwhileGroup].
  final void Function(FigureDraft groupDraft, FigureDraft remainingSide)?
  onCollapseMeanwhileGroup;
  final VoidCallback? onConvertToMeanwhile;
  final VoidCallback? onConvertToModifier;
  final VoidCallback? onConvertToSequence;

  /// Makes this row a heading or a comment. Null for any row but free text.
  final ValueChanged<FigureLineKind>? onMakeLine;

  /// Leaves this row, or the figures under a heading or a comment, out of the
  /// count (`uncounted` true) or counts them again. Null where there are none.
  final ({bool uncounted, VoidCallback apply})? onSetUncounted;

  /// Whether the open row has a field for a phrase label of its own
  /// ([FigureDraft.phraseLabel]).
  final bool showPhraseLabelField;
  final VoidCallback? onUngroupContainer;

  /// The enclosing dance's phrase structure: a sequence's steps must fit in
  /// the phrase it starts in ([PhraseStructure.phraseBeatsAt] at [startBeat]).
  final PhraseStructure phraseStructure;
  final String keyPrefix;

  @override
  State<_FigureDraftCard> createState() => _FigureDraftCardState();
}

/// Replaces an ordinary draft with a minimally valid container draft of
/// [kind] (a modifier or sequence) while preserving the selected figure as its
/// first child: a modifier's core, a sequence's first step. The editor keeps
/// the same parent object so callers only need the usual [onChanged] rebuild.
void _initializeContainer(FigureDraft draft, String kind) {
  if (draft.isContainerDraft) return;
  // A compound placeholder cannot be a container's child (#709): the
  // container starts with an empty one instead. The row's marks stay the row's
  // ([FigureDraft.uncounted]): on the child too, they would come back when the
  // group is undone, though they had been taken off it.
  final core = draft.clone()
    ..compound = null
    ..uncounted = false
    ..phraseLabel = null;
  final beats = draft.beats;
  final beatsTouched = draft.beatsTouched;
  draft.move = null;
  draft.params
    ..clear()
    ..['beats'] = beats;
  draft
    ..note = ''
    ..progression = false
    ..beatsTouched = beatsTouched
    ..assumedSubject = false
    ..customOrigin = CustomOrigin.userEntered
    ..walkthroughOverride = null
    ..wordingOverride = null
    ..compound = null
    ..setContainer(kind, [core, FigureDraft()]);
}

class _FigureDraftCardState extends State<_FigureDraftCard> {
  ValueKey<String> _key(String suffix) =>
      ValueKey('${widget.keyPrefix}-${widget.index}-$suffix');

  /// First enabled item of the ⋮ menu. Opening the menu does not move focus
  /// into it, so without this a keyboard user's Down/Enter land on the page
  /// behind it (#1831). The first items are disabled at the ends of the list.
  final FocusNode _menuFirstItemFocusNode = FocusNode(
    debugLabel: 'figure-row-menu-first',
  );

  /// Whether the on-demand note field is revealed. Existing notes are always
  /// shown (never hide existing content); an empty note starts hidden behind
  /// the "+ Add note" button.
  bool _showNote = false;

  /// Whether the ">3 params" overflow disclosure is expanded.
  bool _showMoreOptions = false;

  /// One-shot flag so the note field autofocuses the first frame after the
  /// user taps "+ Add note".
  bool _justRevealedNote = false;

  /// Whether the on-demand walkthrough snippet field is revealed (#411). An
  /// existing resolved snippet (override or library default) is always shown; an
  /// empty one starts hidden behind the "+ Add walkthrough step" button.
  bool _showSnippet = false;

  /// One-shot autofocus flag for the snippet field, mirroring [_justRevealedNote].
  bool _justRevealedSnippet = false;

  /// Whether the per-dance wording field is revealed.
  bool _showWordingOverride = false;

  @override
  void dispose() {
    _menuFirstItemFocusNode.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _showNote = widget.draft.note.trim().isNotEmpty;
    _showWordingOverride =
        widget.draft.wordingOverride?.trim().isNotEmpty ?? false;
    _showSnippet = _resolvedSnippet().trim().isNotEmpty;
    // For a host that builds a row without its count. The dance editor's rows
    // have theirs before this, because the total is worked out before a row is
    // drawn ([FigureDraft.fromFreeTextFigure]). It is not an edit, so it
    // reports nothing to the host.
    widget.draft.seedTextCount(widget.taxonomy);
  }

  /// The snippet text currently shown for this figure: the per-dance override
  /// if set, else the global library default (via [widget.snippetLibraryDefaultFor]),
  /// else empty.
  String _resolvedSnippet() {
    final override = widget.draft.walkthroughOverride?.trim();
    if (override != null && override.isNotEmpty) return override;
    return widget.snippetLibraryDefaultFor?.call(widget.draft) ?? '';
  }

  // --- Move mutations (live) ------------------------------------------------
  void _selectMove(String picked) {
    final moveId = _storedMoveIdForPick(
      widget.taxonomy,
      picked,
      widget.moveParamDefaults?[picked],
    );
    // A stand still chosen where one only held a place is a figure now.
    if (widget.draft.move == moveId && !widget.draft.isOpenPlace) return;
    widget.draft.move = moveId;
    // Picking a move enters the figure: its required params must be stated
    // before the dance saves (taxonomy v40).
    widget.draft.enteredNew = true;
    widget.draft.compound = null;
    widget.draft.params
      ..clear()
      ..addAll(
        _entryParamsFor(widget.taxonomy, moveId, widget.requireStatedParams),
      );
    // Picking a move is an explicit authorship action: any inherited
    // parser-assumed-subject marker (#460) no longer applies.
    widget.draft.assumedSubject = false;
    // …and the figure is now a stated, user-authored choice, so it is no longer
    // a parser-gap custom (#419): drop any inherited importGap origin.
    widget.draft.customOrigin = CustomOrigin.userEntered;
    widget.draft.wordingOverride = null;
    // A fresh move brings a fresh canonical beat default; that default is
    // authoritative until the user overrides it again. A saved per-move beats
    // default (DD.3) is a user-configured value, so _applyMoveParamDefaults
    // re-marks beats as touched when it applies one.
    widget.draft.beatsTouched = false;
    // #976: apply a saved per-move default FIRST — it may itself override
    // `who` (defaults are sparse per-param diffs, `display_defaults.dart`),
    // and seeding hand from the PRE-override `who` would then store a hand
    // for a role the default just replaced. Seed the role-implied hand
    // afterward, from the now-final `who` — unless the saved default itself
    // named an explicit `hand`, which must win.
    // A pick stored under another id (forward and back, as long lines) takes
    // the defaults saved for what was picked, then those of where it is
    // stored, which win.
    if (moveId != picked) _applyMoveParamDefaults(picked);
    _applyMoveParamDefaults(moveId);
    final chainOverrides = widget.moveParamDefaults?[moveId];
    if (chainOverrides == null || !chainOverrides.containsKey('hand')) {
      seedChainHand(moveId, widget.draft.params);
    }
    _showMoreOptions = false;
    widget.onChanged();
  }

  void _selectContainer(String kind) {
    _initializeContainer(widget.draft, kind);
    widget.onChanged();
  }

  /// Turns this row into a placeholder for the user's compound [entryId]
  /// (#709), its arguments seeded with the values its author wrote. Whatever
  /// the row held before is replaced, as picking a move replaces it.
  void _selectCompound(String entryId) {
    final entry = widget.compoundOptions
        ?.where((e) => e.id == entryId)
        .firstOrNull;
    final definition = widget.resolveCompound?.call(entryId);
    if (entry == null || definition == null) return;
    final draft = widget.draft;
    draft
      ..move = null
      ..beatsTouched = false
      ..assumedSubject = false
      ..customOrigin = CustomOrigin.userEntered
      ..walkthroughOverride = null
      ..wordingOverride = null
      ..compound = CompoundPlaceholder(
        id: entryId,
        name: entry.name,
        args: previewArguments(definition, widget.taxonomy) ?? {},
      );
    draft.params.clear();
    _refreshCompoundBeats();
    _showMoreOptions = false;
    widget.onChanged();
  }

  /// Updates the placeholder's beat count from its expansion, when it has one.
  void _refreshCompoundBeats() {
    final compound = widget.draft.compound;
    final resolve = widget.resolveCompound;
    if (compound == null || resolve == null) return;
    compound.count(expandPlaceholder(compound, resolve), widget.taxonomy);
  }

  /// The user's compounds and new figures as move-picker options, named in
  /// the dialect.
  List<MoveOption> _compoundPickerOptions() => [
    ..._userEntryPickerOptions(
      widget.compoundOptions,
      MoveOptionKind.compound,
      widget.dialect,
    ),
    ..._userEntryPickerOptions(
      widget.userFigureOptions,
      MoveOptionKind.userFigure,
      widget.dialect,
    ),
  ];

  void _onMoveOptionSelected(MoveOption option) => switch (option.kind) {
    MoveOptionKind.modifier => _selectContainer(modifierMove),
    MoveOptionKind.sequence => _selectContainer(sequenceMove),
    MoveOptionKind.compound => _selectCompound(option.id),
    MoveOptionKind.userFigure => _selectUserFigure(option.id),
    MoveOptionKind.move => _selectMove(option.id),
  };

  /// Makes this row a use of the user's figure [entryId] (#1023), with its
  /// defaults and its default beats. Whatever the row held before is
  /// replaced, as picking a move replaces it.
  void _selectUserFigure(String entryId) {
    if (selectUserFigure(widget.draft, entryId, widget.userFigureOptions)) {
      _showMoreOptions = false;
      widget.onChanged();
    }
  }

  /// Enter on Move-box text that takes no option: with free-text entry, the
  /// line is parsed and replaces this row (#1177); otherwise, or when the
  /// replacement is declined, it becomes a stated custom figure.
  ///
  /// With [left], leaving the box entered it: see
  /// [_FigureListEditorState._afterRowReplaced].
  void _submitUnmatched(String text, {bool left = false}) {
    if (widget.onSubmitUnmatchedText?.call(text, left: left) ?? false) return;
    _createCustom(text);
  }

  void _createCustom(String text) {
    final trimmed = text.trim();
    // Ignore an all-whitespace submission rather than creating an empty
    // custom figure.
    if (trimmed.isEmpty) return;
    widget.draft.move = customMove;
    widget.draft.compound = null;
    widget.draft.params
      ..clear()
      ..addAll(widget.taxonomy.effectiveParams(Figure(move: customMove)));
    widget.draft.beatsTouched = false;
    // A user-authored custom figure carries no assumed subject (#460).
    widget.draft.assumedSubject = false;
    // Authoring a custom by hand is a stated choice, not a parser gap (#419).
    // With free-text entry, the line reaches here only when the list
    // declined to replace the row with the parsed figures (#1177).
    widget.draft.customOrigin = CustomOrigin.userEntered;
    widget.draft.wordingOverride = null;
    _applyMoveParamDefaults(customMove);
    widget.draft.params['text'] = trimmed;
    _showMoreOptions = false;
    widget.onChanged();
  }

  /// Overlays the user's saved per-move param defaults (ROADMAP DD.3) on top of
  /// the taxonomy defaults just seeded into [widget.draft.params]. Only keys
  /// present in the move's schema are applied, so stale/unknown override keys
  /// are ignored. A null map or an absent move/param leaves the taxonomy
  /// defaults untouched (today's behavior).
  void _applyMoveParamDefaults(String moveId) {
    final overrides = widget.moveParamDefaults?[moveId];
    if (overrides == null || overrides.isEmpty) return;
    final schema = widget.taxonomy.resolve(moveId)?.params;
    if (schema == null) return;
    for (final entry in overrides.entries) {
      if (schema.containsKey(entry.key) &&
          !skipsMoveDefault(moveId, entry.key, entry.value)) {
        widget.draft.params[entry.key] = entry.value;
        // A saved per-move beats default is a user-configured value; treat it
        // as owned so a later non-beats edit's resync won't revert it to the
        // taxonomy canonical.
        if (entry.key == 'beats') {
          widget.draft.beatsTouched = true;
        }
      }
    }
    // A default saved before Settings stopped recording them may hold a value
    // kept only while stated (a roll away's `where: unspecified`; a saved
    // `double` or `twoPlaces` is skipped above since #2894).
    widget.taxonomy.dropUnstatedParams(moveId, widget.draft.params);
  }

  void _clearMove() {
    if (widget.draft.move == null && !widget.draft.isCompoundPlaceholder) {
      return;
    }
    widget.draft.move = null;
    widget.draft.compound = null;
    widget.draft.params.clear();
    widget.draft.beatsTouched = false;
    widget.draft.wordingOverride = null;
    _showMoreOptions = false;
    widget.onChanged();
  }

  /// Applies a non-`beats` param change with every rule it carries — the
  /// hey and promenade resets, the `balance` flag's ±4 beats, chain's
  /// role-implied hand, inverse-pair rerouting, and reconciling `beats` with
  /// the move's canonical default (#262), which keeps a manual override
  /// ([FigureDraft.beatsTouched]) unless the opt-in "Aggressively recompute
  /// figure beats" setting (#689) is on. The rules are core's
  /// [applyParamChange], which documents each one.
  void _applyNonBeatsParamChange(String key, Object? value) {
    final draft = widget.draft;
    // Explicitly editing the subject makes it a stated choice, so it is no
    // longer a parser-assumed default (#460): drop the non-authoritative marker.
    if (key == 'who') draft.assumedSubject = false;
    final move = draft.move;
    // A heading, a comment or a diagram has no count, so no rule may give it
    // one when its words change (ADR-014 §3.1).
    if (move == null || draft.isLine) {
      draft.params[key] = value;
      return;
    }
    // The rules themselves are in core, shared with compound expansion (#709).
    // The aggressive-beats setting only matters for a manual override, so it is
    // read only then.
    final keepUntimed = draft.untimed && draft.beatsTouched;
    draft.move = applyParamChange(
      widget.taxonomy,
      move: move,
      params: draft.params,
      key: key,
      value: value,
      beatsTouched: draft.beatsTouched,
      aggressiveBeats:
          draft.beatsTouched && AggressiveBeatsUpdateScope.of(context),
    );
    // A step left untimed under a span stays so (ADR-006 §5.5): no rule
    // gives it a count the caller didn't.
    if (keepUntimed) draft.params.remove('beats');
  }

  void _toggleProgression() {
    widget.draft.progression = !widget.draft.progression;
    widget.onChanged();
  }

  // --- Keyboard -------------------------------------------------------------
  KeyEventResult _handleRowKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final isAlt = HardwareKeyboard.instance.isAltPressed;
    if (isAlt && key == LogicalKeyboardKey.arrowUp) {
      final cb = widget.onMoveUp;
      if (cb == null) return KeyEventResult.ignored;
      cb();
      return KeyEventResult.handled;
    }
    if (isAlt && key == LogicalKeyboardKey.arrowDown) {
      final cb = widget.onMoveDown;
      if (cb == null) return KeyEventResult.ignored;
      cb();
      return KeyEventResult.handled;
    }
    // Enter/Space activate the row only when the row itself is focused. Key
    // events also bubble up from the ⋮ button and its open menu, which sit under
    // this Focus; claiming them here would stop the menu from opening and its
    // items from activating by keyboard (#1831).
    if (!isAlt &&
        node.hasPrimaryFocus &&
        (key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter ||
            key == LogicalKeyboardKey.space)) {
      widget.onActivate();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  KeyEventResult _handleEditorKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      widget.onClose();
      return KeyEventResult.handled;
    }
    final ctrlOrMeta =
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    if (ctrlOrMeta &&
        (key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter)) {
      widget.onCommitNext();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return DashedBorder(
      // The "cut" state is shown by a dashed outline plus the Cut badge on the
      // row, never by fading: dimming dropped the row's text below the
      // contrast the rest of the app guarantees.
      dashed: widget.isCut,
      color: Theme.of(context).colorScheme.onSurface,
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: AppSpacing.xxs,
            horizontal: AppSpacing.xs,
          ),
          // The figure's own start is below here, for what is built from this
          // state's methods as for the widgets they build.
          child: FigureStartScope(
            startBeat: widget.startBeat,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Builder(builder: _buildSummary),
                ?widget.notice,
                if (widget.isOpen) Builder(builder: _buildEditor),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- Collapsed summary row ------------------------------------------------
  /// The form to name on [figure]'s row: its home form, when it is borrowed
  /// into the dance of the [BorrowedFiguresScope] above with no counterpart
  /// there ([FigureCounterparts.isLabelledBorrowing]); else null.
  DanceForm? _labelledBorrowedForm(BuildContext context, Figure? figure) {
    final scope = BorrowedFiguresScope.maybeOf(context);
    if (scope == null || figure == null || figure.isContainer) return null;
    return shippedCounterparts.isLabelledBorrowing(figure.move, scope.danceForm)
        ? shippedTaxonomies.formOfMoveId(figure.move)
        : null;
  }

  Widget _buildSummary(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final draft = widget.draft;
    if (draft.isLine) return _buildLineSummary(context, draft.lineKind!);
    final figure = draft.toFigure();
    final hasMove = figure != null;
    final renderer = FigureRenderer(
      widget.taxonomy,
      userFigures: UserFiguresScope.catalogOf(context),
    );
    // A borrowed figure reads in its home form's dialect (ADR-010 §4.7).
    final dialect = BorrowedFiguresScope.wordingDialectOf(
      context,
      widget.dialect,
    );
    String displaySummary({required bool verbose}) {
      return widget.canonicalizeDiscouragedTerms
          ? renderer.renderSummaryWithCanonicalDiscouragedTerms(
              figure!,
              dialect,
              verbose: verbose,
              decimals: !verbose && DecimalTurnsScope.of(context),
            )
          : renderer.renderSummary(
              figure!,
              dialect,
              verbose: verbose,
              decimals: !verbose && DecimalTurnsScope.of(context),
            );
    }

    // A group not complete enough to save, said on its row as the Warnings
    // card says it (AUTH-2), so the row is not mistaken for part of the dance.
    final incomplete = draft.isIncomplete;
    // A figure that must still state a value (taxonomy v40, v41:
    // [unstatedParamsBlockingSave]), said on its row too, so it can be found
    // with the row closed.
    final needsValues =
        widget.requireStatedParams &&
        draftNeedsValues(draft, widget.taxonomy, orChildren: true);
    final compound = draft.compound;
    final resolve = widget.resolveCompound;
    // A placeholder that cannot expand is saved as its name alone (#709).
    final compoundUnavailable =
        compound != null &&
        (resolve == null || expandPlaceholder(compound, resolve) == null);
    // A borrowed figure the dance's own form has no counterpart for says its
    // form on its row (ADR-010 §4.5).
    final borrowedForm = _labelledBorrowedForm(context, figure);
    String withForm(String text) => borrowedForm == null
        ? text
        : '$text · ${danceFormLabel(l10n, borrowedForm)}';
    final sentence = compound != null
        ? capitalizeFirstLetter(
            _compoundSummary(l10n, compound),
            capitalize: CapitalizeFiguresScope.of(context),
          )
        : hasMove
        ? withForm(
            capitalizeFirstLetter(
              displaySummary(verbose: false),
              capitalize: CapitalizeFiguresScope.of(context),
            ),
          )
        : l10n.danceEditorEmptyFigureSummary;
    final spoken = compound != null
        ? l10n.danceEditorCompoundSemantic(
            _compoundSummary(l10n, compound),
            compoundUnavailable ? 'yes' : 'no',
          )
        : hasMove
        ? withForm(displaySummary(verbose: true))
        : l10n.danceEditorEmptyFigureSemantic;
    final note = draft.note.trim();
    final hasNote = note.isNotEmpty;
    final displayNote = hasNote
        ? widget.canonicalizeDiscouragedTerms
              ? renderer.renderFreeTextWithCanonicalDiscouragedTerms(
                  note,
                  widget.dialect,
                )
              : renderer.renderFreeText(note, widget.dialect)
        : '';
    final noteDiscouraged =
        hasNote && canonicalize(note, widget.dialect).discouraged.isNotEmpty;
    // In the format chosen for the dance's form (#2231); in bars for an
    // English dance by default (ADR-006 §5.5).
    final countLabel = figureCountLabel(context, draft.beats);
    final beatsStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    // Parser-gap custom (#398/#419): a *custom* figure the parser could not
    // map, whether from import or a locally-typed free-text line. Guarded on
    // the custom move (like figure_table.dart / perform_card.dart) so a
    // tampered draft that pairs a real move with an importGap origin can't
    // surface the marker. Surfaces the same inline marker as the read-only
    // figure table and stays reparse-eligible.
    final isImportGap =
        draft.move == customMove &&
        draft.customOrigin == CustomOrigin.importGap;
    final labelText = (widget.showLabel && widget.label != null)
        ? widget.label!
        : '';

    // Screen-reader composite: "A1, neighbors balance and swing, progression,
    // 16 beats, note: smooth swing. Figure 3 of 12." (or "4 bars").
    final main = labelText.isEmpty ? spoken : '$labelText, $spoken';
    final summarySemantic = l10n.danceEditorFigureSummarySemantic(
      main,
      isImportGap ? 'yes' : 'no',
      l10n.importGapMessage,
      draft.progression ? 'yes' : 'no',
      hasMove ? 'yes' : 'no',
      // The count in the unit the row shows it in, in words, so a screen
      // reader hears what is on screen (pre-release audit A2-04): in bars for
      // an English dance, "8 beats" for "(8)" (#2231).
      figureCountSemantics(context, draft.beats),
      hasNote ? 'yes' : 'no',
      displayNote,
      widget.figureNumber,
      widget.figureCount,
    );
    final withIncomplete = [
      summarySemantic,
      if (draft.uncounted) l10n.danceEditorNotCountedSemantic,
      if (incomplete) l10n.danceEditorIncompleteFigure,
      if (needsValues) l10n.danceEditorFigureNeedsValues,
    ].join(' ');
    final composite = widget.isCut
        ? '$withIncomplete ${l10n.danceEditorFigureCutState}'
        : withIncomplete;

    return _summaryShell(
      context,
      semantics: composite,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final beatsInline = _beatsFitInline(
            context,
            constraints,
            beatsStyle,
            importGap: isImportGap,
          );
          final labelStyle = theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.primary,
          );
          final label = Text(labelText, key: _key('label'), style: labelStyle);
          final labelAbove = !_fitsLabelGutter(context, labelText, labelStyle);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDragHandle(context),
              const SizedBox(width: 4),
              // Section-label gutter: text only on section boundaries, and
              // only where it fits, else above the sentence. Keyed on every
              // row so `figure-$index-label` resolves.
              SizedBox(width: _labelGutter, child: labelAbove ? null : label),
              // Progression marker (glyph + tooltip; never colour alone).
              SizedBox(
                width: 16,
                child: draft.progression
                    ? Tooltip(
                        message: l10n.commonProgression,
                        child: Icon(
                          progressionIcon,
                          size: MediaQuery.textScalerOf(context)
                              .scale(theme.textTheme.bodyLarge?.fontSize ?? 16)
                              .clamp(14.0, 16.0),
                          color: theme.colorScheme.primary,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 4),
              // The count leads the sentence, on the baseline of its
              // first line, so it stays beside the words however
              // wide the window is (#2231). Every row keeps the
              // column, a row with no move too, so the sentences
              // line up.
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (labelAbove) label,
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        if (beatsInline) ...[
                          FigureCountCell(
                            key: _key('count'),
                            label: hasMove ? countLabel : '',
                            style: beatsStyle,
                          ),
                          const SizedBox(width: _beatsGap),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (compound != null)
                                Row(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsetsDirectional.only(
                                        end: AppSpacing.xxs,
                                      ),
                                      child: Icon(
                                        Icons.person_outline,
                                        size: 16,
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                    Flexible(
                                      child: Text(
                                        sentence,
                                        style: theme.textTheme.bodyLarge,
                                      ),
                                    ),
                                  ],
                                )
                              else
                                Text(
                                  sentence,
                                  style: hasMove
                                      ? theme.textTheme.bodyLarge
                                      : theme.textTheme.bodyLarge?.copyWith(
                                          color: theme
                                              .colorScheme
                                              .onSurfaceVariant,
                                          fontStyle: FontStyle.italic,
                                        ),
                                ),
                              if (hasMove && !beatsInline)
                                Text(
                                  countLabel,
                                  key: _key('count'),
                                  style: beatsStyle,
                                ),
                              if (draft.uncounted)
                                Text(
                                  l10n.danceEditorNotCounted,
                                  key: _key('not-counted'),
                                  style: beatsStyle,
                                ),
                              if (widget.isCut) _cutBadge(context),
                              if (compoundUnavailable)
                                Text(
                                  l10n.danceEditorCompoundUnavailable,
                                  key: _key('compound-unavailable'),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.error,
                                  ),
                                ),
                              if (incomplete)
                                Text(
                                  l10n.danceEditorIncompleteFigure,
                                  key: _key('incomplete'),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.error,
                                  ),
                                ),
                              if (needsValues)
                                Text(
                                  l10n.danceEditorFigureNeedsValues,
                                  key: _key('summary-needs-values'),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.error,
                                  ),
                                ),
                              if (hasNote)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: AppSpacing.xxxs,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (noteDiscouraged) ...[
                                        Icon(
                                          Icons.warning_amber_outlined,
                                          size: 13,
                                          color: theme.colorScheme.error,
                                        ),
                                        const SizedBox(width: 4),
                                      ],
                                      Expanded(
                                        child: Text(
                                          displayNote,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                fontStyle: FontStyle.italic,
                                                color: theme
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
                      ],
                    ),
                  ],
                ),
              ),
              if (isImportGap) ...[
                const SizedBox(width: 8),
                const Padding(
                  padding: EdgeInsets.only(top: AppSpacing.xxxs),
                  child: ImportGapBadge(),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  /// A collapsed row: [child] as a button that opens the row, heard as
  /// [semantics], with the ⋮ menu beside it and the row's keyboard focus around
  /// both.
  Widget _summaryShell(
    BuildContext context, {
    required String semantics,
    required Widget child,
  }) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final summaryContent = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Semantics(
            button: true,
            label: semantics,
            hint: l10n.danceEditorActivateToEditHint,
            excludeSemantics: true,
            child: InkWell(
              key: _key('summary'),
              canRequestFocus: false,
              onTap: widget.onActivate,
              borderRadius: AppShapes.borderRadiusSmall,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.xs,
                  horizontal: AppSpacing.xxs,
                ),
                child: child,
              ),
            ),
          ),
        ),
        if (widget.onWhy case final onWhy?)
          IconButton(
            key: _key('why'),
            icon: const Icon(Icons.info_outline),
            tooltip: widget.whyTooltip,
            onPressed: onWhy,
          ),
        // Overflow (⋮) menu — kept OUTSIDE the excludeSemantics summary so it
        // stays independently accessible to screen readers.
        _buildMenu(context),
      ],
    );

    // Focusable wrapper: 2px primary focus ring + Enter/Space/Alt+Arrow keys.
    return Focus(
      focusNode: widget.rowFocusNode,
      onKeyEvent: _handleRowKey,
      child: AnimatedBuilder(
        animation: widget.rowFocusNode,
        child: summaryContent,
        builder: (context, child) {
          final focused = widget.rowFocusNode.hasFocus;
          return DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(
                color: focused ? theme.colorScheme.primary : Colors.transparent,
                width: 2,
              ),
              borderRadius: AppShapes.borderRadiusSmall,
            ),
            child: child,
          );
        },
      ),
    );
  }

  Widget _cutBadge(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.xxxs),
    child: Row(
      key: _key('cut-badge'),
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.content_cut, size: 14),
        const SizedBox(width: 4),
        Text(
          AppLocalizations.of(context).danceEditorFigureCutState,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ),
  );

  /// The row of a heading, a comment or a diagram ([kind]), drawn as the
  /// dance page draws it: no phrase label, no count, and its words from the
  /// left edge.
  Widget _buildLineSummary(BuildContext context, FigureLineKind kind) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final draft = widget.draft;
    final line = draft.toFigure()!;
    final renderer = FigureRenderer(widget.taxonomy);
    String substitute(String text) => widget.canonicalizeDiscouragedTerms
        ? renderer.renderFreeTextWithCanonicalDiscouragedTerms(
            text,
            widget.dialect,
          )
        : renderer.renderFreeText(text, widget.dialect);
    String plain(String text) =>
        emphasisPlainText(substitutedEmphasisSpans(text.trim(), substitute));
    final isEmpty = line.isEmptyLine;
    final words = plain(line.lineText);
    final note = plain(line.note ?? '');
    final semantics = l10n.danceEditorLineSummarySemantic(
      kind.name,
      isEmpty
          ? l10n.danceEditorEmptyLine(kind.name)
          : words.isEmpty
          ? line.drawingRows.join('\n')
          : words,
      note.isEmpty ? 'no' : 'yes',
      note,
      widget.index + 1,
      widget.totalCount,
    );
    return _summaryShell(
      context,
      semantics: widget.isCut
          ? '$semantics ${l10n.danceEditorFigureCutState}'
          : semantics,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildDragHandle(context),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isEmpty)
                  Text(
                    l10n.danceEditorEmptyLine(kind.name),
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontStyle: FontStyle.italic,
                    ),
                  )
                else
                  FigureLineView(
                    line: line,
                    substitute: substitute,
                    styles: figureTableLineStyles(theme),
                    verticalPadding: 0,
                    headingSpace: 0,
                  ),
                if (widget.isCut) _cutBadge(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The width of the column a row's phrase label is in.
  static const double _labelGutter = 30;

  /// Whether [label] fits on one line of its column ([_labelGutter]): `A1`
  /// does, but an author's `Introduction` or large text would break in the
  /// middle of a word.
  bool _fitsLabelGutter(BuildContext context, String label, TextStyle? style) {
    if (label.isEmpty) return true;
    final painter = TextPainter(
      text: TextSpan(text: label, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width <= _labelGutter;
  }

  /// The widths of the summary row's fixed pieces before the sentence: the
  /// drag handle, its gap, the section-label gutter, the progression marker
  /// and its gap.
  static const double _leadingWidth = 20 + 4 + _labelGutter + 16 + 4;

  /// The gap between the count column and the sentence it leads (#2231).
  static const double _beatsGap = 8;

  /// The narrowest the sentence may be, at the default text size, beside the
  /// count column.
  static const double _minSentenceWidth = 96;

  /// Whether the count column ([figureCountColumnWidth] in [style]) fits
  /// before the sentence in [constraints] and leaves the sentence
  /// [_minSentenceWidth] (scaled with the text), past an [ImportGapBadge] when
  /// the row has one ([importGap]). If not, the count goes on a line of its
  /// own below the sentence, so a narrow screen with large text does not
  /// squeeze the sentence to nothing and overflow the row (pre-release audit
  /// finding B-12).
  bool _beatsFitInline(
    BuildContext context,
    BoxConstraints constraints,
    TextStyle? style, {
    required bool importGap,
  }) {
    if (!constraints.hasBoundedWidth) return true;
    final scaler = MediaQuery.textScalerOf(context);
    // The badge's glyph grows with the text to 24, its tap target's width.
    final badgeWidth = importGap ? _beatsGap + ImportGapBadge.minTapTarget : 0;
    final columnWidth = figureCountColumnWidth(context, style);
    return constraints.maxWidth -
            _leadingWidth -
            badgeWidth -
            _beatsGap -
            columnWidth >=
        scaler.scale(_minSentenceWidth);
  }

  /// A placeholder's one-line summary: the compound's name in the dialect and
  /// the value it gives each parameter, in the order they are declared.
  String _compoundSummary(AppLocalizations l10n, CompoundPlaceholder compound) {
    final name = FigureRenderer(
      widget.taxonomy,
    ).renderFreeText(compound.name, widget.dialect);
    final definition = widget.resolveCompound?.call(compound.id);
    if (definition == null || definition.params.isEmpty) return name;
    final values = compoundArgumentsText(
      l10n,
      definition,
      compound.args,
      widget.dialect,
    );
    return l10n.danceEditorCompoundSummary(name, values);
  }

  Widget _buildDragHandle(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!widget.draggable) {
      // Keep the horizontal footprint stable so rows don't jump between
      // reorderable and cut/paste modes.
      return const Icon(Icons.drag_handle, size: 20, color: Colors.transparent);
    }
    final figureName = _figureDisplayName(
      widget.draft,
      widget.taxonomy,
      l10n,
      widget.dialect,
      UserFiguresScope.catalogOf(context),
    );
    return ReorderableDragStartListener(
      index: widget.index,
      child: Semantics(
        label: l10n.danceEditorDragToReorderFigure(figureName),
        child: const Icon(Icons.drag_handle, size: 20),
      ),
    );
  }

  Widget _buildMenu(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final draft = widget.draft;
    final figureName = _figureDisplayName(
      draft,
      widget.taxonomy,
      l10n,
      widget.dialect,
      UserFiguresScope.catalogOf(context),
    );
    // The first enabled item takes focus when the menu opens; later items get
    // none.
    var firstItemClaimed = false;
    FocusNode? firstEnabled(VoidCallback? onPressed) {
      if (onPressed == null || firstItemClaimed) return null;
      firstItemClaimed = true;
      return _menuFirstItemFocusNode;
    }

    return MenuAnchor(
      onOpen: () => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _menuFirstItemFocusNode.requestFocus();
      }),
      builder: (context, controller, child) => IconButton(
        key: _key('menu'),
        icon: const Icon(Icons.more_vert),
        tooltip: l10n.danceEditorFigureActionsTooltip(figureName),
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
      ),
      menuChildren: [
        MenuItemButton(
          key: _key('move-up'),
          focusNode: firstEnabled(widget.onMoveUp),
          onPressed: widget.onMoveUp,
          leadingIcon: const Icon(Icons.arrow_upward, size: 18),
          child: Text(l10n.danceEditorMoveUp),
        ),
        MenuItemButton(
          key: _key('move-down'),
          focusNode: firstEnabled(widget.onMoveDown),
          onPressed: widget.onMoveDown,
          leadingIcon: const Icon(Icons.arrow_downward, size: 18),
          child: Text(l10n.danceEditorMoveDown),
        ),
        MenuItemButton(
          key: _key('cut'),
          focusNode: firstEnabled(widget.onCut),
          onPressed: widget.onCut,
          leadingIcon: const Icon(Icons.content_cut, size: 18),
          child: Text(l10n.danceEditorCut),
        ),
        if (widget.onDuplicate != null)
          MenuItemButton(
            key: _key('duplicate'),
            focusNode: firstEnabled(widget.onDuplicate),
            onPressed: widget.onDuplicate,
            leadingIcon: const Icon(Icons.copy_outlined, size: 18),
            child: Text(l10n.commonDuplicate),
          ),
        if (widget.onGroupWithNext != null)
          MenuItemButton(
            key: _key('group-with-next'),
            focusNode: firstEnabled(widget.onGroupWithNext),
            onPressed: widget.onGroupWithNext,
            leadingIcon: const Icon(Icons.call_split, size: 18),
            child: Text(l10n.danceEditorGroupWithNext),
          ),
        if (widget.onGroupWithNextAsModifier != null)
          MenuItemButton(
            key: _key('group-with-next-modifier'),
            focusNode: firstEnabled(widget.onGroupWithNextAsModifier),
            onPressed: widget.onGroupWithNextAsModifier,
            leadingIcon: const Icon(Icons.tune, size: 18),
            child: Text(l10n.danceEditorGroupWithNextAsModifier),
          ),
        if (widget.onGroupWithNextAsSequence != null)
          MenuItemButton(
            key: _key('group-with-next-sequence'),
            focusNode: firstEnabled(widget.onGroupWithNextAsSequence),
            onPressed: widget.onGroupWithNextAsSequence,
            leadingIcon: const Icon(Icons.format_list_numbered, size: 18),
            child: Text(l10n.danceEditorGroupWithNextAsSequence),
          ),
        if (widget.onConvertToMeanwhile != null)
          MenuItemButton(
            key: _key('convert-to-meanwhile'),
            focusNode: firstEnabled(widget.onConvertToMeanwhile),
            onPressed: widget.onConvertToMeanwhile,
            leadingIcon: const Icon(Icons.sync_alt, size: 18),
            child: Text(l10n.danceEditorConvertToMeanwhile),
          ),
        if (widget.onConvertToModifier != null)
          MenuItemButton(
            key: _key('convert-to-modifier'),
            focusNode: firstEnabled(widget.onConvertToModifier),
            onPressed: widget.onConvertToModifier,
            leadingIcon: const Icon(Icons.tune, size: 18),
            child: Text(l10n.danceEditorConvertToModifier),
          ),
        if (widget.onConvertToSequence != null)
          MenuItemButton(
            key: _key('convert-to-sequence'),
            focusNode: firstEnabled(widget.onConvertToSequence),
            onPressed: widget.onConvertToSequence,
            leadingIcon: const Icon(Icons.format_list_numbered, size: 18),
            child: Text(l10n.danceEditorConvertToSequence),
          ),
        if (widget.onUngroupContainer != null)
          MenuItemButton(
            key: _key('ungroup-container'),
            focusNode: firstEnabled(widget.onUngroupContainer),
            onPressed: widget.onUngroupContainer,
            leadingIcon: const Icon(Icons.call_merge, size: 18),
            child: Text(switch (draft.containerKind) {
              modifierMove => l10n.danceEditorUngroupModifier,
              sequenceMove => l10n.danceEditorUngroupSequence,
              _ => l10n.danceEditorUngroupMeanwhile,
            }),
          ),
        if (widget.onMakeLine case final makeLine?) ...[
          MenuItemButton(
            key: _key('make-heading'),
            onPressed: () => makeLine(FigureLineKind.heading),
            leadingIcon: const Icon(Icons.title, size: 18),
            child: Text(l10n.danceEditorMakeHeading),
          ),
          MenuItemButton(
            key: _key('make-comment'),
            onPressed: () => makeLine(FigureLineKind.comment),
            leadingIcon: const Icon(Icons.notes, size: 18),
            child: Text(l10n.danceEditorMakeComment),
          ),
        ],
        if (widget.onSetUncounted case (:final uncounted, :final apply))
          MenuItemButton(
            key: _key('set-uncounted'),
            onPressed: apply,
            leadingIcon: Icon(
              uncounted ? Icons.timer_off_outlined : Icons.timer_outlined,
              size: 18,
            ),
            child: Text(switch ((draft.isLine, uncounted)) {
              (true, true) => l10n.danceEditorLeaveOutPassage,
              (true, false) => l10n.danceEditorCountPassage,
              (false, true) => l10n.danceEditorLeaveOutFigure,
              (false, false) => l10n.danceEditorCountFigure,
            }),
          ),
        // Progression is a figure's: a heading, a comment or a diagram has none.
        if (!draft.isLine && widget.allowProgression)
          MenuItemButton(
            key: _key('toggle-progression'),
            focusNode: firstEnabled(_toggleProgression),
            onPressed: _toggleProgression,
            leadingIcon: Icon(
              draft.progression ? Icons.flag : Icons.outlined_flag,
              size: 18,
            ),
            child: Text(
              draft.progression
                  ? l10n.danceEditorClearProgression
                  : l10n.danceEditorMarkProgression,
            ),
          ),
        MenuItemButton(
          key: _key('delete'),
          focusNode: firstEnabled(widget.onDelete),
          onPressed: widget.onDelete,
          leadingIcon: Icon(
            Icons.delete_outline,
            size: 18,
            color: theme.colorScheme.error,
          ),
          style: textButtonStyleIn(theme.colorScheme.error),
          child: Text(l10n.commonDelete),
        ),
      ],
    );
  }

  // --- Expanded editor ------------------------------------------------------
  Widget _buildEditor(BuildContext context) {
    final draft = widget.draft;
    if (draft.isContainerDraft) {
      return _withoutUntimed(context, _buildContainerEditor(context));
    }
    if (draft.isCompoundPlaceholder) {
      return _buildCompoundEditor(context);
    }
    if (isUserFigureDraft(draft)) {
      return _buildUserFigureEditor(context);
    }
    if (draft.lineKind case final kind?) return _buildLineEditor(context, kind);
    final move = draft.move;
    final def = move == null ? null : widget.taxonomy.resolve(move);
    // A figure whose move is not in the active taxonomy (authored in a newer
    // app version, or a since-removed move) degrades to a read-only panel: we
    // don't know its param schema, so exposing the editable move field / param
    // editors risks silently coercing or discarding the preserved data. The
    // original move + params stay intact and untouched, so the figure renders
    // and edits normally again once the move is known (issue #358). Reorder,
    // delete, duplicate, progression, and note remain available.
    final isUnknownMove =
        move != null &&
        move != customMove &&
        move != _standStillMove &&
        def == null;
    if (isUnknownMove) {
      return _buildUnknownMoveEditor(context, move);
    }
    // Open the Move field EMPTY for an unset draft or the placeholder
    // `stand_still` figure so the caller can type over it immediately. Because
    // the editor (and its MoveAutocomplete) remounts on every open, this blanks
    // the field on each activation without ever mutating the stored draft — a
    // real move still shows its display text as before.
    final moveText = (move == null || move == _standStillMove)
        ? ''
        : FigureRenderer(
            widget.taxonomy,
          ).displayMoveName(move, widget.dialect, params: draft.params);

    return _editorFrame(
      context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Move picker FIRST, full width. Keyed by index only (not move
          // text) so selecting a move doesn't remount the field and re-pop
          // the options overlay over the editor. Autofocus is gated to genuine
          // new entry — a blank draft or the `stand_still` placeholder — so
          // opening an already-set figure to tweak its params doesn't steal
          // focus to the Move text field.
          MoveAutocomplete(
            key: _key('move'),
            fieldKey: 'figure-${widget.index}-move',
            taxonomy: BorrowedFiguresScope.entryTaxonomyOf(
              context,
              widget.taxonomy,
            ),
            // Other forms' figures follow the dance's own (ADR-010 §4.3).
            borrowingFor: BorrowedFiguresScope.maybeOf(context)?.danceForm,
            dialect: widget.dialect,
            initialText: moveText,
            autofocus: move == null || move == _standStillMove,
            includeModifier: widget.allowModifierSelection,
            includeSequence: widget.allowModifierSelection,
            sequenceOptionLabel: AppLocalizations.of(
              context,
            ).danceEditorSequenceOptionLabel,
            includeCustomMove: widget.allowCustom,
            compoundOptions: _compoundPickerOptions(),
            compoundMarkerLabel: AppLocalizations.of(
              context,
            ).glossaryCustomMarker,
            onSelected: _onMoveOptionSelected,
            onCustomSubmitted: widget.allowCustom ? _submitUnmatched : null,
            onCustomLeft: widget.allowCustom
                ? (text) => _submitUnmatched(text, left: true)
                : null,
            submitsAsText: widget.allowCustom ? widget.isShorthandToken : null,
            readsAsLine: widget.allowCustom ? widget.readsAsLine : null,
            onCleared: _clearMove,
            commitOnBlur: true,
            // A box that opens empty has nothing to put back, so leaving it, or
            // Save, enters what was typed rather than losing it.
            enterOnBlur:
                widget.onSubmitUnmatchedText != null && moveText.isEmpty,
          ),
          if (def != null) ...[
            const SizedBox(height: 12),
            // Custom figures: lingo text field + beats editor (#795).
            if (draft.move == customMove) ...[
              _LingoCustomTextField(
                key: _key('text-${draft.id}'),
                fieldKey: 'figure-${widget.index}-text',
                dialect: widget.dialect,
                taxonomy: widget.taxonomy,
                value: (draft.params['text'] as String?) ?? '',
                onChanged: (v) {
                  // 'text' only exists on the custom move, which carries a
                  // flat beats default (no paramBeats): editing text never
                  // moves that default, so an existing count is left alone
                  // while a missing one is seeded. A manual override is
                  // still respected.
                  _applyNonBeatsParamChange('text', v);
                  // Rewriting the text is authoring it: the line is no
                  // longer one the parser could not read, so it loses the
                  // "couldn't parse" badge and Re-check leaves it alone.
                  draft.customOrigin = CustomOrigin.userEntered;
                  widget.onChanged();
                },
              ),
              // Source spec and default directly from the taxonomy so the
              // editor and the taxonomy agree without a hardcoded copy (#795).
              if (def.params['beats'] case final beatsSpec?) ...[
                const SizedBox(height: 8),
                FigureParamEditor(
                  keyPrefix: 'figure-${widget.index}',
                  paramKey: 'beats',
                  spec: beatsSpec,
                  dialect: widget.dialect,
                  mixer: widget.mixer,
                  formationShape: widget.formationShape,
                  value: draft.params['beats'] ?? beatsSpec.defaultValue,
                  onChanged: (v) {
                    draft.params['beats'] = v;
                    draft.beatsTouched = true;
                    widget.onChanged();
                  },
                ),
              ],
            ] else if (def.params.isNotEmpty)
              _buildParams(context, def),
            const SizedBox(height: 12),
            _buildProgressionToggle(context),
            _buildPhraseLabel(context),
            const SizedBox(height: 8),
            _buildNote(context),
            _buildWalkthroughSnippet(context),
            if (widget.showWordingOverride) _buildWordingOverride(context),
          ],
        ],
      ),
    );
  }

  /// The box an open row's fields are in, with the row's editing keys (Escape
  /// closes it, Ctrl or Cmd with Enter goes on to the next).
  Widget _editorFrame(BuildContext context, {required Widget child}) {
    final theme = Theme.of(context);
    return Focus(
      canRequestFocus: false,
      onKeyEvent: _handleEditorKey,
      child: Padding(
        padding: const EdgeInsets.only(
          top: AppSpacing.xxs,
          bottom: AppSpacing.xxs,
        ),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: theme.colorScheme.outlineVariant),
            borderRadius: AppShapes.borderRadiusSmall,
            color: theme.colorScheme.surfaceContainerLow,
          ),
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: child,
        ),
      ),
    );
  }

  /// The editor of a heading, a comment or a diagram ([kind]): its words, a
  /// diagram's picture, and a note. It has no Move box, count or progression,
  /// which are a figure's.
  Widget _buildLineEditor(BuildContext context, FigureLineKind kind) {
    final l10n = AppLocalizations.of(context);
    final draft = widget.draft;
    final isDiagram = kind == FigureLineKind.diagram;
    final isNew = draft.toFigure()!.isEmptyLine;
    return _editorFrame(
      context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _LingoCustomTextField(
            key: _key('text-${draft.id}'),
            fieldKey: 'figure-${widget.index}-text',
            dialect: widget.dialect,
            taxonomy: widget.taxonomy,
            value: draft.lineText,
            label: isDiagram
                ? l10n.danceEditorDiagramCaptionLabel
                : l10n.danceLineKind(kind.name),
            helper: isDiagram ? null : l10n.danceEditorLineHelper(kind.name),
            multiline: true,
            autofocus: isNew && !isDiagram,
            onChanged: (text) {
              draft.lineText = text;
              widget.onChanged();
            },
          ),
          if (isDiagram) ...[
            const SizedBox(height: 12),
            _DrawingField(
              key: _key('drawing-${draft.id}'),
              fieldKey: 'figure-${widget.index}-drawing',
              value: draft.drawing,
              autofocus: isNew,
              onChanged: (text) {
                draft.drawing = text;
                widget.onChanged();
              },
            ),
          ],
          const SizedBox(height: 8),
          _buildNote(context),
        ],
      ),
    );
  }

  // --- Compound placeholder editor (#709) -----------------------------------

  /// Expanded editor for a compound placeholder: the move picker (to replace
  /// it), one editor per parameter the compound declares, offering only the
  /// values [allowedValues] admits, what it expands to, and the progression
  /// mark and note. A placeholder has no walkthrough or wording override.
  Widget _buildCompoundEditor(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final draft = widget.draft;
    final compound = draft.compound!;
    final resolve = widget.resolveCompound;
    final definition = resolve?.call(compound.id);
    final expanded = resolve == null
        ? null
        : expandPlaceholder(compound, resolve);
    final name = FigureRenderer(
      widget.taxonomy,
    ).renderFreeText(compound.name, widget.dialect);
    return Focus(
      canRequestFocus: false,
      onKeyEvent: _handleEditorKey,
      child: Padding(
        padding: const EdgeInsets.only(
          top: AppSpacing.xxs,
          bottom: AppSpacing.xxs,
        ),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: theme.colorScheme.outlineVariant),
            borderRadius: AppShapes.borderRadiusSmall,
            color: theme.colorScheme.surfaceContainerLow,
          ),
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MoveAutocomplete(
                key: _key('move'),
                fieldKey: 'figure-${widget.index}-move',
                taxonomy: BorrowedFiguresScope.entryTaxonomyOf(
                  context,
                  widget.taxonomy,
                ),
                // Other forms' figures follow the dance's own (ADR-010 §4.3).
                borrowingFor: BorrowedFiguresScope.maybeOf(context)?.danceForm,
                dialect: widget.dialect,
                initialText: name,
                // A placeholder is never a container's child, so the
                // options would only discard it.
                includeModifier: false,
                includeCustomMove: widget.allowCustom,
                compoundOptions: _compoundPickerOptions(),
                compoundMarkerLabel: l10n.glossaryCustomMarker,
                onSelected: _onMoveOptionSelected,
                onCustomSubmitted: widget.allowCustom ? _submitUnmatched : null,
                onCustomLeft: widget.allowCustom
                    ? (text) => _submitUnmatched(text, left: true)
                    : null,
                submitsAsText: widget.allowCustom
                    ? widget.isShorthandToken
                    : null,
                readsAsLine: widget.allowCustom ? widget.readsAsLine : null,
                onCleared: _clearMove,
                commitOnBlur: true,
              ),
              if (definition != null)
                for (final param in definition.params) ...[
                  const SizedBox(height: 8),
                  _buildCompoundArgument(definition, param),
                ],
              const SizedBox(height: 8),
              Text(
                expanded == null
                    ? l10n.danceEditorCompoundUnavailable
                    // Its length as the row's count reads, in bars for an
                    // English dance (pre-release audit finding GAPE-02).
                    : l10n.danceEditorCompoundExpandsTo(
                        expanded.length,
                        timingLabel(
                          context,
                          CompoundDefinition.beatsOf(expanded, widget.taxonomy),
                        ),
                      ),
                key: _key('compound-status'),
                style: expanded == null
                    ? theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      )
                    : theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              _buildProgressionToggle(context),
              _buildPhraseLabel(context),
              const SizedBox(height: 8),
              _buildNote(context),
            ],
          ),
        ),
      ),
    );
  }

  /// The editor for one of a placeholder's arguments.
  Widget _buildCompoundArgument(
    CompoundDefinition definition,
    CompoundParam param,
  ) {
    final compound = widget.draft.compound!;
    return CompoundArgumentEditor(
      keyPrefix: 'figure-${widget.index}-compound',
      definition: definition,
      param: param,
      value: compound.args[param.key],
      dialect: widget.dialect,
      mixer: widget.mixer,
      formationShape: widget.formationShape,
      taxonomy: widget.taxonomy,
      onChanged: (value) {
        compound.args[param.key] = value;
        _refreshCompoundBeats();
        widget.onChanged();
      },
    );
  }

  // --- Use of one of the user's own figures (#1023) -------------------------

  /// Expanded editor for a use of one of the user's own figures: the move
  /// picker (to replace it), one editor per parameter the figure declares,
  /// its beats, and the progression mark and note. Its line is the figure's
  /// wording, so it has no line of its own to edit, and no walkthrough or
  /// wording override.
  Widget _buildUserFigureEditor(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final draft = widget.draft;
    final view = UserFiguresScope.catalogOf(context)[userFigureIdOf(draft)!];
    final name = _userEntryRenderer.renderFreeText(
      view?.name ?? (draft.params['text'] as String?) ?? '',
      widget.dialect,
    );
    return Focus(
      canRequestFocus: false,
      onKeyEvent: _handleEditorKey,
      child: Padding(
        padding: const EdgeInsets.only(
          top: AppSpacing.xxs,
          bottom: AppSpacing.xxs,
        ),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: theme.colorScheme.outlineVariant),
            borderRadius: AppShapes.borderRadiusSmall,
            color: theme.colorScheme.surfaceContainerLow,
          ),
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MoveAutocomplete(
                key: _key('move'),
                fieldKey: 'figure-${widget.index}-move',
                taxonomy: BorrowedFiguresScope.entryTaxonomyOf(
                  context,
                  widget.taxonomy,
                ),
                // Other forms' figures follow the dance's own (ADR-010 §4.3).
                borrowingFor: BorrowedFiguresScope.maybeOf(context)?.danceForm,
                dialect: widget.dialect,
                initialText: name,
                includeModifier: widget.allowModifierSelection,
                includeSequence: widget.allowModifierSelection,
                sequenceOptionLabel: AppLocalizations.of(
                  context,
                ).danceEditorSequenceOptionLabel,
                includeCustomMove: widget.allowCustom,
                compoundOptions: _compoundPickerOptions(),
                compoundMarkerLabel: l10n.glossaryCustomMarker,
                onSelected: _onMoveOptionSelected,
                onCustomSubmitted: widget.allowCustom ? _submitUnmatched : null,
                onCustomLeft: widget.allowCustom
                    ? (text) => _submitUnmatched(text, left: true)
                    : null,
                submitsAsText: widget.allowCustom
                    ? widget.isShorthandToken
                    : null,
                readsAsLine: widget.allowCustom ? widget.readsAsLine : null,
                onCleared: _clearMove,
                commitOnBlur: true,
              ),
              const SizedBox(height: 12),
              UserFigureUseEditor(
                key: _key('user-figure-${draft.id}'),
                keyPrefix: 'figure-${widget.index}-userFigure',
                params: draft.params,
                dialect: widget.dialect,
                mixer: widget.mixer,
                formationShape: widget.formationShape,
                onChanged: (next) {
                  if (next['beats'] != draft.params['beats']) {
                    draft.beatsTouched = true;
                  }
                  draft.params
                    ..clear()
                    ..addAll(next);
                  widget.onChanged();
                },
              ),
              const SizedBox(height: 12),
              _buildProgressionToggle(context),
              _buildPhraseLabel(context),
              const SizedBox(height: 8),
              _buildNote(context),
            ],
          ),
        ),
      ),
    );
  }

  // --- Sequence spans and timing in bars (ADR-006 §5.5, ADR-007 Q10) --------

  /// [child], a step of this sequence when [isSequence], with its count
  /// optional where the sequence states a span of its own
  /// ([FigureDraft.sequenceSpanStated]). Unchanged where the dance's
  /// sequences have no span ([SequenceSpanScope]).
  Widget _withStepTiming(BuildContext context, bool isSequence, Widget child) {
    final scope = SequenceSpanScope.maybeOf(context);
    if (!isSequence || scope == null) return child;
    return scope.withUntimed(widget.draft.sequenceSpanStated, child: child);
  }

  /// [child], a group's editor, where a count may not be left empty even
  /// when the group is a step of a sequence with a span: the group's own
  /// count is its timing, and only its own sequence steps
  /// ([_withStepTiming]) may go untimed.
  Widget _withoutUntimed(BuildContext context, Widget child) {
    final scope = SequenceSpanScope.maybeOf(context);
    if (scope == null || !scope.allowsUntimed) return child;
    return scope.withUntimed(false, child: child);
  }

  /// A sequence's [length] and the [limit] of the phrase it starts in, for the
  /// message that the first is longer than the second: each in the bars of the
  /// part of the tune it falls in (the sequence from where it starts, the limit
  /// from where its phrase does, [PhraseStructure.phraseStartAt]), as the
  /// dance's warning reads them. Both read in bars only if both come to whole
  /// or half bars, else both in beats, so the message never mixes the two.
  (String, String) _overPhraseLabels(
    BuildContext context,
    int length,
    int limit,
  ) {
    final l10n = AppLocalizations.of(context);
    final timing = BarTimingScope.maybeOf(context)?.timing;
    final start = FigureStartScope.startOf(context);
    final lengthBars = timing?.barsTextAt(start, length);
    final limitBars = timing?.barsTextAt(
      widget.phraseStructure.phraseStartAt(start),
      limit,
    );
    if (lengthBars == null || limitBars == null) {
      return (l10n.danceFigureBeats(length), l10n.danceFigureBeats(limit));
    }
    return (
      l10n.danceFigureBars(
        lengthBars.text,
        lengthBars.halfBars,
        lengthBars.halfBars ~/ 2,
      ),
      l10n.danceFigureBars(
        limitBars.text,
        limitBars.halfBars,
        limitBars.halfBars ~/ 2,
      ),
    );
  }

  /// A sequence in a dance whose sequences may state a span of their own
  /// ([SequenceSpanScope]): the bars it spans in an English dance
  /// ([BarTimingScope]), or the beats in a square, which may be left empty to
  /// count its steps, as a contra sequence does. With a span, its steps may
  /// go untimed, and the steps that do carry timing are checked against it
  /// (`sequenceSpanIssue`).
  Widget _buildSequenceSpan(
    BuildContext context,
    String keyPrefix,
    int beatLimit,
  ) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final bars = BarTimingScope.maybeOf(context);
    final draft = widget.draft;
    final steps = draft.sequenceFigures ?? const <FigureDraft>[];
    final timed = steps.where((step) => !step.untimed).toList();
    final stepsTotal = timed.fold(0, (sum, step) => sum + step.beats);
    final spanStated = draft.sequenceSpanStated;
    final allTimed = timed.length == steps.length;
    final mismatch =
        spanStated &&
        timed.isNotEmpty &&
        !(allTimed ? stepsTotal == draft.beats : stepsTotal < draft.beats);
    final errorStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.error,
    );
    final over = draft.beats > beatLimit
        ? _overPhraseLabels(context, draft.beats, beatLimit)
        : null;
    void setSpan(int? beats) {
      draft.setSequenceSpan(beats);
      widget.onChanged();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (bars != null)
          BarsField(
            fieldKey: '$keyPrefix-sequence-span',
            label: l10n.danceEditorSequenceSpanLabel,
            beats: spanStated ? draft.beats : null,
            timing: bars.timing,
            startBeat: FigureStartScope.startOf(context),
            allowsUntimed: true,
            minHalfBars: 1,
            emptyHint: timingLabel(context, draft.beats),
            onChanged: setSpan,
          )
        else
          BeatsField(
            fieldKey: '$keyPrefix-sequence-span',
            label: l10n.danceEditorSequenceSpanBeatsLabel,
            beats: spanStated ? draft.beats : null,
            minBeats: 1,
            emptyHint: timingLabel(context, draft.beats),
            onChanged: setSpan,
          ),
        const SizedBox(height: 4),
        Text(switch ((spanStated, bars != null)) {
          (true, true) => l10n.danceEditorSequenceSpanHelp,
          (false, true) => l10n.danceEditorSequenceSpanEmptyHelp,
          (true, false) => l10n.danceEditorSequenceSpanBeatsHelp,
          (false, false) => l10n.danceEditorSequenceSpanBeatsEmptyHelp,
        }, style: theme.textTheme.bodySmall),
        if (mismatch)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: Text(
              allTimed
                  ? l10n.danceEditorSequenceSpanMismatch(
                      timingLabel(context, stepsTotal),
                      timingLabel(context, draft.beats),
                    )
                  : (bars != null
                        ? l10n.danceEditorSequenceSpanNoRoom
                        : l10n.danceEditorSequenceSpanBeatsNoRoom)(
                      timingLabel(context, stepsTotal),
                      timingLabel(context, draft.beats),
                    ),
              key: ValueKey('$keyPrefix-sequence-span-mismatch'),
              style: errorStyle,
            ),
          ),
        if (over != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: Text(
              l10n.danceEditorSequenceOverPhraseTimed(over.$1, over.$2),
              key: ValueKey('$keyPrefix-sequence-over-phrase'),
              style: errorStyle,
            ),
          ),
      ],
    );
  }

  // --- Structural container editor (#590/#593/#1198) ------------------------

  /// The group's own destination: where the whole group ends, apart from
  /// where each child ends inside it (ECD taxonomy v2, #2875;
  /// `container_destination.dart`). Its value, then the dancers of a
  /// `placeOf` or the words of a `custom` one, as a movement's destination
  /// offers them; [applyContainerDestinationChange] keeps those two only
  /// beside the value that reads them, and stores no unstated destination.
  Widget _buildContainerDestination(String keyPrefix) {
    final draft = widget.draft;
    final destination = draft.params[containerDestinationParam];
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final key in [
          containerDestinationParam,
          if (destination == 'placeOf') ecdDestinationOfParam,
          if (destination == 'custom') ecdDestinationTextParam,
        ])
          FigureParamEditor(
            keyPrefix: '$keyPrefix-container',
            paramKey: key,
            spec: containerDestinationSpecs[key]!,
            dialect: widget.dialect,
            mixer: widget.mixer,
            value:
                draft.params[key] ??
                containerDestinationSpecs[key]!.defaultValue,
            // A value no choice offers (from a newer build or a hand-edited
            // file) shows as nothing chosen and is kept until changed.
            correctsValue: false,
            onChanged: (v) {
              applyContainerDestinationChange(draft.params, key: key, value: v);
              widget.onChanged();
            },
          ),
      ],
    );
  }

  /// Expanded editor for a structural container draft. A meanwhile or
  /// modifier shows one shared Beats field (the container's single count —
  /// never per-child); a sequence instead shows its total, the sum of its
  /// steps' own Beats fields, and a warning once that total is longer than the
  /// phrase of [_FigureDraftCard.phraseStructure] it starts in. A sequence
  /// that may state a span ([SequenceSpanScope]), an English one's in bars or
  /// a square's in beats, shows its own span field instead
  /// ([_buildSequenceSpan]). Then come each ordered child
  /// editor, an add-child control (capped at the kind's
  /// [maxContainerChildren], and for a sequence hidden once a phrase is full),
  /// and per-child move/remove controls. Ordinary children use
  /// [_MeanwhileSideEditor]; a legal other-kind nested container is delegated
  /// to a nested [FigureListEditor].
  Widget _buildContainerEditor(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final draft = widget.draft;
    final kind = draft.containerKind!;
    final sides = draft.containerChildren!;
    final isModifier = kind == modifierMove;
    final isSequence = kind == sequenceMove;
    final keyPrefix = '${widget.keyPrefix}-${widget.index}';
    final cap = maxContainerChildren(kind);
    // A sequence fits the phrase it starts in.
    final beatLimit = widget.phraseStructure.phraseBeatsAt(widget.startBeat);
    final childStarts = childStartBeatsOfDraft(
      draft,
      FigureStartScope.startOf(context),
    );
    final phraseFull = isSequence && _beatsTowardPhrase(draft) >= beatLimit;
    String childLabel(int i) => isModifier
        ? i == 0
              ? l10n.danceEditorModifierCoreLabel
              : l10n.danceEditorModifierChildLabel
        : isSequence
        ? l10n.danceEditorSequenceStepLabel(i + 1)
        : l10n.danceEditorMeanwhileSideLabel(i + 1);
    String childSemantic(int i) => isModifier
        ? i == 0
              ? l10n.danceEditorModifierCoreSemantic
              : l10n.danceEditorModifierChildSemantic(i + 1, sides.length)
        : isSequence
        ? l10n.danceEditorSequenceStepSemantic(i + 1, sides.length)
        : l10n.danceEditorMeanwhileSideSemantic(i + 1, sides.length);
    String removeTooltip(int i) => isModifier
        ? i == 0
              ? l10n.danceEditorRemoveModifierCore
              : l10n.danceEditorRemoveModifierChild
        : isSequence
        ? l10n.danceEditorRemoveSequenceStep
        : l10n.danceEditorRemoveMeanwhileSide;
    return Focus(
      canRequestFocus: false,
      onKeyEvent: _handleEditorKey,
      child: Padding(
        padding: const EdgeInsets.only(
          top: AppSpacing.xxs,
          bottom: AppSpacing.xxs,
        ),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: theme.colorScheme.outlineVariant),
            borderRadius: AppShapes.borderRadiusSmall,
            color: theme.colorScheme.surfaceContainerLow,
          ),
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Semantics(
            container: true,
            // The count as the group's row shows it, in bars for an English
            // dance (pre-release audit finding A2-04).
            label: switch (kind) {
              modifierMove => l10n.danceEditorModifierGroupSemantic(
                timingLabel(context, draft.beats),
                sides.length,
              ),
              sequenceMove => l10n.danceEditorSequenceGroupSemantic(
                sides.length,
                timingLabel(context, draft.beats),
              ),
              _ => l10n.danceEditorMeanwhileGroupSemantic(
                sides.length,
                timingLabel(context, draft.beats),
              ),
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      isSequence
                          ? Icons.format_list_numbered
                          : Icons.call_split,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(switch (kind) {
                        modifierMove => l10n.danceEditorModifierGroupLabel(
                          sides.length,
                        ),
                        sequenceMove => l10n.danceEditorSequenceGroupLabel(
                          sides.length,
                        ),
                        _ => l10n.danceEditorMeanwhileGroupLabel(sides.length),
                      }, style: theme.textTheme.titleSmall),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // The group's optional name, shown before its figures
                // ("flutterwheel - …"). Offered for every kind and at every
                // level, since a nested group is built here too.
                _ContainerTitleField(
                  fieldKey: '$keyPrefix-container-title',
                  value: draft.containerTitle,
                  // Measured as Save stores it: role words canonicalized in
                  // this dialect, as the dance editor's Save does.
                  measure: (text) =>
                      canonicalizeText(text.trim(), widget.dialect).length,
                  onChanged: (text) {
                    draft.containerTitle = text;
                    widget.onChanged();
                  },
                ),
                const SizedBox(height: 8),
                // Where the whole group ends (ECD taxonomy v2, #2875): only
                // in an English dance, the maintainer's ruling of 13
                // December 2026. Offered at every level, as the title is.
                // A group that already stores one shows it in any dance, so
                // a dance changed from English can still clear the
                // destination its lines show (the implementer's call;
                // clearing it on the change of form was rejected as a
                // silent loss).
                if (widget.taxonomy.form == DanceForm.ecd ||
                    widget.draft.params.containsKey(
                      containerDestinationParam,
                    )) ...[
                  _buildContainerDestination(keyPrefix),
                  const SizedBox(height: 8),
                ],
                if (isSequence && SequenceSpanScope.maybeOf(context) != null)
                  _buildSequenceSpan(context, keyPrefix, beatLimit)
                else if (isSequence) ...[
                  // A sequence's count is its steps' counts added up: each
                  // step edits its own, so there is no field here to edit.
                  Text(
                    l10n.danceEditorSequenceTotalBeats(draft.beats),
                    key: ValueKey('$keyPrefix-sequence-beats'),
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (draft.beats > beatLimit)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xxs),
                      child: Text(
                        l10n.danceEditorSequenceOverPhrase(
                          draft.beats,
                          beatLimit,
                        ),
                        key: ValueKey('$keyPrefix-sequence-over-phrase'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                ] else
                  // The SINGLE shared beats field — this is the container's
                  // own `params['beats']`, not any side's. Sides never show
                  // their own beats field (see [_MeanwhileSideEditor]), so
                  // there is only ever one beats control visible for the whole
                  // group.
                  FigureParamEditor(
                    keyPrefix: '$keyPrefix-$kind',
                    paramKey: 'beats',
                    spec: const ParamSpec(ParamKind.beats, defaultValue: 0),
                    dialect: widget.dialect,
                    mixer: widget.mixer,
                    formationShape: widget.formationShape,
                    value: draft.beats,
                    onChanged: (v) {
                      draft.params['beats'] = v;
                      draft.beatsTouched = true;
                      widget.onChanged();
                    },
                  ),
                _buildPhraseLabel(context),
                const SizedBox(height: 12),
                if (widget.showWordingOverride) _buildWordingOverride(context),
                for (var i = 0; i < sides.length; i++)
                  _withStepTiming(
                    context,
                    isSequence,
                    // Each step starts where the steps before it end, and a
                    // side or part where the group does.
                    FigureStartScope(
                      startBeat: childStarts[i],
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                        child: sides[i].isContainerDraft
                            ? Semantics(
                                container: true,
                                label: childSemantic(i),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            childLabel(i),
                                            style: theme.textTheme.labelLarge,
                                          ),
                                        ),
                                        IconButton(
                                          key: ValueKey(
                                            '$keyPrefix-nested-$i-move-up',
                                          ),
                                          tooltip: l10n.danceEditorMoveUp,
                                          icon: const Icon(
                                            Icons.arrow_upward,
                                            size: 18,
                                          ),
                                          onPressed: i == 0
                                              ? null
                                              : () => _reorderSide(i, i - 1),
                                        ),
                                        IconButton(
                                          key: ValueKey(
                                            '$keyPrefix-nested-$i-move-down',
                                          ),
                                          tooltip: l10n.danceEditorMoveDown,
                                          icon: const Icon(
                                            Icons.arrow_downward,
                                            size: 18,
                                          ),
                                          onPressed: i == sides.length - 1
                                              ? null
                                              : () => _reorderSide(i, i + 1),
                                        ),
                                        IconButton(
                                          key: ValueKey(
                                            '$keyPrefix-nested-$i-remove',
                                          ),
                                          tooltip: removeTooltip(i),
                                          icon: Icon(
                                            Icons.remove_circle_outline,
                                            size: 18,
                                            color: theme.colorScheme.error,
                                          ),
                                          onPressed: () => _removeSide(i),
                                        ),
                                      ],
                                    ),
                                    FigureListEditor(
                                      key: ValueKey(
                                        'nested-container-${sides[i].id}',
                                      ),
                                      drafts: [sides[i]],
                                      taxonomy: widget.taxonomy,
                                      // Labels and totals are hidden below, but a
                                      // nested sequence still fits the phrase
                                      // of this dance it starts in.
                                      phraseStructure: widget.phraseStructure,
                                      dialect: widget.dialect,
                                      mixer: widget.mixer,
                                      formationShape: widget.formationShape,
                                      moveParamDefaults:
                                          widget.moveParamDefaults,
                                      showWordingOverride:
                                          widget.showWordingOverride,
                                      requireStatedParams:
                                          widget.requireStatedParams,
                                      onChanged: _onSideChanged,
                                      onAdd: () {},
                                      onDelete: (_) => _removeSide(i),
                                      onCollapseMeanwhileGroup:
                                          (groupDraft, remainingSide) =>
                                              _collapseNestedContainer(
                                                sides,
                                                i,
                                                groupDraft,
                                                remainingSide,
                                              ),
                                      // A nested container must remain another
                                      // kind than its parent; converting it could
                                      // create invalid same-kind nesting. Ungroup
                                      // is the legal structural escape hatch for
                                      // this menu.
                                      onUngroupContainer:
                                          _canUngroupNestedContainer(sides, i)
                                          ? (nested) => _ungroupNestedContainer(
                                              sides,
                                              i,
                                              nested,
                                            )
                                          : null,
                                      allowNestedContainerSelection: false,
                                      allowCustom: widget.allowCustom,
                                      allowProgression: widget.allowProgression,
                                      allowAdding: false,
                                      allowDuplicating: false,
                                      showPhraseStructure: false,
                                      userFigureOptions:
                                          widget.userFigureOptions,
                                      keyPrefix: '$keyPrefix-nested-$i',
                                    ),
                                  ],
                                ),
                              )
                            : _MeanwhileSideEditor(
                                key: ValueKey('meanwhile-side-${sides[i].id}'),
                                keyPrefix: '$keyPrefix-side-$i',
                                sideNumber: i + 1,
                                totalSides: sides.length,
                                role: isModifier
                                    ? i == 0
                                          ? _ChildRole.core
                                          : _ChildRole.modifier
                                    : isSequence
                                    ? _ChildRole.step
                                    : null,
                                draft: sides[i],
                                taxonomy: widget.taxonomy,
                                dialect: widget.dialect,
                                mixer: widget.mixer,
                                formationShape: widget.formationShape,
                                moveParamDefaults: widget.moveParamDefaults,
                                showWordingOverride: widget.showWordingOverride,
                                requireStatedParams: widget.requireStatedParams,
                                userFigureOptions: widget.userFigureOptions,
                                onChanged: _onSideChanged,
                                allowCustom: widget.allowCustom,
                                includeModifier:
                                    widget.allowModifierSelection &&
                                    kind != modifierMove &&
                                    widget.allowNestedContainerSelection,
                                includeSequence:
                                    widget.allowModifierSelection &&
                                    kind != sequenceMove &&
                                    widget.allowNestedContainerSelection,
                                onMoveUp: i == 0
                                    ? null
                                    : () => _reorderSide(i, i - 1),
                                onMoveDown: i == sides.length - 1
                                    ? null
                                    : () => _reorderSide(i, i + 1),
                                onRemove: () => _removeSide(i),
                              ),
                      ),
                    ),
                  ),
                if (sides.length < cap && !phraseFull)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: ValueKey('$keyPrefix-add-side'),
                      onPressed: _addSide,
                      icon: const Icon(Icons.add),
                      label: Text(switch (kind) {
                        modifierMove => l10n.danceEditorAddModifierChild,
                        sequenceMove => l10n.danceEditorAddSequenceStep,
                        _ => l10n.danceEditorAddMeanwhileSide,
                      }),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxs),
                    child: Text(
                      sides.length < cap
                          ? l10n.danceEditorSequencePhraseFull(beatLimit)
                          : switch (kind) {
                              modifierMove =>
                                l10n.danceEditorModifierChildrenCapReached(cap),
                              sequenceMove =>
                                l10n.danceEditorSequenceStepsCapReached(cap),
                              _ => l10n.danceEditorMeanwhileSidesCapReached(
                                cap,
                              ),
                            },
                      key: ValueKey('$keyPrefix-$kind-cap'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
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

  /// A side of this group changed: the group's shared count follows its
  /// sides until the caller types one (AUTH-11, [FigureDraft.syncContainerBeats]).
  void _onSideChanged() {
    widget.draft.syncContainerBeats();
    widget.onChanged();
  }

  /// The beats of sequence [draft] that count toward its phrase: all of
  /// them, or, with a span of its own, only its steps' (an untimed step counts
  /// none), so a spanned sequence may take another untimed step however much
  /// of the phrase its span fills.
  static int _beatsTowardPhrase(FigureDraft draft) => draft.sequenceSpanStated
      ? draft.containerChildren!.fold(0, (sum, step) => sum + step.beats)
      : draft.beats;

  /// Appends a fresh blank child, capped at the kind's [maxContainerChildren]
  /// and, for a sequence, refused once its steps fill the phrase it starts in
  /// ([_beatsTowardPhrase]) — the add button is already hidden then, by the
  /// same count, so this is a defensive no-op guard.
  void _addSide() {
    final draft = widget.draft;
    final sides = draft.containerChildren!;
    if (sides.length >= maxContainerChildren(draft.containerKind!)) return;
    if (draft.isSequenceGroup &&
        _beatsTowardPhrase(draft) >=
            widget.phraseStructure.phraseBeatsAt(widget.startBeat)) {
      return;
    }
    sides.add(FigureDraft());
    widget.onChanged();
  }

  /// Removes side [index]. When exactly 2 sides remain, removing one would
  /// leave a single-side "group" — instead, the group **collapses** to a
  /// plain figure (acceptance criterion: removing down to one side degrades
  /// gracefully). Prefers [FigureListEditor.onCollapseMeanwhileGroup] when the
  /// host wired it (the dance editor does, so its undo/autosave pipeline runs
  /// via the controller's own `collapseMeanwhileGroup`); when it's `null` —
  /// [FigureListEditor] is reused by other screens (e.g. defaults/shorthand
  /// editors) that don't opt into that callback — falls back to converting
  /// `widget.draft` in place into the remaining side and calling
  /// `widget.onChanged()` directly, the same way every other in-row edit here
  /// (e.g. [_addSide], [_reorderSide]) updates state without a dedicated
  /// controller callback. Without this fallback the remove control would
  /// silently no-op on those hosts (#679 review).
  void _removeSide(int index) {
    final draft = widget.draft;
    final sides = draft.containerChildren!;
    if (index < 0 || index >= sides.length) return;
    if (sides.length <= 2) {
      final remaining = sides[index == 0 ? 1 : 0];
      // A step that leaves a span takes its default count (ADR-006 §5.5).
      remaining.timeIfUntimed();
      final onCollapse = widget.onCollapseMeanwhileGroup;
      if (onCollapse != null) {
        onCollapse(draft, remaining);
        return;
      }
      // Where the group ended goes with the side left (#2875), before the
      // group's params give way to the side's.
      draft.moveDestinationOntoChild([remaining], widget.taxonomy);
      draft
        ..move = remaining.move
        ..note = remaining.note
        ..progression = remaining.progression
        ..beatsTouched = remaining.beatsTouched
        ..assumedSubject = remaining.assumedSubject
        ..customOrigin = remaining.customOrigin
        ..walkthroughOverride = remaining.walkthroughOverride
        ..wordingOverride = remaining.wordingOverride
        ..setContainer(null, null);
      draft.params
        ..clear()
        ..addAll(remaining.params);
      widget.onChanged();
      return;
    }
    sides.removeAt(index);
    _onSideChanged();
  }

  /// Reorders a side within the group (up/down buttons only — sides don't get
  /// their own drag handle to avoid nesting a second reorderable region inside
  /// the outer [ReorderableListView]).
  void _reorderSide(int oldIndex, int newIndex) {
    final sides = widget.draft.containerChildren!;
    final side = sides.removeAt(oldIndex);
    sides.insert(newIndex, side);
    _onSideChanged();
  }

  /// Whether the nested container at [index] can be replaced by its own
  /// children: they must fit this container's child cap and, when this is a
  /// sequence, a phrase — a nested meanwhile's children count their own
  /// beats once they become steps.
  bool _canUngroupNestedContainer(List<FigureDraft> sides, int index) {
    if (index < 0 || index >= sides.length) return false;
    final nested = sides[index];
    if (!nested.isContainerDraft) return false;
    final children = nested.containerChildren;
    if (children == null ||
        children.length < 2 ||
        sides.length - 1 + children.length >
            maxContainerChildren(widget.draft.containerKind!)) {
      return false;
    }
    if (!widget.draft.isSequenceGroup) return true;
    final beats =
        widget.draft.beats -
        nested.beats +
        children.fold(0, (sum, child) => sum + child.beats);
    return beats <= widget.phraseStructure.phraseBeatsAt(widget.startBeat);
  }

  void _ungroupNestedContainer(
    List<FigureDraft> sides,
    int index,
    FigureDraft nested,
  ) {
    if (index < 0 ||
        index >= sides.length ||
        !identical(sides[index], nested) ||
        !_canUngroupNestedContainer(sides, index)) {
      return;
    }
    final children = List<FigureDraft>.of(nested.containerChildren!);
    // Where the group ended goes with the step that ends it (#2875).
    nested.moveDestinationOntoChild(children, widget.taxonomy);
    sides
      ..removeAt(index)
      ..insertAll(index, children);
    _onSideChanged();
  }

  void _collapseNestedContainer(
    List<FigureDraft> sides,
    int index,
    FigureDraft groupDraft,
    FigureDraft remainingSide,
  ) {
    if (index < 0 ||
        index >= sides.length ||
        !identical(sides[index], groupDraft)) {
      return;
    }
    if (!remainingSide.canNestInContainer(widget.draft.containerKind!)) {
      return;
    }
    // Where the group ended goes with the side left (#2875).
    groupDraft.moveDestinationOntoChild([remainingSide], widget.taxonomy);
    sides[index] = remainingSide;
    _onSideChanged();
  }

  /// Read-only editor panel for a figure whose move is unknown to the active
  /// taxonomy (issue #358). Shows best-effort text (the renderer's raw-id
  /// fallback) and a clear "unrecognized move" indicator explaining why it
  /// can't be edited here. The stored move + params are never mutated by this
  /// path; note and progression stay editable (they are not move params, so
  /// editing them can't corrupt the unknown schema).
  Widget _buildUnknownMoveEditor(BuildContext context, String move) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final figure = widget.draft.toFigure();
    final bestEffortText = figure == null
        ? move
        : FigureRenderer(widget.taxonomy).render(figure, widget.dialect);

    return Focus(
      canRequestFocus: false,
      onKeyEvent: _handleEditorKey,
      child: Padding(
        padding: const EdgeInsets.only(
          top: AppSpacing.xxs,
          bottom: AppSpacing.xxs,
        ),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: theme.colorScheme.outlineVariant),
            borderRadius: AppShapes.borderRadiusSmall,
            color: theme.colorScheme.surfaceContainerLow,
          ),
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                key: _key('unknown-move'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.help_outline,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(bestEffortText, style: theme.textTheme.bodyLarge),
                        const SizedBox(height: 4),
                        Text(
                          l10n.danceEditorUnrecognizedMoveReadOnly(move),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildProgressionToggle(context),
              _buildPhraseLabel(context),
              const SizedBox(height: 8),
              _buildNote(context),
              _buildWalkthroughSnippet(context),
              if (widget.showWordingOverride) _buildWordingOverride(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildParams(BuildContext context, MoveDef def) {
    final l10n = AppLocalizations.of(context);
    final draft = widget.draft;
    // A fraction's `amount` (#2120) is read only while the fraction is
    // `other`, so it is offered only then; core's `applyParamChange` seeds it
    // when `other` is picked and drops it when a named fraction is. An ECD
    // destination's selector and words (v2, #2860) follow the same pattern,
    // shown only for `placeOf` and `custom`, as do an ECD end facing's dancer
    // and words (v2, #2861), only for `facingDancer` and `custom`, and a
    // forward and back's words (#2808), only while its formation is `custom`.
    // A mirror figure's `center` (v41, #2829) only while it is mirrored.
    // A balance (contra v41, ECD v2; #2809) shows `formation` only for
    // everyone and `hand` otherwise, or in a star, and the formation's own
    // words only for `custom`; an ECD figure eight's `crosses` and `casts`
    // (#2863) only while it is double. Core's `applyParamChange` clears a
    // field the change hides.
    var entries = def.params.entries
        .where((e) => !hidesDependentParam(e.key, draft.params))
        .where((e) => !hidesMirrorCenter(def.id, e.key, draft.params))
        .where((e) => !hidesFigureEightStart(def.id, e.key, draft.params))
        .where(
          (e) => !hidesBalanceField(
            widget.taxonomy,
            draft.move!,
            e.key,
            draft.params,
          ),
        )
        .toList();
    // issue #576: a partial hey is run until its `meetTarget` meet, so that
    // field is inline, right after `length`. A half or full hey takes one too
    // (taxonomy v42: whom the dancers end facing), but few state it, so there
    // it follows `shoulder`, behind "More options", and the first three fields
    // inline stay the ones they were.
    if (def.id == 'hey') {
      final length =
          draft.params['length'] ?? def.params['length']?.defaultValue;
      if (length != 'lessThanHalf' && length != 'betweenHalfAndFull') {
        final target = entries.firstWhere((e) => e.key == 'meetTarget');
        entries.remove(target);
        entries.insert(
          entries.indexWhere((e) => e.key == 'shoulder') + 1,
          target,
        );
      }
    }
    // v30 (#989): a promenade's `where` gates two other params' relevance:
    // - `direction` (rotation sense) is meaningless once `where` leaves the
    //   across/along plane (`in`/`out`/`up`/`down`) — hidden here, and reset
    //   to the sentinel by core's `applyParamChange` the moment `where`
    //   changes to one of those, so the field can never go stale-but-hidden.
    // - `destination` renders nowhere once `where == 'across'` (the renderer's
    //   `where != 'across'` gate, matching Ask 2) — hidden here too, so the
    //   editor never offers a field the renderer will silently ignore (the
    // defect issue #989/F5 named). Unlike `direction`, its value is left alone
    //   rather than cleared: `across` is the taxonomy default, so a figure
    //   loaded with a stored destination and no stated `where` must not lose
    //   that data on the mere act of opening the editor — only stop
    //   rendering it, exactly as Q3 specified.
    if (def.id == 'promenade') {
      final dir = draft.params['where'] ?? def.params['where']?.defaultValue;
      const rotationless = {'in', 'out', 'up', 'down'};
      final hideTurn = rotationless.contains(dir);
      final hideDestination = dir == 'across';
      if (hideTurn || hideDestination) {
        entries = entries
            .where(
              (e) =>
                  !((hideTurn && e.key == 'direction') ||
                      (hideDestination && e.key == 'destination')),
            )
            .toList(growable: false);
      }
    }
    // Progressive disclosure: >3 params → first 3 inline (2 for a
    // petronella, below), rest behind a
    // collapsed "More options" disclosure. ≤3 params → all inline, no toggle.
    // A fraction's amount (#2120) stays in the same section as its fraction,
    // so picking "other amount…" from an inline fraction (a poussette's)
    // shows the stepper it reveals rather than hiding it behind the toggle.
    // A petronella (contra v41) shows its balance and beats inline, and keeps
    // two-person, who, places and direction behind the disclosure.
    var inlineCount = def.id == 'petronella' ? 2 : 3;
    final fractionAt = entries.indexWhere((e) => e.key == 'fraction');
    if (fractionAt >= 0 &&
        fractionAt < inlineCount &&
        fractionAt + 1 < entries.length &&
        entries[fractionAt + 1].key == fractionAmountParam &&
        fractionAt + 1 >= inlineCount) {
      inlineCount = fractionAt + 2;
    }
    final hasMore = entries.length > inlineCount;
    final inline = hasMore ? entries.take(inlineCount).toList() : entries;
    final extra = hasMore
        ? entries.sublist(inlineCount)
        : const <MapEntry<String, ParamSpec>>[];

    // What the figure's line reads, for the labels that name another field's
    // value: a param the figure leaves out is the one its line shows.
    final labelParams = widget.taxonomy.effectiveParams(
      Figure(move: draft.move!, params: draft.params),
    );

    Widget paramWrap(List<MapEntry<String, ParamSpec>> items) => Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final entry in items)
          FigureParamEditor(
            keyPrefix: 'figure-${widget.index}',
            paramKey: entry.key,
            spec: entry.value,
            dialect: widget.dialect,
            mixer: widget.mixer,
            formationShape: widget.formationShape,
            moveId: draft.move,
            params: labelParams,
            fractionAmountFollows: true,
            // An omitted param shows what the figure's own id means by it: a
            // `pass_by`'s `who` is neighbors, its target's unstated (v40).
            value:
                draft.params[entry.key] ??
                widget.taxonomy.defaultParamValue(draft.move!, entry.key),
            onChanged: (v) {
              if (entry.key == 'beats') {
                draft.params['beats'] = v;
                // The user edited beats directly: lock the value so nothing
                // auto-fills over it.
                draft.beatsTouched = true;
              } else {
                // A non-beats edit may move the canonical duration; snap beats
                // to the new default only if it actually changed and the user
                // doesn't own beats (issue #262).
                _applyNonBeatsParamChange(entry.key, v);
              }
              widget.onChanged();
            },
          ),
      ],
    );

    // A figure states what it must before the dance saves (taxonomy v40,
    // v41: [unstatedParamsBlockingSave]); say so on the figure itself.
    final missingNotice =
        !widget.requireStatedParams || !draftNeedsValues(draft, widget.taxonomy)
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: Text(
              l10n.danceEditorFigureNeedsValues,
              key: _key('needs-values'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          );

    if (!hasMore) {
      if (missingNotice == null) return paramWrap(inline);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [paramWrap(inline), missingNotice],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        paramWrap(inline),
        ?missingNotice,
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: _key('more-options'),
            onPressed: () =>
                setState(() => _showMoreOptions = !_showMoreOptions),
            icon: Icon(
              _showMoreOptions ? Icons.expand_less : Icons.expand_more,
              size: 18,
            ),
            label: Text(
              _showMoreOptions
                  ? l10n.danceEditorFewerOptions
                  : l10n.danceEditorMoreOptions(extra.length),
            ),
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
          ),
        ),
        if (_showMoreOptions)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: paramWrap(extra),
          ),
      ],
    );
  }

  Widget _buildProgressionToggle(BuildContext context) {
    if (!widget.allowProgression) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final draft = widget.draft;
    return Row(
      key: _key('progression-row'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label: l10n.commonProgression,
          child: Switch(
            key: _key('progression'),
            value: draft.progression,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            onChanged: (v) {
              draft.progression = v;
              widget.onChanged();
            },
          ),
        ),
        const SizedBox(width: 8),
        Text(l10n.commonProgression, style: theme.textTheme.bodyMedium),
      ],
    );
  }

  /// The field for this row's own phrase label, shown in place of the one the
  /// app works out (ADR-014 §6), or nothing where the row's list has none.
  Widget _buildPhraseLabel(BuildContext context) {
    if (!widget.showPhraseLabelField) return const SizedBox.shrink();
    final draft = widget.draft;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: _PhraseLabelField(
        key: _key('phrase-label-${draft.id}'),
        fieldKey: 'figure-${widget.index}-phrase-label',
        value: draft.phraseLabel ?? '',
        onChanged: (text) {
          draft.phraseLabel = normalizePhraseLabel(text);
          widget.onChanged();
        },
      ),
    );
  }

  Widget _buildNote(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final draft = widget.draft;
    final showField = _showNote || draft.note.trim().isNotEmpty;
    if (!showField) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: _key('add-note'),
          onPressed: () => setState(() {
            _showNote = true;
            _justRevealedNote = true;
          }),
          icon: const Icon(Icons.note_add_outlined, size: 18),
          label: Text(l10n.danceEditorAddNote),
          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
        ),
      );
    }
    final autofocus = _justRevealedNote;
    if (_justRevealedNote) {
      // Reset after this build so re-renders don't keep stealing focus.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _justRevealedNote = false;
      });
    }
    return _NoteField(
      key: _key('note-${draft.id}'),
      fieldKey: 'figure-${widget.index}-note',
      dialect: widget.dialect,
      taxonomy: widget.taxonomy,
      value: draft.note,
      autofocus: autofocus,
      onChanged: (text) {
        draft.note = text;
        widget.onChanged();
      },
    );
  }

  /// The on-demand per-figure **walkthrough snippet** field (#411). Shown only
  /// when the parent wired [widget.snippetLibraryDefaultFor] (a snippet-library
  /// scope is present) and a move is chosen. Seeded with the resolved snippet
  /// (override → library default); edits update the per-dance override live and
  /// the learn/divergence flow runs on blur via [widget.onSnippetCommitted].
  Widget _buildWalkthroughSnippet(BuildContext context) {
    if (widget.snippetLibraryDefaultFor == null || widget.draft.move == null) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final draft = widget.draft;
    final resolved = _resolvedSnippet();
    final figure = draft.isCompoundPlaceholder ? null : draft.toFigure();
    final canShare =
        widget.onSnippetCommitted != null &&
        figure != null &&
        figureSnippetSignature(figure, widget.taxonomy) != null;
    final libraryDefault = widget.snippetLibraryDefaultFor?.call(draft);
    final String helper;
    if (!canShare) {
      helper = l10n.danceEditorWalkthroughStepLocalHelper;
    } else {
      final managerPath =
          '${l10n.settingsTitle} ▸ ${l10n.settingsDialectTitle} ▸ '
          '${l10n.settingsDialectDanceDetailsHeader} ▸ '
          '${l10n.settingsWalkthroughSnippetsTitle}';
      helper = libraryDefault == null
          ? l10n.danceEditorWalkthroughStepHelper(managerPath)
          : draft.walkthroughOverride != null &&
                draft.walkthroughOverride!.trim().isNotEmpty &&
                draft.walkthroughOverride!.trim() != libraryDefault.trim()
          ? l10n.danceEditorWalkthroughStepOverrideHelper(managerPath)
          : l10n.danceEditorWalkthroughStepDefaultHelper(managerPath);
    }
    final showField = _showSnippet || resolved.trim().isNotEmpty;
    if (!showField) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: _key('add-walkthrough'),
          onPressed: () => setState(() {
            _showSnippet = true;
            _justRevealedSnippet = true;
          }),
          icon: const Icon(Icons.menu_book_outlined, size: 18),
          label: Text(l10n.danceEditorAddWalkthroughStep),
          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
        ),
      );
    }
    final autofocus = _justRevealedSnippet;
    if (_justRevealedSnippet) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _justRevealedSnippet = false;
      });
    }
    return _SnippetField(
      key: _key('walkthrough-${draft.id}'),
      fieldKey: 'figure-${widget.index}-walkthrough',
      dialect: widget.dialect,
      taxonomy: widget.taxonomy,
      value: resolved,
      helperText: helper,
      autofocus: autofocus,
      onChanged: (text) {
        draft.walkthroughOverride = text;
        widget.onChanged();
      },
      onCommit: () => widget.onSnippetCommitted?.call(draft),
    );
  }

  /// Per-dance display wording. Unlike the walkthrough snippet, this value
  /// never participates in the global snippet library and replaces the entire
  /// rendered line, so the preview uses the same renderer as the card summary.
  Widget _buildWordingOverride(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final draft = widget.draft;
    if ((draft.move == null && !draft.isContainerDraft) ||
        draft.move == customMove) {
      return const SizedBox.shrink();
    }
    final value = draft.wordingOverride ?? '';
    final showField = _showWordingOverride || value.trim().isNotEmpty;
    if (!showField) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: _key('add-wording-override'),
          onPressed: () => setState(() => _showWordingOverride = true),
          icon: const Icon(Icons.edit_note, size: 18),
          label: Text(l10n.danceEditorAddWordingOverride),
          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
        ),
      );
    }
    final figure = draft.toFigure();
    // The line as the row shows it: a borrowed figure in its home form's
    // dialect (ADR-010 §4.7).
    final preview = figure == null
        ? ''
        : FigureRenderer(widget.taxonomy).render(
            figure,
            BorrowedFiguresScope.wordingDialectOf(context, widget.dialect),
          );
    return _WordingOverrideField(
      key: _key('wording-override-${draft.id}'),
      fieldKey: 'figure-${widget.index}-wording-override',
      value: value,
      preview: preview,
      onChanged: (text) {
        draft.wordingOverride = text;
        widget.onChanged();
      },
      onCommit: () {
        final trimmed = draft.wordingOverride?.trim();
        final normalized = trimmed == null || trimmed.isEmpty ? null : trimmed;
        if (draft.wordingOverride == normalized) return;
        draft.wordingOverride = normalized;
        widget.onChanged();
      },
      onClear: () {
        draft.wordingOverride = null;
        setState(() => _showWordingOverride = false);
        widget.onChanged();
      },
    );
  }
}

/// The id a figure of the move [picked] is stored under as it is entered:
/// [picked] itself, unless its entry params, with the user's saved
/// [defaults] for it, route it to the other half of an inverse pair
/// ([Taxonomy.resolvedMoveId]). Forward and back does unless a default names
/// another formation, since its default formation is long lines, so picking
/// it starts a long lines (taxonomy v39).
String _storedMoveIdForPick(
  Taxonomy taxonomy,
  String picked,
  Map<String, Object?>? defaults,
) => taxonomy.resolvedMoveId(
  Figure(
    move: picked,
    params: {
      ...taxonomy.entryParams(picked),
      for (final MapEntry(:key, :value) in (defaults ?? const {}).entries)
        if (!skipsMoveDefault(picked, key, value)) key: value,
    },
  ),
);

void _rerouteInversePair(FigureDraft draft, Taxonomy taxonomy) {
  final move = draft.move;
  if (move == null) return;
  final resolved = taxonomy.resolvedMoveId(
    Figure(move: move, params: draft.params),
  );
  if (resolved == move) return;
  // A pass by turned into a pass through keeps the neighbors its omitted
  // `who` meant (taxonomy v40), as [applyParamChange] does.
  keepOmittedMeaning(taxonomy, move, resolved, draft.params);
  draft.move = resolved;
}

// ---------------------------------------------------------------------------
// Inline emphasis affordance (issue #369)
// ---------------------------------------------------------------------------

/// Wraps the current selection of [controller] in [delimiter] (e.g. `*` for
/// bold, `_` for underline) so callers can mark up their own note / custom
/// text. With no selection it inserts an empty `delimiter+delimiter` pair and
/// places the caret between them. The markup lives verbatim in the string;
/// Perform and the dance page's figure table draw it (`emphasis_text.dart`).
@visibleForTesting
void wrapSelectionWith(TextEditingController controller, String delimiter) {
  final value = controller.value;
  final text = value.text;
  var selection = value.selection;
  // Normalise an invalid/absent selection to the end of the text.
  if (!selection.isValid) {
    selection = TextSelection.collapsed(offset: text.length);
  }
  // `isValid` only guarantees non-negative offsets; clamp to the current text
  // length (and order them) so a stale/out-of-range selection can never throw a
  // RangeError on substring / replaceRange.
  final a = selection.start.clamp(0, text.length);
  final b = selection.end.clamp(0, text.length);
  final start = a <= b ? a : b;
  final end = a <= b ? b : a;
  final selected = text.substring(start, end);
  final replacement = '$delimiter$selected$delimiter';
  final newText = text.replaceRange(start, end, replacement);
  final caret = selected.isEmpty
      ? start +
            delimiter
                .length // between the empty pair
      : end + delimiter.length * 2; // after the closing delimiter
  controller.value = TextEditingValue(
    text: newText,
    selection: TextSelection.collapsed(offset: caret),
  );
}

// ---------------------------------------------------------------------------
// _MeanwhileSideEditor (#590/#593)
// ---------------------------------------------------------------------------

/// A child's place in its container, for its label and semantics: a
/// modifier's core or one of its modifiers, or a sequence's step. Null for a
/// meanwhile side.
enum _ChildRole { core, modifier, step }

/// Editor for ONE ordinary child of a structural container: a move-picker +
/// param editors + note, reusing the same widgets [_FigureDraftCard] uses for
/// a top-level figure, but with its own key namespace (so a container's
/// children never collide with the outer row's keys). It has NO "group"
/// affordances of its own — nested containers are rendered by a nested
/// [FigureListEditor]. A meanwhile side's or modifier child's `beats` is
/// display-only, because the parent container's shared beats field is
/// authoritative, so it is not shown; a sequence step's is its share of the
/// sequence's total, so it is ([_ChildRole.step]).
class _MeanwhileSideEditor extends StatefulWidget {
  const _MeanwhileSideEditor({
    super.key,
    required this.keyPrefix,
    required this.sideNumber,
    required this.totalSides,
    this.role,
    required this.draft,
    required this.taxonomy,
    required this.dialect,
    this.mixer = false,
    this.formationShape,
    this.moveParamDefaults,
    this.showWordingOverride = false,
    this.requireStatedParams = false,
    this.includeModifier = false,
    this.includeSequence = false,
    this.userFigureOptions,
    this.allowCustom = true,
    required this.onChanged,
    this.onMoveUp,
    this.onMoveDown,
    required this.onRemove,
  });

  /// See [FigureListEditor.allowCustom].
  final bool allowCustom;

  /// Stem for this side's widget keys (e.g. `figure-2-side-0`).
  final String keyPrefix;

  /// 1-based position among the group's sides (for labels/semantics).
  final int sideNumber;
  final int totalSides;
  final _ChildRole? role;
  final FigureDraft draft;
  final Taxonomy taxonomy;
  final Dialect dialect;

  /// See [FigureListEditor.mixer].
  final bool mixer;

  /// The dance's formation (#2907): the four-face-four relationships
  /// ([ParamVocab.fourFaceFourRelationships]) are offered only in a
  /// four-face-four or three-face-three, as [mixer] gates the partner series.
  final FormationShape? formationShape;

  final Map<String, Map<String, Object?>>? moveParamDefaults;
  final bool showWordingOverride;
  final bool requireStatedParams;
  final bool includeModifier;
  final bool includeSequence;

  /// See [FigureListEditor.userFigureOptions].
  final List<UserGlossaryEntry>? userFigureOptions;

  final VoidCallback onChanged;

  /// Null when this side is already first/last within the group.
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback onRemove;

  @override
  State<_MeanwhileSideEditor> createState() => _MeanwhileSideEditorState();
}

class _MeanwhileSideEditorState extends State<_MeanwhileSideEditor> {
  bool _showNote = false;
  bool _showWordingOverride = false;

  @override
  void initState() {
    super.initState();
    _showNote = widget.draft.note.trim().isNotEmpty;
    _showWordingOverride =
        widget.draft.wordingOverride?.trim().isNotEmpty ?? false;
  }

  void _selectMove(String picked) {
    final moveId = _storedMoveIdForPick(
      widget.taxonomy,
      picked,
      widget.moveParamDefaults?[picked],
    );
    final draft = widget.draft;
    if (draft.move == moveId) return;
    draft.move = moveId;
    draft.enteredNew = true;
    draft.params
      ..clear()
      ..addAll(
        _entryParamsFor(widget.taxonomy, moveId, widget.requireStatedParams),
      );
    draft.assumedSubject = false;
    draft.customOrigin = CustomOrigin.userEntered;
    draft.wordingOverride = null;
    draft.beatsTouched = false;
    // #976: apply a saved per-move default FIRST — it may itself override
    // `who` (defaults are sparse per-param diffs, `display_defaults.dart`),
    // and seeding hand from the PRE-override `who` would then store a hand
    // for a role the default just replaced. Seed the role-implied hand
    // afterward, from the now-final `who` — unless the saved default itself
    // named an explicit `hand`, which must win.
    if (moveId != picked) _applyMoveParamDefaults(picked);
    _applyMoveParamDefaults(moveId);
    final chainOverrides = widget.moveParamDefaults?[moveId];
    if (chainOverrides == null || !chainOverrides.containsKey('hand')) {
      seedChainHand(moveId, draft.params);
    }
    widget.onChanged();
  }

  void _selectContainer(String kind) {
    _initializeContainer(widget.draft, kind);
    widget.onChanged();
  }

  void _selectUserFigure(String entryId) {
    if (selectUserFigure(widget.draft, entryId, widget.userFigureOptions)) {
      widget.onChanged();
    }
  }

  void _createCustom(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final draft = widget.draft;
    draft.move = customMove;
    draft.params
      ..clear()
      ..addAll(widget.taxonomy.effectiveParams(Figure(move: customMove)));
    draft.beatsTouched = false;
    draft.assumedSubject = false;
    draft.customOrigin = CustomOrigin.userEntered;
    draft.wordingOverride = null;
    _applyMoveParamDefaults(customMove);
    draft.params['text'] = trimmed;
    widget.onChanged();
  }

  void _applyMoveParamDefaults(String moveId) {
    final overrides = widget.moveParamDefaults?[moveId];
    if (overrides == null || overrides.isEmpty) return;
    final schema = widget.taxonomy.resolve(moveId)?.params;
    if (schema == null) return;
    final draft = widget.draft;
    for (final entry in overrides.entries) {
      if (schema.containsKey(entry.key) &&
          !skipsMoveDefault(moveId, entry.key, entry.value)) {
        draft.params[entry.key] = entry.value;
        if (entry.key == 'beats') draft.beatsTouched = true;
      }
    }
    // As above: no saved default stores a value kept only while stated.
    widget.taxonomy.dropUnstatedParams(moveId, draft.params);
  }

  void _clearMove() {
    final draft = widget.draft;
    if (draft.move == null) return;
    draft.move = null;
    draft.params.clear();
    draft.beatsTouched = false;
    draft.wordingOverride = null;
    widget.onChanged();
  }

  Widget _buildSideWordingOverride(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final draft = widget.draft;
    if (draft.move == null || draft.move == customMove) {
      return const SizedBox.shrink();
    }
    final value = draft.wordingOverride ?? '';
    if (!_showWordingOverride && value.trim().isEmpty) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: ValueKey('${widget.keyPrefix}-add-wording-override'),
          onPressed: () => setState(() => _showWordingOverride = true),
          icon: const Icon(Icons.edit_note, size: 18),
          label: Text(l10n.danceEditorAddWordingOverride),
          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
        ),
      );
    }
    final figure = draft.toFigure();
    // The line as the row shows it: a borrowed figure in its home form's
    // dialect (ADR-010 §4.7).
    final preview = figure == null
        ? ''
        : FigureRenderer(widget.taxonomy).render(
            figure,
            BorrowedFiguresScope.wordingDialectOf(context, widget.dialect),
          );
    return _WordingOverrideField(
      key: ValueKey('${widget.keyPrefix}-wording-override-${draft.id}'),
      fieldKey: '${widget.keyPrefix}-wording-override',
      value: value,
      preview: preview,
      onChanged: (text) {
        draft.wordingOverride = text;
        widget.onChanged();
      },
      onCommit: () {
        final trimmed = draft.wordingOverride?.trim();
        final normalized = trimmed == null || trimmed.isEmpty ? null : trimmed;
        if (draft.wordingOverride == normalized) return;
        draft.wordingOverride = normalized;
        widget.onChanged();
      },
      onClear: () {
        draft.wordingOverride = null;
        setState(() => _showWordingOverride = false);
        widget.onChanged();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final draft = widget.draft;
    final move = draft.move;
    final def = move == null ? null : widget.taxonomy.resolve(move);
    final userFigureId = userFigureIdOf(draft);
    final userFigure = userFigureId == null
        ? null
        : UserFiguresScope.catalogOf(context)[userFigureId];
    final moveText = move == null
        ? ''
        : userFigureId != null
        ? _userEntryRenderer.renderFreeText(
            userFigure?.name ?? (draft.params['text'] as String?) ?? '',
            widget.dialect,
          )
        : FigureRenderer(
            widget.taxonomy,
          ).displayMoveName(move, widget.dialect, params: draft.params);

    return Semantics(
      container: true,
      label: switch (widget.role) {
        _ChildRole.core => l10n.danceEditorModifierCoreSemantic,
        _ChildRole.modifier => l10n.danceEditorModifierChildSemantic(
          widget.sideNumber,
          widget.totalSides,
        ),
        _ChildRole.step => l10n.danceEditorSequenceStepSemantic(
          widget.sideNumber,
          widget.totalSides,
        ),
        null => l10n.danceEditorMeanwhileSideSemantic(
          widget.sideNumber,
          widget.totalSides,
        ),
      },
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.xs),
        decoration: BoxDecoration(
          border: Border.all(color: theme.colorScheme.outlineVariant),
          borderRadius: AppShapes.borderRadiusSmall,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(switch (widget.role) {
                    _ChildRole.core => l10n.danceEditorModifierCoreLabel,
                    _ChildRole.modifier => l10n.danceEditorModifierChildLabel,
                    _ChildRole.step => l10n.danceEditorSequenceStepLabel(
                      widget.sideNumber,
                    ),
                    null => l10n.danceEditorMeanwhileSideLabel(
                      widget.sideNumber,
                    ),
                  }, style: theme.textTheme.labelLarge),
                ),
                IconButton(
                  key: ValueKey('${widget.keyPrefix}-move-up'),
                  tooltip: l10n.danceEditorMoveUp,
                  icon: const Icon(Icons.arrow_upward, size: 18),
                  onPressed: widget.onMoveUp,
                ),
                IconButton(
                  key: ValueKey('${widget.keyPrefix}-move-down'),
                  tooltip: l10n.danceEditorMoveDown,
                  icon: const Icon(Icons.arrow_downward, size: 18),
                  onPressed: widget.onMoveDown,
                ),
                IconButton(
                  key: ValueKey('${widget.keyPrefix}-remove'),
                  tooltip: switch (widget.role) {
                    _ChildRole.core => l10n.danceEditorRemoveModifierCore,
                    _ChildRole.modifier => l10n.danceEditorRemoveModifierChild,
                    _ChildRole.step => l10n.danceEditorRemoveSequenceStep,
                    null => l10n.danceEditorRemoveMeanwhileSide,
                  },
                  icon: Icon(
                    Icons.remove_circle_outline,
                    size: 18,
                    color: theme.colorScheme.error,
                  ),
                  onPressed: widget.onRemove,
                ),
              ],
            ),
            MoveAutocomplete(
              key: ValueKey('${widget.keyPrefix}-move'),
              fieldKey: '${widget.keyPrefix}-move',
              taxonomy: BorrowedFiguresScope.entryTaxonomyOf(
                context,
                widget.taxonomy,
              ),
              // As for a row: a side or step may borrow (ADR-010 §4.3).
              borrowingFor: BorrowedFiguresScope.maybeOf(context)?.danceForm,
              dialect: widget.dialect,
              initialText: moveText,
              autofocus: false,
              includeModifier: widget.includeModifier,
              includeSequence: widget.includeSequence,
              includeCustomMove: widget.allowCustom,
              sequenceOptionLabel: l10n.danceEditorSequenceOptionLabel,
              compoundOptions: _userEntryPickerOptions(
                widget.userFigureOptions,
                MoveOptionKind.userFigure,
                widget.dialect,
              ),
              compoundMarkerLabel: l10n.glossaryCustomMarker,
              onSelected: (option) => switch (option.kind) {
                MoveOptionKind.modifier => _selectContainer(modifierMove),
                MoveOptionKind.sequence => _selectContainer(sequenceMove),
                MoveOptionKind.userFigure => _selectUserFigure(option.id),
                _ => _selectMove(option.id),
              },
              onCustomSubmitted: widget.allowCustom ? _createCustom : null,
              onCleared: _clearMove,
              commitOnBlur: true,
            ),
            if (def != null) ...[
              const SizedBox(height: 8),
              if (userFigureId != null)
                // A meanwhile or modifier owns the beats, as for any side; a
                // sequence's step keeps its own.
                UserFigureUseEditor(
                  key: ValueKey('${widget.keyPrefix}-user-figure-${draft.id}'),
                  keyPrefix: '${widget.keyPrefix}-userFigure',
                  params: draft.params,
                  dialect: widget.dialect,
                  mixer: widget.mixer,
                  formationShape: widget.formationShape,
                  showBeats: widget.role == _ChildRole.step,
                  onChanged: (next) {
                    draft.params
                      ..clear()
                      ..addAll(next);
                    widget.onChanged();
                  },
                )
              else if (draft.move == customMove)
                _LingoCustomTextField(
                  key: ValueKey('${widget.keyPrefix}-text-${draft.id}'),
                  fieldKey: '${widget.keyPrefix}-text',
                  dialect: widget.dialect,
                  taxonomy: widget.taxonomy,
                  value: (draft.params['text'] as String?) ?? '',
                  onChanged: (v) {
                    draft.params['text'] = v;
                    // Authored, as for a row's own text: see above.
                    draft.customOrigin = CustomOrigin.userEntered;
                    widget.onChanged();
                  },
                )
              else if (def.params.isNotEmpty)
                _buildSideParams(context, def),
              // A free-text step of a sequence owns its count, as a
              // top-level custom row does (#795): its beats add into the
              // sequence's total, so they are shown. A meanwhile side or
              // modifier child stays hidden — the group's count rules.
              if (draft.move == customMove &&
                  userFigureId == null &&
                  widget.role == _ChildRole.step)
                if (def.params['beats'] case final beatsSpec?) ...[
                  const SizedBox(height: 8),
                  FigureParamEditor(
                    keyPrefix: widget.keyPrefix,
                    paramKey: 'beats',
                    spec: beatsSpec,
                    dialect: widget.dialect,
                    mixer: widget.mixer,
                    formationShape: widget.formationShape,
                    value: _shownStepBeats(context, beatsSpec),
                    onChanged: (v) {
                      _setStepBeats(v);
                      widget.onChanged();
                    },
                  ),
                ],
              const SizedBox(height: 8),
              _buildSideNote(context),
              if (widget.showWordingOverride)
                _buildSideWordingOverride(context),
            ],
          ],
        ),
      ),
    );
  }

  /// The count a sequence step's field shows: none for a step with no timing
  /// of its own, where its sequence states a span ([SequenceSpanScope]), else
  /// its own or [spec]'s default.
  Object? _shownStepBeats(BuildContext context, ParamSpec spec) {
    final draft = widget.draft;
    if (draft.untimed && SequenceSpanScope.allowsUntimedOf(context)) {
      return null;
    }
    return draft.params['beats'] ?? spec.defaultValue;
  }

  /// Sets a sequence step's count to [value], a number of beats, or with
  /// null leaves it with no timing of its own. Either is the caller's own,
  /// so nothing fills it in afterwards.
  void _setStepBeats(Object? value) {
    final draft = widget.draft;
    if (value is int) {
      draft.params['beats'] = value;
    } else {
      draft.params.remove('beats');
    }
    draft.beatsTouched = true;
  }

  /// Same param editors as a top-level figure, EXCEPT `beats` for a meanwhile
  /// side or modifier child — its own beats is display-only (the group's
  /// shared count is authoritative), so showing an editable-but-ignored field
  /// here would be a confusing dead control. Hidden rather than disabled. A
  /// sequence step shows `beats`, which counts toward the sequence's total,
  /// and its other edits reconcile beats as a top-level figure's do.
  Widget _buildSideParams(BuildContext context, MoveDef def) {
    final draft = widget.draft;
    final isStep = widget.role == _ChildRole.step;
    final entries = def.params.entries
        .where((e) => isStep || e.key != 'beats')
        // As for a top-level figure: the amount only while `other`, and the
        // fraction rule below keeps `other` with one (#2120); an ECD
        // destination's selector or words only while their value is chosen,
        // an ECD end facing's dancer or words likewise (#2861),
        // and a forward and back's words only while its formation is `custom`
        // (#2808).
        .where((e) => !hidesDependentParam(e.key, draft.params))
        .where((e) => !hidesMirrorCenter(def.id, e.key, draft.params))
        .where((e) => !hidesFigureEightStart(def.id, e.key, draft.params))
        // And a balance's hidden field (#2809), as for a top-level figure.
        .where(
          (e) => !hidesBalanceField(
            widget.taxonomy,
            draft.move!,
            e.key,
            draft.params,
          ),
        )
        .toList(growable: false);
    if (entries.isEmpty) return const SizedBox.shrink();
    // What the figure's line reads, for the labels that name another field's
    // value: a param the figure leaves out is the one its line shows.
    final labelParams = widget.taxonomy.effectiveParams(
      Figure(move: draft.move!, params: draft.params),
    );
    final fields = Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final entry in entries)
          FigureParamEditor(
            keyPrefix: widget.keyPrefix,
            paramKey: entry.key,
            spec: entry.value,
            dialect: widget.dialect,
            mixer: widget.mixer,
            formationShape: widget.formationShape,
            moveId: draft.move,
            params: labelParams,
            fractionAmountFollows: true,
            value: isStep && entry.key == 'beats'
                ? _shownStepBeats(context, entry.value)
                : draft.params[entry.key] ??
                      widget.taxonomy.defaultParamValue(draft.move!, entry.key),
            onChanged: (v) {
              if (entry.key == 'who') draft.assumedSubject = false;
              if (isStep) {
                if (entry.key == 'beats') {
                  _setStepBeats(v);
                } else {
                  final keepUntimed = draft.untimed && draft.beatsTouched;
                  draft.move = applyParamChange(
                    widget.taxonomy,
                    move: draft.move!,
                    params: draft.params,
                    key: entry.key,
                    value: v,
                    beatsTouched: draft.beatsTouched,
                    aggressiveBeats:
                        draft.beatsTouched &&
                        AggressiveBeatsUpdateScope.of(context),
                  );
                  // As in [_applyNonBeatsParamChange]: an untimed step
                  // stays untimed.
                  if (keepUntimed) draft.params.remove('beats');
                }
                widget.onChanged();
                return;
              }
              // A balance's hidden field is cleared as on a top-level
              // figure (#2809).
              clearHiddenBalanceFields(
                widget.taxonomy,
                move: draft.move!,
                params: draft.params,
                key: entry.key,
                value: v,
              );
              // An ECD figure eight's `crosses` and `casts` (#2863) follow
              // the same rule as a top-level figure's: cleared with
              // `double`, and stored only while they name dancers.
              if (applyFigureEightStartChange(
                move: draft.move!,
                params: draft.params,
                key: entry.key,
                value: v,
              )) {
                widget.onChanged();
                return;
              }
              // A fraction and its amount follow the same rule as a
              // top-level figure's (#2120): `other` is never stored without
              // an amount. Beats are left alone, as the container's count.
              // An ECD destination's words likewise follow the value that
              // reads them (ECD v2, #2860), and so do a forward and back's
              // words (#2808): stored only while a `custom` formation states
              // them.
              if (!applyFormationTextChange(
                    params: draft.params,
                    key: entry.key,
                    value: v,
                  ) &&
                  !applyFractionAmountChange(
                    widget.taxonomy,
                    move: draft.move!,
                    params: draft.params,
                    key: entry.key,
                    value: v,
                  ) &&
                  !applyEcdDestinationChange(
                    widget.taxonomy,
                    move: draft.move!,
                    params: draft.params,
                    key: entry.key,
                    value: v,
                  ) &&
                  // An ECD end facing's dancer or words likewise follow the
                  // value that reads them (ECD v2, #2861).
                  !applyEcdEndFacingChange(
                    widget.taxonomy,
                    move: draft.move!,
                    params: draft.params,
                    key: entry.key,
                    value: v,
                  )) {
                draft.params[entry.key] = v;
              }
              // As applyParamChange does for a top-level figure: a mirror
              // figure's center is kept only while it is mirrored and names
              // a pair (taxonomy v41, #2829).
              final resolvedId = widget.taxonomy.resolve(draft.move!)?.id;
              if (resolvedId != null) {
                dropStrayMirrorCenter(resolvedId, draft.params);
              }
              // The params a figure keeps only while stated (a contra
              // corners' `fraction` unless half, v41; a figure 8's `double`
              // unless true; and the rest of `dropUnstatedParams`) go as a top-level figure's do through
              // `applyParamChange`, so a side never stores a key an older
              // peer rejects.
              widget.taxonomy.dropUnstatedParams(draft.move!, draft.params);
              // #976: a `who` edit on a chain rewrites its role-implied
              // hand, mirroring ContraDB's `chainChange` (figure.js:256-263)
              // — an explicit hand set for the OLD role must not silently
              // survive onto the new one.
              if (draft.move == 'chain' && entry.key == 'who') {
                seedChainHand('chain', draft.params);
              }
              _rerouteInversePair(draft, widget.taxonomy);
              widget.onChanged();
            },
          ),
      ],
    );
    // As on a top-level figure's card (taxonomy v40).
    if (!widget.requireStatedParams ||
        !draftNeedsValues(draft, widget.taxonomy)) {
      return fields;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        fields,
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xxs),
          child: Text(
            AppLocalizations.of(context).danceEditorFigureNeedsValues,
            key: ValueKey('${widget.keyPrefix}-needs-values'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ],
    );
  }

  Widget _buildSideNote(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final draft = widget.draft;
    final showField = _showNote || draft.note.trim().isNotEmpty;
    if (!showField) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: ValueKey('${widget.keyPrefix}-add-note'),
          onPressed: () => setState(() => _showNote = true),
          icon: const Icon(Icons.note_add_outlined, size: 18),
          label: Text(l10n.danceEditorAddNote),
          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
        ),
      );
    }
    return _NoteField(
      key: ValueKey('${widget.keyPrefix}-note-${draft.id}'),
      fieldKey: '${widget.keyPrefix}-note',
      dialect: widget.dialect,
      taxonomy: widget.taxonomy,
      value: draft.note,
      onChanged: (text) {
        draft.note = text;
        widget.onChanged();
      },
    );
  }
}

/// A compact bold/underline button pair for marking up user-authored text.
class _EmphasisToolbar extends StatelessWidget {
  const _EmphasisToolbar({
    required this.fieldKey,
    required this.controller,
    required this.onChanged,
  });

  final String fieldKey;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  void _apply(String delimiter) {
    wrapSelectionWith(controller, delimiter);
    onChanged(controller.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          key: ValueKey('$fieldKey-bold'),
          onPressed: () => _apply('*'),
          icon: const Icon(Icons.format_bold, size: 18),
          tooltip: l10n.danceEditorBoldTooltip,
          padding: EdgeInsets.zero,
        ),
        IconButton(
          key: ValueKey('$fieldKey-underline'),
          onPressed: () => _apply('_'),
          icon: const Icon(Icons.format_underlined, size: 18),
          tooltip: l10n.danceEditorUnderlineTooltip,
          padding: EdgeInsets.zero,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// _LingoCustomTextField
// ---------------------------------------------------------------------------

/// Full-width text field for a custom figure's free-text description, or the
/// words of a heading, a comment or a diagram.
/// Uses [LingoTextEditingController] to show live lingo-line decoration.
class _LingoCustomTextField extends StatefulWidget {
  const _LingoCustomTextField({
    super.key,
    required this.fieldKey,
    required this.dialect,
    required this.taxonomy,
    required this.value,
    required this.onChanged,
    this.label,
    this.helper,
    this.multiline = false,
    this.autofocus = false,
  });

  final String fieldKey;
  final Dialect dialect;
  final Taxonomy taxonomy;
  final String value;
  final ValueChanged<String> onChanged;

  /// The field's label and help, or null for a free-text figure's.
  final String? label;
  final String? helper;

  /// Whether the text may have line breaks, as a heading's or a comment's may.
  final bool multiline;
  final bool autofocus;

  @override
  State<_LingoCustomTextField> createState() => _LingoCustomTextFieldState();
}

class _LingoCustomTextFieldState extends State<_LingoCustomTextField> {
  late final LingoTextEditingController _controller;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    if (widget.autofocus) _focusWhenShown(this, _focusNode);
    _controller = LingoTextEditingController(
      text: widget.value,
      dialect: widget.dialect,
      taxonomy: BorrowedFiguresScope.entryTaxonomyReadOf(
        context,
        widget.taxonomy,
      ),
    );
  }

  @override
  void didUpdateWidget(_LingoCustomTextField old) {
    super.didUpdateWidget(old);
    // Sync when the parent reseeds the value (e.g. a move change) without
    // clobbering in-progress typing.
    if (widget.value != old.value && _controller.text != widget.value) {
      _controller.text = widget.value;
    }
    if (widget.dialect != old.dialect) {
      _controller.updateDialect(widget.dialect);
    }
    if (widget.taxonomy != old.taxonomy) {
      // The entry taxonomy, as in initState: words are read with the dance's
      // own form, not the wider taxonomy rows are resolved with. Unlike a
      // typed line, marked words read no other form's figures (ADR-010 §4.4
      // covers lines of figures, not the words of a note).
      _controller.updateTaxonomy(
        BorrowedFiguresScope.entryTaxonomyReadOf(context, widget.taxonomy),
      );
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final discouraged = canonicalize(
      _controller.text,
      widget.dialect,
    ).discouraged;
    final hint = discouraged.isEmpty
        ? null
        : discouraged.map((s) => s.text).toSet().join(', ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _EmphasisToolbar(
          fieldKey: widget.fieldKey,
          controller: _controller,
          onChanged: widget.onChanged,
        ),
        TextField(
          key: ValueKey(widget.fieldKey),
          controller: _controller,
          inputFormatters: kLongTextLimit,
          focusNode: _focusNode,
          minLines: 1,
          maxLines: widget.multiline ? null : 1,
          decoration: InputDecoration(
            labelText: widget.label ?? l10n.danceEditorCustomFigureTextLabel,
            isDense: true,
            border: const OutlineInputBorder(),
            helperText: hint == null
                ? widget.helper ?? l10n.danceEditorLingoStylingHelper
                : null,
            helperMaxLines: 10,
          ),
          onChanged: widget.onChanged,
        ),
        // Accessible text hint when discouraged terms are present — satisfies
        // WCAG requirement not to rely on visual styling alone.
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxxs),
            child: Row(
              children: [
                Icon(
                  Icons.warning_amber_outlined,
                  size: 13,
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Semantics(
                    label: l10n.danceEditorDiscouragedTermSemantic(hint),
                    child: Text(
                      l10n.danceEditorDiscouragedTermText(hint),
                      key: ValueKey('${widget.fieldKey}-lingo-hint'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Gives [node] the focus once [field] is on screen. [TextField.autofocus]
/// does nothing while something else in the route has it, and the Add menu
/// hands it back to what had it before the menu opened.
void _focusWhenShown(State field, FocusNode node) =>
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (field.mounted) node.requestFocus();
    });

// ---------------------------------------------------------------------------
// _PhraseLabelField
// ---------------------------------------------------------------------------

/// The field a figure's own phrase label is typed in: one line, in the
/// author's words, which no dialect rewords.
class _PhraseLabelField extends StatefulWidget {
  const _PhraseLabelField({
    super.key,
    required this.fieldKey,
    required this.value,
    required this.onChanged,
  });

  final String fieldKey;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  State<_PhraseLabelField> createState() => _PhraseLabelFieldState();
}

class _PhraseLabelFieldState extends State<_PhraseLabelField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.value,
  );

  @override
  void didUpdateWidget(_PhraseLabelField old) {
    super.didUpdateWidget(old);
    // Take a new value, such as an undone edit, and leave typing alone: the
    // row holds what is typed without its spaces at the ends.
    if (widget.value != old.value &&
        (normalizePhraseLabel(_controller.text) ?? '') != widget.value) {
      _controller.text = widget.value;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextField(
      key: ValueKey(widget.fieldKey),
      controller: _controller,
      inputFormatters: const [SyncedTextLimit(kMaxPhraseLabelLength)],
      decoration: InputDecoration(
        labelText: l10n.danceEditorPhraseLabelField,
        isDense: true,
        border: const OutlineInputBorder(),
        helperText: l10n.danceEditorPhraseLabelHelper,
        helperMaxLines: 10,
      ),
      onChanged: widget.onChanged,
    );
  }
}

// ---------------------------------------------------------------------------
// _DrawingField
// ---------------------------------------------------------------------------

/// The field a diagram's picture is typed in: the font the picture is shown in,
/// no wrapping (a wide picture scrolls sideways) and none of the keyboard's own
/// corrections, so what is typed is what is drawn.
class _DrawingField extends StatefulWidget {
  const _DrawingField({
    super.key,
    required this.fieldKey,
    required this.value,
    required this.onChanged,
    this.autofocus = false,
  });

  final String fieldKey;
  final String value;
  final ValueChanged<String> onChanged;
  final bool autofocus;

  @override
  State<_DrawingField> createState() => _DrawingFieldState();
}

class _DrawingFieldState extends State<_DrawingField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.value,
  );
  final ScrollController _scroll = ScrollController();
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    if (widget.autofocus) _focusWhenShown(this, _focusNode);
  }

  @override
  void didUpdateWidget(_DrawingField old) {
    super.didUpdateWidget(old);
    // As the text fields above: take a new value, such as an undone edit, and
    // leave typing alone.
    if (widget.value != old.value && _controller.text != widget.value) {
      _controller.text = widget.value;
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _scroll.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final style = AppTypography.diagram(theme.textTheme.bodyLarge);
    final field = TextField(
      key: ValueKey(widget.fieldKey),
      controller: _controller,
      focusNode: _focusNode,
      style: style,
      textDirection: TextDirection.ltr,
      minLines: 4,
      maxLines: null,
      keyboardType: TextInputType.multiline,
      autocorrect: false,
      enableSuggestions: false,
      smartDashesType: SmartDashesType.disabled,
      smartQuotesType: SmartQuotesType.disabled,
      inputFormatters: const [SyncedTextLimit(kMaxDrawingLength)],
      decoration: InputDecoration(
        labelText: l10n.danceEditorDiagramPictureLabel,
        alignLabelWithHint: true,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        isDense: true,
        border: const OutlineInputBorder(),
      ),
      onChanged: widget.onChanged,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) => SidewaysScroll(
            controller: _scroll,
            // The label sits on the field's top edge, half above it.
            topPadding: MediaQuery.textScalerOf(
              context,
            ).scale((style?.fontSize ?? 16) / 2),
            child: ListenableBuilder(
              listenable: _controller,
              child: field,
              builder: (context, child) => SizedBox(
                width: math.max(
                  constraints.maxWidth,
                  _widthOf(context, _controller.text, style),
                ),
                child: child,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Text(
            l10n.danceEditorDiagramPictureHelper,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  /// The width a field needs to show [text] in [style] without wrapping it:
  /// its widest row, the field's own padding and room for the cursor.
  static double _widthOf(BuildContext context, String text, TextStyle? style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width + 2 * AppSpacing.md + AppSpacing.md;
  }
}

// ---------------------------------------------------------------------------
// _NoteField  (lingo-aware)
// ---------------------------------------------------------------------------

class _NoteField extends StatefulWidget {
  const _NoteField({
    super.key,
    required this.fieldKey,
    required this.dialect,
    required this.taxonomy,
    required this.value,
    required this.onChanged,
    this.autofocus = false,
  });

  final String fieldKey;
  final Dialect dialect;
  final Taxonomy taxonomy;
  final String value;
  final ValueChanged<String> onChanged;
  final bool autofocus;

  @override
  State<_NoteField> createState() => _NoteFieldState();
}

class _NoteFieldState extends State<_NoteField> {
  late final LingoTextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = LingoTextEditingController(
      text: widget.value,
      dialect: widget.dialect,
      taxonomy: BorrowedFiguresScope.entryTaxonomyReadOf(
        context,
        widget.taxonomy,
      ),
    );
  }

  @override
  void didUpdateWidget(_NoteField old) {
    super.didUpdateWidget(old);
    // Keep the note in sync when the parent supplies a new value (e.g. a
    // different draft loaded into this row) without disrupting live typing.
    if (widget.value != old.value && _controller.text != widget.value) {
      _controller.text = widget.value;
    }
    if (widget.dialect != old.dialect) {
      _controller.updateDialect(widget.dialect);
    }
    if (widget.taxonomy != old.taxonomy) {
      // The entry taxonomy, as in initState: words are read with the dance's
      // own form, not the wider taxonomy rows are resolved with. Unlike a
      // typed line, marked words read no other form's figures (ADR-010 §4.4
      // covers lines of figures, not the words of a note).
      _controller.updateTaxonomy(
        BorrowedFiguresScope.entryTaxonomyReadOf(context, widget.taxonomy),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _EmphasisToolbar(
          fieldKey: widget.fieldKey,
          controller: _controller,
          onChanged: widget.onChanged,
        ),
        TextField(
          key: ValueKey(widget.fieldKey),
          controller: _controller,
          inputFormatters: kLongTextLimit,
          autofocus: widget.autofocus,
          decoration: InputDecoration(
            labelText: l10n.danceEditorNoteOptionalLabel,
            isDense: true,
            border: const OutlineInputBorder(),
          ),
          onChanged: widget.onChanged,
        ),
      ],
    );
  }
}

/// A per-figure **walkthrough snippet** field (#411). Mirrors [_NoteField]'s
/// lingo-aware editing, but commits on blur (loses focus) so the parent can run
/// the learn-on-first-entry / divergence-prompt flow once, when the user is done
/// editing — not on every keystroke. Live keystrokes still flow through
/// [onChanged] so the per-dance override and autosave/undo stay in sync.
class _SnippetField extends StatefulWidget {
  const _SnippetField({
    super.key,
    required this.fieldKey,
    required this.dialect,
    required this.taxonomy,
    required this.value,
    required this.helperText,
    required this.onChanged,
    required this.onCommit,
    this.autofocus = false,
  });

  final String fieldKey;
  final Dialect dialect;
  final Taxonomy taxonomy;
  final String value;
  final String helperText;
  final ValueChanged<String> onChanged;
  final VoidCallback onCommit;
  final bool autofocus;

  @override
  State<_SnippetField> createState() => _SnippetFieldState();
}

class _SnippetFieldState extends State<_SnippetField> {
  late final LingoTextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = LingoTextEditingController(
      text: widget.value,
      dialect: widget.dialect,
      taxonomy: BorrowedFiguresScope.entryTaxonomyReadOf(
        context,
        widget.taxonomy,
      ),
    );
    _focusNode = FocusNode(debugLabel: widget.fieldKey);
    _focusNode.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    // Commit once, when focus LEAVES the field — the point at which a snippet
    // edit is "done" and the learn/divergence flow should run.
    if (!_focusNode.hasFocus) widget.onCommit();
  }

  @override
  void didUpdateWidget(_SnippetField old) {
    super.didUpdateWidget(old);
    if (widget.value != old.value && _controller.text != widget.value) {
      _controller.text = widget.value;
    }
    if (widget.dialect != old.dialect) {
      _controller.updateDialect(widget.dialect);
    }
    if (widget.taxonomy != old.taxonomy) {
      // The entry taxonomy, as in initState: words are read with the dance's
      // own form, not the wider taxonomy rows are resolved with. Unlike a
      // typed line, marked words read no other form's figures (ADR-010 §4.4
      // covers lines of figures, not the words of a note).
      _controller.updateTaxonomy(
        BorrowedFiguresScope.entryTaxonomyReadOf(context, widget.taxonomy),
      );
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _EmphasisToolbar(
          fieldKey: widget.fieldKey,
          controller: _controller,
          onChanged: widget.onChanged,
        ),
        Semantics(
          hint: widget.helperText,
          child: TextField(
            key: ValueKey(widget.fieldKey),
            controller: _controller,
            focusNode: _focusNode,
            autofocus: widget.autofocus,
            minLines: 1,
            maxLines: 4,
            maxLength: kMaxWalkthroughSnippetLength,
            decoration: InputDecoration(
              labelText: l10n.danceEditorWalkthroughStepLabel,
              helper: ExcludeSemantics(child: Text(widget.helperText)),
              isDense: true,
              border: const OutlineInputBorder(),
            ),
            onChanged: widget.onChanged,
          ),
        ),
      ],
    );
  }
}

/// The optional title of a meanwhile, modifier or sequence group: one line,
/// held by [ContainerTitleLengthLimit] to what the model stores
/// ([kMaxContainerTitleLength] UTF-16 code units after Save's role-word
/// canonicalization, which [measure] computes), so Save never cuts what the
/// field shows. Blank means no title.
class _ContainerTitleField extends StatefulWidget {
  const _ContainerTitleField({
    required this.fieldKey,
    required this.value,
    required this.measure,
    required this.onChanged,
  });

  final String fieldKey;
  final String value;
  final int Function(String text) measure;
  final ValueChanged<String> onChanged;

  @override
  State<_ContainerTitleField> createState() => _ContainerTitleFieldState();
}

class _ContainerTitleFieldState extends State<_ContainerTitleField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(_ContainerTitleField old) {
    super.didUpdateWidget(old);
    if (widget.value != old.value && _controller.text != widget.value) {
      _controller.text = widget.value;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextField(
      key: ValueKey(widget.fieldKey),
      controller: _controller,
      maxLines: 1,
      inputFormatters: [ContainerTitleLengthLimit(measure: widget.measure)],
      textInputAction: TextInputAction.done,
      decoration: InputDecoration(
        labelText: l10n.danceEditorGroupTitleLabel,
        helperText: l10n.danceEditorGroupTitleHelper,
        helperMaxLines: 3,
        isDense: true,
        border: const OutlineInputBorder(),
      ),
      onChanged: widget.onChanged,
    );
  }
}

/// A display-only wording override for one figure occurrence. Text is stored
/// live for autosave/undo, while [onCommit] normalizes it when focus leaves.
class _WordingOverrideField extends StatefulWidget {
  const _WordingOverrideField({
    super.key,
    required this.fieldKey,
    required this.value,
    required this.preview,
    required this.onChanged,
    required this.onCommit,
    required this.onClear,
  });

  final String fieldKey;
  final String value;
  final String preview;
  final ValueChanged<String> onChanged;
  final VoidCallback onCommit;
  final VoidCallback onClear;

  @override
  State<_WordingOverrideField> createState() => _WordingOverrideFieldState();
}

class _WordingOverrideFieldState extends State<_WordingOverrideField> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
    _focusNode = FocusNode(debugLabel: widget.fieldKey)
      ..addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (!_focusNode.hasFocus) widget.onCommit();
  }

  @override
  void didUpdateWidget(_WordingOverrideField old) {
    super.didUpdateWidget(old);
    if (widget.value != old.value && _controller.text != widget.value) {
      _controller.text = widget.value;
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          key: ValueKey(widget.fieldKey),
          controller: _controller,
          focusNode: _focusNode,
          minLines: 1,
          maxLines: 4,
          maxLength: kMaxWalkthroughSnippetLength,
          decoration: InputDecoration(
            labelText: l10n.danceEditorWordingOverrideLabel,
            helperText: l10n.danceEditorWordingOverrideHelper,
            helperMaxLines: 3,
            isDense: true,
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(
              key: ValueKey('${widget.fieldKey}-clear'),
              tooltip: l10n.danceEditorResetWordingOverride,
              icon: const Icon(Icons.restart_alt),
              onPressed: widget.onClear,
            ),
          ),
          onChanged: widget.onChanged,
        ),
        if (widget.preview.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: Text(
              l10n.danceEditorWordingOverridePreview(widget.preview),
              key: ValueKey('${widget.fieldKey}-preview'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

class _BeatSummary extends StatelessWidget {
  const _BeatSummary({
    required this.totalBeats,
    required this.count,
    required this.leftOut,
    this.keyPrefix = 'figure',
  });

  final int totalBeats;

  /// What is left out of [totalBeats] ([TuneCount.leftOut]), which the total says
  /// beside it.
  final List<({int start, int beats})> leftOut;

  /// [totalBeats] against the phrase structure, or null for a free-form dance,
  /// which has none: then only the total shows, and never a warning.
  final TuneCount? count;
  final String keyPrefix;

  ValueKey<String> _key(String suffix) => ValueKey('$keyPrefix-$suffix');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final expectedBeats = count?.expected;
    // In bars for an English dance, where both totals come to whole or half
    // bars from the top, as the phrase warning reads them; else in beats
    // (pre-release audit finding GAPE-02).
    final timing = countTiming(
      BarTimingScope.maybeOf(context)?.timing,
      moved: count?.moved ?? false,
    );
    final totalBars = timing?.barsTextAt(0, totalBeats);
    final expectedBars = expectedBeats == null
        ? null
        : timing?.barsTextAt(0, expectedBeats);
    // A dance with no phrase structure to count against is a free-form
    // square, never timed in bars, so only a total with an expected one is.
    final inBars = totalBars != null && expectedBars != null;
    String difference() {
      if (totalBars != null && expectedBars != null) {
        final half = (totalBars.halfBars - expectedBars.halfBars).abs();
        final text = halfBarsText(half);
        final count = l10n.danceFigureBars(text, half, half ~/ 2);
        return totalBeats > expectedBeats!
            ? l10n.danceEditorOverByBars(count)
            : l10n.danceEditorUnderByBars(count);
      }
      return totalBeats > expectedBeats!
          ? l10n.danceEditorOverByBeats(totalBeats - expectedBeats)
          : l10n.danceEditorUnderByBeats(expectedBeats - totalBeats);
    }

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            switch ((expectedBeats, inBars)) {
              _ when count?.hasHeading ?? false => tuneCountText(
                l10n,
                count!,
                form: FigureCountScope.maybeOf(context)?.form,
                timing: timing,
              ),
              (null, _) => withLeftOut(
                l10n,
                l10n.danceEditorBeatTotalFreeForm(totalBeats),
                leftOut,
              ),
              (_?, true) => withLeftOut(
                l10n,
                l10n.danceEditorBarTotal(
                  totalBars!.text,
                  expectedBars!.text,
                  expectedBars.halfBars,
                  expectedBars.halfBars ~/ 2,
                ),
                leftOut,
                bars: timing,
              ),
              (final expected?, false) => withLeftOut(
                l10n,
                l10n.danceEditorBeatTotal(totalBeats, expected),
                leftOut,
              ),
            },
            key: _key('beats-total'),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (count?.warns ?? false)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xxs),
              child: Row(
                key: _key('beats-warning'),
                children: [
                  Icon(
                    Icons.warning_amber_outlined,
                    size: 16,
                    color: theme.colorScheme.tertiary,
                  ),
                  const SizedBox(width: 6),
                  // Wraps rather than overflowing a narrow screen with large
                  // text (pre-release audit finding B-12).
                  Flexible(
                    child: Text(
                      difference(),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.tertiary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

final FigureRenderer _userEntryRenderer = FigureRenderer(
  shippedTaxonomies.anyForm,
);

/// The user's [entries] (compounds or new figures, by [kind]) as move-picker
/// options, named and found by their keywords in [dialect].
List<MoveOption> _userEntryPickerOptions(
  List<UserGlossaryEntry>? entries,
  MoveOptionKind kind,
  Dialect dialect,
) => [
  for (final entry in entries ?? const <UserGlossaryEntry>[])
    MoveOption(
      id: entry.id,
      displayName: _userEntryRenderer.renderFreeText(entry.name, dialect),
      kind: kind,
      searchTerms: [
        for (final k in entry.keywords)
          _userEntryRenderer.renderFreeText(k, dialect),
      ],
    ),
];

/// The params a figure of [moveId] starts with when it is picked: the
/// taxonomy's entry params ([Taxonomy.entryParams]). Where the editor does
/// not require stated params (an editor other than the dance editor, which
/// would never refuse the save), a param seeded unstated only because a new
/// figure must state it ([ParamSpec.requiredOnEntry]) starts at what leaving
/// it out means instead, as before taxonomy v40: a pass by's neighbors.
Map<String, Object?> _entryParamsFor(
  Taxonomy taxonomy,
  String moveId,
  bool requireStatedParams,
) {
  final params = taxonomy.entryParams(moveId);
  if (requireStatedParams) return params;
  final def = taxonomy.resolve(moveId);
  for (final MapEntry(:key, :value)
      in def?.params.entries ?? const <MapEntry<String, ParamSpec>>[]) {
    if (value.requiredOnEntry && params[key] == ParamVocab.unspecified) {
      params[key] = taxonomy.defaultParamValue(moveId, key);
    }
  }
  return params;
}
