import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

import '../theme/app_spacing.dart';

/// Renders a computed [FigureDiffResult] (issue #686) as an inline
/// added/removed figure-line diff, grouped by phrase label where one is
/// available.
///
/// Purely presentational and Flutter-only — the comparison itself
/// ([diffFigures]) is Flutter-free and lives in `compendium_core`; this widget
/// just lays out [FigureDiffResult.entries] plus the truncation footer
/// ([FigureDiffResult.truncated] / [FigureDiffResult.omittedCount]) so a
/// hostile/huge import can never make this widget lay out an unbounded
/// number of lines (both caps — [kMaxFiguresForDiff] and
/// [kMaxFigureDiffLines] — are enforced by the core engine, not here).
///
/// Callers should not render this at all when [FigureDiffResult.identical] is
/// true — there is nothing to show (see [ImportReviewScreen]'s usage).
///
/// An added line whose incoming figure carries a note ([FigureDiffEntry.note])
/// gets a Show note button under it, which shows the note beneath the line
/// (#3119 F27). The note is shown on demand only: notes never make two
/// figures differ, so a note-only change has no line here at all.
class FigureDiffView extends StatefulWidget {
  const FigureDiffView({super.key, required this.result});

  final FigureDiffResult result;

  @override
  State<FigureDiffView> createState() => _FigureDiffViewState();
}

class _FigureDiffViewState extends State<FigureDiffView> {
  /// The entries (by index into [FigureDiffResult.entries]) whose note is
  /// shown.
  final Set<int> _shownNotes = {};

  @override
  void didUpdateWidget(FigureDiffView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Another comparison (another target chosen) starts with notes hidden.
    if (!identical(oldWidget.result, widget.result)) _shownNotes.clear();
  }

  FigureDiffResult get result => widget.result;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final grouped = _groupByPhrase(result.entries);
    return Column(
      key: const ValueKey('figure-diff-view'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final group in grouped) ...[
          if (group.phraseLabel.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(
                top: AppSpacing.xxs,
                bottom: AppSpacing.xxxs,
              ),
              child: Text(
                group.phraseLabel,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          for (final (index, entry) in group.entries)
            _buildLine(context, index, entry),
        ],
        if (result.truncated)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: Text(
              l10n.importReviewVariationMoreDifferences(result.omittedCount),
              key: const ValueKey('figure-diff-truncated'),
              style: theme.textTheme.bodySmall?.copyWith(
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildLine(BuildContext context, int index, FigureDiffEntry entry) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final line = _buildLineText(context, entry);
    if (entry.note.isEmpty) return line;
    final shown = _shownNotes.contains(index);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        line,
        Padding(
          padding: const EdgeInsetsDirectional.only(
            start: AppSpacing.md + AppSpacing.xxs,
          ),
          // The line it belongs to, so a screen reader can tell several
          // Show note buttons apart. Merged, so the hint is on the button's
          // own node rather than an unannounced parent.
          child: MergeSemantics(
            child: Semantics(
              hint: entry.displayText,
              child: TextButton(
                key: ValueKey('figure-diff-note-toggle-$index'),
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: () => setState(() {
                  if (!_shownNotes.remove(index)) _shownNotes.add(index);
                }),
                child: Text(
                  shown
                      ? l10n.importReviewVariationHideNote
                      : l10n.importReviewVariationShowNote,
                ),
              ),
            ),
          ),
        ),
        if (shown)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: AppSpacing.md + AppSpacing.xxs,
              bottom: AppSpacing.xxs,
            ),
            child: Text(
              l10n.importReviewVariationNote(entry.note),
              key: ValueKey('figure-diff-note-$index'),
              style: theme.textTheme.bodySmall,
            ),
          ),
      ],
    );
  }

  Widget _buildLineText(BuildContext context, FigureDiffEntry entry) {
    final theme = Theme.of(context);
    final added = entry.kind == FigureDiffKind.added;
    // Color is never the only signal (accessibility): the leading glyph
    // (+/−), a strike-through on removed lines and a semantic label carry the
    // same information for screen-reader/high-contrast users. Only the glyph is
    // tinted, and only with palette roles every theme keeps legible on the
    // surface; the figure text stays in the body color.
    final color = added ? theme.colorScheme.primary : theme.colorScheme.error;
    final glyph = added ? '+' : '\u2212';
    final l10n = AppLocalizations.of(context);
    final label = added
        ? l10n.importReviewVariationAdded
        : l10n.importReviewVariationRemoved;
    final text = entry.uncounted
        ? l10n.danceFigureNotCounted(entry.displayText)
        : entry.displayText;
    return Semantics(
      label: '$label: $text',
      child: Padding(
        padding: const EdgeInsets.only(
          left: AppSpacing.xxs,
          bottom: AppSpacing.xxxs,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 16,
              child: Text(
                glyph,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Expanded(
              child: Text(
                text,
                style: added
                    ? theme.textTheme.bodyMedium
                    : theme.textTheme.bodyMedium?.copyWith(
                        decoration: TextDecoration.lineThrough,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<_PhraseGroup> _groupByPhrase(List<FigureDiffEntry> entries) {
    final groups = <_PhraseGroup>[];
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      if (groups.isEmpty || groups.last.phraseLabel != entry.phraseLabel) {
        groups.add(_PhraseGroup(entry.phraseLabel, [(i, entry)]));
      } else {
        groups.last.entries.add((i, entry));
      }
    }
    return groups;
  }
}

class _PhraseGroup {
  _PhraseGroup(this.phraseLabel, this.entries);

  final String phraseLabel;

  /// Each entry with its index into [FigureDiffResult.entries].
  final List<(int, FigureDiffEntry)> entries;
}
