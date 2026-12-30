import 'package:compendium_core/compendium_core.dart';

import 'figure_draft.dart';
import 'user_figure_draft.dart';

/// Rewrites with [convert] the text of [drafts], and of the figures of a group
/// among them, that is stored with canonical role words and edited in the words
/// of a dialect: notes, a custom figure's text (DIA-02), the words of a
/// `custom` formation (a forward and back's, #2808, or a balance's, #2809) and
/// a group's title.
///
/// The text of a use of one of the user's own figures (#1023) stays: it is
/// shown rendered from the figure, and a changed line would detach it.
void convertDraftText(
  Iterable<FigureDraft> drafts,
  String Function(String text) convert,
) {
  for (final draft in drafts) {
    final from = draft.readFrom;
    final isChanged = draft.isChangedSinceRead;
    draft.note = convert(draft.note);
    for (final key in [
      if (draft.move == customMove && !isUserFigureDraft(draft)) 'text',
      forwardAndBackFormationTextParam,
    ]) {
      final text = draft.params[key];
      if (text is String && text.isNotEmpty) draft.params[key] = convert(text);
    }
    if (draft.isContainerDraft && draft.containerTitle.isNotEmpty) {
      draft.containerTitle = convert(draft.containerTitle);
    }
    convertDraftText(draft.containerChildren ?? const [], convert);
    if (from != null) {
      // What it was read as is in the words of the dialect too.
      draft.markReadFrom(from.reading);
      draft.readFrom = (
        reading: from.reading,
        note: convert(from.note),
        figure: isChanged ? from.figure : draft.readFrom!.figure,
      );
    }
  }
}
