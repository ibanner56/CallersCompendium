import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../search/facet_labels.dart';
import '../theme/app_theme_extension.dart';
import 'program_status_labels.dart';

/// Icon + text label for a [ProgramStatus]. Pairs an icon with text so status
/// is never conveyed by color alone (`docs/research/accessibility-baseline.md`,
/// `docs/design/ux.md` cross-cutting rule).
({IconData icon, String label}) programStatusPresentation(
  ProgramStatus status,
  AppLocalizations l10n,
) => switch (status) {
  ProgramStatus.draft => (
    icon: Icons.edit_note_outlined,
    label: programStatusLabel(l10n, status),
  ),
  ProgramStatus.finalized => (
    icon: Icons.check_circle_outline,
    label: programStatusLabel(l10n, status),
  ),
  ProgramStatus.performed => (
    icon: Icons.event_available_outlined,
    label: programStatusLabel(l10n, status),
  ),
};

/// The §2 semantic color for a [ProgramStatus], read from [AppThemeExtension]
/// so it tracks light / dark / high-contrast. Color is only ever additive here
/// — the icon + text label already carry the meaning.
Color programStatusColor(ProgramStatus status, ThemeData theme) {
  final ext = theme.extension<AppThemeExtension>();
  final fallback = theme.colorScheme.onSurfaceVariant;
  return switch (status) {
    ProgramStatus.draft => ext?.statusDraft ?? fallback,
    ProgramStatus.finalized => ext?.statusFinalized ?? fallback,
    ProgramStatus.performed => ext?.statusPerformed ?? fallback,
  };
}

/// Icon + text label for a [DanceStatus]. Mirrors [programStatusPresentation]
/// so dance and program status are built the same way. `active` renders no chip
/// in the UI, but is mapped here for exhaustiveness.
({IconData icon, String label}) danceStatusPresentation(
  DanceStatus status,
  AppLocalizations l10n,
) => switch (status) {
  DanceStatus.active => (
    icon: Icons.check_circle_outline,
    label: danceStatusLabel(l10n, DanceStatus.active),
  ),
  DanceStatus.deprecated => (
    icon: Icons.history_toggle_off,
    label: danceStatusLabel(l10n, DanceStatus.deprecated),
  ),
  DanceStatus.broken => (
    icon: Icons.report_problem_outlined,
    label: danceStatusLabel(l10n, DanceStatus.broken),
  ),
  DanceStatus.draft => (
    icon: Icons.edit_note_outlined,
    label: danceStatusLabel(l10n, DanceStatus.draft),
  ),
  DanceStatus.variation => (
    icon: Icons.alt_route,
    label: danceStatusLabel(l10n, DanceStatus.variation),
  ),
};

/// The §2 semantic color for a [DanceStatus], read from [AppThemeExtension]
/// (`statusDeprecated` / `statusBroken`) so it tracks light / dark /
/// high-contrast. Color is only ever additive — the icon + text label already
/// carry the meaning. These are the tokens built for dance status that the
/// previous plain-`Chip` rendering never used.
Color danceStatusColor(DanceStatus status, ThemeData theme) {
  final ext = theme.extension<AppThemeExtension>();
  final fallback = theme.colorScheme.onSurfaceVariant;
  return switch (status) {
    DanceStatus.active => fallback,
    DanceStatus.deprecated => ext?.statusDeprecated ?? fallback,
    DanceStatus.broken => ext?.statusBroken ?? fallback,
    DanceStatus.draft => ext?.statusDeprecated ?? fallback,
    DanceStatus.variation => ext?.statusDeprecated ?? fallback,
  };
}

/// Shared status-chip construction (icon + text) tinted with a semantic
/// [color] using the §2 treatment: a [AppThemeExtension.statusTintAlpha]
/// [color] fill, a full-alpha [color] border, and an icon in [color] moved
/// only as far as it needs to clear 3:1 on the fill
/// ([AppThemeExtension.statusIconColor]). The
/// label text uses the theme's `onSurface`, which clears WCAG AA (≥4.5:1)
/// against the tinted fill in every bundled theme, including high contrast,
/// when the chip sits on the canvas or on a card or sheet
/// (`surfaceContainerLow`); `palette_contrast_test.dart` checks both, and the
/// label on `surfaceContainer` too. On the higher tiers (dialogs) it is not
/// guaranteed. Both
/// [ProgramStatusChip] and [DanceStatusChip] delegate here so program and
/// dance status render identically.
class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Chip(
      avatar: Icon(
        icon,
        size: 16,
        color: AppThemeExtension.statusIconColor(color, theme.colorScheme),
      ),
      label: Text(label, style: TextStyle(color: theme.colorScheme.onSurface)),
      backgroundColor: color.withValues(
        alpha: AppThemeExtension.statusTintAlpha,
      ),
      // Full alpha: at 50% the border fell below the 3:1 a component boundary
      // needs. The token itself clears 3:1 on the surface.
      side: BorderSide(color: color),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

/// Compact status chip for a program (icon + text), tinted with the §2 status
/// color for the active theme.
class ProgramStatusChip extends StatelessWidget {
  const ProgramStatusChip({super.key, required this.status});

  final ProgramStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = programStatusPresentation(status, AppLocalizations.of(context));
    return StatusChip(
      icon: p.icon,
      label: p.label,
      color: programStatusColor(status, theme),
    );
  }
}

/// Compact chip marking an archived program (icon + text), shown beside its
/// [ProgramStatusChip] on the Programs list row and the summary. Neutral
/// colour: archiving is not a status, and the label carries the meaning. It
/// uses the scheme's `outline`, which clears the chip's label and border
/// contrast in every bundled theme; `onSurfaceVariant` fell short of 4.5:1
/// for the label in Everforest Light when this chip was added, before that
/// palette's onSurface was darkened (`palette_contrast_test.dart`).
class ProgramArchivedChip extends StatelessWidget {
  const ProgramArchivedChip({super.key});

  @override
  Widget build(BuildContext context) => StatusChip(
    key: const ValueKey('program-archived-chip'),
    icon: Icons.archive_outlined,
    label: AppLocalizations.of(context).programsArchivedLabel,
    color: Theme.of(context).colorScheme.outline,
  );
}

/// Compact status chip for a dance's non-active [DanceStatus] (Deprecated /
/// Broken). Shares [StatusChip] with [ProgramStatusChip] so dance status finally
/// uses the `statusDeprecated` / `statusBroken` tokens instead of a plain chip.
class DanceStatusChip extends StatelessWidget {
  const DanceStatusChip({super.key, required this.status})
    : assert(
        status != DanceStatus.active,
        'DanceStatusChip is only for non-active statuses; active renders no '
        'chip in the UI.',
      );

  final DanceStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = danceStatusPresentation(status, AppLocalizations.of(context));
    return StatusChip(
      icon: p.icon,
      label: p.label,
      color: danceStatusColor(status, theme),
    );
  }
}
