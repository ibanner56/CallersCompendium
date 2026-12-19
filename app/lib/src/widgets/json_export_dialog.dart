import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../export/share_file.dart';
import '../theme/app_motion.dart';

/// The delivery choices offered for a canonical JSON export.
enum JsonExportChoice { save, copy, share }

/// Shows the JSON delivery choice dialog.
///
/// Dismissing the dialog (including barrier, back, and platform dismissal)
/// returns `null`, which callers treat exactly like [JsonExportChoice] cancel.
Future<JsonExportChoice?> showJsonExportChoiceDialog(BuildContext context) =>
    showDialog<JsonExportChoice>(
      context: context,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        return AlertDialog(
          title: Text(l10n.exportJsonDialogTitle),
          content: Text(l10n.exportJsonDialogMessage),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(JsonExportChoice.save),
              child: Text(
                isBundleShareUnsupported()
                    ? l10n.exportSaveEllipsis
                    : l10n.exportJsonSave,
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(JsonExportChoice.copy),
              child: Text(l10n.exportJsonCopy),
            ),
            // Linux's share sheet cannot carry files: Share would save
            // through the same dialog as Save, so it is left out (#3122).
            if (!isBundleShareUnsupported())
              TextButton(
                onPressed: () =>
                    Navigator.of(context).pop(JsonExportChoice.share),
                child: Text(l10n.exportJsonShare),
              ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.exportJsonCancel),
            ),
          ],
        );
      },
      animationStyle: AppMotion.styleFor(context),
    );
