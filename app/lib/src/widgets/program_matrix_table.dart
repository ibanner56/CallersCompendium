import 'dart:math' as math;

import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../search/facet_labels.dart' show formationIcon, formationLabel;
import '../theme/app_motion.dart';
import '../theme/app_shapes.dart';
import '../theme/app_spacing.dart';
import 'empty_state.dart';
import '../theme/app_breakpoints.dart';
import '../theme/state_fills.dart';

/// Read-only **programming matrix** (moves × dances) for the Program builder's
/// Matrix tab (`docs/design/ux.md` §4).
///
/// Columns are the moves actually present across the program's dances (derived
/// by [buildProgramMatrix] — no manual checklist, CC's failure mode). Each cell
/// shows whether a dance uses that move. Two highlights are overlaid: the
/// **program debut** (★ — the first dance, in program order, to use a move) and
/// the **dance's first figure** (flag — the move each dance opens with). Both,
/// and presence, are conveyed with an **icon + text/semantics, never colour
/// alone** (WCAG 1.4.1).
///
/// Layout: a four-quadrant grid (corner / pinned column headers / pinned row
/// headers / scrolling body) with the row- and column-header scroll positions
/// mirrored to the body's (horizontally through a linked [ScrollController],
/// vertically from the body's scroll notifications), so both headers stay
/// pinned while the body scrolls in both directions. The legend above the
/// grid is not pinned: it scrolls away first (#3152). The grid is exposed as a
/// semantic table: header cells are flagged headers and every data cell
/// announces `<dance>, <move>: present/not present[, introduced here]`
/// `[, dance's first figure]`, or `<dance>, <move>: no structured figures`
/// on the row of a dance with none (#3121 F9).
class ProgramMatrixTable extends StatefulWidget {
  const ProgramMatrixTable({
    super.key,
    required this.matrix,
    required this.taxonomy,
    required this.dialect,
    this.formationLabelBuilder,
    this.dialectForColumn,
    this.config = MatrixColumnConfig.empty,
    this.omittedFreeTextCount = 0,
    this.altDanceIds = const {},
    this.altRowIndices,
    this.showAlternates = true,
    this.hiddenColumns = const {},
    this.showPhrases = false,
    this.onHideColumn,
    this.rowBlocks,
    this.blockLabels = const [],
  });

  final ProgramMatrix matrix;
  final Taxonomy taxonomy;
  final Dialect dialect;

  /// Optional display transformation for a row's formation details. Kept
  /// caller-owned so settings/editor embeds can preserve literal text, and
  /// given the whole row so a caller can show each dance's details in that
  /// dance's own dialect (ADR-006 §12.2, S3).
  final String Function(MatrixRow row)? formationLabelBuilder;

  /// The dialect a column's label is shown in, or `null` for [dialect]. Lets
  /// a program that mixes dance forms name each form's figures in that form's
  /// dialect (ADR-006 §12.2, S3).
  final Dialect Function(MatrixColumn column)? dialectForColumn;

  /// App-wide program-matrix column configuration (issue #935). Threaded in
  /// only so the on-screen column headers honour the config's **renames** —
  /// hide/reorder are already baked into [matrix] by [buildProgramMatrix], so
  /// this table never re-applies them. Defaults to [MatrixColumnConfig.empty]
  /// (today's labels) for callers that don't wire the config (tests/embeds).
  final MatrixColumnConfig config;

  /// Number of free-text slots omitted from the matrix (shown as a caption so
  /// the omission is explicit).
  final int omittedFreeTextCount;

  /// Dance ids whose row is an alternate slot (badged "ALT").
  ///
  /// Kept for existing read-only callers. Hosts that build rows from program
  /// slots should provide [altRowIndices], because a dance can occur in both a
  /// primary and an alternate slot.
  final Set<String> altDanceIds;

  /// Matrix row indexes whose source program slots are alternates.
  final Set<int>? altRowIndices;

  /// Whether alternate rows are included in this render-only view.
  final bool showAlternates;

  /// Column **ids** ([MatrixColumn.moveId] of [matrix]'s move columns — the
  /// pinned formation column is never hideable) that the caller has hidden
  /// from view (#669). Keyed by id, not index (#935), so an app-wide column
  /// reorder can never make a stored index hide the wrong column. Purely a
  /// render-layer filter: [matrix] itself keeps computing debut/collision
  /// analysis over every column, and this table never mutates it — the host
  /// screen owns this set and is the only thing that changes it (via
  /// [onHideColumn] and its own reset control).
  final Set<String> hiddenColumns;

  /// Whether comparable cells show phrase labels alongside priority glyphs,
  /// replacing only ordinary presence checks. Custom/compound glyphs stay.
  final bool showPhrases;

  /// Called with a column's **id** ([MatrixColumn.moveId]) when its hide glyph
  /// is activated. Null (the default) disables the hide affordance's button —
  /// used by callers that only need the read-only matrix (e.g. most existing
  /// tests/embeds).
  final ValueChanged<String>? onHideColumn;

  /// For a matrix over several programs (#2349): the index in [blockLabels]
  /// of the program each row belongs to, aligned to [matrix]'s rows. Each
  /// program's rows are then shown as a labelled block, and no row shows the
  /// single-program section badge ("1st", "2nd"), whose number would run on
  /// from one program to the next. `null` (the default) is one program's
  /// matrix.
  final List<int>? rowBlocks;

  /// Each block's heading (a program's title and date), indexed by
  /// [rowBlocks].
  final List<String> blockLabels;

  static const double columnWidth = 64;
  static const double rowHeaderWidth = 168;

  /// One line of the `bodyMedium` dance title at 1× text.
  static const double rowLineHeight = 20;

  /// A body row holds two title lines and this much padding. Rows and the
  /// column-header strip grow with the text scale — see [rowHeightFor] and
  /// [columnHeaderHeightFor] — so a dance title or move name that fits at 1×
  /// is not clipped at 200% (WCAG 1.4.4, 1.4.10). The row is sized from the
  /// scaled *line*, not by scaling the whole 48dp box, because a nonlinear
  /// system scaler (Android 14+) scales a small font more than a large number.
  static const double rowVerticalPadding = AppSpacing.xs;

  /// A body row's height at 1× text.
  static const double rowHeight = 2 * rowLineHeight + rowVerticalPadding;

  /// One line of the `labelSmall` move header at 1× text.
  static const double headerLineHeight = 16;

  /// The most lines a move header shows before it ellipsizes (and offers its
  /// full text on long-press).
  static const int headerMaxLines = 3;

  /// The row height under the ambient text scale.
  static double rowHeightFor(BuildContext context) =>
      2 * MediaQuery.textScalerOf(context).scale(rowLineHeight) +
      rowVerticalPadding;

  /// The most lines a program block's heading shows before it ellipsizes (and
  /// offers its full text on long-press): two, so a weekend session's title
  /// and its date both fit, where on one line the date was the first thing
  /// cut (pre-release audit finding D1b-07).
  static const int blockHeadingMaxLines = 2;

  /// A program block's heading row (#2349) under the ambient text scale:
  /// [blockHeadingMaxLines] lines of the heading and padding, the same height
  /// in the pinned column and the scrolling body so their rows stay aligned.
  static double blockHeadingHeightFor(BuildContext context) =>
      blockHeadingMaxLines *
          MediaQuery.textScalerOf(context).scale(rowLineHeight) +
      2 * AppSpacing.xs;

  /// The column-header strip's height under the ambient text scale: the full
  /// 48dp hide-column button on top (it does not scale: it is a touch target),
  /// then [headerMaxLines] lines of the scaled label beneath it, so the button
  /// never overlaps the label.
  static double columnHeaderHeightFor(BuildContext context) =>
      kMinInteractiveDimension +
      MediaQuery.textScalerOf(context).scale(headerLineHeight) *
          headerMaxLines +
      AppSpacing.xs * 2;

  /// Width of the pinned **formation** column (#663) — wide enough for
  /// labels like "Becket (CCW)" without wrapping badly, but narrower than
  /// [rowHeaderWidth] since it never carries the ALT/half badges.
  static const double formationColumnWidth = 112;

  @override
  State<ProgramMatrixTable> createState() => _ProgramMatrixTableState();
}

class _ProgramMatrixTableState extends State<ProgramMatrixTable> {
  final _bodyH = ScrollController();
  final _headerH = ScrollController();
  final _headerV = ScrollController();

  @override
  void initState() {
    super.initState();
    _bodyH.addListener(_syncH);
    // The scroll-edge cues (#662) read `_bodyH`'s metrics to decide whether
    // more columns are off-screen, but `_bodyH` only attaches to its
    // `Scrollable` partway through the very first build — too late for that
    // same build's `AnimatedBuilder`s to see it. Force one extra rebuild
    // right after the first frame so the cues pick up accurate metrics as
    // soon as they're available.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  void _syncH() {
    if (_headerH.hasClients && _headerH.offset != _bodyH.offset) {
      _headerH.jumpTo(_bodyH.offset);
    }
  }

  /// Keeps the pinned row headers level with the body's vertical scroll.
  /// Only the body's own vertical scroll counts: the horizontal one below it
  /// reports at a greater depth.
  bool _syncV(ScrollUpdateNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    final offset = notification.metrics.pixels;
    if (_headerV.hasClients && _headerV.offset != offset) {
      _headerV.jumpTo(offset);
    }
    return false;
  }

  @override
  void dispose() {
    _bodyH.dispose();
    _headerH.dispose();
    _headerV.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final matrix = widget.matrix;
    assert(
      widget.rowBlocks == null ||
          widget.rowBlocks!.length == matrix.rows.length,
      'rowBlocks must be aligned to the matrix rows',
    );

    if (matrix.isEmpty) {
      return _EmptyState(omittedFreeTextCount: widget.omittedFreeTextCount);
    }

    final labels = [
      for (final c in matrix.columns)
        matrixColumnLabel(
          c,
          widget.taxonomy,
          widget.dialectForColumn?.call(c) ?? widget.dialect,
          config: widget.config,
        ),
    ];
    final visibleRows = [
      for (var r = 0; r < matrix.rows.length; r++)
        if (widget.showAlternates || !_isAlternateRow(r)) r,
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        // At a 360dp phone width the grid reserves [rowHeaderWidth] (168) for
        // the pinned dance column, leaving room for only ~3 move columns: too
        // few to read which moves repeat across the set without scrolling the
        // whole grid. The compact view shows that directly, grouped by move.
        final compact = constraints.maxWidth < AppBreakpoints.compact;
        // The compact view drops columns no dance actually uses (e.g. the
        // always-emitted swing baseline), so its announced move count is the
        // number of columns actually shown — keeping the semantics label
        // accurate for assistive tech. Both views also exclude columns the
        // caller has hidden (#669): a hidden column isn't part of what's on
        // screen, so it shouldn't be part of the announced count either.
        final moveCount = compact
            ? _presentColumnCount(matrix, visibleRows, widget.hiddenColumns)
            : _visibleColumnCount(matrix, widget.hiddenColumns);
        final content = compact
            ? _CompactMatrix(
                matrix: matrix,
                labels: labels,
                altDanceIds: widget.altDanceIds,
                altRowIndices: widget.altRowIndices,
                visibleRows: visibleRows,
                hiddenColumns: widget.hiddenColumns,
                showPhrases: widget.showPhrases,
                formationLabelBuilder: widget.formationLabelBuilder,
                blockLabelOf: _blockLabelOf,
              )
            : _wideTable(labels, visibleRows);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The legend scrolls away with the matrix rather than staying
            // pinned above it (#3152 F-18): at the largest text sizes it is
            // taller than a phone's Matrix tab, and pinned it left the matrix
            // no room at all. At rest it sits where it always has; scrolling
            // the matrix (either view) first scrolls the legend away, then
            // the matrix itself.
            Expanded(
              child: NestedScrollView(
                key: const ValueKey('program-matrix-scroll'),
                headerSliverBuilder: (context, _) => [
                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Legend(
                          collisionMode: matrix.collisionMode,
                          noFigures: visibleRows.any(
                            (r) => _hasNoFigures(matrix.rows[r]),
                          ),
                        ),
                        const Divider(height: 1, thickness: 1),
                      ],
                    ),
                  ),
                ],
                body: Semantics(
                  container: true,
                  label: l10n.programsMatrixSemanticLabel(
                    visibleRows.length,
                    moveCount,
                  ),
                  child: content,
                ),
              ),
            ),
            if (widget.omittedFreeTextCount > 0)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Text(
                  l10n.programsMatrixOmittedCaption(
                    widget.omittedFreeTextCount,
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  /// The block heading of [rowIndex]'s program, or `null` on one program's
  /// matrix ([ProgramMatrixTable.rowBlocks]).
  String? _blockLabelOf(int rowIndex) {
    final blocks = widget.rowBlocks;
    if (blocks == null) return null;
    final block = blocks[rowIndex];
    return block < widget.blockLabels.length ? widget.blockLabels[block] : '';
  }

  /// Whether a block heading goes above [visibleRows]`[i]`: its program
  /// differs from the row shown above it's.
  bool _startsBlock(List<int> visibleRows, int i) {
    final blocks = widget.rowBlocks;
    if (blocks == null) return false;
    return i == 0 || blocks[visibleRows[i]] != blocks[visibleRows[i - 1]];
  }

  bool _isAlternateRow(int rowIndex) {
    final explicitIndexes = widget.altRowIndices;
    return explicitIndexes != null
        ? explicitIndexes.contains(rowIndex)
        : widget.altDanceIds.contains(widget.matrix.rows[rowIndex].danceId);
  }

  /// The full four-quadrant scrolling grid (corner / pinned column headers /
  /// pinned row headers / two-axis scrolling body) used at tablet and desktop
  /// widths. Below [AppBreakpoints.compact] it is replaced by
  /// [_CompactMatrix].
  Widget _wideTable(List<String> labels, List<int> visibleRows) {
    final matrix = widget.matrix;
    final rowHeights = {for (final r in visibleRows) r: _rowHeightFor(r)};
    final table = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top strip: corner + pinned formation column header + horizontally-
        // scrolling move column headers.
        Row(
          children: [
            _Corner(),
            const _FormationColumnHeader(),
            Expanded(
              child: Stack(
                children: [
                  SingleChildScrollView(
                    controller: _headerH,
                    scrollDirection: Axis.horizontal,
                    physics: const NeverScrollableScrollPhysics(),
                    child: Row(
                      children: [
                        for (var c = 0; c < matrix.columns.length; c++)
                          if (!widget.hiddenColumns.contains(
                            matrix.columns[c].moveId,
                          ))
                            _HideableColumnHeader(
                              label: labels[c],
                              columnIndex: c,
                              onHide: widget.onHideColumn == null
                                  ? null
                                  : () => widget.onHideColumn!(
                                      matrix.columns[c].moveId,
                                    ),
                            ),
                      ],
                    ),
                  ),
                  // Decorative edge cues so callers can tell there are more
                  // columns off-screen (#662) — the pinned header strip has
                  // no scrollbar of its own (it's `NeverScrollableScrollPhysics`,
                  // mirrored from the body via `_syncH`), unlike the body,
                  // which already shows a native `Scrollbar`. Purely visual:
                  // the semantic table structure (row/column `Semantics`
                  // headers) already conveys the full column set to
                  // assistive tech, so these are `ExcludeSemantics`.
                  _HeaderScrollCue(
                    controller: _bodyH,
                    alignment: Alignment.centerLeft,
                    cueKey: const ValueKey('program-matrix-header-scroll-left'),
                  ),
                  _HeaderScrollCue(
                    controller: _bodyH,
                    alignment: Alignment.centerRight,
                    cueKey: const ValueKey(
                      'program-matrix-header-scroll-right',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const Divider(height: 1, thickness: 1),
        // Body strip: pinned row headers + pinned formation column + two-axis
        // scrolling cells.
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SingleChildScrollView(
                controller: _headerV,
                physics: const NeverScrollableScrollPhysics(),
                child: Column(
                  children: [
                    for (var i = 0; i < visibleRows.length; i++) ...[
                      if (_startsBlock(visibleRows, i))
                        _BlockHeading(label: _blockLabelOf(visibleRows[i])!),
                      Row(
                        children: [
                          _RowHeader(
                            height: rowHeights[visibleRows[i]]!,
                            title: matrix.rows[visibleRows[i]].title,
                            noFigures: _hasNoFigures(
                              matrix.rows[visibleRows[i]],
                            ),
                            program: _blockLabelOf(visibleRows[i]),
                            isAlt: _isAlternateRow(visibleRows[i]),
                            section: widget.rowBlocks == null
                                ? matrix.rows[visibleRows[i]].section
                                : null,
                          ),
                          _FormationCell(
                            height: rowHeights[visibleRows[i]]!,
                            danceTitle: matrix.rows[visibleRows[i]].title,
                            formation: matrix.rows[visibleRows[i]].formation,
                            label:
                                widget.formationLabelBuilder?.call(
                                  matrix.rows[visibleRows[i]],
                                ) ??
                                formationLabel(
                                  AppLocalizations.of(context),
                                  matrix.rows[visibleRows[i]].formation,
                                ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const VerticalDivider(width: 1, thickness: 1),
              Expanded(
                // The vertical body is the inner scroll of the table's
                // NestedScrollView (the primary controller), so a drag
                // scrolls the legend away first; the pinned row headers
                // follow it through [_syncV].
                child: NotificationListener<ScrollUpdateNotification>(
                  onNotification: _syncV,
                  child: Scrollbar(
                    child: SingleChildScrollView(
                      primary: true,
                      child: Scrollbar(
                        controller: _bodyH,
                        child: SingleChildScrollView(
                          key: const ValueKey('program-matrix-body-h-scroll'),
                          controller: _bodyH,
                          scrollDirection: Axis.horizontal,
                          child: Column(
                            children: [
                              for (var i = 0; i < visibleRows.length; i++)
                                for (final r in [visibleRows[i]]) ...[
                                  if (_startsBlock(visibleRows, i))
                                    ExcludeSemantics(
                                      child: SizedBox(
                                        height:
                                            ProgramMatrixTable.blockHeadingHeightFor(
                                              context,
                                            ),
                                        width:
                                            ProgramMatrixTable.columnWidth *
                                            _visibleColumnCount(
                                              matrix,
                                              widget.hiddenColumns,
                                            ),
                                      ),
                                    ),
                                  Row(
                                    children: [
                                      for (
                                        var c = 0;
                                        c < matrix.columns.length;
                                        c++
                                      )
                                        if (!widget.hiddenColumns.contains(
                                          matrix.columns[c].moveId,
                                        ))
                                          _Cell(
                                            height: rowHeights[r]!,
                                            danceTitle: matrix.rows[r].title,
                                            noFigures: _hasNoFigures(
                                              matrix.rows[r],
                                            ),
                                            moveLabel: labels[c],
                                            present: matrix.isPresent(r, c),
                                            first: matrix.isFirst(r, c),
                                            programDebut: matrix.isProgramDebut(
                                              r,
                                              c,
                                            ),
                                            collision: matrix.isCollision(r, c),
                                            collisionMode: matrix.collisionMode,
                                            phraseLabels: _phraseLabelsForCell(
                                              matrix,
                                              r,
                                              c,
                                            ),
                                            showPhrases: widget.showPhrases,
                                          ),
                                    ],
                                  ),
                                ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
    // The table's NestedScrollView gives it the height the legend leaves,
    // which grows as the legend scrolls away (#3152 F-18). At the largest
    // text sizes that can be less than the pinned header strip and a row:
    // the table then keeps that much, and what doesn't fit yet is cut off
    // until the legend has scrolled out of the way. One widget shape at
    // every height, so crossing the minimum mid-scroll keeps the table's
    // state (its sideways scroll, the drag in progress) rather than
    // rebuilding it.
    final minHeight =
        ProgramMatrixTable.columnHeaderHeightFor(context) +
        1 +
        ProgramMatrixTable.rowHeightFor(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = math.max(constraints.maxHeight, minHeight);
        return ClipRect(
          child: OverflowBox(
            alignment: Alignment.topCenter,
            minHeight: height,
            maxHeight: height,
            child: table,
          ),
        );
      },
    );
  }

  double _rowHeightFor(int row) {
    var height = ProgramMatrixTable.rowHeightFor(context);
    if (!widget.showPhrases) return height;
    for (var c = 0; c < widget.matrix.columns.length; c++) {
      if (widget.hiddenColumns.contains(widget.matrix.columns[c].moveId)) {
        continue;
      }
      final phrases = _phraseLabelsForCell(widget.matrix, row, c);
      if (phrases.isEmpty) continue;
      final painter =
          TextPainter(
            text: TextSpan(
              text: phrases.join(', '),
              style: Theme.of(context).textTheme.labelSmall,
            ),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout(
            maxWidth: ProgramMatrixTable.columnWidth - 2 * AppSpacing.xxs - 0.5,
          );
      // Reserve the largest priority icon above the full, wrapping phrase list.
      final needed = painter.height + 20 + 2 + 2 * AppSpacing.xxs + 0.5;
      painter.dispose();
      if (needed > height) height = needed;
    }
    return height;
  }
}

/// Decorative edge cue shown over the pinned column-header strip when there
/// are more columns off-screen in [alignment]'s direction (#662): a gradient
/// fade paired with a chevron, so the cue never relies on colour/opacity
/// alone (WCAG 1.4.1).
///
/// The header strip itself is `NeverScrollableScrollPhysics` — it only
/// mirrors the body's scroll offset (`_syncH`) — so [controller] is always
/// the *body*'s horizontal `ScrollController`, the single source of truth
/// for how much content is off to either side.
class _HeaderScrollCue extends StatelessWidget {
  const _HeaderScrollCue({
    required this.controller,
    required this.alignment,
    required this.cueKey,
  });

  final ScrollController controller;

  /// [Alignment.centerLeft] or [Alignment.centerRight].
  final Alignment alignment;

  /// Applied only to the visible (overflowing) subtree, so tests can assert
  /// on presence/absence directly instead of on this wrapper widget (which
  /// always exists, whether or not the cue is currently showing).
  final Key cueKey;

  static const double _width = 28;

  bool get _isLeft => alignment == Alignment.centerLeft;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final visible =
            controller.hasClients &&
            (_isLeft
                ? controller.position.extentBefore > 0.5
                : controller.position.extentAfter > 0.5);
        if (!visible) {
          return const SizedBox.shrink();
        }
        final theme = Theme.of(context);
        final base = theme.colorScheme.surfaceContainerHighest;
        return Positioned(
          left: _isLeft ? 0 : null,
          right: _isLeft ? null : 0,
          top: 0,
          bottom: 0,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: Container(
                key: cueKey,
                width: _width,
                alignment: alignment,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: _isLeft
                        ? Alignment.centerLeft
                        : Alignment.centerRight,
                    end: _isLeft ? Alignment.centerRight : Alignment.centerLeft,
                    colors: [base, base.withValues(alpha: 0)],
                  ),
                ),
                child: Icon(
                  _isLeft ? Icons.chevron_left : Icons.chevron_right,
                  size: 16,
                  color: theme.colorScheme.onSurfaceVariant.withValues(
                    alpha: 0.7,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Corner extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    width: ProgramMatrixTable.rowHeaderWidth,
    height: ProgramMatrixTable.columnHeaderHeightFor(context),
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
  );
}

/// Header for the pinned **formation** column (#663) — a fixed-width sibling
/// of [_Corner], sitting before the horizontally-scrolling move-header strip
/// so it never interacts with that strip's #662 scroll cues. Deliberately
/// plain (no per-formation colour, `Semantics` label only, no `Tooltip`)
/// matching the rest of the header row.
class _FormationColumnHeader extends StatelessWidget {
  const _FormationColumnHeader();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      header: true,
      label: l10n.programsMatrixFormationColumnHeader,
      excludeSemantics: true,
      child: Container(
        width: ProgramMatrixTable.formationColumnWidth,
        height: ProgramMatrixTable.columnHeaderHeightFor(context),
        alignment: Alignment.bottomCenter,
        color: theme.colorScheme.surfaceContainerHighest,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xs,
        ),
        child: _FullTextOnLongPress(
          text: l10n.programsMatrixFormationColumnHeader,
          textAlign: TextAlign.center,
          maxLines: 2,
          style: theme.textTheme.labelSmall,
        ),
      ),
    );
  }
}

class _ColumnHeader extends StatelessWidget {
  const _ColumnHeader({required this.label, this.topInset = 0});

  final String label;

  /// Space kept clear at the top for a control drawn over the header.
  final double topInset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      header: true,
      label: l10n.programsMatrixMoveHeaderSemantic(label),
      excludeSemantics: true,
      child: Container(
        width: ProgramMatrixTable.columnWidth,
        height: ProgramMatrixTable.columnHeaderHeightFor(context),
        alignment: Alignment.bottomCenter,
        color: theme.colorScheme.surfaceContainerHighest,
        padding: EdgeInsets.only(
          left: AppSpacing.xxxs,
          right: AppSpacing.xxxs,
          top: topInset,
          bottom: AppSpacing.xs,
        ),
        child: _FullTextOnLongPress(
          text: label,
          textAlign: TextAlign.center,
          maxLines: ProgramMatrixTable.headerMaxLines,
          style: theme.textTheme.labelSmall,
        ),
      ),
    );
  }
}

/// Wraps a [_ColumnHeader] with a hide affordance (#669): an eye glyph that
/// hides the column from the matrix view (the underlying [matrix] analysis is
/// untouched — see [ProgramMatrixTable.hiddenColumns]).
///
/// The glyph is always present, focusable and hit-testable (`onHide` — when
/// non-null — is wired regardless of hover or focus state) and always drawn at
/// full opacity in `onSurfaceVariant`: a dimmed resting state fell to about 2:1
/// against the header, below the 3:1 a control's icon needs. This mirrors
/// #662's decision to keep `_ColumnHeader` itself tooltip-free — the button's
/// own label comes from [AppLocalizations.programsMatrixHideColumnSemantic],
/// exposed as its `Semantics`/tooltip text, not a second header tooltip.
class _HideableColumnHeader extends StatelessWidget {
  const _HideableColumnHeader({
    required this.label,
    required this.columnIndex,
    required this.onHide,
  });

  /// The full Material touch target. The glyph sits in the header's top-right
  /// corner and the label starts beneath it, so a three-line label is never
  /// covered by the button, at any text size.
  static const double _glyphSize = kMinInteractiveDimension;

  final String label;
  final int columnIndex;
  final VoidCallback? onHide;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        _ColumnHeader(label: label, topInset: _glyphSize),
        Positioned(
          top: 0,
          right: 0,
          child: SizedBox(
            width: _glyphSize,
            height: _glyphSize,
            child: IconButton(
              key: ValueKey('program-matrix-hide-column-$columnIndex'),
              icon: const Icon(Icons.visibility_off_outlined),
              iconSize: 14,
              style: iconButtonStyleIn(
                Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              tooltip: l10n.programsMatrixHideColumnSemantic(label),
              padding: EdgeInsets.zero,
              onPressed: onHide == null ? null : () => onHide!(),
            ),
          ),
        ),
      ],
    );
  }
}

/// Header or row text that ellipsizes, with the full text a long-press away.
///
/// The matrix has a deliberate no-tooltip policy for its headers (a hover
/// tooltip over a pinned, scrolling strip fights the scroll), so this is the
/// way to read a clipped dance title or move name. It only claims the gesture
/// when the text really is cut off. Screen readers already get the full text
/// from the header's own semantics label.
class _FullTextOnLongPress extends StatelessWidget {
  const _FullTextOnLongPress({
    required this.text,
    required this.maxLines,
    required this.style,
    this.textAlign,
  });

  final String text;
  final int maxLines;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final shown = Text(
      text,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textAlign: textAlign ?? TextAlign.start,
          textDirection: direction,
          textScaler: scaler,
          maxLines: maxLines,
        )..layout(maxWidth: constraints.maxWidth);
        final truncated = painter.didExceedMaxLines;
        painter.dispose();
        if (!truncated) return shown;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPress: () => showDialog<void>(
            context: context,
            animationStyle: AppMotion.styleFor(context),
            builder: (dialogContext) => AlertDialog(
              content: SelectableText(text),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(AppLocalizations.of(dialogContext).commonClose),
                ),
              ],
            ),
          ),
          child: shown,
        );
      },
    );
  }
}

/// A program block's heading on a matrix over several programs (#2349): the
/// program's title and date across the pinned dance and formation columns, in
/// up to [ProgramMatrixTable.blockHeadingMaxLines] lines with the full label a
/// long-press away when even that cuts it, and a header to assistive
/// technology. The body beside it is an empty strip of the same height
/// ([ProgramMatrixTable.blockHeadingHeightFor]).
class _BlockHeading extends StatelessWidget {
  const _BlockHeading({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      label: label,
      excludeSemantics: true,
      child: Container(
        key: const ValueKey('program-matrix-block-heading'),
        width:
            ProgramMatrixTable.rowHeaderWidth +
            ProgramMatrixTable.formationColumnWidth,
        height: ProgramMatrixTable.blockHeadingHeightFor(context),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        alignment: AlignmentDirectional.centerStart,
        color: theme.colorScheme.secondaryContainer,
        child: Row(
          children: [
            Icon(
              Icons.event_note_outlined,
              size: 16,
              color: theme.colorScheme.onSecondaryContainer,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _FullTextOnLongPress(
                text: label,
                maxLines: ProgramMatrixTable.blockHeadingMaxLines,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onSecondaryContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RowHeader extends StatelessWidget {
  const _RowHeader({
    required this.height,
    required this.title,
    required this.noFigures,
    required this.isAlt,
    this.section,
    this.program,
  });

  final String title;
  final double height;
  final bool isAlt;
  final int? section;

  /// Whether the dance has no structured figures ([_hasNoFigures]), which
  /// the header announces; its cells carry the visible mark.
  final bool noFigures;

  /// The program the row belongs to, on a matrix over several programs
  /// (#2349): announced with the title, since the block heading is read once.
  final String? program;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final sectionValue = section;
    final sectionLabel = sectionValue == null
        ? 'none'
        : _localizedSectionLabel(l10n, sectionValue);
    final rowLabel = l10n.programsMatrixSectionRowHeaderSemantic(
      program == null
          ? title
          : l10n.programsCombinedRowInProgram(title, program!),
      isAlt ? 'yes' : 'no',
      sectionLabel,
    );
    return Semantics(
      header: true,
      label: noFigures ? l10n.programsMatrixRowNoFigures(rowLabel) : rowLabel,
      excludeSemantics: true,
      child: Container(
        width: ProgramMatrixTable.rowHeaderWidth,
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        alignment: Alignment.centerLeft,
        color: theme.colorScheme.surfaceContainerHighest,
        child: Row(
          children: [
            if (isAlt) ...[
              Icon(
                Icons.alt_route,
                size: 16,
                color: theme.colorScheme.secondary,
              ),
              const SizedBox(width: 4),
              Text(l10n.programsAltOrdinal, style: theme.textTheme.labelSmall),
              const SizedBox(width: 6),
            ],
            if (section != null) ...[
              _SectionBadge(section: section!),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: _FullTextOnLongPress(
                text: title,
                maxLines: 2,
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The pinned per-dance **formation** cell (#663) — a fixed-width sibling of
/// [_RowHeader], always visible alongside the dance title regardless of how
/// far the move columns are scrolled (the whole point: spotting too many
/// non-improper formations in a row shouldn't require scrolling). Deliberately
/// plain (icon + text, no [FormationColorsScope] tint) since the issue chose
/// a dedicated column over colour-coding as the primary signal.
class _FormationCell extends StatelessWidget {
  const _FormationCell({
    required this.height,
    required this.danceTitle,
    required this.formation,
    required this.label,
  });

  final String danceTitle;
  final double height;
  final Formation formation;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      label: l10n.programsMatrixFormationSemantic(danceTitle, label),
      excludeSemantics: true,
      child: Container(
        width: ProgramMatrixTable.formationColumnWidth,
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        alignment: Alignment.centerLeft,
        color: theme.colorScheme.surfaceContainerHighest,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(formationIcon, size: 15, color: theme.colorScheme.onSurface),
            const SizedBox(width: 4),
            Expanded(
              child: _FullTextOnLongPress(
                text: label,
                maxLines: 2,
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A numbered program-section badge. Conveys the section with **icon + text**,
/// never colour alone (WCAG 1.4.1); the surrounding [_RowHeader]/[_DanceChip]
/// owns the screen-reader phrasing, so this badge excludes its own semantics.
class _SectionBadge extends StatelessWidget {
  const _SectionBadge({required this.section});

  final int section;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xxs,
          vertical: AppSpacing.xxxs,
        ),
        decoration: BoxDecoration(
          color: theme.colorScheme.tertiaryContainer,
          borderRadius: AppShapes.borderRadiusSmall,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _sectionIcon(section),
              size: 13,
              color: theme.colorScheme.onTertiaryContainer,
            ),
            const SizedBox(width: 2),
            Text(
              _localizedSectionLabel(l10n, section),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onTertiaryContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _localizedSectionLabel(AppLocalizations l10n, int section) =>
    l10n.programsMatrixSectionShort('s$section', '$section');

IconData _sectionIcon(int section) => switch (section) {
  1 => Icons.looks_one_outlined,
  2 => Icons.looks_two_outlined,
  3 => Icons.looks_3_outlined,
  4 => Icons.looks_4_outlined,
  5 => Icons.looks_5_outlined,
  6 => Icons.looks_6_outlined,
  _ => Icons.tag_outlined,
};

class _Cell extends StatelessWidget {
  const _Cell({
    required this.height,
    required this.danceTitle,
    this.noFigures = false,
    required this.moveLabel,
    required this.present,
    required this.first,
    required this.programDebut,
    required this.collision,
    required this.collisionMode,
    required this.phraseLabels,
    required this.showPhrases,
  });

  final String danceTitle;
  final double height;
  final String moveLabel;

  /// The dance has no structured figures: the cell shows [_NoFiguresMark]
  /// and says so, rather than "not present" (#3121 F9).
  final bool noFigures;
  final bool present;
  final bool first;
  final bool programDebut;
  final bool collision;
  final MatrixCollisionMode collisionMode;
  final List<String> phraseLabels;
  final bool showPhrases;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    Widget? mark;
    if (collision) {
      // Same-figure collision with a strictly-adjacent dance (issue #962: the
      // exact rule depends on the matrix's collisionMode): a shape-distinct
      // alert (never colour alone) that takes precedence over the
      // debut/first highlights — it's the signal a caller must notice.
      mark = Icon(Icons.report, size: 20, color: theme.colorScheme.error);
    } else if (programDebut) {
      // Program debut: distinct SHAPE (star) + text, not colour alone.
      mark = Icon(Icons.star, size: 20, color: theme.colorScheme.primary);
    } else if (first) {
      // Dance's opening figure: a shape-distinct flag (not the star) + text.
      mark = Icon(
        Icons.flag_outlined,
        size: 18,
        color: theme.colorScheme.secondary,
      );
    } else if (present) {
      mark = Icon(Icons.check, size: 18, color: theme.colorScheme.onSurface);
    } else if (noFigures) {
      mark = const _NoFiguresMark();
    }
    final phraseText = phraseLabels.join(', ');
    final phraseMode = showPhrases && phraseLabels.isNotEmpty;

    return Semantics(
      label: noFigures
          ? l10n.programsMatrixCellNoFiguresSemantic(danceTitle, moveLabel)
          : l10n.programsMatrixCellSemantic(
              danceTitle,
              moveLabel,
              present ? 'yes' : 'no',
              phraseMode ? phraseText : 'none',
              _collisionSemanticsArg(collision, collisionMode),
              programDebut ? 'yes' : 'no',
              first ? 'yes' : 'no',
            ),
      excludeSemantics: true,
      child: Container(
        width: ProgramMatrixTable.columnWidth,
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: collision
              ? theme.colorScheme.errorContainer.withValues(alpha: 0.4)
              : programDebut
              ? theme.colorScheme.primaryContainer.withValues(alpha: 0.4)
              : first
              ? theme.colorScheme.secondaryContainer.withValues(alpha: 0.3)
              : null,
          border: Border(
            right: BorderSide(color: theme.dividerColor, width: 0.5),
            bottom: BorderSide(color: theme.dividerColor, width: 0.5),
          ),
        ),
        child: phraseMode
            ? Padding(
                padding: const EdgeInsets.all(AppSpacing.xxs),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (collision || programDebut || first) ...[
                      mark!,
                      const SizedBox(height: 2),
                    ],
                    Text(
                      phraseText,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              )
            : mark,
      ),
    );
  }
}

/// Semantics phrasing shared by the grid and compact views is modelled directly
/// in the `programsMatrixCellSemantic` ICU message (a single message with
/// select branches for present / introduced-here / dance's-first-figure), so no
/// fragment concatenation happens in Dart.
///
/// The `collision` argument for `programsMatrixCellSemantic` (issue #962): the
/// ICU message needs to say WHICH collision rule fired, not merely that one
/// did, since the two modes describe genuinely different situations. `'other'`
/// (the message's default/no-match arm) covers "no collision".
String _collisionSemanticsArg(bool collision, MatrixCollisionMode mode) {
  if (!collision) return 'other';
  return mode == MatrixCollisionMode.exactBeats ? 'beats' : 'phrase';
}

List<String> _phraseLabelsForCell(ProgramMatrix matrix, int row, int column) {
  final kind = matrix.columns[column].kind;
  if (kind == MatrixColumnKind.custom || kind == MatrixColumnKind.compound) {
    return const [];
  }
  final labels =
      matrix.rows[row].phraseLabelsByMove[matrix.columns[column].moveId];
  if (labels == null || labels.isEmpty) return const [];
  return labels.toList()..sort();
}

class _CompactMatrix extends StatelessWidget {
  const _CompactMatrix({
    required this.matrix,
    required this.labels,
    required this.altDanceIds,
    required this.visibleRows,
    this.altRowIndices,
    this.formationLabelBuilder,
    this.hiddenColumns = const {},
    required this.showPhrases,
    required this.blockLabelOf,
  });

  /// The program heading of a row on a matrix over several programs, or
  /// `null` ([ProgramMatrixTable.rowBlocks]).
  final String? Function(int row) blockLabelOf;

  final ProgramMatrix matrix;
  final List<String> labels;
  final Set<String> altDanceIds;
  final Set<int>? altRowIndices;
  final List<int> visibleRows;
  final String Function(MatrixRow row)? formationLabelBuilder;

  /// Columns hidden by the caller (#669) — see
  /// [ProgramMatrixTable.hiddenColumns]. Keyed by [MatrixColumn.moveId]. The
  /// compact view has no per-column hide UI of its own (no header row to
  /// hover/tap), but it still respects a hidden set supplied from the wide
  /// view/host so a column stays hidden consistently across breakpoints.
  final Set<String> hiddenColumns;
  final bool showPhrases;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final total = visibleRows.length;

    // Group present moves into those shared across dances (the core insight)
    // and those used just once. Columns with zero present dances (e.g. the
    // always-emitted partner/neighbor swing baseline when no dance swings that
    // role) are dropped — an unused move isn't part of "the set's moves".
    final repeated = <_MoveSummary>[];
    final singles = <_MoveSummary>[];
    for (var c = 0; c < matrix.columns.length; c++) {
      if (hiddenColumns.contains(matrix.columns[c].moveId)) continue;
      final dances = <_DanceUse>[];
      for (final r in visibleRows) {
        if (matrix.isPresent(r, c)) {
          dances.add(
            _DanceUse(
              title: matrix.rows[r].title,
              first: matrix.isFirst(r, c),
              programDebut: matrix.isProgramDebut(r, c),
              collision: matrix.isCollision(r, c),
              isAlt: altRowIndices != null
                  ? altRowIndices!.contains(r)
                  : altDanceIds.contains(matrix.rows[r].danceId),
              program: blockLabelOf(r),
              section: blockLabelOf(r) == null ? matrix.rows[r].section : null,
              row: matrix.rows[r],
              phraseLabels: _phraseLabelsForCell(matrix, r, c),
            ),
          );
        }
      }
      if (dances.isEmpty) continue;
      final summary = _MoveSummary(label: labels[c], order: c, dances: dances);
      (dances.length >= 2 ? repeated : singles).add(summary);
    }
    // Most-repeated first; ties keep taxonomy column order (deterministic).
    repeated.sort((a, b) {
      final byCount = b.dances.length.compareTo(a.dances.length);
      return byCount != 0 ? byCount : a.order.compareTo(b.order);
    });

    final children = <Widget>[];
    if (repeated.isEmpty && singles.isEmpty) {
      // Dances exist but carry no comparable moves (e.g. only figure-less
      // dances, whose sole columns are the unused swing baseline). Say so
      // plainly rather than implying a move list that isn't there.
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Text(
            l10n.programsMatrixNoComparableMoves,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    } else {
      if (repeated.isNotEmpty) {
        children.add(
          _SectionHeader(label: l10n.programsMatrixRepeatedMovesHeader),
        );
        children.add(
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.xxxs,
              bottom: AppSpacing.xxs,
            ),
            child: Text(
              l10n.programsMatrixRepeatedMovesSubtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        );
        for (final m in repeated) {
          children.add(
            _MoveCard(
              summary: m,
              total: total,
              collisionMode: matrix.collisionMode,
              showPhrases: showPhrases,
              formationLabelBuilder: formationLabelBuilder,
            ),
          );
        }
      } else {
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Text(
              l10n.programsMatrixNoRepeatsNote,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        );
      }

      if (singles.isNotEmpty) {
        children.add(_SectionHeader(label: l10n.programsMatrixUsedOnceHeader));
        for (final m in singles) {
          children.add(
            _MoveCard(
              summary: m,
              total: total,
              collisionMode: matrix.collisionMode,
              showPhrases: showPhrases,
              formationLabelBuilder: formationLabelBuilder,
            ),
          );
        }
      }
    }

    // Dances with no structured figures are in no move's card, so they are
    // listed on their own rather than silently left out (#3121 F9).
    final untranscribed = [
      for (final r in visibleRows)
        if (_hasNoFigures(matrix.rows[r])) r,
    ];
    if (untranscribed.isNotEmpty) {
      children.add(_SectionHeader(label: l10n.programsMatrixLegendNoFigures));
      for (final r in untranscribed) {
        final title = blockLabelOf(r) == null
            ? matrix.rows[r].title
            : l10n.programsCombinedRowInProgram(
                matrix.rows[r].title,
                blockLabelOf(r)!,
              );
        final isAlt = altRowIndices != null
            ? altRowIndices!.contains(r)
            : altDanceIds.contains(matrix.rows[r].danceId);
        final section = blockLabelOf(r) == null ? matrix.rows[r].section : null;
        children.add(
          Semantics(
            label: l10n.programsMatrixRowNoFigures(
              l10n.programsMatrixSectionRowHeaderSemantic(
                title,
                isAlt ? 'yes' : 'no',
                section == null
                    ? 'none'
                    : _localizedSectionLabel(l10n, section),
              ),
            ),
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxxs),
              child: Row(
                children: [
                  const _NoFiguresMark(),
                  const SizedBox(width: AppSpacing.xs),
                  if (isAlt) ...[
                    Text(
                      l10n.programsAltOrdinal,
                      style: theme.textTheme.labelSmall,
                    ),
                    const SizedBox(width: 6),
                  ],
                  if (section != null) ...[
                    _SectionBadge(section: section),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Text(title, style: theme.textTheme.bodyMedium),
                  ),
                ],
              ),
            ),
          ),
        );
      }
    }

    // The inner scroll of the table's NestedScrollView, so a drag scrolls
    // the legend away first ([ProgramMatrixTable]'s build). The scroll view
    // would adopt that primary controller anyway (NestedScrollView offers it
    // on every platform); `primary` says so.
    return SingleChildScrollView(
      primary: true,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

/// Number of matrix columns present in at least one dance — the move count the
/// compact view actually renders (it drops columns no dance uses). Also
/// excludes any [hiddenColumns] (#669), so the announced count matches what's
/// actually rendered.
int _presentColumnCount(
  ProgramMatrix matrix,
  List<int> visibleRows,
  Set<String> hiddenColumns,
) {
  var count = 0;
  for (var c = 0; c < matrix.columns.length; c++) {
    if (hiddenColumns.contains(matrix.columns[c].moveId)) continue;
    for (final r in visibleRows) {
      if (matrix.isPresent(r, c)) {
        count++;
        break;
      }
    }
  }
  return count;
}

/// Number of matrix columns the wide grid actually renders — every column
/// except those in [hiddenColumns] (#669). Unlike [_presentColumnCount], the
/// wide grid shows every column regardless of whether any dance uses it, so
/// this doesn't check presence — only the hidden set.
int _visibleColumnCount(ProgramMatrix matrix, Set<String> hiddenColumns) {
  var count = 0;
  for (var c = 0; c < matrix.columns.length; c++) {
    if (!hiddenColumns.contains(matrix.columns[c].moveId)) count++;
  }
  return count;
}

/// Per-move roll-up for the compact view: the move's label, its stable column
/// [order] (for deterministic tie-breaking), and the dances that use it.
class _MoveSummary {
  _MoveSummary({
    required this.label,
    required this.order,
    required this.dances,
  });

  final String label;
  final int order;
  final List<_DanceUse> dances;
}

/// A single dance's use of a move: its title, whether the move is that dance's
/// FIRST figure, whether this is the move's program debut (mirrors the grid's
/// two highlights), and whether the dance is an alternate slot (mirrors the
/// grid's ALT row badge).
class _DanceUse {
  _DanceUse({
    required this.title,
    required this.first,
    required this.programDebut,
    required this.collision,
    required this.isAlt,
    required this.row,
    this.section,
    this.program,
    this.phraseLabels = const [],
  });

  /// The row's program, on a matrix over several programs (#2349).
  final String? program;

  final String title;
  final bool first;
  final bool programDebut;
  final bool collision;
  final bool isAlt;
  final int? section;

  /// The dance's matrix row, for its formation (#663), mirrored from the wide
  /// grid's pinned formation column since the compact view has no per-row
  /// slot to pin one to — it rides on [_DanceChip] instead, like ALT/section
  /// already do.
  final MatrixRow row;

  Formation get formation => row.formation;
  final List<String> phraseLabels;
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(
        top: AppSpacing.sm,
        bottom: AppSpacing.xxxs,
      ),
      child: Semantics(
        header: true,
        child: Text(
          label,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// One move in the compact view: a header row (move label + "N of M dances"
/// count) over a wrap of the dances that use it. Preserves the grid's table
/// semantics — the header is flagged a semantic header ("Move: label, used in
/// N of M dances") and each dance chip announces "dance, move: present" (plus
/// "introduced here" / "dance's first figure"), matching [_Cell].
class _MoveCard extends StatelessWidget {
  const _MoveCard({
    required this.summary,
    required this.total,
    required this.collisionMode,
    required this.showPhrases,
    this.formationLabelBuilder,
  });

  final _MoveSummary summary;
  final int total;
  final MatrixCollisionMode collisionMode;
  final bool showPhrases;
  final String Function(MatrixRow row)? formationLabelBuilder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final n = summary.dances.length;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            label: l10n.programsMatrixMoveUsedInSemantic(
              summary.label,
              n,
              total,
            ),
            excludeSemantics: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    summary.label,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  l10n.programsMatrixNOfTotal(n, total),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final d in summary.dances)
                _DanceChip(
                  danceTitle: d.title,
                  moveLabel: summary.label,
                  first: d.first,
                  programDebut: d.programDebut,
                  collision: d.collision,
                  collisionMode: collisionMode,
                  showPhrases: showPhrases,
                  phraseLabels: d.phraseLabels,
                  isAlt: d.isAlt,
                  section: d.section,
                  program: d.program,
                  formation: d.formation,
                  formationLabel:
                      formationLabelBuilder?.call(d.row) ??
                      formationLabel(l10n, d.formation),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DanceChip extends StatelessWidget {
  const _DanceChip({
    required this.danceTitle,
    required this.moveLabel,
    required this.first,
    required this.programDebut,
    required this.collision,
    required this.collisionMode,
    required this.showPhrases,
    required this.phraseLabels,
    required this.isAlt,
    required this.formation,
    required this.formationLabel,
    this.section,
    this.program,
  });

  /// The dance's program on a matrix over several programs (#2349), shown
  /// after the title and announced with it.
  final String? program;

  final String danceTitle;
  final String moveLabel;
  final bool first;
  final bool programDebut;
  final bool collision;
  final MatrixCollisionMode collisionMode;
  final bool showPhrases;
  final List<String> phraseLabels;
  final bool isAlt;
  final int? section;
  final Formation formation;
  final String formationLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    // Preserve the grid's ALT and section distinctions, which otherwise live only
    // in the wide row header, so they aren't lost on phones. The qualifier
    // phrasing is modelled as one ICU message (no fragment concatenation).
    final sectionValue = section;
    final sectionLabel = sectionValue == null
        ? 'none'
        : _localizedSectionLabel(l10n, sectionValue);
    final who = l10n.programsMatrixSectionChipQualifiedTitle(
      program == null
          ? danceTitle
          : l10n.programsCombinedRowInProgram(danceTitle, program!),
      isAlt ? 'yes' : 'no',
      sectionLabel,
    );
    // Formation (#663) is announced as a standalone composed fragment rather
    // than folding into `programsMatrixSectionChipQualifiedTitle`, so that
    // message stays untouched (shared-file caution around #662/#669).
    final whoWithFormation = l10n.programsMatrixFormationSemantic(
      who,
      formationLabel,
    );
    final phraseText = phraseLabels.join(', ');
    final phraseMode = showPhrases && phraseLabels.isNotEmpty;
    final IconData markIcon;
    final Color markColor;
    if (collision) {
      // Same-figure collision with a strictly-adjacent dance (issue #962: the
      // exact rule depends on the matrix's collisionMode): top-precedence
      // alert (shape + semantics, never colour alone).
      markIcon = Icons.report;
      markColor = theme.colorScheme.error;
    } else if (programDebut) {
      markIcon = Icons.star;
      markColor = theme.colorScheme.primary;
    } else if (first) {
      markIcon = Icons.flag_outlined;
      markColor = theme.colorScheme.secondary;
    } else {
      markIcon = Icons.check;
      markColor = theme.colorScheme.onSurface;
    }
    return Semantics(
      label: l10n.programsMatrixCellSemantic(
        whoWithFormation,
        moveLabel,
        'yes',
        phraseMode ? phraseText : 'none',
        _collisionSemanticsArg(collision, collisionMode),
        programDebut ? 'yes' : 'no',
        first ? 'yes' : 'no',
      ),
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xxs,
        ),
        decoration: BoxDecoration(
          color: collision
              ? theme.colorScheme.errorContainer.withValues(alpha: 0.4)
              : programDebut
              ? theme.colorScheme.primaryContainer.withValues(alpha: 0.4)
              : first
              ? theme.colorScheme.secondaryContainer.withValues(alpha: 0.3)
              : theme.colorScheme.surfaceContainerHighest,
          borderRadius: AppShapes.borderRadiusSmall,
        ),
        child: phraseMode
            ? Wrap(
                spacing: 4,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (collision || programDebut || first)
                    Icon(markIcon, size: 14, color: markColor),
                  if (isAlt)
                    Icon(
                      Icons.alt_route,
                      size: 14,
                      color: theme.colorScheme.secondary,
                    ),
                  Text(phraseText, style: theme.textTheme.labelSmall),
                  Text(
                    danceTitle,
                    style: theme.textTheme.labelMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (formation.shape != FormationShape.dupleImproper)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          formationIcon,
                          size: 13,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 2),
                        Flexible(
                          child: Text(
                            formationLabel,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  if (section != null) _SectionBadge(section: section!),
                  if (program != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.event_note_outlined,
                          size: 13,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 2),
                        Flexible(
                          child: Text(
                            program!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(markIcon, size: 14, color: markColor),
                  if (isAlt) ...[
                    const SizedBox(width: 3),
                    Icon(
                      Icons.alt_route,
                      size: 14,
                      color: theme.colorScheme.secondary,
                    ),
                  ],
                  const SizedBox(width: 4),
                  // Flexible + ellipsis: the chip sits in a Wrap, so its max width is
                  // the row width; a long title must shrink rather than overflow.
                  Flexible(
                    child: Text(
                      danceTitle,
                      style: theme.textTheme.labelMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  // The formation badge is shown only when it's NOT the common
                  // duple-improper default — surfacing exactly the atypical
                  // formations (Becket, 4x4, …) callers actually need to watch for,
                  // matching this feature's motivation, and keeping the common-case
                  // chip compact. Screen readers still always hear the formation
                  // (`whoWithFormation` above), regardless of this visual shortcut.
                  if (formation.shape != FormationShape.dupleImproper) ...[
                    const SizedBox(width: 4),
                    Icon(
                      formationIcon,
                      size: 13,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      formationLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (section != null) ...[
                    const SizedBox(width: 4),
                    _SectionBadge(section: section!),
                  ],
                  if (program != null) ...[
                    const SizedBox(width: 4),
                    Icon(
                      Icons.event_note_outlined,
                      size: 13,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 2),
                    Flexible(
                      child: Text(
                        program!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

/// Whether [row]'s dance has no structured figures (none transcribed, or
/// figures that can't be read): it uses no move at all, so an empty cell
/// would say "not present" of a move nobody has checked (#3121 F9). A dance
/// with some figures is not marked, however few.
bool _hasNoFigures(MatrixRow row) => row.presentMoveIds.isEmpty;

/// The mark on each cell of a row with no structured figures, and its legend
/// entry: a dash, a shape rather than a colour, with the legend's text.
class _NoFiguresMark extends StatelessWidget {
  const _NoFiguresMark();

  static const IconData icon = Icons.remove;

  @override
  Widget build(BuildContext context) => Icon(
    icon,
    key: const ValueKey('matrix-no-figures-mark'),
    size: 18,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
  );
}

class _Legend extends StatelessWidget {
  const _Legend({required this.collisionMode, required this.noFigures});

  final MatrixCollisionMode collisionMode;

  /// Whether a shown row has no structured figures, so the legend explains
  /// its mark ([_NoFiguresMark]).
  final bool noFigures;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 4,
        children: [
          _LegendItem(
            icon: Icons.report,
            color: theme.colorScheme.error,
            label: collisionMode == MatrixCollisionMode.exactBeats
                ? l10n.programsMatrixLegendCollisionBeats
                : l10n.programsMatrixLegendCollision,
          ),
          _LegendItem(
            icon: Icons.star,
            color: theme.colorScheme.primary,
            label: l10n.programsMatrixLegendIntroduced,
          ),
          _LegendItem(
            icon: Icons.flag_outlined,
            color: theme.colorScheme.secondary,
            label: l10n.programsMatrixLegendFirstFigure,
          ),
          _LegendItem(
            icon: Icons.check,
            color: theme.colorScheme.onSurface,
            label: l10n.programsMatrixLegendPresent,
          ),
          if (noFigures)
            _LegendItem(
              icon: _NoFiguresMark.icon,
              color: theme.colorScheme.onSurfaceVariant,
              label: l10n.programsMatrixLegendNoFigures,
            ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.icon,
    required this.color,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 4),
        Flexible(child: Text(label, style: theme.textTheme.labelMedium)),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.omittedFreeTextCount});

  final int omittedFreeTextCount;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return EmptyState(
      icon: EmptyState.glyph(context, Icons.grid_on_outlined),
      title: l10n.programsMatrixEmptyTitle,
      body: omittedFreeTextCount > 0
          ? '${l10n.programsMatrixEmptyBody}\n'
                '${l10n.programsMatrixOmittedCaption(omittedFreeTextCount)}'
          : l10n.programsMatrixEmptyBody,
    );
  }
}
