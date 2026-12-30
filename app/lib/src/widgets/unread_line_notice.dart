import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_spacing.dart';

/// Under a figure row made from a typed line that the app could not read: says
/// so, and asks which figure it is (ADR-015). It waits in the list rather than
/// opening anything, so a caller typing on is not interrupted.
class UnreadLineNotice extends StatelessWidget {
  const UnreadLineNotice({
    super.key,
    required this.hasGuess,
    required this.onChoose,
    required this.onSkip,
  });

  /// Whether the app has a guess for the caller to check.
  final bool hasGuess;

  final VoidCallback onChoose;

  /// Leaves the line as text.
  final VoidCallback onSkip;

  /// What the notice says, for the announcement of the row it is under.
  static String message(AppLocalizations l10n, {required bool hasGuess}) =>
      hasGuess ? l10n.unreadLineGuessNotice : l10n.unreadLineNotice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final color = theme.colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(
        left: AppSpacing.xs,
        right: AppSpacing.xs,
        bottom: AppSpacing.xxs,
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.xs,
        children: [
          Text(
            message(l10n, hasGuess: hasGuess),
            style: theme.textTheme.bodyMedium,
          ),
          TextButton(
            key: const ValueKey('unread-line-choose'),
            onPressed: onChoose,
            child: Text(
              hasGuess ? l10n.unreadLineCheckGuess : l10n.unreadLineChoose,
              style: TextStyle(color: color),
            ),
          ),
          TextButton(
            key: const ValueKey('unread-line-skip'),
            onPressed: onSkip,
            child: Text(l10n.unreadLineSkip, style: TextStyle(color: color)),
          ),
        ],
      ),
    );
  }
}
