import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/active_dialect_scope.dart';
import '../data/unread_lines_review.dart';
import '../data/wording_lessons_controller.dart';
import '../data/wording_lessons_scope.dart';
import '../diagnostics/error_log.dart';
import '../widgets/app_snack_bar_action.dart';
import 'unread_lines_screen.dart';

/// Reads the lines that an import left as text with what the caller has taught
/// the app (ADR-015): `ImportPipeline.plan`'s `reparse`. Null while there is
/// nothing to read them with.
FigureReparser? lessonsReparserOf(BuildContext context) {
  final lessons = WordingLessonsScope.maybeReadOf(context);
  return lessons == null || lessons.taught.isEmpty && !lessons.keepRemarks.value
      ? null
      : _reparser(_dialectsOf(context), lessons.wordingsFor);
}

DialectsByForm _dialectsOf(BuildContext context) =>
    ActiveDialectScope.maybeOf(context) ?? DialectsByForm.defaults;

FigureReparser _reparser(
  DialectsByForm dialects,
  LearnedWordings Function(DanceForm form) wordingsFor, {
  LessonUses? uses,
  OwnReadings? ownReadings,
}) => reparseImportGapFiguresIn(
  dialects,
  lessonsFor: wordingsFor,
  justImported: true,
  onLearned: uses?.add,
  ownReadings: ownReadings,
);

/// [reparse] for a dance that has the caller's own lines from the file just
/// imported. Where the import replaced one from a published source, that is still
/// what the dance says of itself.
FigureReparser _asOwn(FigureReparser reparse) =>
    (
      figures, {
      taxonomy,
      meter,
      phraseStructure,
      beatsPerBar,
      source,
      externalId,
      formation,
    }) => reparse(
      figures,
      taxonomy: taxonomy,
      meter: meter,
      phraseStructure: phraseStructure,
      beatsPerBar: beatsPerBar,
      source: hasCallersOwnLines(source, externalId: externalId)
          ? source
          : ProvenanceSource.manual,
      formation: formation,
    );

/// The lines that [dance] has as text, in canonical role words, but for those of a
/// contra dance that only say which way the dancers face, which are no figure to
/// choose. Of figures danced at the same time they are those of its sides.
List<String> _unreadIn(Dance dance, DialectsByForm dialects) => [
  for (final figure in _figuresOf(dance))
    if (!figure.isCustom ||
        dance.form != DanceForm.contra ||
        readContraFacingLine(unreadLineOf(figure) ?? '', [figure]) == null)
      for (final line in unreadLinesOf(figure))
        canonicalizeText(line, dialects.forForm(dance.form)),
];

List<Figure> _figuresOf(Dance dance) => switch (dance.figuresSource) {
  DecodedFigures(:final figures) => figures,
  UnreadableFigures() => const [],
};

/// Each of [drafts] as [reparse] reads it, with the one it was. A library can have
/// thousands, so this lets the screen draw in between.
Stream<(StructuredDraft, StructuredDraft)> _reparsed(
  Iterable<StructuredDraft> drafts,
  FigureReparser reparse,
) async* {
  final working = Stopwatch()..start();
  for (final draft in drafts) {
    yield (draft, draft.reparsedBy(reparse));
    if (working.elapsedMilliseconds < 12) continue;
    await Future<void>.delayed(Duration.zero);
    working.reset();
  }
}

/// The lines that [drafts], of one form, still have as text once they are read with
/// [wordings]. Stops once [isStale] says that nothing waits for it.
Future<List<String>> _readAgain(
  Iterable<StructuredDraft> drafts,
  DialectsByForm dialects,
  LearnedWordings wordings, {
  required bool Function() isStale,
  required OwnReadings ownReadings,
}) async {
  final unread = <String>[];
  await for (final (_, read) in _reparsed(
    drafts,
    _reparser(dialects, (_) => wordings, ownReadings: ownReadings),
  )) {
    if (isStale()) break;
    unread.addAll(_unreadIn(read.dance, dialects));
  }
  return unread;
}

/// Keeps that the lessons which read lines of [batch] did so, for the dances that
/// came in ([session]).
void markLessonsUsed(
  BuildContext context, {
  required ImportBatchResult batch,
  required ImportSession session,
}) {
  final lessons = WordingLessonsScope.maybeReadOf(context);
  if (lessons == null) return;
  unawaited(
    lessons.markUsed([
      for (final (i, record) in session.records.indexed)
        if (record.succeeded && record.danceId != null)
          ...batch.records[i].draft.lessonIds,
    ]),
  );
}

/// Offers the caller the lines that the dances just written have as text, for
/// them to say what each means ([offerUnreadLines]), and then reads those dances
/// again with what they said (ADR-015 §5). [session] is what committing [batch]
/// did. Null when no such line is there.
///
/// It is for after the import's result, whose Done closes the screen: so what
/// it needs of the tree is read here, and the step returned runs without
/// [context]. It logs a failure and says so, and never throws.
Future<void> Function()? unreadLinesStepFor(
  BuildContext context, {
  required CompendiumRepositories repos,
  required ImportBatchResult batch,
  required ImportSession session,
}) {
  final lessons = WordingLessonsScope.maybeReadOf(context);
  if (lessons == null) return null;
  final dialects = _dialectsOf(context);
  // The dances with such lines, as they were imported.
  final drafts = <String, StructuredDraft>{};
  for (final (i, record) in session.records.indexed) {
    final id = record.danceId;
    if (id == null || !record.succeeded) continue;
    final draft = batch.records[i].draft;
    if (_unreadIn(draft.dance, dialects).isNotEmpty) drafts[id] = draft;
  }
  if (drafts.isEmpty) return null;

  final navigator = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  void say(String message, {VoidCallback? onTryAgain}) =>
      messenger.showSnackBar(
        SnackBar(
          content: Text(message),
          action: onTryAgain == null
              ? null
              : AppSnackBarAction(
                  label: l10n.commonTryAgain,
                  onPressed: onTryAgain,
                ),
        ),
      );
  return () async {
    final uses = lessons.uses();
    final lines = <DanceForm, List<String>>{};
    // An answer changes none of what the app itself reads in the lines.
    final ownReadings = OwnReadings();
    final sides = <(DanceForm, String)>{};
    for (final StructuredDraft(:dance) in drafts.values) {
      (lines[dance.form] ??= []).addAll(_unreadIn(dance, dialects));
      sides.addAll([
        for (final figure in _figuresOf(dance))
          for (final (side: _, :line) in unreadSidesOf(figure))
            (dance.form, canonicalizeText(line, dialects.forForm(dance.form))),
      ]);
    }
    final review = UnreadLinesReview(
      lessons,
      lines,
      isSide: (line) => sides.contains((line.form, line.text)),
      readAgain: (form, review) {
        final answers = review.answersFor(form);
        return _readAgain(
          drafts.values.where((draft) => draft.dance.form == form),
          dialects,
          review.wordingsFor(form),
          isStale: () => review.answersFor(form) != answers,
          ownReadings: ownReadings,
        );
      },
    );
    final wordings = <DanceForm, LearnedWordings>{};
    // Trying again is the only way to give some dances the answers: Re-check
    // leaves a dance from a published source as it is, and has no answer that
    // couldn't be kept.
    Future<void> update() async {
      try {
        final reparse = _reparser(
          dialects,
          (form) => wordings[form] ??= review.wordingsFor(form),
          uses: uses,
          ownReadings: ownReadings,
        );
        // Most dances have none of the lines, and the write below reads all those it
        // is given at one go.
        final affected = <StructuredDraft>{
          await for (final (draft, read) in _reparsed(drafts.values, reparse))
            if (!identical(read, draft)) draft,
        };
        final changed = await repos.dances.reparseImportGapFiguresForMany(
          [
            for (final MapEntry(key: id, value: draft) in drafts.entries)
              if (affected.contains(draft)) id,
          ],
          reparse: _asOwn(reparse),
          now: DateTime.now().toUtc(),
        );
        if (changed > 0) unawaited(uses.save());
        say(
          changed == 0
              ? l10n.reparseNothingChangedSnack
              : l10n.reparseUpgradedSnack(changed),
        );
      } on Object catch (error, stack) {
        logCaughtError(error, stack, source: 'import: read unread lines again');
        say(
          DanceForm.values.any((form) => review.notKeptFor(form).isNotEmpty)
              ? l10n.reparseFailed
              : l10n.importLinesReadAgainFailed,
          onTryAgain: () => unawaited(update()),
        );
      }
    }

    try {
      await offerUnreadLines(navigator, review);
      if (review.hasAnswers) await update();
    } finally {
      review.dispose();
    }
  };
}
