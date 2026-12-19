import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_spacing.dart';
import 'advanced_query_builder.dart' show MoveTypeAheadField;
import 'move_autocomplete.dart' show moveLabelWithForm;

/// A Caller's Box-style "search by phrase" panel
/// (https://www.ibiblio.org/contradance/thecallersbox/). For each phrase in
/// [sectionLabels] (the standard A1, A2, B1, B2, plus any label an English
/// dance's named phrases give, from `sectionLabelsFor`) the caller
/// lists figures that phrase MUST contain (**Contains**) and figures it must
/// NOT (**Must not contain**), the deciding words first (#3121 F21).
///
/// It edits the mutable [selections] in place and calls [onChanged] after every
/// edit so the parent recompiles and re-runs the search. The selections compile
/// to the existing section-aware figure query in [buildCollectionFilter]:
/// within a phrase every Contains move must be present (AND) and no Must not
/// contain move may be present (each negated); across phrases all constraints
/// AND together.
///
/// A phrase that holds a pick but that no dance has any more (or that came in
/// with a saved search) still gets its row, after the others, so a constraint
/// that is narrowing the list can be seen and removed.
class ByPhrasePanel extends StatelessWidget {
  const ByPhrasePanel({
    super.key,
    required this.selections,
    required this.taxonomy,
    required this.sectionLabels,
    required this.onChanged,
    this.dialect,
  });

  final ByPhraseSelections selections;
  final Taxonomy taxonomy;
  final List<String> sectionLabels;
  final VoidCallback onChanged;

  /// Active dialect: move suggestions and chips use its own move names, as the
  /// dance editor's move entry does. Canonical when null. Picks are stored as
  /// canonical move ids either way.
  final Dialect? dialect;

  /// Caller's Box-style caption for a standard phrase, by its place in the
  /// standard A1 A2 B1 B2, e.g. "first phrase (usually A1)". Any other label,
  /// such as an English dance's named `A` or `C1`, is captioned by itself,
  /// because its place differs from dance to dance.
  static String captionFor(AppLocalizations l10n, String label) {
    final index = PhraseStructure.standard.labels.indexOf(label);
    if (index < 0) return label;
    final ordinal = switch (index) {
      0 => l10n.collectionByPhraseOrdinalFirst,
      1 => l10n.collectionByPhraseOrdinalSecond,
      2 => l10n.collectionByPhraseOrdinalThird,
      3 => l10n.collectionByPhraseOrdinalFourth,
      _ => l10n.collectionByPhraseOrdinalN(index + 1),
    };
    return l10n.collectionByPhraseCaption(ordinal, label);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final offered = sectionLabels.toSet();
    final unoffered = {
      for (final picks in [selections.match, selections.exclude])
        for (final MapEntry(:key, :value) in picks.entries)
          if (value.isNotEmpty && !offered.contains(key)) key,
    }.toList()..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final label in [...sectionLabels, ...unoffered])
          _PhraseRow(
            key: ValueKey('by-phrase-$label'),
            label: label,
            caption: captionFor(l10n, label),
            selections: selections,
            taxonomy: taxonomy,
            dialect: dialect,
            onChanged: onChanged,
          ),
      ],
    );
  }
}

class _PhraseRow extends StatelessWidget {
  const _PhraseRow({
    super.key,
    required this.label,
    required this.caption,
    required this.selections,
    required this.taxonomy,
    required this.dialect,
    required this.onChanged,
  });

  final String label;
  final String caption;
  final ByPhraseSelections selections;
  final Taxonomy taxonomy;
  final Dialect? dialect;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Visual grouping header. Excluded from the semantics tree because
          // each field below already carries the phrase in its accessible name,
          // so assistive tech hears the phrase once (on the control it acts on).
          ExcludeSemantics(
            child: Text(caption, style: theme.textTheme.titleSmall),
          ),
          const SizedBox(height: 4),
          _MoveMultiField(
            keyPrefix: 'match-$label',
            visibleLabel: l10n.collectionByPhraseContains,
            fieldLabel: l10n.collectionByPhraseFieldMatch(caption),
            moves: selections.match.putIfAbsent(label, () => []),
            taxonomy: taxonomy,
            dialect: dialect,
            onChanged: onChanged,
          ),
          const SizedBox(height: 4),
          _MoveMultiField(
            keyPrefix: 'exclude-$label',
            visibleLabel: l10n.collectionByPhraseMustNotContain,
            fieldLabel: l10n.collectionByPhraseFieldExclude(caption),
            moves: selections.exclude.putIfAbsent(label, () => []),
            taxonomy: taxonomy,
            dialect: dialect,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

/// One Contains / Must not contain input: a labeled row of removable chips
/// (the chosen moves) plus a [MoveTypeAheadField] to add more. Multiple moves
/// accumulate; the compile step ANDs Contains moves and negates each Must not
/// contain move.
class _MoveMultiField extends StatelessWidget {
  const _MoveMultiField({
    required this.keyPrefix,
    required this.visibleLabel,
    required this.fieldLabel,
    required this.moves,
    required this.taxonomy,
    required this.dialect,
    required this.onChanged,
  });

  final String keyPrefix;

  /// The field's visible label ("Contains"); the row's heading names the
  /// phrase.
  final String visibleLabel;

  /// The field's accessible name: [visibleLabel], then the phrase.
  final String fieldLabel;
  final List<String> moves;
  final Taxonomy taxonomy;
  final Dialect? dialect;
  final VoidCallback onChanged;

  /// The chip's label: the move's name in the active dialect, as the
  /// suggestion that added it read, its form named when another form's
  /// figure is named alike ("circle · English (ECD)").
  String _displayName(BuildContext context, String moveId) =>
      taxonomy.resolve(moveId) == null
      ? moveId
      : moveLabelWithForm(
          context,
          taxonomy,
          moveId,
          FigureRenderer(
            taxonomy,
          ).displayMoveName(moveId, dialect ?? Dialect.canonical),
        );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (moves.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
            child: Wrap(
              spacing: 6,
              runSpacing: 2,
              children: [
                for (final moveId in moves)
                  InputChip(
                    key: ValueKey('$keyPrefix-chip-$moveId'),
                    label: Text(_displayName(context, moveId)),
                    onDeleted: () {
                      moves.remove(moveId);
                      onChanged();
                    },
                    deleteButtonTooltipMessage: l10n
                        .collectionByPhraseRemoveMove(
                          _displayName(context, moveId),
                          fieldLabel,
                        ),
                  ),
              ],
            ),
          ),
        // 260dp at 1x text, growing as the 16sp label does up to the row's
        // width, so the label is never cut short at large text (#3121 F21).
        // Scaled by the label's own size, not 260's: Android 14+ scales a
        // large number less than a small font.
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.textScalerOf(context).scale(16) / 16 * 260,
          ),
          child: MoveTypeAheadField(
            // Remount (clearing the input) after each pick so the next move can
            // be typed into an empty field. The key also stays stable per moves
            // count for reliable test targeting.
            key: ValueKey('$keyPrefix-input-${moves.length}'),
            taxonomy: taxonomy,
            dialect: dialect,
            labelText: visibleLabel,
            semanticLabel: fieldLabel,
            // New capability (see MoveTypeAheadField.fieldKey doc comment):
            // this call site had no ValueKeys on the field/options before.
            fieldKey: keyPrefix,
            onSelected: (id) {
              if (!moves.contains(id)) {
                moves.add(id);
                onChanged();
              }
            },
          ),
        ),
      ],
    );
  }
}
