import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';
import 'confirm_discard_changes.dart';
import 'picture_text_buttons.dart';

/// Import's **From a photo of text…** sheet: reads a picture's text on the
/// device ([PictureTextButtons]) into a box where the user corrects it.
/// **Review import** closes the sheet with the text, which the import screen
/// reads as it reads a text file; Cancel closes it with nothing.
///
/// Corrected text is not lost to a stray tap: once it differs from what the
/// sheet opened with, Back, Escape and a tap outside ask first
/// ([DiscardChangesGuard]), and the sheet cannot be swiped down.
class ImportPhotoTextSheet extends StatefulWidget {
  const ImportPhotoTextSheet({super.key, this.initialText = ''});

  /// The text the box opens with: what an earlier visit left in it.
  final String initialText;

  /// Opens the sheet and resolves to the text to import, or null when the
  /// user closed it.
  static Future<String?> show(BuildContext context, {String initialText = ''}) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // A swipe would close the sheet without asking; see the class comment.
      enableDrag: false,
      builder: (_) => ImportPhotoTextSheet(initialText: initialText),
      sheetAnimationStyle: AppMotion.styleFor(context),
    );
  }

  @override
  State<ImportPhotoTextSheet> createState() => _ImportPhotoTextSheetState();
}

class _ImportPhotoTextSheetState extends State<ImportPhotoTextSheet> {
  late final _textController = TextEditingController(text: widget.initialText);

  /// Puts a picture's [text] in the box, after any already there: a card's
  /// back or a book's next page belongs with the first. No blank line goes
  /// between them, because one starts another dance.
  void _addText(String text) {
    final before = _textController.text.trimRight();
    _textController.text = before.isEmpty ? text : '$before\n$text';
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final media = MediaQuery.of(context);
    return ListenableBuilder(
      listenable: _textController,
      builder: (context, _) {
        final text = _textController.text;
        return DiscardChangesGuard(
          dirty: text != widget.initialText,
          child: Padding(
            // The route does not lift a sheet above the keyboard.
            padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: media.size.height * 0.9),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.importPhotoTextTitle,
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            l10n.importPhotoTextHelp,
                            style: theme.textTheme.bodyMedium,
                          ),
                          PictureTextButtons(
                            keyPrefix: 'import-photo-text',
                            onText: _addText,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          TextField(
                            key: const ValueKey('import-photo-text-field'),
                            controller: _textController,
                            minLines: 5,
                            maxLines: 12,
                            keyboardType: TextInputType.multiline,
                            textInputAction: TextInputAction.newline,
                            decoration: InputDecoration(
                              labelText: l10n.importPhotoTextFieldLabel,
                              alignLabelWithHint: true,
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      0,
                      AppSpacing.md,
                      AppSpacing.md,
                    ),
                    child: OverflowBar(
                      alignment: MainAxisAlignment.end,
                      spacing: AppSpacing.sm,
                      overflowAlignment: OverflowBarAlignment.end,
                      children: [
                        TextButton(
                          key: const ValueKey('import-photo-text-cancel'),
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(l10n.commonCancel),
                        ),
                        FilledButton(
                          key: const ValueKey('import-photo-text-review'),
                          onPressed: text.trim().isEmpty
                              ? null
                              : () => Navigator.of(context).pop(text),
                          child: Text(l10n.importReviewReviewButton),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
