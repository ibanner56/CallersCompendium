import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';

import '../../l10n/app_localizations.dart';
import '../data/display_defaults.dart' show isProgramTemplateBreakText;
import '../data/formation_colors_scope.dart';
import '../data/set_list_color_coding_scope.dart';
import '../search/facet_labels.dart';
import '../theme/on_selection_fill.dart';
import '../theme/app_motion.dart';
import '../theme/app_shapes.dart';
import '../theme/app_spacing.dart';
import '../theme/set_list_accents.dart';
import '../theme/state_fills.dart';
import '../utils/slot_display_text.dart';
import 'dirty_dialog_guard.dart';
import 'empty_state.dart';
import 'event_rule_text.dart' show EventRuleName;
import 'preview_hold_listener.dart';
import '../theme/app_breakpoints.dart';
import 'synced_text_limit.dart';

/// Editable, reorderable list of a program's slots for the builder
/// (`docs/design/ux.md` §4).
///
/// Reordering offers a drag handle **plus** a non-drag alternative (move
/// up/down), for WCAG 2.5.7. The scissors button removes the slot (issue
/// #1270); there is no cut/paste reordering here, unlike
/// `figure_list_editor.dart`. On a narrow row (see [AppBreakpoints.compact])
/// only the drag handle and the "…" menu stay on the row; move up/down, View
/// details and cut move into that menu, up and down first.
/// `isAlt` slots render **indented** under their primary with an alt icon +
/// "Alt" text (never colour alone), matching [Program.grouped] semantics.
///
/// A primary and its alternates are one **stack**
/// ([Program.alternateGroupRanges]) that reorders as a unit: dragging or
/// moving the primary takes its alternates with it, and another slot dragged
/// past a stack moves above or below the whole stack, never into it. An
/// alternate drags and moves within its stack; dropped outside it (or moved
/// up or down past either end), a dialog asks whether it becomes a primary at
/// that place or an alternate of the dance just above it.
///
/// All mutations flow through callbacks so the parent builder owns the slot
/// list and its dirty/undo state. Positions are the parent's responsibility to
/// renumber contiguously after each [onReorder] or [onPromoteAlternate].
class ProgramSlotListEditor extends StatefulWidget {
  const ProgramSlotListEditor({
    super.key,
    required this.slots,
    required this.danceTitles,
    required this.formationFor,
    required this.mixerFor,
    this.formFor,
    required this.onReorder,
    required this.onSlotChanged,
    required this.onPromoteAlternate,
    required this.onRemove,
    required this.onCreateDance,
    this.isDeletedDance,
    this.canRestoreDance,
    this.onRestoreDeletedDance,
    this.reservedPerformedAt,
    this.dialect,
    this.dialectFor,
    this.canonicalizeDiscouragedTerms = false,
    this.onPickReplacementDance,
    this.onPreviewDanceStarted,
    this.onPreviewDanceEnded,
    this.onViewDanceDetails,
    this.onAddDanceAt,
    this.insertionTargetSlotIds = const {},
    this.ruleMarkers = const {},
    this.markRepeatedDances = false,
    this.onFillPlaceholder,
  });

  /// Slots in position order.
  final List<ProgramSlot> slots;

  /// Resolves a slot's `danceId` to a display title. An id that resolves to
  /// nothing yields null → a tombstone is shown.
  final String? Function(String danceId) danceTitles;

  /// Whether a slot's `danceId` is a dance in Recently deleted. Its row keeps
  /// the title [danceTitles] gives it but has no preview or details, which
  /// load live dances only, and shows the tombstone icon. `null` treats every
  /// dance as live.
  final bool Function(String danceId)? isDeletedDance;

  /// Whether a slot's `danceId` is a dance Recently deleted can restore: one
  /// [isDeletedDance] marks, unless another device deleted it for good.
  /// `null` offers no Restore.
  final bool Function(String danceId)? canRestoreDance;

  /// Restores a slot's dance from Recently deleted (LIFE-8), offered on the
  /// "…" menu of a row [canRestoreDance] accepts. `null` offers nothing.
  final void Function(String danceId)? onRestoreDeletedDance;

  /// Resolves a slot's `danceId` to its [Formation], or null when the dance is
  /// unavailable. Drives the redundant formation-family row accent (issue #270)
  /// and the formation text shown beside it.
  final Formation? Function(String danceId) formationFor;

  /// Resolves a slot's `danceId` to its mixer flag (`Dance.mixer`). Returns
  /// `false` for free-text slots and unavailable dances. Used together with
  /// [formationFor] to resolve the mixer-aware row accent (issue #732) and to
  /// append the mixer term to the subtitle when true.
  final bool Function(String danceId) mixerFor;

  /// Resolves a slot's `danceId` to its dance form, or null when the dance is
  /// unavailable. A program has no form of its own; when its dances are of
  /// more than one form, each dance row names its form as the first part of
  /// its subtitle (ADR-006 §12.2, S5). `null` names no form.
  final DanceForm? Function(String danceId)? formFor;

  /// Replace the slots with [reordered]: the same slots in a new order, some
  /// of them with `isAlt` changed when a stack's leading orphaned alternate
  /// is kept whole or an alternate is moved out of its stack. An alternate
  /// made primary from **Edit slot** also carries that dialog's edits.
  final void Function(List<ProgramSlot> reordered) onReorder;

  /// Replace the slot at [index] with [updated] (same id).
  final void Function(int index, ProgramSlot updated) onSlotChanged;

  /// Atomically **Swap with primary** (#1236), from the slot menu: the
  /// alternate at [index], as [updated] (the slot with its flag cleared),
  /// trades places with the nearest preceding primary, keeping its own
  /// dirty/undo state. **Make primary**, and unticking **Alternate dance** in
  /// Edit slot, keep the primary and put the alternate after its group
  /// (#3121); they go through [onReorder] instead.
  final void Function(int index, ProgramSlot updated) onPromoteAlternate;

  /// A performed timestamp reserved by an active bulk Undo action. A manual
  /// re-mark must not reuse it while the inverse can still run.
  final DateTime? reservedPerformedAt;

  /// Remove the slot at [index].
  final void Function(int index) onRemove;

  /// Create a new dance seeded from the note-slot at [index] and convert that
  /// slot to reference it (issue #881). Only offered on the slot's "…" menu
  /// for a note slot (no `danceId`) that isn't the structural break and whose
  /// text isn't blank — see [_SlotTile.build]'s gating.
  final void Function(int index) onCreateDance;

  /// Dialect used for read-only slot previews, and for a formation preview
  /// when [dialectFor] gives none. The edit dialog remains lossless and never
  /// uses this value.
  final Dialect? dialect;

  /// The dialect a slot's dance is shown in (its own form's, ADR-006 §9.1,
  /// point 1), for the formation preview; `null` falls back to [dialect].
  final Dialect? Function(String danceId)? dialectFor;

  /// Whether read-only slot and formation previews should use canonical
  /// discouraged-term wording.
  final bool canonicalizeDiscouragedTerms;

  /// Opens the host's dance picker for the slot being edited (as it stands in
  /// [slots], before the dialog's unsaved edits, except that its `danceId` is
  /// the dance the dialog currently shows) and resolves to the id of the
  /// dance the user picked, or `null` if they dismissed it without picking
  /// one (issue #964). The host ranks Suggested for that slot's place
  /// (#2344) and leaves the dance the dialog shows out of the list, since
  /// picking it would change nothing. Passed straight through to the slot
  /// edit dialog, whose "Replace…" **button** (not the whole dance row) is
  /// omitted when this is `null` — a host with no picker to offer (e.g. a
  /// future embedding without `CollectionData`) need not supply it. The pick is held in the dialog's
  /// own state and only committed if the dialog's Save is tapped afterward, so
  /// Cancel discards it like every other in-dialog edit.
  final Future<String?> Function(ProgramSlot slot)? onPickReplacementDance;

  /// Optional Program-only lifecycle for a held preview of a resolvable dance.
  final void Function(String danceId)? onPreviewDanceStarted;
  final void Function(String danceId)? onPreviewDanceEnded;

  /// Opens a persistent details preview for keyboard and AT users.
  final void Function(String danceId)? onViewDanceDetails;

  /// "Add a dance before" / "Add a dance after" on a slot's "…" menu (#2339):
  /// the host picks a dance and inserts it at the boundary of the alternate
  /// group ([Program.insertSlotAtGroupBoundary]). `index` is that group's
  /// primary, whichever of the group's slots the menu was opened on, since the
  /// dance lands next to the whole group. Both items are omitted when this is
  /// null.
  final void Function(int index, {required bool after})? onAddDanceAt;

  /// Ids of the slots a pending "Add a dance before/after" will land next to,
  /// highlighted until a dance is chosen or the insertion is cancelled.
  final Set<String> insertionTargetSlotIds;

  /// The event-rule marker for each slot that breaks an applied rule
  /// (#2340), by slot id: an icon and a text, never colour alone, with a
  /// screen-reader label naming the rules. Empty while Event rules is off.
  final Map<String, SlotRuleMarker> ruleMarkers;

  /// Whether each slot whose dance is in another slot too says which: the
  /// **Mark in the list** choice of **Repeated dances**. Counts alternates
  /// as the picker's marker does ([Program.danceSlotCountsOf]).
  final bool markRepeatedDances;

  /// **Fill** on an unfilled placeholder (#2338, [ProgramSlot.isPlaceholder]):
  /// the host opens its picker with the placeholder's saved search loaded and
  /// turns the slot into a dance slot with the dance chosen. A placeholder row
  /// shows its label and this action on the row itself; with null it shows as
  /// the note it is.
  final void Function(int index)? onFillPlaceholder;

  /// List width below which rows use the compact layout even on a wide window.
  /// The builder's two-pane layout halves the window, so up to about 1100dp
  /// the program pane is too narrow for the full row (in a program pane about
  /// 380dp wide, an alternate row's title got no width at all, and the row
  /// overflowed).
  static const double minFullRowWidth = 520;

  @override
  State<ProgramSlotListEditor> createState() => _ProgramSlotListEditorState();
}

/// What an alternate moved out of its stack becomes.
enum _AltMoveOut { primary, alternate }

class _ProgramSlotListEditorState extends State<ProgramSlotListEditor> {
  /// Where the pointer last was during a drag, in global coordinates: an
  /// alternate's drop is placed by it, since the stack's own list only knows
  /// places inside the stack.
  Offset? _lastPointer;

  /// Each stack's box, by its first slot's id, to place an alternate dropped
  /// outside its stack.
  final Map<String, GlobalKey> _stackKeys = {};

  GlobalKey _stackKey(String id) => _stackKeys.putIfAbsent(id, GlobalKey.new);

  /// Each stack's first row, by its slot's id: a drop over the lower half of
  /// a primary's row is under that primary.
  final Map<String, GlobalKey> _headKeys = {};

  GlobalKey _headKey(String id) => _headKeys.putIfAbsent(id, GlobalKey.new);

  /// The stack (by its first slot's id) whose alternates list will still
  /// report a reorder for an alternate dropped outside it, when its drop
  /// animation ends. That one report is swallowed, since the dialog decides
  /// where the alternate goes; the list's other reorders, its screen-reader
  /// actions included, still apply.
  String? _swallowReorderFor;

  /// The alternate being dragged: its stack's first slot id, its slot index
  /// and its place among the stack's alternates.
  ({String stack, int index, int offset})? _altDrag;

  bool _isAltAtIndex(int index) {
    final slot = widget.slots[index];
    // A leading alt (no preceding primary) is degenerate — treat it as a
    // primary for indentation so it still renders at the base level, matching
    // Program.grouped's total behaviour.
    if (!slot.isAlt) return false;
    for (var i = index - 1; i >= 0; i--) {
      if (!widget.slots[i].isAlt) return true; // has a preceding primary
    }
    return false;
  }

  /// [ProgramSlotListEditor.onRestoreDeletedDance] for [slot], or null when
  /// its dance is not in Recently deleted: a live dance has nothing to restore,
  /// and one deleted for good (purged, or blanked by another device) is gone.
  VoidCallback? _restoreCallback(ProgramSlot slot) {
    final danceId = slot.danceId;
    final restore = widget.onRestoreDeletedDance;
    if (danceId == null ||
        restore == null ||
        !(widget.canRestoreDance?.call(danceId) ?? false)) {
      return null;
    }
    return () => restore(danceId);
  }

  bool _isTombstone(ProgramSlot slot) {
    final danceId = slot.danceId;
    if (danceId == null) return false;
    return widget.danceTitles(danceId) == null ||
        (widget.isDeletedDance?.call(danceId) ?? false);
  }

  /// [message] followed, when [index]'s first alternate takes its place on a
  /// cut ([Program.removeSlotPromotingAlternate]), by which alternate that
  /// is: the row changes level without the caller asking.
  String _withPromotion(AppLocalizations l10n, int index, String message) {
    final promoted = Program.alternatePromotedByRemoving(widget.slots, index);
    if (promoted == null) return message;
    final name = _slotTitle(l10n, widget.slots[promoted]);
    return '$message ${l10n.programsAlternatePromoted(name)}';
  }

  String _slotTitle(AppLocalizations l10n, ProgramSlot slot) =>
      programSlotTitle(
        l10n,
        slot,
        danceTitles: widget.danceTitles,
        dialect: widget.dialect,
        canonicalizeDiscouragedTerms: widget.canonicalizeDiscouragedTerms,
      );

  String? _slotNote(ProgramSlot slot) {
    final text = slot.text?.trim();
    if (text == null || text.isEmpty) return null;
    if (!widget.canonicalizeDiscouragedTerms ||
        widget.dialect == null ||
        (slot.danceId == null && slot.isPurgedDance != false)) {
      return text;
    }
    return FigureRenderer(
      shippedTaxonomies.anyForm,
    ).renderFreeTextWithCanonicalDiscouragedTerms(text, widget.dialect!);
  }

  /// Resolves a slot's dance formation, or null for free-text slots and
  /// unavailable dances. Used for the row's formation text + accent.
  Formation? _slotFormation(ProgramSlot slot) {
    final danceId = slot.danceId;
    return danceId == null ? null : widget.formationFor(danceId);
  }

  /// Resolves whether a slot's dance is a mixer. Always false for free-text
  /// slots and unavailable dances.
  bool _slotMixer(ProgramSlot slot) {
    final danceId = slot.danceId;
    return danceId == null ? false : widget.mixerFor(danceId);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final slots = widget.slots;
    if (slots.isEmpty) {
      return EmptyState(
        key: const ValueKey('slots-empty'),
        inline: true,
        icon: EmptyState.glyph(context, Icons.queue_music_outlined),
        title: l10n.programsSlotEditorEmptyTitle,
        body: l10n.programsSlotEditorEmptyBody,
      );
    }

    // Each slot's 1-based dance number, or `null` for an alternate or the
    // break: the same numbers as the set list, its text and its PDF, so the
    // builder's "5" is the band's "5." (GIG-10).
    final danceNumbers = Program.danceNumbersForSlots(slots);
    // Each dance's form, named only when the program mixes forms.
    final forms = [
      for (final slot in slots)
        switch (slot.danceId) {
          final id? => widget.formFor?.call(id),
          null => null,
        },
    ];
    final mixesForms = forms.nonNulls.toSet().length > 1;
    // Below the compact width each row keeps only its drag handle and "…"
    // menu, folding View details, move up/down and cut into the menu: at 360dp
    // the full row left the title 8dp and overflowed an alternate row by 24dp.
    final narrowWindow =
        MediaQuery.sizeOf(context).width < AppBreakpoints.compact;
    final stacks = Program.alternateGroupRanges(slots);
    final repeats = widget.markRepeatedDances
        ? repeatedDanceNumbers(slots)
        : const <String, List<int>>{};
    return Listener(
      onPointerDown: (e) => _lastPointer = e.position,
      onPointerMove: (e) => _lastPointer = e.position,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact =
              narrowWindow ||
              constraints.maxWidth < ProgramSlotListEditor.minFullRowWidth;
          Widget tile(int i, {required int dragIndex}) => _SlotTile(
            key: ValueKey('slot-${slots[i].id}'),
            compact: compact,
            index: i,
            dragIndex: dragIndex,
            slot: slots[i],
            title: _slotTitle(l10n, slots[i]),
            note: _slotNote(slots[i]),
            dialect: widget.dialect,
            formationDialect: switch (slots[i].danceId) {
              final id? => widget.dialectFor?.call(id),
              null => null,
            },
            canonicalizeDiscouragedTerms: widget.canonicalizeDiscouragedTerms,
            formation: _slotFormation(slots[i]),
            mixer: _slotMixer(slots[i]),
            form: mixesForms ? forms[i] : null,
            ordinal: danceNumbers[i],
            isDanceSlot: slots[i].danceId != null,
            isTombstone: _isTombstone(slots[i]),
            indented: _isAltAtIndex(i),
            onMoveUp: _canMoveUp(stacks, i) ? () => _moveUp(i) : null,
            onMoveDown: _canMoveDown(stacks, i) ? () => _moveDown(i) : null,
            onEdit: () => _editSlot(i),
            onMarkAlternate: _canMarkAlternate(slots[i])
                ? () => _markAlternate(i)
                : null,
            onMakePrimary: slots[i].isAlt ? () => _makePrimary(i) : null,
            onSwapWithPrimary: _canSwapWithPrimary(slots, i)
                ? () => _swapWithPrimary(i)
                : null,
            onTogglePerformed: () => _togglePerformed(i),
            onRemove: () => _remove(i),
            onCreateDance: () => widget.onCreateDance(i),
            onRestoreDance: _restoreCallback(slots[i]),
            onPreviewDanceStarted:
                widget.onPreviewDanceStarted == null || slots[i].danceId == null
                ? null
                : () => widget.onPreviewDanceStarted!(slots[i].danceId!),
            onPreviewDanceEnded:
                widget.onPreviewDanceEnded == null || slots[i].danceId == null
                ? null
                : () => widget.onPreviewDanceEnded!(slots[i].danceId!),
            onViewDanceDetails:
                widget.onViewDanceDetails == null || slots[i].danceId == null
                ? null
                : () => widget.onViewDanceDetails!(slots[i].danceId!),
            onAddDanceBefore: widget.onAddDanceAt == null
                ? null
                : () => _addDanceAt(i, after: false),
            onAddDanceAfter: widget.onAddDanceAt == null
                ? null
                : () => _addDanceAt(i, after: true),
            insertionTarget: widget.insertionTargetSlotIds.contains(
              slots[i].id,
            ),
            ruleMarker: widget.ruleMarkers[slots[i].id],
            alsoInSlots: repeats[slots[i].id],
            onFill: widget.onFillPlaceholder == null || !slots[i].isPlaceholder
                ? null
                : () => widget.onFillPlaceholder!(i),
          );
          // One reorderable item per stack: a primary drags its alternates
          // with it, and nothing can be dropped between them.
          return ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderItem: (from, to) =>
                widget.onReorder(Program.moveAlternateGroup(slots, from, to)),
            children: [
              for (var g = 0; g < stacks.length; g++)
                KeyedSubtree(
                  key: ValueKey('slot-stack-${slots[stacks[g].start].id}'),
                  child: Column(
                    key: _stackKey(slots[stacks[g].start].id),
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      KeyedSubtree(
                        key: _headKey(slots[stacks[g].start].id),
                        child: tile(stacks[g].start, dragIndex: g),
                      ),
                      if (stacks[g].end - stacks[g].start > 1)
                        _alternatesList(
                          stacks,
                          g,
                          (offset) => tile(
                            stacks[g].start + 1 + offset,
                            dragIndex: offset,
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  /// The alternates of stack [g], reorderable among themselves. One dropped
  /// outside the stack asks where it goes ([_moveAlternateOut]).
  Widget _alternatesList(
    List<({int start, int end})> stacks,
    int g,
    Widget Function(int offset) tile,
  ) {
    final stack = stacks[g];
    final stackId = widget.slots[stack.start].id;
    final count = stack.end - stack.start - 1;
    return ReorderableListView(
      key: ValueKey('slot-stack-$stackId-alternates'),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      onReorderStart: (offset) {
        _swallowReorderFor = null;
        _altDrag = (
          stack: stackId,
          index: stack.start + 1 + offset,
          offset: offset,
        );
      },
      onReorderEnd: (insertIndex) {
        final drag = _altDrag;
        _altDrag = null;
        if (drag == null || drag.stack != stackId) return;
        final gap = _gapOutsideStack(stacks, g);
        if (gap == null) return;
        // The list reorders the row within the stack when the drop animation
        // ends, unless it lands back where it was (insertIndex counts the
        // dragged row as still in place). That reorder is swallowed: the
        // dialog decides.
        if (insertIndex != drag.offset && insertIndex != drag.offset + 1) {
          _swallowReorderFor = stackId;
        }
        _moveAlternateOut(drag.index, gap);
      },
      onReorderItem: (from, to) {
        if (_swallowReorderFor == stackId) {
          _swallowReorderFor = null;
          return;
        }
        widget.onReorder(
          Program.moveAlternateWithinGroup(
            widget.slots,
            stack.start + 1 + from,
            stack.start + 1 + to,
          ),
        );
      },
      children: [for (var offset = 0; offset < count; offset++) tile(offset)],
    );
  }

  void _addDanceAt(int i, {required bool after}) {
    final primary = Program.alternateGroupRange(widget.slots, i).start;
    widget.onAddDanceAt?.call(primary, after: after);
  }

  /// Whether [a] and [b] hold the same slots in the same order and stacks.
  static bool _sameOrder(List<ProgramSlot> a, List<ProgramSlot> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id || a[i].isAlt != b[i].isAlt) return false;
    }
    return true;
  }

  /// The stack holding slot [i] in [stacks], by number.
  static int _stackOf(List<({int start, int end})> stacks, int i) =>
      stacks.indexWhere((r) => r.start <= i && i < r.end);

  /// Whether slot [i] has somewhere to move up to. A stack's first slot moves
  /// the whole stack, so not from the top; an alternate always can, since
  /// past the top of its stack it is asked where it goes.
  bool _canMoveUp(List<({int start, int end})> stacks, int i) =>
      _stackOf(stacks, i) > 0 || stacks[0].start != i;

  /// Whether slot [i] has somewhere to move down to; as [_canMoveUp].
  bool _canMoveDown(List<({int start, int end})> stacks, int i) =>
      _stackOf(stacks, i) < stacks.length - 1 || stacks.last.start != i;

  /// The stack boundary an alternate of stack [g] was dropped at, or null
  /// when the pointer is still within the stack (or nothing can be measured),
  /// counted as [Program.moveAlternateOutOfGroup] counts it. A drop over the
  /// upper half of a stack's primary is above that stack; one over its lower
  /// half or any of its alternates is under it, so the stack's primary is
  /// the dance it was dragged underneath.
  int? _gapOutsideStack(List<({int start, int end})> stacks, int g) {
    final pointer = _lastPointer;
    if (pointer == null) return null;
    RenderBox? measure(Map<String, GlobalKey> keys, int stack) {
      final box = keys[widget.slots[stacks[stack].start].id]?.currentContext
          ?.findRenderObject();
      if (box is! RenderBox || !box.hasSize || !box.attached) return null;
      return box;
    }

    RenderBox? boxOf(int stack) => measure(_stackKeys, stack);

    final own = boxOf(g);
    if (own == null) return null;
    final ownRect = own.localToGlobal(Offset.zero) & own.size;
    if (pointer.dy >= ownRect.top && pointer.dy <= ownRect.bottom) return null;
    var gap = 0;
    for (var k = 0; k < stacks.length; k++) {
      final head = measure(_headKeys, k);
      if (head == null) continue;
      final top = head.localToGlobal(Offset.zero).dy;
      if (top + head.size.height / 2 < pointer.dy) gap = k + 1;
    }
    return gap;
  }

  void _moveUp(int i) => _moveBy(i, up: true);

  void _moveDown(int i) => _moveBy(i, up: false);

  /// Moves slot [i] one place: a stack's first slot moves the whole stack
  /// past the next stack; an alternate moves within its stack, and past
  /// either end of it is asked where it goes ([_moveAlternateOut]).
  void _moveBy(int i, {required bool up}) {
    final slots = widget.slots;
    final stacks = Program.alternateGroupRanges(slots);
    final g = _stackOf(stacks, i);
    final stack = stacks[g];
    final List<ProgramSlot> next;
    if (i == stack.start) {
      // onReorderItem semantics: newIndex is the post-removal insertion
      // index, so moving down one stack targets g + 1.
      next = Program.moveAlternateGroup(slots, g, up ? g - 1 : g + 1);
    } else if (up ? i - 1 > stack.start : i + 1 < stack.end) {
      next = Program.moveAlternateWithinGroup(slots, i, up ? i - 1 : i + 1);
    } else {
      _moveAlternateOut(i, up ? g : g + 1);
      return;
    }
    final l10n = AppLocalizations.of(context);
    widget.onReorder(next);
    SemanticsService.sendAnnouncement(
      View.of(context),
      up ? l10n.programsSlotMovedUp : l10n.programsSlotMovedDown,
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  /// Asks where the alternate at [index], taken out of its stack at stack
  /// boundary [gap], goes: a primary of its own there, or an alternate of the
  /// dance just above the boundary. That second choice is offered only when
  /// the stack above is another stack, led by a primary other than the break,
  /// and the slot moved is not itself a break (#3121 F11). Cancel leaves the
  /// program as it was.
  Future<void> _moveAlternateOut(int index, int gap) async {
    final slots = widget.slots;
    final slot = slots[index];
    final stacks = Program.alternateGroupRanges(slots);
    final own = _stackOf(stacks, index);
    final above = gap > 0 && gap - 1 != own ? stacks[gap - 1].start : null;
    // Not the break, and not a leading run of orphaned alternates, which has
    // no primary to be an alternate of. A break saved as an alternate is
    // only ever made a primary: it is not made an alternate again (#3121
    // F11).
    final target =
        above != null &&
            !slot.isBreak &&
            !slots[above].isBreak &&
            !slots[above].isAlt
        ? above
        : null;
    final l10n = AppLocalizations.of(context);
    final name = _slotTitle(l10n, slot);
    final targetName = target == null ? null : _slotTitle(l10n, slots[target]);
    final choice = await showDialog<_AltMoveOut>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('alt-move-out-dialog'),
        title: Text(l10n.programsAltMoveOutTitle(name)),
        content: Text(
          targetName == null
              ? l10n.programsAltMoveOutBodyPrimaryOnly(name)
              : l10n.programsAltMoveOutBody(name, targetName),
        ),
        actions: [
          TextButton(
            key: const ValueKey('alt-move-out-cancel'),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonCancel),
          ),
          if (targetName != null)
            TextButton(
              key: const ValueKey('alt-move-out-alternate'),
              onPressed: () => Navigator.of(context).pop(_AltMoveOut.alternate),
              child: Text(l10n.programsAltMoveOutMakeAlternate(targetName)),
            ),
          TextButton(
            key: const ValueKey('alt-move-out-primary'),
            onPressed: () => Navigator.of(context).pop(_AltMoveOut.primary),
            child: Text(l10n.programsAltMoveOutMakePrimary),
          ),
        ],
      ),
      animationStyle: AppMotion.styleFor(context),
    );
    // The list may have changed while the dialog was open; the move applies
    // only to the order it was asked about.
    if (choice == null || !mounted || !_sameOrder(widget.slots, slots)) return;
    final asAlternate = choice == _AltMoveOut.alternate;
    widget.onReorder(
      // The current slots: the same order, with any other edit kept.
      Program.moveAlternateOutOfGroup(
        widget.slots,
        index,
        gap: gap,
        asAlternate: asAlternate,
      ),
    );
    if (!mounted) return;
    SemanticsService.sendAnnouncement(
      View.of(context),
      asAlternate
          ? l10n.programsAltMovedOutAlternate(name, targetName!)
          : l10n.programsAltMovedOutPrimary(name),
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  /// Whether [slot] is offered **Mark as alternate**: a primary that is not
  /// the break. A break is never made an alternate (#3121 F11, maintainer's
  /// option A); one already saved as an alternate keeps counting as it did.
  static bool _canMarkAlternate(ProgramSlot slot) =>
      !slot.isAlt && !slot.isBreak;

  /// Whether the alternate at [i] is offered **Swap with primary**: its
  /// stack has a primary to trade places with, and neither is the break,
  /// which a swap would make an alternate or a stack's primary.
  static bool _canSwapWithPrimary(List<ProgramSlot> slots, int i) {
    final slot = slots[i];
    if (!slot.isAlt || slot.isBreak) return false;
    final head = slots[Program.alternateGroupRange(slots, i).start];
    return !head.isAlt && !head.isBreak;
  }

  void _markAlternate(int i) {
    final l10n = AppLocalizations.of(context);
    widget.onSlotChanged(i, widget.slots[i].copyWith(isAlt: true));
    SemanticsService.sendAnnouncement(
      View.of(context),
      l10n.programsMarkedAlternate,
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  /// **Make primary**, and unticking **Alternate dance** in Edit slot: the
  /// alternate at [i], as [updated] (its edits from Edit slot, or the slot as
  /// it is), becomes a planned dance of its own
  /// just after its stack, by the same [Program.moveAlternateOutOfGroup] that
  /// the drag dialog's Make primary uses (#3134). The stack's primary and
  /// other alternates stay as they are. The first slot of a leading run of
  /// orphaned alternates has no stack above it to leave, so it becomes a
  /// primary where it is and the rest of the run its alternates.
  void _makePrimary(int i, [ProgramSlot? updated]) {
    final l10n = AppLocalizations.of(context);
    final slots = [...widget.slots];
    if (updated != null) slots[i] = updated.copyWith(isAlt: true);
    final name = _slotTitle(l10n, slots[i]);
    final stacks = Program.alternateGroupRanges(slots);
    final g = _stackOf(stacks, i);
    if (stacks[g].start == i) {
      slots[i] = slots[i].copyWith(isAlt: false);
      widget.onReorder(slots);
    } else {
      widget.onReorder(
        Program.moveAlternateOutOfGroup(
          slots,
          i,
          gap: g + 1,
          asAlternate: false,
        ),
      );
    }
    SemanticsService.sendAnnouncement(
      View.of(context),
      l10n.programsAltMovedOutPrimary(name),
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  /// **Swap with primary** (#1236), from the slot menu: the alternate at [i]
  /// trades places with its stack's primary ([onPromoteAlternate]).
  void _swapWithPrimary(int i) {
    final l10n = AppLocalizations.of(context);
    widget.onPromoteAlternate(i, widget.slots[i].copyWith(isAlt: false));
    SemanticsService.sendAnnouncement(
      View.of(context),
      l10n.programsMarkedPrimary,
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  void _togglePerformed(int i) {
    final slot = widget.slots[i];
    final l10n = AppLocalizations.of(context);
    if (slot.performedAt == null) {
      widget.onSlotChanged(
        i,
        slot.copyWith(
          performedAt: nextStoredTimestamp(
            now: DateTime.now().toUtc(),
            current: [
              ...widget.slots.map((s) => s.performedAt),
              widget.reservedPerformedAt,
            ],
          ),
        ),
      );
      SemanticsService.sendAnnouncement(
        View.of(context),
        l10n.programsMarkedPerformed,
        Directionality.maybeOf(context) ?? TextDirection.ltr,
      );
    } else {
      widget.onSlotChanged(i, slot.copyWith(clearPerformedAt: true));
      SemanticsService.sendAnnouncement(
        View.of(context),
        l10n.programsPerformedCleared,
        Directionality.maybeOf(context) ?? TextDirection.ltr,
      );
    }
  }

  void _remove(int i) {
    final l10n = AppLocalizations.of(context);
    final name = _slotTitle(l10n, widget.slots[i]);
    final message = _withPromotion(l10n, i, l10n.programsRemovedSlot(name));
    widget.onRemove(i);
    SemanticsService.sendAnnouncement(
      View.of(context),
      message,
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  Future<void> _editSlot(int index) async {
    final slot = widget.slots[index];
    final result = await showDialog<ProgramSlot>(
      context: context,
      builder: (_) => _SlotEditDialog(
        slot: slot,
        danceTitle: widget.danceTitles,
        onPickReplacementDance: widget.onPickReplacementDance,
      ),
      animationStyle: AppMotion.styleFor(context),
    );
    if (result != null && mounted) {
      // The list may have changed while the dialog was open: the edit goes
      // to the slot it was made on, wherever that is now.
      final at = widget.slots.indexWhere((s) => s.id == slot.id);
      if (at < 0) return;
      if (slot.isAlt && !result.isAlt) {
        // Unticking Alternate dance is the menu's Make primary: the slot
        // becomes a primary just after its stack (maintainer, 2026-12-19).
        _makePrimary(at, result);
      } else {
        widget.onSlotChanged(at, result);
      }
    }
  }
}

/// The name the slot list shows for [slot]: its dance's title, or its note
/// (with discouraged terms canonicalized when [canonicalizeDiscouragedTerms]
/// and a [dialect] are given). Shared with the program editor, which names
/// an "Add a dance before/after" target the same way (#2339).
String programSlotTitle(
  AppLocalizations l10n,
  ProgramSlot slot, {
  required String? Function(String danceId) danceTitles,
  required Dialect? dialect,
  required bool canonicalizeDiscouragedTerms,
}) {
  final danceId = slot.danceId;
  if (danceId != null) {
    final title = danceTitles(danceId);
    return title ?? l10n.programsDeletedDanceFallback;
  }
  if (slot.isBreak) return l10n.programsBreakSlotLabel;
  final text = slot.text;
  if (text == null || text.trim().isEmpty) {
    return l10n.programsSlotNoteFallback;
  }
  if (!canonicalizeDiscouragedTerms ||
      dialect == null ||
      (slot.danceId == null && slot.isPurgedDance != false)) {
    return text;
  }
  return FigureRenderer(
    shippedTaxonomies.anyForm,
  ).renderFreeTextWithCanonicalDiscouragedTerms(text, dialect);
}

/// A single slot row: drag handle + alt-indent + summary + controls (inline,
/// or in the "…" menu when [compact]).
class _SlotTile extends StatelessWidget {
  const _SlotTile({
    super.key,
    required this.compact,
    required this.index,
    required this.dragIndex,
    required this.slot,
    required this.title,
    required this.note,
    required this.dialect,
    this.formationDialect,
    required this.canonicalizeDiscouragedTerms,
    required this.formation,
    required this.mixer,
    this.form,
    required this.ordinal,
    required this.isDanceSlot,
    required this.isTombstone,
    required this.indented,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onEdit,
    required this.onMarkAlternate,
    required this.onMakePrimary,
    required this.onSwapWithPrimary,
    required this.onTogglePerformed,
    required this.onRemove,
    required this.onCreateDance,
    this.onRestoreDance,
    this.onPreviewDanceStarted,
    this.onPreviewDanceEnded,
    this.onViewDanceDetails,
    this.onAddDanceBefore,
    this.onAddDanceAfter,
    this.insertionTarget = false,
    this.ruleMarker,
    this.alsoInSlots,
    this.onFill,
  });

  /// The slot's event-rule marker, or null (#2340).
  final SlotRuleMarker? ruleMarker;

  /// The numbers of the other slots that hold this dance
  /// ([repeatedDanceNumbers]), or null when there is nothing to mark.
  final List<int>? alsoInSlots;

  /// Keep only the drag handle and the "…" menu on the row; View details,
  /// move up/down and cut become menu items (see
  /// [AppBreakpoints.compact]).
  final bool compact;
  final int index;

  /// The row's index in the reorderable list its drag handle belongs to: its
  /// stack's number for a stack's first slot, its place among the stack's
  /// alternates for an alternate.
  final int dragIndex;
  final ProgramSlot slot;
  final String title;
  final String? note;
  final Dialect? dialect;

  /// The slot's dance's own dialect for its formation label, or `null` to
  /// use [dialect].
  final Dialect? formationDialect;
  final bool canonicalizeDiscouragedTerms;

  /// The resolved dance formation for a dance slot, or null for free-text
  /// slots / unavailable dances. Drives the redundant accent + formation text.
  final Formation? formation;

  /// Whether the dance is a mixer (issue #732). Always false for free-text
  /// slots and unavailable dances. Used with [formation] to resolve the
  /// mixer-aware accent and to append the mixer term to the subtitle.
  final bool mixer;

  /// The dance's form, named first in the subtitle; `null` names none.
  final DanceForm? form;

  /// The 1-based dance number ([Program.danceNumbersForSlots]), or `null` for
  /// an alternate (grouped under its primary, and marked "ALT") or the break
  /// (left blank).
  final int? ordinal;
  final bool isDanceSlot;
  final bool isTombstone;
  final bool indented;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback onEdit;

  /// **Mark as alternate**, or `null` where it is not offered (an alternate,
  /// or the break).
  final VoidCallback? onMarkAlternate;

  /// **Make primary**, or `null` on a primary.
  final VoidCallback? onMakePrimary;

  /// **Swap with primary**, or `null` where there is no primary to swap with.
  final VoidCallback? onSwapWithPrimary;
  final VoidCallback onTogglePerformed;
  final VoidCallback onRemove;

  /// Create a dance from this slot's note text (issue #881). Only meaningful
  /// when [_showCreateDance] gates the menu item in.
  final VoidCallback onCreateDance;

  /// Restores the slot's dance from Recently deleted; non-null only while it
  /// is there.
  final VoidCallback? onRestoreDance;
  final VoidCallback? onPreviewDanceStarted;
  final VoidCallback? onPreviewDanceEnded;
  final VoidCallback? onViewDanceDetails;

  /// "Add a dance before" / "Add a dance after" (#2339); both menu items are
  /// omitted when null.
  final VoidCallback? onAddDanceBefore;
  final VoidCallback? onAddDanceAfter;

  /// Whether a pending "Add a dance before/after" will land next to this slot:
  /// the row is outlined and tinted until a dance is chosen or it is cancelled.
  final bool insertionTarget;

  /// **Fill** for an unfilled placeholder (#2338); non-null only on one. The
  /// row then shows the placeholder's icon and a Fill button, in both the
  /// full and the compact layout, since filling it is what the row is for.
  final VoidCallback? onFill;

  /// Whether to offer "create a dance from this" on the "…" menu: only for a
  /// note slot (no [ProgramSlot.danceId]) that isn't the structural break
  /// token and whose text isn't blank — a break has nothing to seed a title
  /// from, and a blank note has nothing either.
  bool get _showCreateDance =>
      !isDanceSlot && !slot.isBreak && (slot.text?.trim().isNotEmpty ?? false);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final performed = slot.performedAt != null;
    // On the insertion target's fill, every glyph takes the fill's own
    // foreground (#3118): the row's usual colours are written for the
    // surface, and several are unreadable on the fill (High contrast's
    // onSurface reads at 1.19:1 on its mint). The ALT, performed and rule
    // marks keep their text or icon, so colour is never the only cue.
    // The row's buttons wear the fill's foreground for their focus ring and
    // outlines while it is the insertion target (#3136).
    Widget onTarget(Widget button) => insertionTarget
        ? OnSelectionFill(
            color: theme.colorScheme.onSecondaryContainer,
            child: button,
          )
        : button;
    final Color? targetForeground = insertionTarget
        ? theme.colorScheme.onSecondaryContainer
        : null;
    final previewable =
        isDanceSlot && !isTombstone && onPreviewDanceStarted != null;
    final canViewDetails = onViewDanceDetails != null && !isTombstone;

    // Redundant formation-family accent (issue #270, extended for mixer flag in
    // issue #732): only for dance slots with a resolved formation, when the user
    // has colour-coding on. Mixer-flagged dances get the mixer accent regardless
    // of shape; otherwise the user's own formation colour wins over the family
    // tint (PRES-12) — see setListAccentForRow. The mixer term is also
    // appended to the subtitle text so colour is never the sole cue (ux.md §4).
    final colorCodingEnabled = SetListColorCodingScope.of(context);
    final brightAccents = setListAccentsBright(context);
    final accent = (formation != null && colorCodingEnabled)
        ? setListAccentForRow(
            formation!.shape,
            mixer,
            userColor: FormationColorsScope.of(
              context,
            )?.overrideFor(formation!.shape),
            brightPalette: brightAccents,
          )
        : null;

    final subtitleParts = <String>[
      if (form != null) danceFormLabel(l10n, form!),
      if (formation != null)
        formationDisplayLabel(
          l10n,
          formation!,
          FigureRenderer(shippedTaxonomies.anyForm),
          formationDialect ?? dialect ?? Dialect.larksRobins,
          canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
        ),
      if (mixer) l10n.commonMixer,
      if (isDanceSlot && (slot.text?.trim().isNotEmpty ?? false))
        l10n.programsSummaryNote(note ?? slot.text!.trim()),
      if (!isDanceSlot && (slot.text?.trim().isNotEmpty ?? false)) '',
      if (slot.guestCaller != null)
        l10n.programsSummaryGuest(slot.guestCaller!),
      if (slot.plannedTotalMinutes != null)
        l10n.programsPlannedMinutes(slot.plannedTotalMinutes!),
      if (onFill != null) l10n.programsPlaceholderSubtitle,
    ]..removeWhere((s) => s.isEmpty);

    return Padding(
      // Indent alternates under their primary.
      padding: EdgeInsets.only(
        left: indented ? AppSpacing.xl : 0,
        top: AppSpacing.xxs,
        bottom: AppSpacing.xxs,
      ),
      child: Card(
        key: insertionTarget
            ? ValueKey('slot-${slot.id}-insertion-target')
            : null,
        margin: EdgeInsets.zero,
        color: insertionTarget ? theme.colorScheme.secondaryContainer : null,
        shape: insertionTarget
            ? AppShapes.cardShape.copyWith(
                side: BorderSide(color: theme.colorScheme.primary, width: 2),
              )
            : null,
        child: Container(
          key: accent != null ? ValueKey('slot-${slot.id}-accent') : null,
          decoration: accent != null
              ? BoxDecoration(
                  border: Border(left: BorderSide(color: accent, width: 4)),
                )
              : null,
          child: Padding(
            padding: EdgeInsets.only(
              left: accent != null ? AppSpacing.sm : AppSpacing.xs,
              right: AppSpacing.xs,
              top: AppSpacing.xs,
              bottom: AppSpacing.xs,
            ),
            // One traversal group per row, in widget order: Tab walks this
            // row's controls left to right before the next row, rather than
            // sorting every row's controls into shared "bands" by height.
            child: FocusTraversalGroup(
              policy: WidgetOrderTraversalPolicy(),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Ordinal: the slot's 1-based dance number; the break has none.
                  // Alternates are grouped under their primary, so they show an
                  // "ALT" marker instead of a number (never color alone) to
                  // avoid implying a separate running-order position.
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xxs),
                    child: SizedBox(
                      width: 24,
                      child: Text(
                        ordinal != null
                            ? '$ordinal'
                            : slot.isAlt
                            ? l10n.programsAltOrdinal
                            : '',
                        key: ValueKey('slot-$index-ordinal'),
                        textAlign: TextAlign.center,
                        style:
                            (ordinal != null
                                    ? theme.textTheme.labelMedium
                                    : theme.textTheme.labelSmall)
                                ?.copyWith(
                                  color:
                                      targetForeground ??
                                      theme.colorScheme.onSurfaceVariant,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                      ),
                    ),
                  ),
                  ReorderableDragStartListener(
                    index: dragIndex,
                    child: Semantics(
                      label: l10n.programsDragToReorder(title),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xxs,
                        ),
                        child: Icon(Icons.drag_handle, color: targetForeground),
                      ),
                    ),
                  ),
                  // Type icon (icon + text, never colour alone).
                  Icon(
                    isDanceSlot
                        ? (isTombstone
                              ? Icons.report_gmailerrorred_outlined
                              : Icons.music_note_outlined)
                        : onFill != null
                        ? Icons.manage_search
                        : Icons.notes_outlined,
                    size: 20,
                    color:
                        targetForeground ?? theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PreviewHoldListener(
                      onPreviewStarted: previewable
                          ? onPreviewDanceStarted
                          : null,
                      onPreviewEnded: onPreviewDanceEnded,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              if (slot.isAlt) ...[
                                Icon(
                                  Icons.subdirectory_arrow_right,
                                  size: 16,
                                  color:
                                      targetForeground ??
                                      theme.colorScheme.tertiary,
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  l10n.programsAltBadge,
                                  key: ValueKey('slot-${slot.id}-alt-badge'),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color:
                                        targetForeground ??
                                        theme.colorScheme.tertiary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                              Flexible(
                                child: Text(
                                  title,
                                  key: ValueKey('slot-${slot.id}-title'),
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    color: targetForeground,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (performed) ...[
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.check_circle_outline,
                                  size: 16,
                                  color:
                                      targetForeground ??
                                      theme.colorScheme.primary,
                                  semanticLabel: l10n.programsPerformed,
                                ),
                              ],
                            ],
                          ),
                          if (subtitleParts.isNotEmpty)
                            Text(
                              subtitleParts.join(' · '),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color:
                                    targetForeground ??
                                    theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          if (ruleMarker case final marker?)
                            _RuleMarker(
                              slotId: slot.id,
                              marker: marker,
                              color: targetForeground,
                            ),
                          if (alsoInSlots case final numbers?)
                            _RepeatMarker(
                              slotId: slot.id,
                              numbers: numbers,
                              color: targetForeground,
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (onFill case final fill?)
                    onTarget(
                      TextButton(
                        key: ValueKey('slot-$index-fill'),
                        style: targetForeground == null
                            ? null
                            : textButtonStyleIn(targetForeground),
                        onPressed: fill,
                        child: Text(
                          l10n.programsFillPlaceholderButton,
                          semanticsLabel: l10n.programsFillPlaceholderSemantics(
                            title,
                          ),
                        ),
                      ),
                    ),
                  if (!compact) ...[
                    if (canViewDetails)
                      onTarget(
                        IconButton(
                          key: ValueKey('slot-$index-view-details'),
                          style: iconButtonStyleIn(targetForeground),
                          tooltip: l10n.viewDetails,
                          icon: const Icon(Icons.visibility_outlined, size: 18),
                          onPressed: onViewDanceDetails,
                        ),
                      ),
                    onTarget(
                      IconButton(
                        key: ValueKey('slot-$index-move-up'),
                        style: iconButtonStyleIn(targetForeground),
                        tooltip: l10n.programsMoveSlotUp(title),
                        icon: const Icon(Icons.arrow_upward, size: 18),
                        onPressed: onMoveUp,
                      ),
                    ),
                    onTarget(
                      IconButton(
                        key: ValueKey('slot-$index-move-down'),
                        style: iconButtonStyleIn(targetForeground),
                        tooltip: l10n.programsMoveSlotDown(title),
                        icon: const Icon(Icons.arrow_downward, size: 18),
                        onPressed: onMoveDown,
                      ),
                    ),
                    // Scissors icon and "Cut …" tooltip kept by maintainer
                    // decision (issue #1270), but the action is removal.
                    onTarget(
                      IconButton(
                        key: ValueKey('slot-$index-remove'),
                        style: iconButtonStyleIn(targetForeground),
                        tooltip: l10n.programsCutSlot(title),
                        icon: const Icon(Icons.content_cut, size: 18),
                        onPressed: onRemove,
                      ),
                    ),
                  ],
                  onTarget(
                    PopupMenuButton<String>(
                      style: menuButtonStyle(context),
                      key: ValueKey('slot-$index-menu'),
                      iconColor: targetForeground,
                      tooltip: l10n.programsMoreActionsForSlot(title),
                      onSelected: (value) {
                        switch (value) {
                          case 'move_up':
                            onMoveUp?.call();
                          case 'move_down':
                            onMoveDown?.call();
                          case 'view_details':
                            onViewDanceDetails?.call();
                          case 'remove':
                            onRemove();
                          case 'add_before':
                            onAddDanceBefore?.call();
                          case 'add_after':
                            onAddDanceAfter?.call();
                          case 'edit':
                            onEdit();
                          case 'mark_alternate':
                            onMarkAlternate?.call();
                          case 'make_primary':
                            onMakePrimary?.call();
                          case 'swap_primary':
                            onSwapWithPrimary?.call();
                          case 'performed':
                            onTogglePerformed();
                          case 'create_dance':
                            onCreateDance();
                          case 'restore_dance':
                            onRestoreDance?.call();
                        }
                      },
                      itemBuilder: (context) => [
                        // A compact row's inline actions, under the same keys and
                        // labels as the buttons they replace. Up and down come
                        // first so the non-drag reorder stays one step away.
                        if (compact) ...[
                          PopupMenuItem(
                            key: ValueKey('slot-$index-move-up'),
                            value: 'move_up',
                            enabled: onMoveUp != null,
                            child: ListTile(
                              leading: const Icon(Icons.arrow_upward),
                              title: Text(l10n.programsMoveSlotUp(title)),
                              enabled: onMoveUp != null,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                          PopupMenuItem(
                            key: ValueKey('slot-$index-move-down'),
                            value: 'move_down',
                            enabled: onMoveDown != null,
                            child: ListTile(
                              leading: const Icon(Icons.arrow_downward),
                              title: Text(l10n.programsMoveSlotDown(title)),
                              enabled: onMoveDown != null,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                          if (canViewDetails)
                            PopupMenuItem(
                              key: ValueKey('slot-$index-view-details'),
                              value: 'view_details',
                              child: ListTile(
                                leading: const Icon(Icons.visibility_outlined),
                                title: Text(l10n.viewDetails),
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          // Scissors icon and "Cut …" wording kept by maintainer
                          // decision (issue #1270), but the action is removal.
                          PopupMenuItem(
                            key: ValueKey('slot-$index-remove'),
                            value: 'remove',
                            child: ListTile(
                              leading: const Icon(Icons.content_cut),
                              title: Text(l10n.programsCutSlot(title)),
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                          const PopupMenuDivider(),
                        ],
                        // After the compact row's inline actions (D-2's order
                        // stays intact) and before Edit slot (#2339).
                        if (onAddDanceBefore != null &&
                            onAddDanceAfter != null) ...[
                          PopupMenuItem(
                            key: ValueKey('slot-$index-add-before'),
                            value: 'add_before',
                            child: ListTile(
                              leading: const Icon(Icons.vertical_align_top),
                              title: Text(l10n.programsAddDanceBeforeMenu),
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                          PopupMenuItem(
                            key: ValueKey('slot-$index-add-after'),
                            value: 'add_after',
                            child: ListTile(
                              leading: const Icon(Icons.vertical_align_bottom),
                              title: Text(l10n.programsAddDanceAfterMenu),
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                          const PopupMenuDivider(),
                        ],
                        PopupMenuItem(
                          key: ValueKey('slot-$index-edit'),
                          value: 'edit',
                          child: ListTile(
                            leading: const Icon(Icons.edit_outlined),
                            title: Text(l10n.programsEditSlotMenu),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                        if (onMarkAlternate != null)
                          PopupMenuItem(
                            key: ValueKey('slot-$index-mark-alternate'),
                            value: 'mark_alternate',
                            child: ListTile(
                              leading: const Icon(Icons.alt_route),
                              title: Text(l10n.programsMarkAlternateMenu),
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        if (onMakePrimary != null)
                          PopupMenuItem(
                            key: ValueKey('slot-$index-make-primary'),
                            value: 'make_primary',
                            child: ListTile(
                              leading: const Icon(Icons.alt_route),
                              title: Text(l10n.programsMakePrimaryMenu),
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        if (onSwapWithPrimary != null)
                          PopupMenuItem(
                            key: ValueKey('slot-$index-swap-primary'),
                            value: 'swap_primary',
                            child: ListTile(
                              leading: const Icon(Icons.swap_vert),
                              title: Text(l10n.programsSwapWithPrimaryMenu),
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        PopupMenuItem(
                          value: 'performed',
                          child: ListTile(
                            leading: const Icon(Icons.check_circle_outline),
                            title: Text(
                              performed
                                  ? l10n.programsClearPerformedMenu
                                  : l10n.programsMarkPerformedMenu,
                            ),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                        if (onRestoreDance != null)
                          PopupMenuItem(
                            key: ValueKey('slot-$index-restore-dance'),
                            value: 'restore_dance',
                            child: ListTile(
                              leading: const Icon(Icons.restore_from_trash),
                              title: Text(l10n.programsRestoreDeletedDance),
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        if (_showCreateDance)
                          PopupMenuItem(
                            key: const ValueKey('slot-menu-create-dance'),
                            value: 'create_dance',
                            child: ListTile(
                              leading: const Icon(Icons.library_music_outlined),
                              title: Text(l10n.programsCreateDanceFromNoteMenu),
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dialog to edit a slot's dance (via in-place replacement, issue #964), and
/// its per-slot note, guest caller, split planned timing, and alt flag. Returns the
/// updated [ProgramSlot] (or null if cancelled).
class _SlotEditDialog extends StatefulWidget {
  const _SlotEditDialog({
    required this.slot,
    this.danceTitle,
    this.onPickReplacementDance,
  });

  final ProgramSlot slot;

  /// Resolves a dance id to its display title; passed straight through from
  /// [ProgramSlotListEditor.danceTitles]. Used both for the slot's original
  /// dance and, after a pick, the replacement — [ProgramEditorScreen]'s
  /// resolver routes through its `_createdDances` overlay, so a dance created
  /// moments ago (issue #881) resolves immediately rather than showing the
  /// deleted-dance placeholder.
  final String? Function(String danceId)? danceTitle;

  /// See [ProgramSlotListEditor.onPickReplacementDance].
  final Future<String?> Function(ProgramSlot slot)? onPickReplacementDance;

  @override
  State<_SlotEditDialog> createState() => _SlotEditDialogState();
}

class _SlotEditDialogState extends State<_SlotEditDialog> {
  // A break opens showing its translated label; [_save] keeps the stored
  // token while the label is left as it was.
  late final String _initialNote = widget.slot.isBreak
      ? AppLocalizations.of(context).programsBreakSlotLabel
      : widget.slot.text ?? '';
  late final TextEditingController _note = TextEditingController(
    text: _initialNote,
  );
  late final TextEditingController _guest = TextEditingController(
    text: widget.slot.guestCaller ?? '',
  );
  late final TextEditingController _walkthroughMinutes = TextEditingController(
    text: widget.slot.walkthroughMinutes?.toString() ?? '',
  );
  late final TextEditingController _danceMinutes = TextEditingController(
    text: widget.slot.danceMinutes?.toString() ?? '',
  );
  late bool _isAlt = widget.slot.isAlt;

  /// The slot's dance id, possibly replaced by [_pickReplacement]. Held in
  /// local state (not committed to the caller) until [_save] — cancelling the
  /// dialog discards a pick exactly like every other edit here.
  late String? _danceId = widget.slot.danceId;
  String? _walkthroughMinutesError;
  String? _danceMinutesError;
  String? _noteError;

  bool get _isDanceSlot => _danceId != null;

  /// Whether anything differs from the slot the dialog opened with. Compared
  /// as typed (not trimmed), so adding a space still counts as an edit.
  bool _isDirty() {
    final s = widget.slot;
    return _note.text != _initialNote ||
        _guest.text != (s.guestCaller ?? '') ||
        _walkthroughMinutes.text != (s.walkthroughMinutes?.toString() ?? '') ||
        _danceMinutes.text != (s.danceMinutes?.toString() ?? '') ||
        _isAlt != s.isAlt ||
        _danceId != s.danceId;
  }

  bool get _isBreakNote =>
      !_isDanceSlot &&
      isProgramTemplateBreakText(
        storedSlotText(
          AppLocalizations.of(context),
          stored: widget.slot.text,
          shown: _note.text,
        ),
      );

  /// Whether the dialog offers **Alternate dance**: not on a break, which is
  /// never made an alternate (#3121 F11). A break already saved as one keeps
  /// the box, so it can be unticked.
  bool get _offersAlternate =>
      !_isBreakNote || (widget.slot.isAlt && widget.slot.isBreak);

  @override
  void dispose() {
    _note.dispose();
    _guest.dispose();
    _walkthroughMinutes.dispose();
    _danceMinutes.dispose();
    super.dispose();
  }

  Future<void> _pickReplacement() async {
    final pick = widget.onPickReplacementDance;
    if (pick == null) return;
    // The dance shown now, which may be an earlier pick in this dialog, so
    // the host can leave it out of the list.
    final shown = _danceId;
    final picked = await pick(
      shown == null || shown == widget.slot.danceId
          ? widget.slot
          : widget.slot.copyWith(danceId: shown),
    );
    if (picked == null || !mounted) return;
    final wasNoteSlot = _danceId == null;
    setState(() {
      _danceId = picked;
      if (wasNoteSlot) {
        // Replacing a free-text slot converts it into a dance slot. The note
        // was the slot's old content, not a caller note for the dance.
        _note.clear();
        _noteError = null;
      }
    });
  }

  void _save() {
    final l10n = AppLocalizations.of(context);
    final noteText = storedSlotText(
      l10n,
      stored: widget.slot.text,
      shown: _note.text.trim(),
    );
    final guestText = _guest.text.trim();
    final walkthroughMinutesText = _walkthroughMinutes.text.trim();
    final danceMinutesText = _danceMinutes.text.trim();

    // A free-text slot must keep some text (its danceId is null); a dance slot
    // may clear its optional caller note entirely.
    if (!_isDanceSlot && noteText.isEmpty) {
      setState(() => _noteError = l10n.programsSlotTextRequiredError);
      return;
    }

    int? parseMinutes(String text, void Function(String?) setError) {
      if (text.isEmpty) return null;
      final parsed = int.tryParse(text);
      if (parsed == null || parsed < 0) {
        setError(l10n.programsWholeNumberError);
        return null;
      }
      return parsed;
    }

    var valid = true;
    final walkthroughMinutes = parseMinutes(
      walkthroughMinutesText,
      (error) => setState(() {
        _walkthroughMinutesError = error;
        valid = false;
      }),
    );
    final danceMinutes = parseMinutes(
      danceMinutesText,
      (error) => setState(() {
        _danceMinutesError = error;
        valid = false;
      }),
    );
    if (!valid) return;

    final updated = ProgramSlot(
      id: widget.slot.id,
      position: widget.slot.position,
      danceId: _danceId,
      text: noteText.isEmpty ? null : noteText,
      isPurgedDance: _danceId == null && noteText == widget.slot.text
          ? widget.slot.isPurgedDance
          : false,
      isAlt: _isAlt && _offersAlternate,
      guestCaller: guestText.isEmpty ? null : guestText,
      walkthroughMinutes: walkthroughMinutes,
      danceMinutes: danceMinutes,
      performedAt: widget.slot.performedAt,
      // An unfilled placeholder keeps its saved search while it stays a note;
      // a dance picked with Replace… fills it, and the constructor drops it.
      placeholderSearchId: widget.slot.placeholderSearchId,
    );
    if (_danceId != widget.slot.danceId && _danceId != null) {
      final title =
          widget.danceTitle?.call(_danceId!) ??
          l10n.programsDeletedDanceFallback;
      SemanticsService.sendAnnouncement(
        View.of(context),
        l10n.programsReplacedDanceAnnounce(title),
        Directionality.maybeOf(context) ?? TextDirection.ltr,
      );
    }
    Navigator.of(context).pop(updated);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final danceId = _danceId;
    return DirtyDialogGuard(
      listenable: Listenable.merge([
        _note,
        _guest,
        _walkthroughMinutes,
        _danceMinutes,
      ]),
      isDirty: _isDirty,
      child: AlertDialog(
        title: Text(
          _isDanceSlot
              ? l10n.programsEditDanceSlotTitle
              : l10n.programsEditNoteTitle,
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_isDanceSlot && danceId != null) ...[
                _ReplaceDanceRow(
                  title:
                      widget.danceTitle?.call(danceId) ??
                      l10n.programsDeletedDanceFallback,
                  onPickReplacementDance: widget.onPickReplacementDance == null
                      ? null
                      : _pickReplacement,
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                key: const ValueKey('slot-edit-note'),
                controller: _note,
                inputFormatters: kLongTextLimit,
                minLines: 1,
                maxLines: 4,
                onChanged: (_) {
                  if (!_isDanceSlot || _noteError != null) {
                    setState(() => _noteError = null);
                  }
                },
                decoration: InputDecoration(
                  labelText: _isDanceSlot
                      ? l10n.programsCallerNoteLabel
                      : l10n.programsFreeTextLabel,
                  hintText: _isDanceSlot
                      ? l10n.programsCallerNoteHint
                      : l10n.programsFreeTextHint,
                  errorText: _noteError,
                  border: const OutlineInputBorder(),
                ),
              ),
              if (!_isDanceSlot &&
                  !_isBreakNote &&
                  widget.onPickReplacementDance != null) ...[
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    key: const ValueKey('slot-edit-replace-dance'),
                    onPressed: _pickReplacement,
                    icon: const Icon(Icons.swap_horiz, size: 18),
                    label: Text(l10n.programsReplaceDanceButton),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('slot-edit-guest'),
                controller: _guest,
                inputFormatters: kShortTextLimit,
                decoration: InputDecoration(
                  labelText: l10n.programsGuestCallerLabel,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.programsPlannedTimingHeader,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey('slot-edit-walkthrough-minutes'),
                controller: _walkthroughMinutes,
                keyboardType: TextInputType.number,
                onChanged: (_) {
                  if (_walkthroughMinutesError != null) {
                    setState(() => _walkthroughMinutesError = null);
                  }
                },
                decoration: InputDecoration(
                  labelText: l10n.programsWalkthroughMinutesLabel,
                  errorText: _walkthroughMinutesError,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey('slot-edit-dance-minutes'),
                controller: _danceMinutes,
                keyboardType: TextInputType.number,
                onChanged: (_) {
                  if (_danceMinutesError != null) {
                    setState(() => _danceMinutesError = null);
                  }
                },
                decoration: InputDecoration(
                  labelText: l10n.programsDanceMinutesLabel,
                  errorText: _danceMinutesError,
                  border: const OutlineInputBorder(),
                ),
              ),
              if (_offersAlternate) ...[
                const SizedBox(height: 4),
                CheckboxListTile(
                  key: const ValueKey('slot-edit-alt'),
                  contentPadding: EdgeInsets.zero,
                  value: _isAlt,
                  onChanged: (v) => setState(() => _isAlt = v ?? false),
                  title: Text(l10n.programsAlternateDanceTitle),
                  subtitle: Text(l10n.programsAlternateDanceSubtitle),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('slot-edit-cancel'),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: const ValueKey('slot-edit-save'),
            onPressed: _save,
            child: Text(l10n.commonDone),
          ),
        ],
      ),
    );
  }
}

/// The current dance's title + a "Replace…" affordance (issue #964), shown
/// only for a dance slot. The row itself (title) always renders when this
/// widget is built (its host, `_SlotEditDialog`, is the one gating on
/// `_isDanceSlot`); only the Replace **button** is omitted when the host
/// offers no picker ([onPickReplacementDance] null), rather than rendering it
/// disabled.
class _ReplaceDanceRow extends StatelessWidget {
  const _ReplaceDanceRow({required this.title, this.onPickReplacementDance});

  final String title;
  final VoidCallback? onPickReplacementDance;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.programsCurrentDanceLabel,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Row(
          children: [
            Expanded(child: Text(title, style: theme.textTheme.bodyLarge)),
            if (onPickReplacementDance != null)
              TextButton.icon(
                key: const ValueKey('slot-edit-replace-dance'),
                onPressed: onPickReplacementDance,
                icon: const Icon(Icons.swap_horiz, size: 18),
                label: Text(l10n.programsReplaceDanceButton),
              ),
          ],
        ),
      ],
    );
  }
}

/// What a slot's event-rule marker says (#2340): whether the slot is an
/// alternate that breaks a rule only if called, and the names of the rules it
/// breaks ([eventRuleName]); its screen-reader label reads each by its
/// nickname and sentence, else its sentence (#2535).
@immutable
class SlotRuleMarker {
  const SlotRuleMarker({required this.ifCalled, required this.rules});

  final bool ifCalled;
  final List<EventRuleName> rules;
}

class _RepeatMarker extends StatelessWidget {
  const _RepeatMarker({
    required this.slotId,
    required this.numbers,
    this.color,
  });

  final String slotId;
  final List<int> numbers;

  /// The marker's colour on a filled row (the insertion target, #3118), or
  /// null for the subtitle's colour.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final color = this.color ?? theme.colorScheme.onSurfaceVariant;
    return Padding(
      key: ValueKey('slot-$slotId-repeat-marker'),
      padding: const EdgeInsets.only(top: AppSpacing.xxs),
      child: Row(
        children: [
          Icon(Icons.playlist_add_check, size: 16, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              numbers.isEmpty
                  ? l10n.programsSlotRepeatedElsewhere
                  : l10n.programsSlotRepeated(
                      numbers.length,
                      numbers.join(l10n.commonListSeparator),
                    ),
              style: theme.textTheme.labelSmall?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// For each slot of [slots] whose dance is in another slot too, by slot id, the
/// numbers the list shows for those others, in order and without repeats. An
/// alternate has no number of its own, so it gives the number of the dance it
/// stands in for. A number the slot's own group has is left out: "Also in slot
/// 1" would say nothing on slot 1. Empty when no number is left, as when the
/// others are its own alternates or stand under a break.
Map<String, List<int>> repeatedDanceNumbers(List<ProgramSlot> slots) {
  final counts = Program.danceSlotCountsOf(slots);
  if (counts.values.every((count) => count < 2)) return const {};
  final own = Program.danceNumbersForSlots(slots);
  final numbers = [
    for (var i = 0; i < slots.length; i++)
      own[Program.alternateGroupRange(slots, i).start],
  ];
  return {
    for (var i = 0; i < slots.length; i++)
      if (slots[i].danceId case final danceId? when counts[danceId]! > 1)
        slots[i].id: {
          for (var j = 0; j < slots.length; j++)
            if (slots[j].danceId == danceId && numbers[j] != numbers[i])
              ?numbers[j],
        }.toList(),
  };
}

class _RuleMarker extends StatelessWidget {
  const _RuleMarker({required this.slotId, required this.marker, this.color});

  final String slotId;
  final SlotRuleMarker marker;

  /// The marker's colour on a filled row (the insertion target, #3118), or
  /// null for the error colour it takes on the surface.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final color = this.color ?? theme.colorScheme.error;
    final spoken = marker.rules
        .map((r) => r.spoken)
        .join(l10n.commonClauseSeparator);
    return Semantics(
      key: ValueKey('slot-$slotId-rule-marker'),
      container: true,
      // An alternate breaks its rules only if called: its label says so, as
      // its text does, so a screen reader never hears a real break.
      label: marker.ifCalled
          ? l10n.programsSlotRuleMarkerAlternateSemantic(
              marker.rules.length,
              spoken,
            )
          : l10n.programsSlotRuleMarkerSemantic(marker.rules.length, spoken),
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xxs),
          child: Row(
            children: [
              Icon(Icons.rule, size: 16, color: color),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  marker.ifCalled
                      ? l10n.programsSlotRuleMarkerAlternate
                      : l10n.programsSlotRuleMarker,
                  style: theme.textTheme.labelSmall?.copyWith(color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
