import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/semantics.dart' show SemanticsService;

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_spacing.dart';
import 'search_panel_bar.dart';

/// One criterion the search applies, as the row of active criteria names it:
/// "Tag: Workshop".
///
/// Built afresh from the search's own state on every build
/// (`activeFacetCriteria`), never kept in a list of
/// its own, so a chip cannot outlive or misname what it removes.
@immutable
class SearchCriterion {
  const SearchCriterion({
    required this.id,
    required this.label,
    required this.panel,
    required this.onRemove,
    this.semanticsLabel,
  });

  /// Unique within the row and stable while the criterion applies: what keeps
  /// a chip's focus across rebuilds, and its test key (`criterion-<id>`).
  final String id;

  /// What the chip says.
  final String label;

  /// What a screen reader hears for it, where [label] uses symbols ("≥3★",
  /// "100–120"): the same words spelled out. Null reads [label].
  final String? semanticsLabel;

  /// [semanticsLabel], or [label] when it needs no spelling out.
  String get spoken => semanticsLabel ?? label;

  /// The tool that holds this criterion, which "+N more" opens when this is
  /// the first criterion it hides.
  final Key panel;

  /// Removes just this criterion from the search state. The host re-runs the
  /// search; the row only calls this.
  final VoidCallback onRemove;
}

/// The row under the search tools that names each criterion the search
/// applies as a removable chip, on one line (#3087).
///
/// A chip's whole target removes its criterion: that is its only action, so
/// a keyboard user reaches it as one button, and a screen reader hears
/// "Remove Tag: Workshop", then "Tag: Workshop removed" once it is.
/// Criteria that do not fit fold into "+N more", which opens the tool
/// holding the first criterion it hides.
///
/// After them come the tools that apply as a whole, each one chip that opens
/// its panel, never folded and never removed from here (the maintainer's
/// decision, #3087): By phrase ([byPhrasePanel]) and Advanced
/// ([advancedPanel]), whose AND, OR and NOT groups cannot be removed one
/// leaf at a time without changing what the others mean.
///
/// The chips fill the line edge to edge. Which ones fit is measured from
/// their labels at the current text size; at the default size the row never
/// takes a second line. Only when even one criterion, "+N more" and the tool
/// chips cannot share a line (very large text on a phone) does it wrap.
///
/// With nothing to show it builds nothing, so a search with no filters pays
/// no height for it.
///
/// When the chip that had focus goes, focus moves to the chip now in its
/// place (the next one), or, with none, to [fallbackPanel]'s toggle.
class ActiveCriteriaRow extends StatefulWidget {
  const ActiveCriteriaRow({
    super.key,
    required this.criteria,
    required this.bar,
    required this.fallbackPanel,
    this.byPhrasePanel,
    this.advancedPanel,
  });

  final List<SearchCriterion> criteria;
  final SearchPanelBarHandle bar;

  /// The toggle that takes focus when the last chip goes: Filters.
  final Key fallbackPanel;

  /// The By phrase tool, while its rows apply; null shows no By phrase chip.
  final Key? byPhrasePanel;

  /// The Advanced tool, while its query applies; null shows no Advanced chip.
  final Key? advancedPanel;

  /// Horizontal space a removable chip takes besides its label's text, and
  /// an action chip ("+N more", By phrase, Advanced): the chips built here
  /// lay out at 36 and 18 at any text size (their padding and ✕ do not
  /// scale), and each has 2 more for rounding. `active_criteria_row_test.dart`
  /// checks, from the laid-out labels, that none is cut short and that none
  /// is folded that fits.
  static const double removableChrome = 38;
  static const double actionChrome = 20;

  /// Gap between chips.
  static const double spacing = AppSpacing.xxs;

  @override
  State<ActiveCriteriaRow> createState() => _ActiveCriteriaRowState();
}

class _ActiveCriteriaRowState extends State<ActiveCriteriaRow> {
  final Map<String, FocusNode> _focus = {};
  final FocusNode _moreFocus = FocusNode(debugLabel: 'criteria +N more');
  final FocusNode _byPhraseFocus = FocusNode(debugLabel: 'criteria By phrase');
  final FocusNode _advancedFocus = FocusNode(debugLabel: 'criteria Advanced');

  /// The focus nodes of the chips last built, in order.
  List<FocusNode> _shown = const [];

  FocusNode _nodeFor(String id) =>
      _focus.putIfAbsent(id, () => FocusNode(debugLabel: 'criterion $id'));

  @override
  void didUpdateWidget(ActiveCriteriaRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ids = {for (final c in widget.criteria) c.id};
    _focus.removeWhere((id, node) {
      if (ids.contains(id)) return false;
      // Disposed after this frame: the chip may still hold it until then.
      WidgetsBinding.instance.addPostFrameCallback((_) => node.dispose());
      return true;
    });
  }

  @override
  void dispose() {
    for (final node in _focus.values) {
      node.dispose();
    }
    _moreFocus.dispose();
    _byPhraseFocus.dispose();
    _advancedFocus.dispose();
    super.dispose();
  }

  void _remove(SearchCriterion criterion) {
    final node = _focus[criterion.id];
    final index = node == null ? -1 : _shown.indexOf(node);
    final hadFocus = node?.hasFocus ?? false;
    final bar = widget.bar;
    final fallback = widget.fallbackPanel;
    final announcement = AppLocalizations.of(
      context,
    ).searchCriterionRemoved(criterion.spoken);
    final view = View.of(context);
    final direction = Directionality.of(context);
    criterion.onRemove();
    unawaited(
      SemanticsService.sendAnnouncement(
        view,
        announcement,
        direction,
      ).catchError((Object _) {
        // diagnostics: silent — a screen-reader announcement is
        // best-effort; focus still moves to the next chip.
      }),
    );
    if (!hadFocus || index < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && index < _shown.length) {
        _shown[index].requestFocus();
      } else {
        bar.focusToggle(fallback);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final criteria = widget.criteria;
    final l10n = AppLocalizations.of(context);
    // The tools that apply as a whole: one chip each, last, never folded.
    final tools = [
      if (widget.byPhrasePanel case final panel?)
        (
          key: const ValueKey('criteria-by-phrase'),
          label: l10n.collectionByPhraseTitle,
          semantics: l10n.searchCriteriaByPhraseSemantics,
          focus: _byPhraseFocus,
          panel: panel,
        ),
      if (widget.advancedPanel case final panel?)
        (
          key: const ValueKey('criteria-advanced'),
          label: l10n.collectionAdvancedTitle,
          semantics: l10n.searchCriteriaAdvancedSemantics,
          focus: _advancedFocus,
          panel: panel,
        ),
    ];
    if (criteria.isEmpty && tools.isEmpty) {
      _shown = const [];
      return const SizedBox.shrink();
    }
    final style =
        ChipTheme.of(context).labelStyle ??
        Theme.of(context).textTheme.labelLarge;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    double textWidth(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width.ceilToDouble();
    }

    final natural = [
      for (final c in criteria)
        textWidth(c.label) + ActiveCriteriaRow.removableChrome,
    ];
    double moreWidth(int hidden) =>
        textWidth(l10n.searchCriteriaMore(hidden)) +
        ActiveCriteriaRow.actionChrome;
    final toolWidths = [
      for (final tool in tools)
        textWidth(tool.label) + ActiveCriteriaRow.actionChrome,
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final available = constraints.maxWidth;
          const gap = ActiveCriteriaRow.spacing;
          // Every chip shown on the line, with the width it needs.
          ({int shown, List<double> widths}) plan(int shown) {
            final widths = [
              for (var i = 0; i < shown; i++) natural[i],
              if (shown < criteria.length) moreWidth(criteria.length - shown),
              ...toolWidths,
            ];
            return (shown: shown, widths: widths);
          }

          double need(List<double> widths) =>
              widths.fold<double>(0, (a, w) => a + w) +
              gap * math.max(0, widths.length - 1);

          var chosen = plan(math.min(criteria.length, 1));
          for (var shown = criteria.length; shown >= 1; shown--) {
            final candidate = plan(shown);
            if (need(candidate.widths) <= available) {
              chosen = candidate;
              break;
            }
          }
          final widths = chosen.widths;
          final spare = available - need(widths);
          final List<double> laidOut;
          var wrap = false;
          if (spare >= 0) {
            // Fill the line: the spare width is shared out evenly.
            laidOut = [for (final w in widths) w + spare / widths.length];
          } else {
            // Only the first criterion, "+N more" and Advanced are left, and
            // they still overflow: the criterion gives up width (its label
            // ellipsizes; its semantics still carry it whole) down to a
            // floor, below which the row wraps instead.
            final first = widths.first + spare;
            final floor = 64 * scaler.scale(1);
            if (chosen.shown == 1 && first >= floor) {
              laidOut = [first, ...widths.skip(1)];
            } else {
              laidOut = widths;
              wrap = true;
            }
          }

          final children = <Widget>[];
          final nodes = <FocusNode>[];
          for (var i = 0; i < chosen.shown; i++) {
            final criterion = criteria[i];
            final node = _nodeFor(criterion.id);
            nodes.add(node);
            children.add(
              _RemovableChip(
                key: ValueKey('criterion-${criterion.id}'),
                label: criterion.label,
                semanticsLabel: l10n.searchCriterionRemove(criterion.spoken),
                focusNode: node,
                onRemove: () => _remove(criterion),
              ),
            );
          }
          if (chosen.shown < criteria.length) {
            final hidden = criteria.length - chosen.shown;
            final firstHidden = criteria[chosen.shown];
            nodes.add(_moreFocus);
            children.add(
              _ActionCriteriaChip(
                key: const ValueKey('criteria-more'),
                label: l10n.searchCriteriaMore(hidden),
                semanticsLabel: l10n.searchCriteriaMoreSemantics(hidden),
                focusNode: _moreFocus,
                onPressed: () => widget.bar.open(firstHidden.panel),
              ),
            );
          }
          for (final tool in tools) {
            nodes.add(tool.focus);
            children.add(
              _ActionCriteriaChip(
                key: tool.key,
                label: tool.label,
                semanticsLabel: tool.semantics,
                focusNode: tool.focus,
                onPressed: () => widget.bar.open(tool.panel),
              ),
            );
          }
          _shown = nodes;

          if (wrap) {
            return StretchWrap(
              spacing: gap,
              runSpacing: gap,
              stretchCount: children.length,
              children: children,
            );
          }
          return Row(
            key: const ValueKey('criteria-row'),
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(width: gap),
                SizedBox(width: laidOut[i], child: children[i]),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// The size the chip's ✕ is drawn and laid out at.
const double _deleteIconSize = 18;

/// A criterion's chip: the label, then ✕; the whole chip removes it.
class _RemovableChip extends StatelessWidget {
  const _RemovableChip({
    super.key,
    required this.label,
    required this.semanticsLabel,
    required this.focusNode,
    required this.onRemove,
  });

  final String label;
  final String semanticsLabel;
  final FocusNode focusNode;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    // One node, as the search tools' toggles are: the label, button role and
    // tap action are read together. Keyboard focus and activation come from
    // the chip.
    return Semantics(
      button: true,
      label: semanticsLabel,
      onTap: onRemove,
      excludeSemantics: true,
      child: Tooltip(
        message: semanticsLabel,
        excludeFromSemantics: true,
        child: InputChip(
          focusNode: focusNode,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
          labelPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
          materialTapTargetSize: MaterialTapTargetSize.padded,
          // Fills the label slot, so the chip's body grows to the width the
          // row gives it, as the toggles above it do.
          label: Center(
            heightFactor: 1,
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          onPressed: onRemove,
          onDeleted: onRemove,
          deleteButtonTooltipMessage: '',
          // The ✕ in a box of its own size: by default the chip lays it out
          // in a square as tall as the label (32dp or more) while measuring
          // it at 18, and a label sized from that measure was cut short.
          deleteIconBoxConstraints: const BoxConstraints.tightFor(
            width: _deleteIconSize,
            height: _deleteIconSize,
          ),
        ),
      ),
    );
  }
}

/// "+N more" and Advanced: open a tool rather than remove anything.
class _ActionCriteriaChip extends StatelessWidget {
  const _ActionCriteriaChip({
    super.key,
    required this.label,
    required this.semanticsLabel,
    required this.focusNode,
    required this.onPressed,
  });

  final String label;
  final String semanticsLabel;
  final FocusNode focusNode;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticsLabel,
      onTap: onPressed,
      excludeSemantics: true,
      child: ActionChip(
        focusNode: focusNode,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
        labelPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
        materialTapTargetSize: MaterialTapTargetSize.padded,
        label: Center(
          heightFactor: 1,
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        onPressed: onPressed,
      ),
    );
  }
}
