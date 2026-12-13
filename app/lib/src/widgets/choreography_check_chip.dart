import 'dart:async';

import 'package:compendium_core/compendium_core.dart' show Dance, Dialect;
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
import '../data/capitalize_figures_scope.dart';
import '../data/choreography_check.dart';
import '../data/figure_summary.dart';
import '../data/user_figures_scope.dart';
import '../theme/app_motion.dart';
import '../theme/app_theme_extension.dart';
import '../theme/app_spacing.dart';

/// Names one of a dance's top-level figures (counted from 0) for the
/// explanation sheet, or null when there is no such figure.
typedef FigureDescriber = String? Function(int figure);

/// Names top-level figure [index] (counted from 0) of [dance] for the
/// check's sheet, in the words the figure table uses for it (the dialect,
/// discouraged terms, decimal turns and capitals settings), under its phrase
/// part (A2), or by its number when the dance has no parts. Null when
/// [dance] has no such figure.
String? describeCheckedFigure(
  BuildContext context,
  Dance dance,
  Dialect dialect,
  int index,
) {
  final section = dance.sectionedFigures
      .where((section) => section.index == index)
      .firstOrNull;
  if (section == null) return null;
  final l10n = AppLocalizations.of(context);
  final text = capitalizeFirstLetter(
    renderFigureSummary(
      context,
      UserFiguresScope.rendererOf(context),
      section.figure,
      dialect,
    ),
    capitalize: CapitalizeFiguresScope.of(context),
  );
  return section.label.isEmpty
      ? l10n.danceCheckFigureNumbered(index + 1, text)
      : l10n.danceCheckFigureInPart(section.label, text);
}

/// The experimental choreography check (#1031, ADR-008 §3.1), on a dance's
/// details and in the editor: a chip naming what Rubric found when it danced
/// [dance]'s figures, which opens a sheet that explains it.
///
/// The check runs on [choreographyCheckRunner] when the chip is shown and
/// again when [dance] is replaced by one with other choreography
/// ([sameChoreography]); nothing is stored (ADR-008 §3.1). While
/// it runs the chip says so. The wording is a finding, never a verdict:
/// "Can't check yet" is never shown as a failure, and an assumed
/// progression is always named as assumed.
class ChoreographyCheckChip extends StatefulWidget {
  const ChoreographyCheckChip({
    super.key,
    required this.dance,
    required this.describeFigure,
    this.canEdit = true,
  });

  final Dance dance;

  /// Names the figures the sheet points to. Called when the sheet opens, for
  /// the figures it will name, and not again.
  final FigureDescriber describeFigure;

  /// Whether the dance can be edited here, so the sheet may suggest marking
  /// the progression in the editor. False for an online preview.
  final bool canEdit;

  @override
  State<ChoreographyCheckChip> createState() => _ChoreographyCheckChipState();
}

class _ChoreographyCheckChipState extends State<ChoreographyCheckChip> {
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
  void didUpdateWidget(ChoreographyCheckChip oldWidget) {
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
    final l10n = AppLocalizations.of(context);
    final result = _result;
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
          result == null ? Icons.fact_check_outlined : _icon(result),
          size: 18,
          color: color == null
              ? null
              : AppThemeExtension.statusIconColor(color, scheme),
        ),
        label: Text(
          result == null
              ? l10n.danceCheckRunning
              : choreographyCheckLabel(l10n, result),
        ),
        onPressed: result == null ? null : () => _open(context, result),
      ),
    );
  }

  void _open(BuildContext context, Verification result) {
    // Named now, against the dance this result is for: the sheet keeps these
    // and never calls back into the screen that shows the chip, which may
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

  // Each state its own icon, so a result that rests on a guess never looks
  // like one that rests on the record (ADR-008 §3.1). A refusal never uses a
  // dance status icon, so it does not read as the dance's Broken status.
  static IconData _icon(Verification result) => switch (result) {
    Works() => Icons.check_circle_outline,
    WorksIfProgressionAssumed() => Icons.help_outline,
    DoesNotProgress() => Icons.error_outline,
    FigureDidNotFit() => Icons.extension_off_outlined,
    CannotCheckYet() => Icons.hourglass_empty,
  };
}

/// The status colour the chip is tinted with for [result], from the theme's
/// status tokens ([AppThemeExtension]), the ones the program and dance
/// status chips use:
///
/// - a result that compiled, [Works] (labelled "Verified") and
///   [WorksIfProgressionAssumed], takes `statusFinalized`, the "done" green;
/// - one the check found wrong, [DoesNotProgress] and [FigureDidNotFit],
///   takes `statusBroken`, the theme's error colour;
/// - [CannotCheckYet], where the check declined the dance (a free-text or
///   custom figure, one Rubric can't read yet), takes `statusDeprecated`, the
///   neutral between the two.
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
  DoesNotProgress(:final assumed) => assumed,
  FigureDidNotFit(:final figure, :final assumed) => [?figure, ...assumed],
  CannotCheckYet(:final figure) => [?figure],
};

/// The chip's words for [result] (ADR-008 §3.1's five states). A finding
/// that rests on an assumed progression says so on the chip itself.
String choreographyCheckLabel(AppLocalizations l10n, Verification result) =>
    switch (result) {
      Works() => l10n.danceCheckWorks,
      WorksIfProgressionAssumed() => l10n.danceCheckWorksIfProgressionAssumed,
      DoesNotProgress(:final assumed) when assumed.isNotEmpty =>
        l10n.danceCheckDoesNotProgressIfProgressionAssumed,
      DoesNotProgress() => l10n.danceCheckDoesNotProgress,
      FigureDidNotFit(:final assumed) when assumed.isNotEmpty =>
        l10n.danceCheckFigureDidNotFitIfProgressionAssumed,
      FigureDidNotFit() => l10n.danceCheckFigureDidNotFit,
      CannotCheckYet() => l10n.danceCheckCannotCheckYet,
    };

/// The sheet the chip opens: what the check found, where, and that it is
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

  /// As [ChoreographyCheckChip.canEdit].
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
      case DoesNotProgress(assumed: final figures):
        say(l10n.danceCheckDoesNotProgressBody);
        assumed(figures);
      case FigureDidNotFit(figure: final index, assumed: final figures):
        final described = index == null ? null : describeFigure(index);
        if (index == null) {
          say(l10n.danceCheckNoFigurePerformsProgression);
        } else if (described == null) {
          say(l10n.danceCheckFigureDidNotFitUnnamedBody);
        } else {
          say(l10n.danceCheckFigureDidNotFitBody);
          figure(index);
        }
        assumed(figures);
      case CannotCheckYet(reason: final reason, figure: final index):
        _cannotCheck(l10n, reason, index, say, figure);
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
    void Function(int?) figure,
  ) {
    switch (reason) {
      case CannotCheckReason.freeText:
        say(l10n.danceCheckFreeTextBody);
      case CannotCheckReason.noFigures:
        say(l10n.danceCheckNoFiguresBody);
      case CannotCheckReason.unreadable:
        say(l10n.danceCheckUnreadableBody);
      case CannotCheckReason.internalError:
        say(l10n.danceCheckInternalErrorBody);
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
