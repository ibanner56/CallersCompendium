import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'bar_timing.dart';
import 'emphasis_text.dart';
import 'figure_count.dart';
import 'figure_line_view.dart';
import '../data/verbose_figure_rendering_scope.dart';
import '../data/capitalize_figures_scope.dart';
import '../data/decimal_turns_scope.dart';
import '../data/tune_count_labels.dart';
import '../data/canonical_discouraged_terms_scope.dart';
import '../search/facet_labels.dart';
import '../theme/app_spacing.dart';
import 'import_gap_badge.dart';
import 'selectable_content.dart';
import 'warnings_card.dart';

/// Read-only figure table grouped by derived phrase section (`docs/design/ux.md`
/// §2). Each section (A1, A2, …) heads a group; rows show the rendered figure
/// text (under [dialect]), a progression marker, and the beat count.
///
/// When the figures' beats do not add up to [phraseStructure], the table
/// opens with the same warning the editor shows ([WarningsCard]): the section
/// labels are then derived from the wrong totals, and the detail view is where
/// a saved dance is read (AUTH-12, October behaviour audit). Perform and print
/// do not show it: a warning on stage is not something the caller can act on.
/// A dance with a heading has no such warning. Its count is information, on a
/// quiet line under the figures (`tuneCountText`, ADR-014 §4).
/// With [checkPhraseFill] (a square dance, ADR-007 §5.3) the card also names a
/// figure that runs past the end of its phrase, as the editor does.
/// With [freeForm] (free-form patter, ADR-007 §8.1) there are no sections:
/// the figures follow one another with no phrase headings and no phrase
/// warning.
///
/// A heading, a comment or a diagram among the figures (ADR-014) is a line of
/// its own ([FigureLineView]) with no count and no phrase heading. A figure
/// left out of the count has [NotCountedMark] under its words (ADR-014 §5).
///
/// The table is display-only; the dance detail view shows it.
class FigureTable extends StatelessWidget {
  const FigureTable({
    super.key,
    required this.figures,
    required this.phraseStructure,
    required this.renderer,
    required this.dialect,
    this.checkPhraseFill = false,
    this.freeForm = false,
  });

  final List<Figure> figures;
  final PhraseStructure phraseStructure;
  final FigureRenderer renderer;
  final Dialect dialect;

  /// Whether to warn about a figure that runs past a phrase line; the dance
  /// page sets it for a square dance, matching the editor.
  final bool checkPhraseFill;

  /// Whether the dance is free form ([Dance.isFreeForm]): no phrase headings
  /// and no phrase warnings.
  final bool freeForm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    if (figures.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Text(l10n.danceFiguresEmpty, style: theme.textTheme.bodyMedium),
      );
    }

    final warnings = <ValidationIssue>[];
    final sectioned = deriveSections(
      figures,
      phraseStructure,
      issues: warnings,
      checkPhraseFill: checkPhraseFill,
      freeForm: freeForm,
    );
    // ROADMAP G.7: when "always verbose" is on, the visible row text uses the
    // spoken-style verbose rendering instead of the terse notation.
    final verbose = VerboseFigureRenderingScope.of(context);
    final decimals = DecimalTurnsScope.of(context);
    final canonicalDiscouragedTerms = CanonicalDiscouragedTermsScope.of(
      context,
    );
    final rows = <Widget>[
      if (warnings.isNotEmpty) ...[
        WarningsCard(
          warnings: warnings,
          timing: BarTimingScope.maybeOf(context)?.timing,
        ),
        const SizedBox(height: 8),
      ],
    ];
    String renderSummary(
      Figure figure, {
      bool verbose = false,
      bool decimals = false,
    }) {
      return canonicalDiscouragedTerms
          ? renderer.renderSummaryWithCanonicalDiscouragedTerms(
              figure,
              dialect,
              verbose: verbose,
              decimals: decimals,
            )
          : renderer.renderSummary(
              figure,
              dialect,
              verbose: verbose,
              decimals: decimals,
            );
    }

    String substitute(String text) => canonicalDiscouragedTerms
        ? renderer.renderFreeTextWithCanonicalDiscouragedTerms(text, dialect)
        : renderer.renderFreeText(text, dialect);

    final lineStyles = figureTableLineStyles(theme);
    final headings = phraseHeadings(sectioned);
    // A line between two rows of a phrase, and none beside a heading.
    var needsDivider = false;
    for (final (i, sf) in sectioned.indexed) {
      if (headings[i] case final label?) {
        rows.add(_SectionHeader(label: label));
        needsDivider = false;
      }
      final kind = sf.figure.lineKind;
      if (needsDivider && kind != FigureLineKind.heading) {
        rows.add(const Divider(height: 1));
      }
      needsDivider = kind != FigureLineKind.heading;
      if (kind != null) {
        rows.add(
          FigureLineView(
            line: sf.figure,
            substitute: substitute,
            styles: lineStyles,
            headingSpace: i == 0 ? AppSpacing.xxs : AppSpacing.md,
          ),
        );
        continue;
      }
      final text = renderSummary(sf.figure, decimals: decimals);
      // A note and a custom figure's own text are the caller's words, so they
      // may carry bold and underline marks, drawn as Perform draws them
      // (#3120 P9). A custom figure drawn from a user figure's wording is not
      // its own text, so it stays as rendered.
      final customText = sf.figure.isCustom
          ? (sf.figure.params['text'] as String?)?.trim() ?? ''
          : '';
      final rawNote = sf.figure.note?.trim() ?? '';
      rows.add(
        FigureStartScope(
          startBeat: sf.startBeat,
          child: _FigureRow(
            text: text,
            verboseText: renderSummary(sf.figure, verbose: true),
            showVerbose: verbose,
            beats: sf.figure.beats,
            uncounted: sf.figure.isUncounted,
            progression: sf.figure.progression,
            mainSpans: customText.isNotEmpty && substitute(customText) == text
                ? substitutedEmphasisSpans(customText, substitute)
                : null,
            noteSpans: rawNote.isEmpty
                ? null
                : substitutedEmphasisSpans(rawNote, substitute),
            isImportGap:
                sf.figure.isCustom &&
                sf.figure.customOrigin == CustomOrigin.importGap,
          ),
        ),
      );
    }

    // With a heading the count is information, so it sits quietly under the
    // figures and not among the warnings above them (ADR-014 §4). A dance with
    // steps left out of its count has it too, to say how much that is (§5).
    final count = freeForm ? null : TuneCount.of(figures, phraseStructure);
    if (count != null && (count.hasHeading || count.leftOut.isNotEmpty)) {
      rows.add(
        Padding(
          key: const ValueKey('figure-table-tune-count'),
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: SelectableLine(
            child: Text(
              tuneCountText(
                l10n,
                count,
                form: FigureCountScope.maybeOf(context)?.form,
                timing: BarTimingScope.maybeOf(context)?.timing,
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows);
  }
}

/// How the dance page draws a line that isn't a step: a heading larger than a
/// phrase's label and in the colour of the text, so a part is told from a
/// phrase, and a comment in italics, as a figure's note is.
FigureLineStyles figureTableLineStyles(ThemeData theme) {
  final muted = theme.colorScheme.onSurfaceVariant;
  final text = theme.textTheme;
  return (
    heading: text.titleLarge,
    comment: text.bodyLarge?.copyWith(fontStyle: FontStyle.italic),
    caption: text.bodyMedium?.copyWith(color: muted),
    picture: text.bodyLarge,
    note: text.bodySmall?.copyWith(fontStyle: FontStyle.italic, color: muted),
  );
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
        bottom: AppSpacing.xxs,
      ),
      child: Semantics(
        header: true,
        child: Text(
          label,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }
}

class _FigureRow extends StatelessWidget {
  const _FigureRow({
    required this.text,
    required this.verboseText,
    required this.showVerbose,
    required this.beats,
    required this.uncounted,
    required this.progression,
    required this.mainSpans,
    required this.noteSpans,
    required this.isImportGap,
  });

  /// Terse, dialect-applied text shown on screen (unless [showVerbose]).
  final String text;

  /// Verbose, spoken-friendly rendering announced to assistive tech in place of
  /// the terse [text] (figure-taxonomy.md §5.4 / accessibility baseline). When
  /// [showVerbose] is true it is also used as the visible text (ROADMAP G.7).
  final String verboseText;

  /// When true, the visible row text is [verboseText] rather than [text]
  /// ("always show verbose figure text" — ROADMAP G.7).
  final bool showVerbose;
  final int beats;

  /// Whether the figure is left out of the dance's count ([StepMarks]).
  final bool uncounted;
  final bool progression;

  /// A custom figure's own text as emphasis runs, dialect applied, drawn in
  /// place of [text] and [verboseText] (they are the same words); `null` for
  /// any other figure.
  final List<EmphasisSpan>? mainSpans;

  /// The figure's note as emphasis runs, dialect applied, or `null` for none.
  final List<EmphasisSpan>? noteSpans;

  /// Whether this is a parser-gap custom figure ([CustomOrigin.importGap]),
  /// which gets a badge + subtle row shading.
  final bool isImportGap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    // In the format chosen for the dance's form (#2231); in bars for an
    // English dance by default (ADR-006 §5.5).
    final countLabel = figureCountLabel(context, beats);
    final capitalize = CapitalizeFiguresScope.of(context);
    final custom = mainSpans;
    final notes = noteSpans;
    final note = notes == null ? '' : emphasisPlainText(notes).trim();
    // The marks are drawn, not spoken: a screen reader hears the words.
    final semanticsLabel = [
      custom == null ? verboseText : emphasisPlainText(custom),
      if (isImportGap) l10n.importGapMessage,
      if (progression) l10n.danceFigureProgressionSemantic,
      figureCountSemantics(context, beats, uncounted: uncounted),
      if (note.isNotEmpty) l10n.danceFigureNote(note),
    ].join(', ');
    return Semantics(
      label: semanticsLabel,
      excludeSemantics: true,
      child: Container(
        color: isImportGap
            ? theme.colorScheme.tertiaryContainer.withValues(alpha: 0.35)
            : null,
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 24,
              child: progression
                  ? Tooltip(
                      message: l10n.commonProgression,
                      child: Icon(
                        progressionIcon,
                        size: MediaQuery.textScalerOf(context)
                            .scale(theme.textTheme.bodyLarge?.fontSize ?? 16)
                            .clamp(16.0, 24.0),
                        color: theme.colorScheme.primary,
                      ),
                    )
                  : null,
            ),
            // The count leads the words, so it stays beside them however wide
            // the window is (#2231), on the baseline of their first line.
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  FigureCountCell(
                    label: countLabel,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (custom != null)
                          _EmphasisLine(
                            spans: capitalizedEmphasisLead(custom, capitalize),
                            style: theme.textTheme.bodyLarge,
                          )
                        else
                          SelectableLine(
                            child: Text(
                              capitalizeFirstLetter(
                                showVerbose ? verboseText : text,
                                capitalize: capitalize,
                              ),
                              style: theme.textTheme.bodyLarge,
                            ),
                          ),
                        if (uncounted)
                          NotCountedMark(
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        if (notes != null && note.isNotEmpty)
                          _EmphasisLine(
                            spans: notes,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontStyle: FontStyle.italic,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // The badge is chrome around the figure, not part of it: leaving
            // it selectable would copy a label between lines.
            if (isImportGap) ...[
              const SizedBox(width: 8),
              const SelectionContainer.disabled(child: ImportGapBadge()),
            ],
          ],
        ),
      ),
    );
  }
}

/// A line of the caller's own words with its emphasis drawn: the marks show as
/// bold and underline, and a copy writes them back (#3120 P9).
class _EmphasisLine extends StatelessWidget {
  const _EmphasisLine({required this.spans, required this.style});

  final List<EmphasisSpan> spans;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => SelectableLine(
    copyText: (start, end) => emphasisMarkup(spans, start, end),
    child: Text.rich(emphasisTextSpan(spans), style: style),
  );
}
