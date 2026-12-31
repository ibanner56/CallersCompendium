import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/capitalize_figures_scope.dart';
import '../data/decimal_turns_scope.dart';
import '../editor/line_reading.dart';
import '../search/facet_labels.dart'
    show figureParamChoiceLabel, figureParamKeyLabel;
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';

/// Why [reading] is what it is, in one or two sentences, with the lines it
/// names shown as [shown] gives them. With [isChanged] it adds that
/// the caller has changed the row's figure since.
String lineReadingReason(
  AppLocalizations l10n,
  LineReading reading,
  String Function(String line) shown, {
  required bool isChanged,
}) {
  final lessons = reading.lessonLines
      .map((line) => l10n.explainLineWord(shown(line)))
      .join(l10n.commonListSeparator);
  final reason = switch (reading.kind) {
    null => l10n.lineReadingBuiltIn(reading.typed),
    LearnedReadingKind.exact => l10n.lineReadingExact(reading.typed),
    LearnedReadingKind.pattern => l10n.lineReadingPattern(
      reading.typed,
      lessons,
    ),
    LearnedReadingKind.words => l10n.lineReadingWords(reading.typed, lessons),
    LearnedReadingKind.parts => l10n.lineReadingParts(reading.typed, lessons),
  };
  return isChanged ? '$reason\n${l10n.lineReadingChanged}' : reason;
}

/// Shows why a typed line became the figures it did (ADR-015): the reason, the
/// figures of [reading], and what each word was taken for ([pieces], from
/// [LearnedWordings.explain]). Returns whether the caller wants to correct it.
Future<bool> showLineReading(
  BuildContext context, {
  required LineReading reading,
  required bool isChanged,
  required List<LearnedPiece> pieces,
  required Taxonomy taxonomy,
  required Dialect dialect,
}) async =>
    await showDialog<bool>(
      context: context,
      animationStyle: AppMotion.styleFor(context),
      builder: (_) => _LineReadingDialog(
        reading: reading,
        isChanged: isChanged,
        pieces: pieces,
        taxonomy: taxonomy,
        dialect: dialect,
      ),
    ) ??
    false;

class _LineReadingDialog extends StatelessWidget {
  const _LineReadingDialog({
    required this.reading,
    required this.isChanged,
    required this.pieces,
    required this.taxonomy,
    required this.dialect,
  });

  final LineReading reading;
  final bool isChanged;
  final List<LearnedPiece> pieces;
  final Taxonomy taxonomy;
  final Dialect dialect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final renderer = FigureRenderer(taxonomy);
    String shown(String text) => renderer.renderFreeText(text, dialect);
    final used = pieces.where(_isUsed);
    return AlertDialog(
      key: const ValueKey('line-reading'),
      title: Text(l10n.lineReadingTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(lineReadingReason(l10n, reading, shown, isChanged: isChanged)),
            const SizedBox(height: AppSpacing.md),
            Text(l10n.lineReadingReadAs, style: theme.textTheme.labelLarge),
            for (final (i, figure) in reading.asPlaced.indexed) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                capitalizeFirstLetter(
                  renderer.renderSummary(
                    figure,
                    dialect,
                    decimals: DecimalTurnsScope.of(context),
                  ),
                  capitalize: CapitalizeFiguresScope.of(context),
                ),
                style: theme.textTheme.titleSmall,
              ),
              for (final piece in used)
                if (piece.figure == i) _word(theme, l10n, piece, shown),
            ],
            // What no figure says belongs to none of them.
            for (final piece in pieces)
              if (!_isUsed(piece)) ...[
                const SizedBox(height: AppSpacing.xs),
                _word(theme, l10n, piece, shown),
              ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.commonClose),
        ),
        TextButton(
          key: const ValueKey('line-reading-correct'),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.lineReadingCorrect),
        ),
      ],
    );
  }

  static bool _isUsed(LearnedPiece piece) =>
      piece.isName || piece.param != null;

  /// One stretch of the line, and what it was taken for.
  Widget _word(
    ThemeData theme,
    AppLocalizations l10n,
    LearnedPiece piece,
    String Function(String text) shown,
  ) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(l10n.explainLineWord(shown(piece.words))),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            flex: 3,
            child: Text(
              _meaning(l10n, piece),
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    ),
  );

  String _meaning(AppLocalizations l10n, LearnedPiece piece) {
    if (piece.isName) return l10n.lineReadingName;
    final figure = reading.figures.elementAtOrNull(piece.figure);
    final param = piece.param;
    if (figure == null || param == null) {
      return _isInNote(piece) ? l10n.lineReadingNote : l10n.lineReadingUnused;
    }
    return l10n.lineReadingOption(
      figureParamKeyLabel(
        l10n,
        param,
        moveId: figure.move,
        params: taxonomy.effectiveParams(figure),
        dialect: dialect,
      ),
      switch (piece.value) {
        final String value => _choice(l10n, figure, param, value),
        final List<Object?> values =>
          values
              .map((value) => _choice(l10n, figure, param, '$value'))
              .join(l10n.commonListSeparator),
        true => l10n.commonYes,
        false => l10n.commonNo,
        final double value when value == value.roundToDouble() =>
          '${value.round()}',
        final value => '$value',
      },
    );
  }

  String _choice(
    AppLocalizations l10n,
    Figure figure,
    String param,
    String value,
  ) => switch (taxonomy.resolve(figure.move)?.params[param]) {
    final spec? => figureParamChoiceLabel(l10n, spec, dialect, value),
    null => value,
  };

  /// Whether the words of [piece] are in the note of one of the figures.
  bool _isInNote(LearnedPiece piece) {
    final words = _wordsIn(piece.words);
    return words.isNotEmpty &&
        reading.figures.any(
          (figure) => _wordsIn(figure.note ?? '').containsAll(words),
        );
  }

  static final _noteWord = RegExp(r"[\p{L}\p{N}'’/]+", unicode: true);

  static Set<String> _wordsIn(String text) => {
    for (final match in _noteWord.allMatches(text.toLowerCase())) match[0]!,
  };
}
