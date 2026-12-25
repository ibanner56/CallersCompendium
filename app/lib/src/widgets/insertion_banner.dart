import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_spacing.dart';
import '../theme/on_selection_fill.dart';
import '../theme/state_fills.dart';

/// The program builder's banner above the inline picker while "Add a dance
/// before/after" waits for a dance: which slot it goes beside, and Cancel.
class InsertionBanner extends StatelessWidget {
  const InsertionBanner({
    super.key,
    required this.targetTitle,
    required this.after,
    required this.onCancel,
  });

  /// The title of the slot the dance goes beside.
  final String targetTitle;

  /// Whether it goes after that slot, rather than before it.
  final bool after;

  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Material(
      key: const ValueKey('insertion-banner'),
      color: colors.secondaryContainer,
      child: OnSelectionFill(
        color: colors.onSecondaryContainer,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            children: [
              Icon(
                after ? Icons.vertical_align_bottom : Icons.vertical_align_top,
                color: colors.onSecondaryContainer,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  after
                      ? l10n.programsAddingAfterBanner(targetTitle)
                      : l10n.programsAddingBeforeBanner(targetTitle),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.onSecondaryContainer,
                  ),
                ),
              ),
              TextButton(
                key: const ValueKey('insertion-banner-cancel'),
                // The banner's own foreground: the theme's primary is not
                // legible on its fill in every theme (#3118).
                style: textButtonStyleIn(colors.onSecondaryContainer),
                onPressed: onCancel,
                child: Text(l10n.commonCancel),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
