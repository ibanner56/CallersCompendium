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
/// until they do. Where the limit of lines is the nearer one it also has the unused
/// lines of figures in use, and counts lines. Reached from [ExplainedLinesScreen].
class UnusedLinesScreen extends StatefulWidget {
  const UnusedLinesScreen({super.key});

  @override
  State<UnusedLinesScreen> createState() => _UnusedLinesScreenState();
}

class _UnusedLinesScreenState extends State<UnusedLinesScreen> {
  /// The ids of the lines selected: an entry is when all of its lines are, so that
  /// one a sync adds a line to has to be selected again.
  final Set<String> _selected = {};
  bool _deleting = false;

  /// Whether single lines are offered too. It stays so while the screen is open:
  /// they mustn't go from it once the caller has deleted a few.
  bool? _singleLines;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lessons = WordingLessonsScope.maybeOf(context);
    final singleLines = _singleLines ??= lessons?.isNearlyFullOfLines ?? false;
    final unused =
        lessons?.longUnused(singleLines: singleLines) ?? const <UnusedEntry>[];
    bool isSelected(LessonEntry entry) =>
        entry.lessons.every((line) => _selected.contains(line.id));
    final selected = [
      for (final unused in unused)
        if (isSelected(unused.entry)) unused,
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
          final (:entry, :isFigureInUse) = unused[i - 1];
          final TaughtLesson(:id, :lesson, :form) = entry.lesson;
          return CheckboxListTile(
            key: ValueKey('unused-line-$id'),
            controlAffinity: ListTileControlAffinity.leading,
            value: isSelected(entry),
            onChanged: _deleting
                ? null
                : (value) => setState(() {
                    final ids = entry.lessons.map((line) => line.id);
                    value == true
                        ? _selected.addAll(ids)
                        : _selected.removeAll(ids);
                  }),
            title: Text(lineAsWritten(context, lesson.text, form)),
            subtitle: Text(
              [
                figuresAsWritten(context, lesson.figures, form),
                for (final added in entry.additions)
                  l10n.explainedLinesAdded(
                    lineAsWritten(context, added.words, form),
                  ),
                since(entry),
                if (isFigureInUse) l10n.unusedLinesFigureInUse,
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
                                      linesOf(unused).map((line) => line.id),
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
                      child: Text(
                        l10n.unusedLinesDelete(
                          singleLines
                              ? linesOf(selected).length
                              : selected.length,
                        ),
                      ),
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
    List<UnusedEntry> selected,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final accessibleNavigation = MediaQuery.accessibleNavigationOf(context);
    final singleLines = _singleLines!;
    final lines = linesOf(selected);
    final confirmed = await confirmDeleteWith(
      context,
      body: singleLines
          ? l10n.unusedLinesDeleteLinesBody(lines.length)
          : l10n.unusedLinesDeleteBody(selected.length),
      effects: effectsOfDeleting(context, lessons, lines),
    );
    if (!confirmed || !mounted) return;
    // A sync may have changed them while the question was open.
    final ids = {for (final line in lines) line.id};
    final entries = [
      for (final unused in lessons.longUnused(singleLines: singleLines))
        if (unused.entry.lessons.every((line) => ids.contains(line.id))) unused,
    ];
    if (entries.isEmpty) return;
    final current = linesOf(entries);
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
      message: singleLines
          ? l10n.unusedLinesDeletedLines(current.length)
          : l10n.unusedLinesDeleted(entries.length),
      undoLabel: l10n.commonUndo,
      undoFailedMessage: l10n.commonUndoFailed,
      accessibleNavigation: accessibleNavigation,
      onUndo: () => lessons.restoreAll(current, lastUsed: lastUsed),
    );
  }
}

/// The lines that [unused] has.
List<TaughtLesson> linesOf(Iterable<UnusedEntry> unused) => [
  for (final (:entry, isFigureInUse: _) in unused) ...entry.lessons,
];
