import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../editor/figure_draft.dart';
import '../editor/line_reading.dart';
import '../screens/explain_line_screen.dart' show LineInDance;
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';
import 'confirm_discard_changes.dart';
import 'figure_line_view.dart';
import 'picture_text_buttons.dart';

/// What one line of the **Add figures from text** sheet becomes.
class FigureTextLineReading {
  const FigureTextLineReading({
    required this.line,
    required this.drafts,
    required this.unrecognized,
    this.figures,
    this.taught = const {},
    this.learned,
    this.readFrom,
    this.inDance,
    this.joinsAbove = false,
  });

  /// The line as the parser read it, without any phrase label it dropped.
  final FigureTextLine line;

  /// The rows the line inserts, in order: one per figure, or one for a
  /// compound or own-figure shorthand.
  final List<FigureDraft> drafts;

  /// Whether any of [drafts] is a figure the parser did not recognise, kept
  /// as an unrecognized figure carrying the text.
  final bool unrecognized;

  /// The figures [drafts] were made of, or null for a compound or own-figure
  /// shorthand, which makes its rows itself.
  final List<Figure>? figures;

  /// Which of [figures], by position, are a lesson's ([LearnedReading.taught]).
  final Set<int> taught;

  /// How the caller's lessons read the line, or null when they didn't.
  final LearnedReading? learned;

  /// Works out what [drafts] say they were read from ([FigureDraft.readFrom]).
  /// It takes another reading of the line, so it isn't done as the text is typed.
  final LineReading Function()? readFrom;

  /// Works out what the line goes by in the dance ([LineInDance]), for the caller
  /// to say what it means.
  final LineInDance Function()? inDance;

  /// Whether the line only says which way the dancers face and is part of the
  /// figure above it, in that line's [drafts]. It gives none of its own.
  final bool joinsAbove;
}

/// What the text in the **Add figures from text** sheet becomes: a reading
/// per line, or why the text was refused.
class FigureTextReading {
  const FigureTextReading({required this.lines}) : refusal = null;

  const FigureTextReading.refused(FigureTextRefusal this.refusal)
    : lines = const [];

  final List<FigureTextLineReading> lines;

  /// Set when the text was over a cap. Nothing is offered for insertion.
  final FigureTextRefusal? refusal;

  /// Every row the text inserts, line by line.
  List<FigureDraft> get drafts => [for (final line in lines) ...line.drafts];

  /// How many of [lines] are a heading, a comment or a diagram, which are rows
  /// but not figures.
  int get otherLines => lines.where((line) => line.line.line != null).length;

  int get unrecognizedLines => lines.where((line) => line.unrecognized).length;
}

/// The dance editor's **Add figures from text** sheet (#2326): a multi-line
/// text box where each non-empty line is read as one figure line, as typing it
/// in the Move box would read it, but for a contra dance's line
/// that only says which way the dancers face, which is part of the figure above
/// it. A live preview says how many figures each line gives and marks the lines
/// kept as unrecognized figures. **Add figures** closes the sheet with the rows
/// to insert; Cancel closes it with nothing.
///
/// Typed text is never lost (#2219): while the box holds text, Back, Escape
/// and a tap outside ask before discarding it ([DiscardChangesGuard]), and an
/// empty sheet closes as usual. The sheet cannot be swiped down: a swipe pops
/// the route directly, past that guard, so [show] turns dragging off and
/// shows no drag handle.
///
/// The sheet does no reading of its own: [read] turns the text into rows, so
/// the host reads lines with the dance's taxonomy, dialect, shorthands,
/// formation and meter, as its Move box does.
class FigureTextSheet extends StatefulWidget {
  const FigureTextSheet({
    super.key,
    required this.read,
    required this.dropsPhraseLabels,
  });

  /// Reads the sheet's text. Called on every change, so it must not change
  /// the dance.
  final FigureTextReading Function(String text) read;

  /// Whether [read] drops a leading `A1`…`C2` phrase label (contra and
  /// square dances), which the help text then says.
  final bool dropsPhraseLabels;

  /// Opens the sheet and resolves to its text and the reading whose rows to
  /// insert, or null when the user closed it without adding any.
  static Future<({String text, FigureTextReading reading})?> show(
    BuildContext context, {
    required FigureTextReading Function(String text) read,
    required bool dropsPhraseLabels,
  }) {
    return showModalBottomSheet<({String text, FigureTextReading reading})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // A swipe or the drag handle would close the sheet without asking about
      // the typed text; see the class comment.
      enableDrag: false,
      builder: (_) =>
          FigureTextSheet(read: read, dropsPhraseLabels: dropsPhraseLabels),
      sheetAnimationStyle: AppMotion.styleFor(context),
    );
  }

  @override
  State<FigureTextSheet> createState() => _FigureTextSheetState();
}

class _FigureTextSheetState extends State<FigureTextSheet> {
  final _textController = TextEditingController();
  FigureTextReading _reading = const FigureTextReading(lines: []);

  @override
  void initState() {
    super.initState();
    _textController.addListener(_reread);
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  /// The text [_reading] was read from. The controller also notifies on a
  /// caret or selection move, which must not re-read the whole text.
  String _readText = '';

  void _reread() {
    final text = _textController.text;
    if (text == _readText) return;
    _readText = text;
    final reading = widget.read(text);
    setState(() => _reading = reading);
  }

  void _add() {
    if (_reading.refusal != null || _reading.drafts.isEmpty) return;
    Navigator.of(context).pop((text: _readText, reading: _reading));
  }

  String? _refusalMessage(AppLocalizations l10n) => switch (_reading.refusal) {
    FigureTextRefusal.tooLong => l10n.figureTextSheetTooLong(
      maxFigureTextLength,
    ),
    FigureTextRefusal.tooManyLines => l10n.figureTextSheetTooManyLines(
      maxFigureTextLines,
    ),
    FigureTextRefusal.lineTooLong => l10n.figureTextSheetLineTooLong(
      maxFreeTextEntryLength,
    ),
    null => null,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final media = MediaQuery.of(context);
    final refusal = _refusalMessage(l10n);
    final rows = _reading.drafts.length;
    final otherLines = _reading.otherLines;
    final canAdd = refusal == null && rows > 0;
    // Rebuilt by [_reread]'s setState on every change to the text.
    return DiscardChangesGuard(
      dirty: _textController.text.isNotEmpty,
      child: Padding(
        // The route does not lift a sheet above the keyboard.
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: media.size.height * 0.9),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                // At most [maxFigureTextLines] preview rows, so building them
                // all is cheap, and none goes missing from the semantics tree.
                child: SingleChildScrollView(
                  // Top space the drag handle used to give, as the venue
                  // sheet has: neither sheet has a handle (see [show]).
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.md,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.figureTextSheetTitle,
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        widget.dropsPhraseLabels
                            ? l10n.figureTextSheetHelpDropsLabels
                            : l10n.figureTextSheetHelp,
                        style: theme.textTheme.bodyMedium,
                      ),
                      PictureTextButtons(
                        keyPrefix: 'figure-text-sheet',
                        onText: (text) => _textController.text = text,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextField(
                        key: const ValueKey('figure-text-sheet-field'),
                        controller: _textController,
                        autofocus: true,
                        minLines: 5,
                        maxLines: 12,
                        keyboardType: TextInputType.multiline,
                        textInputAction: TextInputAction.newline,
                        decoration: InputDecoration(
                          labelText: l10n.figureTextSheetFieldLabel,
                          alignLabelWithHint: true,
                          border: const OutlineInputBorder(),
                          errorText: refusal,
                          errorMaxLines: 4,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (refusal == null) ...[
                        // Not a live region: it changes on almost every keystroke.
                        if (rows > otherLines || otherLines == 0)
                          Text(
                            key: const ValueKey('figure-text-sheet-summary'),
                            l10n.figureTextSheetSummary(rows - otherLines),
                            style: theme.textTheme.titleSmall,
                          ),
                        if (otherLines > 0)
                          Text(
                            key: const ValueKey(
                              'figure-text-sheet-lines-summary',
                            ),
                            l10n.figureTextSheetLinesSummary(otherLines),
                            style: theme.textTheme.titleSmall,
                          ),
                        if (_reading.unrecognizedLines > 0)
                          Text(
                            key: const ValueKey(
                              'figure-text-sheet-unrecognized',
                            ),
                            l10n.figureTextSheetUnrecognizedSummary(
                              _reading.unrecognizedLines,
                            ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                        for (final (index, line) in _reading.lines.indexed)
                          _LinePreview(
                            key: ValueKey('figure-text-sheet-line-$index'),
                            reading: line,
                          ),
                      ],
                      const SizedBox(height: AppSpacing.sm),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: OverflowBar(
                  alignment: MainAxisAlignment.end,
                  spacing: AppSpacing.sm,
                  overflowAlignment: OverflowBarAlignment.end,
                  children: [
                    TextButton(
                      key: const ValueKey('figure-text-sheet-cancel'),
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(l10n.commonCancel),
                    ),
                    FilledButton(
                      key: const ValueKey('figure-text-sheet-add'),
                      onPressed: canAdd ? _add : null,
                      child: Text(l10n.figureTextSheetAdd),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One line of the preview: the text as read, and what it gives.
class _LinePreview extends StatelessWidget {
  const _LinePreview({super.key, required this.reading});

  final FigureTextLineReading reading;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final count = reading.drafts.length;
    final line = reading.line.line;
    final words =
        stepLineLead(reading.line.phraseLabel ?? '', authors: true) +
        reading.line.text;
    final gives = line != null
        ? l10n.danceLineKind(line.lineKind!.name)
        : reading.joinsAbove
        ? l10n.figureTextSheetLineJoinsAbove
        : reading.unrecognized
        ? l10n.figureTextSheetLineUnrecognized
        : l10n.figureTextSheetLineFigures(count);
    final outcome = reading.line.uncounted
        ? l10n.danceFigureNotCounted(gives)
        : gives;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
              child: Icon(
                reading.unrecognized
                    ? Icons.help_outline
                    : Icons.check_circle_outline,
                size: 18,
                color: reading.unrecognized
                    ? theme.colorScheme.error
                    : theme.colorScheme.primary,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // A diagram with no caption has only its picture to show.
                  if (words.isNotEmpty)
                    Text(words, style: theme.textTheme.bodyMedium),
                  if (line != null && line.drawing.isNotEmpty)
                    DiagramPicture(
                      rows: line.drawingRows,
                      style: theme.textTheme.bodyMedium,
                    ),
                  Text(
                    outcome,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: reading.unrecognized
                          ? theme.colorScheme.error
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
