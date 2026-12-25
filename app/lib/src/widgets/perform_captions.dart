import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// "Timing only", under the dance-start toggle in Perform's footer (#3130).
///
/// The footer's height comes from `_danceStartHeight` in
/// `perform_program_screen.dart`, which measures this text in this style:
/// change the two together.
class DanceStartCaption extends StatelessWidget {
  const DanceStartCaption({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      AppLocalizations.of(context).performDanceStartCaption,
      key: const ValueKey('perform-dance-start-caption'),
      textAlign: TextAlign.center,
      style: theme.textTheme.labelSmall?.copyWith(
        color: theme.colorScheme.onSurface,
      ),
    );
  }
}

/// How the Adjust sheet's edits last, under its title once there is one to
/// keep (#3130).
class AdjustKeepsCaption extends StatelessWidget {
  const AdjustKeepsCaption({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      AppLocalizations.of(context).performAdjustKeepsCaption,
      key: const ValueKey('adjust-keeps-caption'),
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
