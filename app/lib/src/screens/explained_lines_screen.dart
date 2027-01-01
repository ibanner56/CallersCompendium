import 'dart:math' show min;

import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/active_dialect_scope.dart';
import '../data/figure_summary.dart';
import '../data/keep_remarks.dart';
import '../data/wording_lessons_controller.dart';
import '../data/wording_lessons_scope.dart';
import '../diagnostics/error_log.dart';
import '../editor/line_reading.dart' show shortenedLine;
import '../search/facet_labels.dart' show danceFormLabel;
import '../theme/app_spacing.dart';
import '../theme/state_fills.dart';
import '../utils/confirm_delete.dart';
import '../utils/undo_snack_bar.dart';
import '../widgets/empty_state.dart';
import '../widgets/notice_card.dart';
import 'explain_line_screen.dart';
import 'unused_lines_screen.dart';

/// The lines the caller has explained (ADR-015), called learned figures, to change
/// or delete, and the abbreviations worked out from them. Reached from Settings ▸ Dialect ▸ "Dance
/// details & shorthands", beside the figure shorthands.
///
/// It has no rules to edit: a rule is worked out from the lines, and changes when
/// one of them does.
class ExplainedLinesScreen extends StatelessWidget {
  const ExplainedLinesScreen({super.key});

  /// Most lines named as the source of one abbreviation.
  static const int _maxSources = 3;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lessons = WordingLessonsScope.maybeOf(context);
    // The latest first: the caller has just explained it, or come to change it.
    final taught = [...?lessons?.inForce.reversed];
    // An entry stands where the latest of its lines does.
    final place = {for (final (at, line) in taught.indexed) line.id: at};
    final entries = [...?lessons?.entries]
      ..sort((a, b) => _placeOf(a, place).compareTo(_placeOf(b, place)));
    final rows = <(TaughtLesson, String?)>[
      for (final entry in entries) ...[
        (entry.lesson, null),
        for (final (:lesson, :words) in entry.additions.reversed)
          (lesson, words),
      ],
    ];
    final forms = {for (final line in taught) line.form};
    final words = [
      for (final form in DanceForm.values)
        if (forms.contains(form))
          for (final word in lessons!.wordingsFor(form).words) (form, word),
    ];
    final unreadable = lessons?.unreadable ?? 0;
    final unused = lessons != null && lessons.isNearlyFull
        ? lessons.longUnused(singleLines: lessons.hasManyLines)
        : const <UnusedEntry>[];
    final unusedFigures = unused.where((unused) => !unused.isFigureInUse);
    // Also where only single lines are unused.
    final countsLines =
        lessons != null &&
        (lessons.isNearlyFullOfLines ||
            unused.isNotEmpty && unusedFigures.isEmpty);
    final above = <Widget>[
      if (unused.isNotEmpty || countsLines)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            0,
          ),
          child: NoticeCard(
            key: const ValueKey('explained-lines-nearly-full'),
            kind: NoticeKind.info,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    if (countsLines) ...[
                      l10n.explainedLinesNearlyFullOfLines(
                        lessons.heldLines,
                        wordingLessonMaxLines,
                      ),
                      if (unused.isNotEmpty)
                        l10n.explainedLinesUnusedLines(linesOf(unused).length),
                    ] else ...[
                      l10n.explainedLinesNearlyFull(
                        lessons!.held,
                        wordingLessonMaxCount,
                      ),
                      l10n.explainedLinesUnused(unusedFigures.length),
                    ],
                  ].join(' '),
                ),
                if (unused.isNotEmpty)
                  TextButton(
                    key: const ValueKey('explained-lines-review-unused'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const UnusedLinesScreen(),
                      ),
                    ),
                    child: Text(l10n.explainedLinesReviewUnused),
                  ),
              ],
            ),
          ),
        ),
      if (taught.isNotEmpty)
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Text(
            l10n.explainedLinesIntro,
            style: theme.textTheme.bodySmall,
          ),
        )
      else
        EmptyState(
          key: const ValueKey('explained-lines-empty'),
          inline: true,
          icon: EmptyState.glyph(context, Icons.lightbulb_outline),
          title: l10n.explainedLinesEmptyTitle,
          body: l10n.explainedLinesEmptyBody,
        ),
      if (lessons != null)
        SwitchListTile(
          key: const ValueKey('explained-lines-keep-remarks'),
          title: Text(l10n.keepRemarksTitle),
          subtitle: Text(l10n.keepRemarksHelp),
          value: lessons.keepRemarks.value,
          onChanged: (value) => setKeepRemarks(context, value: value),
        ),
    ];
    final between = <Widget>[
      if (unreadable > 0)
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: NoticeCard(
            key: const ValueKey('explained-lines-unreadable'),
            kind: NoticeKind.info,
            child: Text(l10n.explainedLinesUnreadable(unreadable)),
          ),
        ),
      if (words.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.explainedLinesWordsTitle,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.explainedLinesWordsHelp,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
    ];
    final formShown = forms.length > 1;
    // A caller can have a thousand lines, so only those in view are built.
    return Scaffold(
      appBar: AppBar(title: Text(l10n.explainedLinesTitle)),
      body: CustomScrollView(
        slivers: [
          SliverList.list(children: above),
          SliverList.builder(
            itemCount: rows.length,
            itemBuilder: (context, i) {
              final (line, added) = rows[i];
              return _LineRow(
                key: ValueKey('explained-line-${line.id}'),
                taught: line,
                added: added,
                formShown: formShown,
                onEdit: () => _edit(context, lessons!, line),
                onDelete: () => _delete(context, lessons!, line),
              );
            },
          ),
          SliverList.list(children: between),
          SliverList.builder(
            itemCount: words.length,
            itemBuilder: (context, i) {
              final (form, word) = words[i];
              return _WordRow(
                key: ValueKey('explained-word-${form.name}-${word.word}'),
                word: word,
                form: form,
                formShown: formShown,
                lines: [
                  for (final line in taught)
                    if (word.lessonIds.contains(line.id)) line.lesson.text,
                ],
              );
            },
          ),
          const SliverPadding(padding: EdgeInsets.only(bottom: AppSpacing.lg)),
        ],
      ),
    );
  }

  static int _placeOf(LessonEntry entry, Map<String, int> place) => [
    entry.lesson,
    for (final addition in entry.additions) addition.lesson,
  ].map((line) => place[line.id]!).reduce(min);

  Future<void> _edit(
    BuildContext context,
    WordingLessonsController lessons,
    TaughtLesson taught,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final TaughtLesson(:lesson, :form) = taught;
    final answer = await explainLineOfNoDance(
      context,
      lesson.text,
      form: form,
      guess: lesson.figures,
      isSaved: true,
      exactOnly: lesson.exactOnly,
      lessons: lessons.lessonsFor(form),
    );
    if (answer == null) return;
    // What the caller left alone stays as a sync made it in the meantime, which
    // may have brought another lesson for the line.
    final current =
        lessons.inForce
            .where(
              (other) =>
                  other.form == form && areForSameLine(other.lesson, lesson),
            )
            .firstOrNull
            ?.lesson ??
        lesson;
    try {
      await lessons.teach(
        text: lesson.text,
        figures: listEquals(answer.figures, lesson.figures)
            ? current.figures
            : answer.figures,
        form: form,
        exactOnly: answer.exactOnly == lesson.exactOnly
            ? current.exactOnly
            : answer.exactOnly,
      );
    } on Object catch (error, stack) {
      logCaughtError(error, stack, source: 'explained_lines.edit');
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.explainedLinesNotChanged)),
      );
    }
  }

  /// [taught] as it is now, or null once it no longer says what its line means.
  TaughtLesson? _current(
    WordingLessonsController lessons,
    TaughtLesson taught,
  ) => lessons.inForce.where((other) => other.id == taught.id).firstOrNull;

  /// Deletes [taught] at once and offers Undo, asking first only when "Confirm
  /// before delete" is on (see `confirm_delete.dart`), or when other lines read
  /// differently then.
  Future<void> _delete(
    BuildContext context,
    WordingLessonsController lessons,
    TaughtLesson taught,
  ) async {
    // Short enough to leave Undo on the screen.
    final label = shortenedLine(
      lineAsWritten(context, taught.lesson.text, taught.form),
    );
    final confirmed = await confirmDeleteIfEnabled(
      context,
      itemLabel: label,
      effects: effectsOfDeleting(context, lessons, [taught]),
    );
    if (!confirmed) return;
    if (!context.mounted) return;
    // A sync may have changed or replaced it while the confirmation was open.
    final current = _current(lessons, taught);
    if (current == null) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final accessibleNavigation = MediaQuery.accessibleNavigationOf(context);
    final lastUsed = lessons.lastUsedOfAll([current]);
    try {
      await lessons.delete(current);
    } on Object catch (error, stack) {
      logCaughtError(error, stack, source: 'explained_lines.delete');
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.customFieldsDeleteFailed(label))),
      );
      return;
    }
    showUndoSnackBar(
      messenger,
      actionKey: const ValueKey('explained-line-delete-undo'),
      // Nothing else brings it back: a later prompt carries this Undo.
      onlyWayBack: true,
      message: l10n.commonDeletedSnack(label),
      undoLabel: l10n.commonUndo,
      undoFailedMessage: l10n.commonUndoFailed,
      accessibleNavigation: accessibleNavigation,
      onUndo: () => lessons.restoreAll([current], lastUsed: lastUsed),
    );
  }
}

/// What deleting [lines] changes that the caller can't see in the list of them, a
/// sentence each.
List<String> effectsOfDeleting(
  BuildContext context,
  WordingLessonsController lessons,
  List<TaughtLesson> lines,
) {
  final l10n = AppLocalizations.of(context);
  final sentences = <String>[];
  for (final form in {for (final line in lines) line.form}) {
    final effect = lessons.wordingsFor(form).effectOfRemoving(
      {
        for (final line in lines)
          if (line.form == form) line.id,
      },
      builtIn: (line) => parseFreeTextFigureEntry(
        line,
        taxonomy: shippedTaxonomies.forForm(form),
        danceForm: form,
      ),
    );
    String quoted(TaughtLesson line) => l10n.explainLineWord(
      shortenedLine(lineAsWritten(context, line.lesson.text, form)),
    );
    final rules = [
      for (final line in lessons.inForce)
        if (effect.lessonIds.contains(line.id)) quoted(line),
    ];
    sentences.addAll([
      for (final line in lines)
        if (effect.readAs[line.id] case final figures?)
          if (figuresAsWritten(context, figures, form) case final figures)
            lines.length == 1
                ? l10n.explainedLinesDeleteReadAs(figures)
                : l10n.explainedLinesDeleteLineReadAs(quoted(line), figures),
      if (rules.isNotEmpty)
        l10n.explainedLinesDeleteRules(
          rules.length,
          [
            ...rules.take(ExplainedLinesScreen._maxSources),
            if (rules.length > ExplainedLinesScreen._maxSources) '…',
          ].join(l10n.commonListSeparator),
        ),
      for (final word in effect.words)
        l10n.explainedLinesDeleteWord(
          word.word,
          lineAsWritten(context, word.meaning, form),
        ),
    ]);
  }
  return sentences;
}

/// [figures], of a dance of [form], in one line of text.
String figuresAsWritten(
  BuildContext context,
  List<Figure> figures,
  DanceForm form,
) {
  final l10n = AppLocalizations.of(context);
  // A rule can have another type of dance's figures (ADR-010).
  final renderer = FigureRenderer(shippedCounterparts.figureTaxonomy(form));
  final dialects = ActiveDialectScope.of(context);
  return [
    for (final figure in figures)
      [
        renderFigureSummary(
          context,
          renderer,
          figure,
          dialects.wordingFor(form),
        ),
        ?_ownBeats(l10n, renderer.taxonomy, figure),
        if (figure.note case final note? when note.trim().isNotEmpty)
          l10n.danceFigureNote(
            renderer.renderFreeText(note, dialects.forForm(form)),
          ),
      ].join(' · '),
  ].join(' → ');
}

/// The beats of [figure] where they aren't the usual ones for it.
String? _ownBeats(AppLocalizations l10n, Taxonomy taxonomy, Figure figure) {
  final beats = figure.params['beats'];
  if (beats is! int) return null;
  final usual = figure.isContainer
      ? null
      : taxonomy.effectiveParams(
          figure.copyWith(params: {...figure.params}..remove('beats')),
        )['beats'];
  return beats == usual ? null : l10n.danceFigureBeats(beats);
}

/// One line, the figures it means, and a menu to change or delete it.
class _LineRow extends StatelessWidget {
  const _LineRow({
    super.key,
    required this.taught,
    required this.added,
    required this.formShown,
    required this.onEdit,
    required this.onDelete,
  });

  final TaughtLesson taught;

  /// The words that this adds to the line above it that it is shown under, or
  /// null for a line of its own.
  final String? added;
  final bool formShown;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final TaughtLesson(:lesson, :form) = taught;
    final about = [
      if (formShown) danceFormLabel(l10n, form),
      if (lesson.exactOnly) l10n.wordingLessonOnlyThisLine,
    ].join(l10n.commonListSeparator);
    final line = lineAsWritten(context, lesson.text, form);
    return ListTile(
      contentPadding: added == null
          ? null
          : const EdgeInsetsDirectional.only(
              start: AppSpacing.xl,
              end: AppSpacing.lg,
            ),
      title: added == null
          ? Text(line)
          // Read out in full: what it is shown under isn't at hand then.
          : Text(
              l10n.explainedLinesAdded(lineAsWritten(context, added!, form)),
              semanticsLabel: line,
            ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(figuresAsWritten(context, lesson.figures, form)),
          if (about.isNotEmpty) Text(about),
        ],
      ),
      onTap: onEdit,
      trailing: PopupMenuButton<VoidCallback>(
        key: ValueKey('explained-line-menu-${taught.id}'),
        style: menuButtonStyle(context),
        tooltip: l10n.explainedLinesActionsTooltip,
        onSelected: (action) => action(),
        itemBuilder: (_) => [
          PopupMenuItem(value: onEdit, child: Text(l10n.commonEdit)),
          PopupMenuItem(value: onDelete, child: Text(l10n.commonDelete)),
        ],
      ),
    );
  }
}

/// One abbreviation, what it stands for, and the lines it was worked out from.
class _WordRow extends StatelessWidget {
  const _WordRow({
    super.key,
    required this.word,
    required this.form,
    required this.formShown,
    required this.lines,
  });

  final LearnedWord word;
  final DanceForm form;
  final bool formShown;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final named = lines
        .take(ExplainedLinesScreen._maxSources)
        .map((line) => l10n.explainLineWord(lineAsWritten(context, line, form)))
        .join(l10n.commonListSeparator);
    final more = lines.length - ExplainedLinesScreen._maxSources;
    return ListTile(
      title: Text(
        l10n.explainedLinesWord(
          word.word,
          lineAsWritten(context, word.meaning, form),
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            more > 0
                ? l10n.explainedLinesWordsFromMore(named, more)
                : l10n.explainedLinesWordsFrom(named),
          ),
          if (formShown) Text(danceFormLabel(l10n, form)),
        ],
      ),
    );
  }
}
