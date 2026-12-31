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
  }
}
