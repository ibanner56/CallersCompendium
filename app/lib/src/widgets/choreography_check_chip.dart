import 'dart:async';

import 'package:compendium_core/compendium_core.dart'
    show Dance, Dialect, FigureSteps, ParseQuality, Progression;
import 'package:compendium_rubric/compendium_rubric.dart'
    show
        CannotCheckReason,
        CannotCheckYet,
        DoesNotProgress,
        FigureDidNotFit,
        Verification,
        Works,
        WorksIfProgressionAssumed;
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/canonical_discouraged_terms_scope.dart';
import '../data/capitalize_figures_scope.dart';
import '../data/choreography_check.dart';
import '../data/figure_summary.dart';
import '../data/user_figures_scope.dart';
import '../search/facet_labels.dart' show progressionLabel;
import '../theme/app_motion.dart';
import '../theme/app_theme_extension.dart';
import '../theme/app_spacing.dart';
import 'emphasis_text.dart';

/// Names one of a dance's top-level figures (counted from 0) for the
/// explanation sheet, or null when there is no such figure.
typedef FigureDescriber = String? Function(int figure);

/// Names top-level figure [index] (counted from 0) of [dance] for the
/// check's sheet, in the words the figure table uses for it (the dialect,
/// discouraged terms, decimal turns and capitals settings), under its phrase
/// part (A2), or by its number when the dance has no parts (headings, comments
/// and diagrams not counted), with its note on a
/// line below, as the table has it: the note can hold the very words the check
/// can't read ("around the major set"). Null when [dance] has no such figure.
String? describeCheckedFigure(
  BuildContext context,
  Dance dance,
  Dialect dialect,
  int index,
) {
  final sections = dance.sectionedFigures;
  final section = sections
      .where((section) => section.index == index)
      .firstOrNull;
  if (section == null) return null;
  final l10n = AppLocalizations.of(context);
  final renderer = UserFiguresScope.rendererOf(context);
  final summary = renderFigureSummary(
    context,
    renderer,
    section.figure,
    dialect,
  );
  final text = capitalizeFirstLetter(
    // Free text, a line's own or a part's, may carry bold and underline
    // marks; the sheet draws none.
    ParseQuality.ofFigures([section.figure]).customFigures > 0
        ? emphasisPlainText(substitutedEmphasisSpans(summary, (words) => words))
        : summary,
    capitalize: CapitalizeFiguresScope.of(context),
  );
  final named = section.label.isEmpty
      ? l10n.danceCheckFigureNumbered(
          sections.map((section) => section.figure).stepNumber(index),
          text,
        )
      : l10n.danceCheckFigureInPart(section.label, text);
  final canonicalTerms = CanonicalDiscouragedTermsScope.of(context);
  final note = emphasisPlainText(
    substitutedEmphasisSpans(
      section.figure.note?.trim() ?? '',
      (words) => canonicalTerms
          ? renderer.renderFreeTextWithCanonicalDiscouragedTerms(words, dialect)
          : renderer.renderFreeText(words, dialect),
    ),
  ).trim();
  return note.isEmpty ? named : '$named\n$note';
}

/// Called by [ChoreographyCheckBuilder] with the check's [result], null while
/// it runs, and [open], which shows the sheet explaining it (null while it
/// runs).
typedef ChoreographyCheckWidgetBuilder =
    Widget Function(
      BuildContext context,
      Verification? result,
      VoidCallback? open,
    );

/// Runs the experimental choreography check (#1031, ADR-008 §3.1) on
/// [dance] and hands its result to [builder], with the opener of the sheet
/// that explains it. [ChoreographyCheckChip] (the editor) and
/// [ChoreographyCheckStrip] (a dance's details) are its two presentations,
/// so the two cannot drift apart in what they run, show or open.
///
/// The check runs on [choreographyCheckRunner] when this is shown and again
/// when [dance] is replaced by one with other choreography
/// ([sameChoreography]); nothing is stored (ADR-008 §3.1). The wording is a
/// finding, never a verdict: "Can't check yet" is never shown as a failure,
/// and an assumed progression is always named as assumed.
class ChoreographyCheckBuilder extends StatefulWidget {
  const ChoreographyCheckBuilder({
    super.key,
    required this.dance,
    required this.describeFigure,
    required this.builder,
    this.canEdit = true,
  });

  final Dance dance;

  /// Names the figures the sheet points to. Called when the sheet opens, for
  /// the figures it will name, and not again.
  final FigureDescriber describeFigure;

  /// Whether the dance can be edited here, so the sheet may suggest marking
  /// the progression in the editor. False for an online preview.
  final bool canEdit;

  final ChoreographyCheckWidgetBuilder builder;

  @override
  State<ChoreographyCheckBuilder> createState() =>
      _ChoreographyCheckBuilderState();
}

class _ChoreographyCheckBuilderState extends State<ChoreographyCheckBuilder> {
  Verification? _result;

  /// Counts checks started, so the answer of one superseded by a newer dance
  /// is dropped rather than shown for the wrong dance.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _check();
  }

  @override
  void didUpdateWidget(ChoreographyCheckBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Only when what Rubric reads changed: see [sameChoreography].
    if (!sameChoreography(oldWidget.dance, widget.dance)) {
      _result = null;
      _check();
    }
  }

  void _check() {
    final generation = ++_generation;
    unawaited(
      choreographyCheckRunner(widget.dance).then((result) {
        if (!mounted || generation != _generation) return;
        setState(() => _result = result);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return widget.builder(
      context,
      result,
      result == null ? null : () => _open(context, result),
    );
  }

  void _open(BuildContext context, Verification result) {
    // Named now, against the dance this result is for: the sheet keeps these
    // and never calls back into the screen that shows the check, which may
    // have moved on to another dance, or gone, while the sheet is open.
    final names = <int, String?>{
      for (final index in figuresNamedBy(result))
        index: widget.describeFigure(index),
    };
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        sheetAnimationStyle: AppMotion.styleFor(context),
        builder: (_) => ChoreographyCheckSheet(
          result: result,
          describeFigure: (index) => names[index],
          canEdit: widget.canEdit,
        ),
      ),
    );
  }
}

/// The choreography check in the dance editor, under the figure list: a
/// button naming what Rubric found when it danced [dance]'s figures, which
/// opens a sheet that explains it ([ChoreographyCheckBuilder]). While the
/// check runs the button says so and does nothing.
class ChoreographyCheckChip extends StatelessWidget {
  const ChoreographyCheckChip({
    super.key,
    required this.dance,
    required this.describeFigure,
    this.canEdit = true,
  });

  final Dance dance;

  /// As [ChoreographyCheckBuilder.describeFigure].
  final FigureDescriber describeFigure;

  /// As [ChoreographyCheckBuilder.canEdit].
  final bool canEdit;

  @override
  Widget build(BuildContext context) => ChoreographyCheckBuilder(
    dance: dance,
    describeFigure: describeFigure,
    canEdit: canEdit,
    builder: _build,
  );

  Widget _build(
    BuildContext context,
    Verification? result,
    VoidCallback? open,
  ) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Tinted like the status chips (`StatusChip`): the result's colour as a
    // tint behind an `onSurface` label, a full-colour border and an icon eased
    // until it reads on the tint. The check while it runs is left untinted.
    final color = result == null ? null : choreographyCheckColor(result, theme);
    // A button rather than a Chip: a chip's label stays on one line and fades
    // out at large text sizes, which could cut "progression assumed" off and
    // leave what reads like a plain "Verified" (ADR-008 §3.1).
    return Tooltip(
      message: l10n.danceCheckTooltip,
      child: OutlinedButton.icon(
        key: ValueKey(
          result == null
              ? 'choreography-check-running'
              : 'choreography-check-chip',
        ),
        style: color == null
            ? null
            : OutlinedButton.styleFrom(
                backgroundColor: color.withValues(
                  alpha: AppThemeExtension.statusTintAlpha,
                ),
                foregroundColor: scheme.onSurface,
                // Hover, focus and press lighten the tint toward the surface,
                // which keeps the label and icon readable; the token or
                // onSurface as the overlay darkened it below AA in several
                // palettes (`palette_contrast_test.dart`).
                overlayColor: scheme.surface,
                // Full colour: the token clears 3:1 on the surface, which a
                // component boundary needs; a faded border would not.
                side: BorderSide(color: color),
              ),
        icon: Icon(
          choreographyCheckIcon(result),
          size: 18,
          color: color == null
              ? null
              : AppThemeExtension.statusIconColor(color, scheme),
        ),
        label: Text(choreographyCheckText(l10n, result)),
        onPressed: open,
      ),
    );
  }
}

/// The choreography check on a dance's details (#3082): a strip across the
/// bottom of the details card, edge to edge, naming what Rubric found when
/// it danced [dance]'s figures, which opens the sheet that explains it
/// ([ChoreographyCheckBuilder]). The same label, icon and colour as the
/// editor's [ChoreographyCheckChip]: the result's colour as a tint behind
/// the label and as a line across the strip's top, and a trailing info icon
/// that marks the strip as something to open.
///
/// While the check runs the strip is untinted, says so, has no info icon and
/// does nothing. It keeps its height wherever the running label and the
/// answer each fit on one line, so nothing below it moves when the answer
/// arrives; at large text or on a narrow screen a label that wraps makes the
/// strip taller rather than being cut off (ADR-008 §3.1). The caller lays it
/// out across the card's full width and clips it to the card's corners.
class ChoreographyCheckStrip extends StatelessWidget {
  const ChoreographyCheckStrip({
    super.key,
    required this.dance,
    required this.describeFigure,
    this.canEdit = true,
  });

  final Dance dance;

  /// As [ChoreographyCheckBuilder.describeFigure].
  final FigureDescriber describeFigure;

  /// As [ChoreographyCheckBuilder.canEdit].
  final bool canEdit;

  /// The size of the strip's icons, as on the editor's button.
  static const double iconSize = 18;

  @override
  Widget build(BuildContext context) => ChoreographyCheckBuilder(
    dance: dance,
    describeFigure: describeFigure,
    canEdit: canEdit,
    builder: _build,
  );

  Widget _build(
    BuildContext context,
    Verification? result,
    VoidCallback? open,
  ) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = result == null ? null : choreographyCheckColor(result, theme);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color?.withValues(alpha: AppThemeExtension.statusTintAlpha),
        // The full colour, where the editor's button has its border: the
        // token clears 3:1 on the card (`palette_contrast_test.dart`). None
        // while the check runs. A box's border takes no room, so the line
        // does not change the strip's height.
        border: color == null ? null : Border(top: BorderSide(color: color)),
      ),
      // Over the whole strip; the button's own semantics carry the tooltip
      // (below), so a screen reader hears one button.
      child: Tooltip(
        message: l10n.danceCheckTooltip,
        excludeFromSemantics: true,
        child: TextButton(
          key: ValueKey(
            result == null
                ? 'choreography-check-strip-running'
                : 'choreography-check-strip',
          ),
          style: TextButton.styleFrom(
            foregroundColor: scheme.onSurface,
            // As on the editor's button: hover, focus and press lighten the
            // tint toward the surface, which keeps the label and icons
            // readable (`palette_contrast_test.dart`).
            overlayColor: scheme.surface,
            shape: const RoundedRectangleBorder(),
            // No box of its own, whatever the theme's buttons wear (High
            // contrast outlines them): the strip is edged by the card and by
            // its top line. Keyboard focus is ringed by `FocusRingLayer`.
            side: BorderSide.none,
            alignment: AlignmentDirectional.centerStart,
            // Lined up with the card's own content.
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            minimumSize: const Size.fromHeight(kMinInteractiveDimension),
          ),
          onPressed: open,
          child: Semantics(
            tooltip: l10n.danceCheckTooltip,
            child: Row(
              children: [
                Icon(
                  choreographyCheckIcon(result),
                  size: iconSize,
                  color: color == null
                      ? null
                      : AppThemeExtension.statusIconColor(
                          color,
                          scheme,
                          // On the details card (`surfaceContainer`).
                          onContainer: true,
                        ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(choreographyCheckText(l10n, result))),
                // Marks the strip as something to open; the button's own label
                // and tooltip already say what it is, so it is not announced.
                // While the check runs there is nothing to open: it is left
                // out, and an empty box of its size keeps the strip's height
                // (the label's line count aside).
                const SizedBox(width: AppSpacing.sm),
                if (result == null)
                  const SizedBox.square(dimension: iconSize)
                else
                  ExcludeSemantics(
                    child: Icon(
                      Icons.info_outline,
                      key: const ValueKey('choreography-check-strip-info'),
                      size: iconSize,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The icon the check shows for [result], or for the check while it runs
/// (null).
///
/// Each state its own icon, so a result that rests on a guess never looks
/// like one that rests on the record (ADR-008 §3.1). A refusal never uses a
/// dance status icon, so it does not read as the dance's Broken status.
IconData choreographyCheckIcon(Verification? result) => switch (result) {
  null => Icons.fact_check_outlined,
  Works() => Icons.check_circle_outline,
  WorksIfProgressionAssumed() => Icons.help_outline,
  DoesNotProgress() => Icons.error_outline,
  FigureDidNotFit() => Icons.extension_off_outlined,
  CannotCheckYet() => Icons.hourglass_empty,
};

/// The check's words for [result], or for the check while it runs (null).
String choreographyCheckText(AppLocalizations l10n, Verification? result) =>
    result == null
    ? l10n.danceCheckRunning
    : choreographyCheckLabel(l10n, result);

/// The status colour the check is tinted with for [result], from the theme's
/// status tokens ([AppThemeExtension]), the ones the program and dance
/// status chips use:
///
/// - a result that compiled, [Works] (labelled "Verified") and
///   [WorksIfProgressionAssumed], takes `statusFinalized`, the "done" green;
/// - one the check found wrong, [DoesNotProgress] and [FigureDidNotFit],
///   takes `statusBroken`, the theme's error colour (or the coral a palette
///   keeps by hand, `GalleryPalettes.statusBrokenFor`);
/// - [CannotCheckYet], where the check declined the dance (a free-text or
///   custom figure, one Rubric can't read yet, a progression the dance
///   doesn't mark, or a dance with no progression, which Rubric does not
///   check at all), takes `statusDeprecated`, the neutral grey between the
///   two.
///
/// Colour never carries the meaning alone: each result has its own label and
/// icon. Without the extension (a bare test theme) it falls back to the
/// scheme's own roles.
Color choreographyCheckColor(Verification result, ThemeData theme) {
  final ext = theme.extension<AppThemeExtension>();
  final scheme = theme.colorScheme;
  return switch (result) {
    Works() ||
    WorksIfProgressionAssumed() => ext?.statusFinalized ?? scheme.primary,
    DoesNotProgress() || FigureDidNotFit() => ext?.statusBroken ?? scheme.error,
    CannotCheckYet() => ext?.statusDeprecated ?? scheme.onSurfaceVariant,
  };
}

/// The top-level figures the sheet for [result] names.
Iterable<int> figuresNamedBy(Verification result) => switch (result) {
  Works() => const [],
  WorksIfProgressionAssumed(:final assumed) => assumed,
  DoesNotProgress() => const [],
  FigureDidNotFit(:final figure) => [?figure],
  CannotCheckYet(:final figure) => [?figure],
};

/// The check's words for [result] (ADR-008 §3.1's five states). A pass that
/// rests on an assumed progression says so in the label itself.
String choreographyCheckLabel(AppLocalizations l10n, Verification result) =>
    switch (result) {
      Works() => l10n.danceCheckWorks,
      WorksIfProgressionAssumed() => l10n.danceCheckWorksIfProgressionAssumed,
      DoesNotProgress() => l10n.danceCheckDoesNotProgress,
      FigureDidNotFit() => l10n.danceCheckFigureDidNotFit,
      CannotCheckYet() => l10n.danceCheckCannotCheckYet,
    };

/// The sheet the check opens: what the check found, where, and that it is
/// experimental.
class ChoreographyCheckSheet extends StatelessWidget {
  const ChoreographyCheckSheet({
    super.key,
    required this.result,
    required this.describeFigure,
    this.canEdit = true,
  });

  final Verification result;
  final FigureDescriber describeFigure;

  /// As [ChoreographyCheckBuilder.canEdit].
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final paragraphs = <Widget>[];

    void say(String text) => paragraphs.add(
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Text(text, style: theme.textTheme.bodyMedium),
      ),
    );

    // A figure the check names, on a line of its own. A figure the dance no
    // longer has (it changed while the sheet was open) is left out.
    void figure(int? index) {
      final described = index == null ? null : describeFigure(index);
      if (described == null) return;
      paragraphs.add(
        Padding(
          padding: const EdgeInsets.only(
            left: AppSpacing.md,
            bottom: AppSpacing.sm,
          ),
          child: Text(described, style: theme.textTheme.bodyMedium),
        ),
      );
    }

    // Every result that rests on a guessed progression says so and where
    // (ADR-008 §3.1: an assumed progression is always shown as assumed).
    void assumed(List<int> figures) {
      if (figures.isEmpty) return;
      if (figures.any((index) => describeFigure(index) != null)) {
        say(l10n.danceCheckAssumedNote);
        figures.forEach(figure);
      } else {
        say(l10n.danceCheckAssumedUnnamedNote);
      }
      if (canEdit) say(l10n.danceCheckAssumedHint);
    }

    switch (result) {
      case Works():
        say(l10n.danceCheckWorksBody);
      case WorksIfProgressionAssumed(assumed: final figures):
        say(l10n.danceCheckWorksIfProgressionAssumedBody);
        assumed(figures);
      case DoesNotProgress():
        say(l10n.danceCheckDoesNotProgressBody);
      case FigureDidNotFit(figure: final index):
        final described = index == null ? null : describeFigure(index);
        if (index == null) {
          say(l10n.danceCheckNoFigurePerformsProgression);
        } else if (described == null) {
          say(l10n.danceCheckFigureDidNotFitUnnamedBody);
        } else {
          say(l10n.danceCheckFigureDidNotFitBody);
          figure(index);
        }
      case CannotCheckYet(reason: final reason, figure: final index):
        _cannotCheck(l10n, reason, index, say, figure, canEdit: canEdit);
    }
    say(l10n.danceCheckExperimentalNote);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          key: const ValueKey('choreography-check-sheet'),
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.danceCheckTooltip, style: theme.textTheme.labelLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(
              choreographyCheckLabel(l10n, result),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.md),
            ...paragraphs,
          ],
        ),
      ),
    );
  }

  void _cannotCheck(
    AppLocalizations l10n,
    CannotCheckReason reason,
    int? index,
    void Function(String) say,
    void Function(int?) figure, {
    required bool canEdit,
  }) {
    switch (reason) {
      case CannotCheckReason.progressionNotMarked:
        say(l10n.danceCheckNoProgressionBody);
        if (canEdit) say(l10n.danceCheckNoProgressionHint);
      case CannotCheckReason.freeText:
        if (index != null && describeFigure(index) != null) {
          say(l10n.danceCheckFreeTextFigureBody);
          figure(index);
        } else {
          say(l10n.danceCheckFreeTextBody);
        }
      case CannotCheckReason.noFigures:
        say(l10n.danceCheckNoFiguresBody);
      case CannotCheckReason.unreadable:
        say(l10n.danceCheckUnreadableBody);
      case CannotCheckReason.internalError:
        say(l10n.danceCheckInternalErrorBody);
      case CannotCheckReason.noProgression:
        // Not "yet": the check does not look at a dance without a
        // progression, and that is not something it is waiting to learn.
        // The sentence names the field's value by its own label, since such
        // a dance can still mark a figure as its progression.
        // (`danceCheckNoProgressionBody`, for all its name, is the sentence
        // of `progressionNotMarked` below.)
        say(
          l10n.danceCheckProgressionNoneBody(
            progressionLabel(l10n, Progression.none),
          ),
        );
      case CannotCheckReason.deferred || CannotCheckReason.unsupported:
        if (index != null && describeFigure(index) != null) {
          say(l10n.danceCheckNotYetFigureBody);
          figure(index);
        } else {
          say(l10n.danceCheckNotYetDanceBody);
        }
    }
  }
}
