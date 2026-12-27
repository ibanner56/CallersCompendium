import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_motion.dart';

/// Asks whether to add a dance a program already holds: the add-to-program
/// sheet always, and the builder's picker while **Repeated dances** says to
/// ask. **Add again** is the primary button; **Cancel** (and a dismissal)
/// returns false, and whatever asked stays open for another choice. Adding a
/// dance is undoable, so this is a named exception to the
/// confirm-only-without-Undo rule (`docs/design/ux.md` §1), not a destructive
/// confirm.
Future<bool> confirmAddAgain(
  BuildContext context, {
  required String danceTitle,
  required String programTitle,
  required int count,
  required AppLocalizations l10n,
}) async {
  final again = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const ValueKey('add-again-dialog'),
      title: Text(l10n.programsAddAgainTitle),
      content: Text(l10n.programsAddAgainBody(danceTitle, programTitle, count)),
      actions: [
        TextButton(
          key: const ValueKey('add-again-cancel'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const ValueKey('add-again-confirm'),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(l10n.programsAddAgain),
        ),
      ],
    ),
    animationStyle: AppMotion.styleFor(context),
  );
  return again ?? false;
}
