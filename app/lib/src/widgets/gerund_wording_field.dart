import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_spacing.dart';
import 'synced_text_limit.dart';
import 'wording_condition_notes.dart';

/// How a figure reads when it says how another one is danced, and the caller's
/// own wording for that (#2996): a live line showing today's reading, with a
/// button that opens an empty field.
///
/// Shared by the dialect editor and the editor of a figure of the user's own.
class GerundWordingField extends StatelessWidget {
  const GerundWordingField({
    required this.id,
    required this.line,
    required this.controller,
    required this.vocabulary,
    required this.check,
    required this.unknownSlots,
    required this.onOpen,
    required this.onChanged,
    required this.onRemove,
    super.key,
  });

  /// What tells this field's keys from another's.
  final String id;

  /// How the figure reads now, or null when that can't be shown.
  final String? line;

  /// The caller's own wording, or null while the app's is used.
  final TextEditingController? controller;
  final WordingVocabulary vocabulary;

  /// The wording as typed, read against [vocabulary].
  final WordingCheck check;

  /// What to say about slots the figure doesn't have, or null.
  final String? unknownSlots;
  final VoidCallback onOpen;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  static final RegExp _lineBreaks = RegExp(r'\r\n|[\r\n\u2028\u2029]');

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final controller = this.controller;
    final typed = controller?.text.trim().isNotEmpty ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (line case final line?)
          Text(
            l10n.gerundWordingLine(line),
            key: ValueKey('gerund-line-$id'),
            style: theme.textTheme.bodySmall,
          ),
        if (controller == null)
          TextButton(
            key: ValueKey('gerund-open-$id'),
            onPressed: onOpen,
            child: Text(l10n.gerundWordingOpen),
          )
        else ...[
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: ValueKey('gerund-field-$id'),
                  controller: controller,
                  minLines: 1,
                  maxLines: 3,
                  // One line: a break reads as a space, not as nothing.
                  inputFormatters: [
                    FilteringTextInputFormatter.deny(
                      _lineBreaks,
                      replacementString: ' ',
                    ),
                    // Not a wording's own limit: that is on the stored form,
                    // which can be shorter than what is typed, and [check]
                    // says when it is passed.
                    ...kLongTextLimit,
                  ],
                  decoration: InputDecoration(
                    labelText: l10n.gerundWordingLabel,
                  ),
                  onChanged: (_) => onChanged(),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              IconButton(
                key: ValueKey('gerund-remove-$id'),
                icon: const Icon(Icons.undo),
                tooltip: l10n.gerundWordingRemove,
                onPressed: onRemove,
              ),
            ],
          ),
          if (typed) ...[
            WordingConditionNotes(
              vocabulary: vocabulary,
              check: check,
              errorKey: ValueKey('gerund-error-$id'),
              showHelp: false,
            ),
            if (unknownSlots case final unknown?)
              Text(
                unknown,
                key: ValueKey('gerund-unknown-$id'),
                style: TextStyle(color: theme.colorScheme.error),
              ),
          ],
        ],
      ],
    );
  }
}
