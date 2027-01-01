import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/date_format_scope.dart';
import '../data/regional_formats.dart';
import '../data/wording_lessons_controller.dart';
import '../data/wording_lessons_scope.dart';
import '../diagnostics/error_log.dart';
import '../theme/app_spacing.dart';
import '../theme/destructive_button_style.dart';
import '../utils/confirm_delete.dart';
import '../utils/undo_snack_bar.dart';
import 'explain_line_screen.dart' show lineAsWritten;
import 'explained_lines_screen.dart';

/// The learned figures that no line has used for long
/// ([WordingLessonsController.longUnused]), for the caller to select those to
/// delete when the list is nearly full (ADR-015 §8, question 16). None is selected
/// until they do. Reached from [ExplainedLinesScreen].
class UnusedLinesScreen extends StatefulWidget {
  const UnusedLinesScreen({super.key});

  @override
  State<UnusedLinesScreen> createState() => _UnusedLinesScreenState();
}

class _UnusedLinesScreenState extends State<UnusedLinesScreen> {
  final Set<String> _selected = {};
  bool _deleting = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lessons = WordingLessonsScope.maybeOf(context);
    final unused = lessons?.longUnused() ?? const <LessonEntry>[];
    final selected = [
      for (final entry in unused)
        if (_selected.contains(entry.lesson.id)) entry,
    ];
    final setting = DateFormatScope.of(context);
    final material = MaterialLocalizations.of(context);
    String since(LessonEntry entry) {
      String day(DateTime date) =>
          formatEventDate(date, setting, material, l10n);
      // A day, and no moment: it is the same in every time zone.
      return switch (lessons!.lastUsedOfEntry(entry)) {
        final used? => l10n.unusedLinesLastUsed(day(used)),
        null => l10n.unusedLinesNeverUsed(
          day(lessons.taughtOnOf(entry).toLocal()),
        ),
      };
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.unusedLinesTitle)),
      // A caller can have a thousand lines, so only those in view are built.
      body: ListView.builder(
        itemCount: unused.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text(
                unused.isEmpty ? l10n.unusedLinesNone : l10n.unusedLinesIntro,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            );
          }
          final entry = unused[i - 1];
          final TaughtLesson(:id, :lesson, :form) = entry.lesson;
          return CheckboxListTile(
            key: ValueKey('unused-line-$id'),
            controlAffinity: ListTileControlAffinity.leading,
            value: _selected.contains(id),
            onChanged: _deleting
                ? null
                : (value) => setState(
                    () => value == true
                        ? _selected.add(id)
                        : _selected.remove(id),
                  ),
            title: Text(lineAsWritten(context, lesson.text, form)),
            subtitle: Text(
              [
                figuresAsWritten(context, lesson.figures, form),
                for (final added in entry.additions)
                  l10n.explainedLinesAdded(
                    lineAsWritten(context, added.words, form),
                  ),
                since(entry),
              ].join('\n'),
            ),
          );
        },
      ),
      bottomNavigationBar: unused.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: OverflowBar(
                  alignment: MainAxisAlignment.spaceBetween,
                  overflowAlignment: OverflowBarAlignment.end,
                  overflowSpacing: AppSpacing.xs,
                  children: [
                    TextButton(
                      key: const ValueKey('unused-lines-select-all'),
                      onPressed: _deleting
                          ? null
                          : () => setState(
                              () => selected.length == unused.length
                                  ? _selected.clear()
                                  : _selected.addAll(
                                      unused.map((entry) => entry.lesson.id),
                                    ),
                            ),
                      child: Text(
                        selected.length == unused.length
                            ? l10n.unusedLinesSelectNone
                            : l10n.unusedLinesSelectAll,
                      ),
                    ),
                    FilledButton(
                      key: const ValueKey('unused-lines-delete'),
                      style: destructiveFilledButtonStyle(
                        Theme.of(context).colorScheme,
                      ),
                      onPressed: selected.isEmpty || _deleting
                          ? null
                          : () => _delete(lessons!, selected),
                      child: Text(l10n.unusedLinesDelete(selected.length)),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  /// Deletes [selected], once the caller has confirmed it, and offers Undo.
  Future<void> _delete(
    WordingLessonsController lessons,
    List<LessonEntry> selected,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final accessibleNavigation = MediaQuery.accessibleNavigationOf(context);
    final confirmed = await confirmDeleteWith(
      context,
      body: l10n.unusedLinesDeleteBody(selected.length),
      effects: effectsOfDeleting(context, lessons, [
        for (final entry in selected) ...entry.lessons,
      ]),
    );
    if (!confirmed || !mounted) return;
    // A sync may have changed them while the question was open.
    final ids = {
      for (final entry in selected)
        for (final line in entry.lessons) line.id,
    };
    final entries = [
      for (final entry in lessons.longUnused())
        if (entry.lessons.every((line) => ids.contains(line.id))) entry,
    ];
    if (entries.isEmpty) return;
    final current = [for (final entry in entries) ...entry.lessons];
    final lastUsed = lessons.lastUsedOfAll(current);
    setState(() => _deleting = true);
    try {
      await lessons.deleteAll(current);
    } on Object catch (error, stack) {
      logCaughtError(error, stack, source: 'unused_lines.delete');
      messenger.showSnackBar(SnackBar(content: Text(l10n.unusedLinesFailed)));
      return;
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
    _selected.clear();
    showUndoSnackBar(
      messenger,
      actionKey: const ValueKey('unused-lines-undo'),
      // Nothing else brings them back: a later prompt carries this Undo.
      onlyWayBack: true,
      message: l10n.unusedLinesDeleted(entries.length),
      undoLabel: l10n.commonUndo,
      undoFailedMessage: l10n.commonUndoFailed,
      accessibleNavigation: accessibleNavigation,
      onUndo: () => lessons.restoreAll(current, lastUsed: lastUsed),
    );
  }
}
