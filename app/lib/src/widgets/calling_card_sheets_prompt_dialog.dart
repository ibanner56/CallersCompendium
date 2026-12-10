import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_motion.dart';

/// Asks, before several calling cards print (a program's dances, or dances
/// selected in the Collection), whether to tile them several to a page of
/// ordinary paper or print one card per page at the card's own size.
///
/// Result contract:
/// * `null` — the user cancelled **or** dismissed the dialog. The caller MUST
///   not print.
/// * `true` — several cards to a page ([CallingCardSettings.onSheets] on).
/// * `false` — one card per page.
///
/// The dialog starts on [initialOnSheets], the Settings › Experimental ›
/// Calling cards › Several cards to a page switch. Choosing here does not
/// change that setting.
class CallingCardSheetsPromptDialog extends StatefulWidget {
  const CallingCardSheetsPromptDialog({
    super.key,
    required this.initialOnSheets,
  });

  final bool initialOnSheets;

  /// Shows the dialog; see the class's result contract.
  static Future<bool?> show(
    BuildContext context, {
    required bool initialOnSheets,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (_) =>
          CallingCardSheetsPromptDialog(initialOnSheets: initialOnSheets),
      animationStyle: AppMotion.styleFor(context),
    );
  }

  @override
  State<CallingCardSheetsPromptDialog> createState() =>
      _CallingCardSheetsPromptDialogState();
}

class _CallingCardSheetsPromptDialogState
    extends State<CallingCardSheetsPromptDialog> {
  late bool _onSheets = widget.initialOnSheets;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      key: const ValueKey('calling-card-sheets-prompt'),
      // Two choices with a second line each outgrow a phone in landscape or
      // at large text sizes.
      scrollable: true,
      title: Text(l10n.callingCardsPrintPromptTitle),
      content: RadioGroup<bool>(
        groupValue: _onSheets,
        onChanged: (v) {
          if (v != null) setState(() => _onSheets = v);
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioListTile<bool>(
              key: const ValueKey('calling-card-sheets-prompt-tiled'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: true,
              title: Text(l10n.callingCardsPrintPromptSheets),
              subtitle: Text(l10n.callingCardsPrintPromptSheetsDetail),
            ),
            RadioListTile<bool>(
              key: const ValueKey('calling-card-sheets-prompt-one-per-page'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: false,
              title: Text(l10n.callingCardsPrintPromptOnePerPage),
              subtitle: Text(l10n.callingCardsPrintPromptOnePerPageDetail),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const ValueKey('calling-card-sheets-prompt-confirm'),
          onPressed: () => Navigator.of(context).pop(_onSheets),
          child: Text(l10n.callingCardsPrintPromptConfirm),
        ),
      ],
    );
  }
}
