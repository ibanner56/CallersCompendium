import '../../l10n/app_localizations.dart';

/// The label of each user-visible dance field, keyed by the field's id in
/// core's sync payload (`callingNotes`, `walkthrough`, ...), in reading order.
/// The published-collection catalog also names a permission's covered fields
/// with it, for ids that match.
///
/// The sync conflict comparison lists exactly these fields (core's
/// `syncUserVisibleFields`), so a field added there gets its label here.
Map<String, String> danceFieldLabels(AppLocalizations l10n) => {
  'title': l10n.programsTitleLabel,
  'authorIds': l10n.danceEditorAuthorsLabel,
  'form': l10n.danceEditorFormLabel,
  'formation': l10n.danceEditorFormationLabel,
  'progression': l10n.commonProgression,
  'phraseStructure': l10n.danceEditorPhraseStructureLabel,
  'figures': l10n.danceSectionFigures,
  'hook': l10n.danceEditorHookLabel,
  'callingNotes': l10n.danceEditorCallingNotesLabel,
  'walkthrough': l10n.danceEditorWalkthroughLabel,
  'meter': l10n.danceEditorMeterLabel,
  'musicalKey': l10n.danceEditorMusicalKeyLabel,
  'alternateTitles': l10n.danceEditorAlternateTitlesLabel,
  'barnesReference': l10n.danceEditorBarnesReferenceLabel,
  'tempo': l10n.danceEditorTempoLabel,
  'beatsPerBar': l10n.danceEditorBeatsPerBarLabel,
  'squareKind': l10n.danceEditorSquareKindLabel,
  'repeatOrder': l10n.danceEditorRepeatOrderLabel,
  'repeatOrderText': l10n.danceEditorRepeatOrderOtherLabel,
  'newPartner': l10n.danceEditorNewPartnerLabel,
  'newPartnerText': l10n.danceEditorNewPartnerOtherLabel,
  'singing': l10n.danceEditorSingingLabel,
  'freeForm': l10n.danceEditorFreeFormLabel,
  'difficultyLevelId': l10n.danceEditorLevelLabel,
  'mixedLevel': l10n.commonMixedLevel,
  'mixer': l10n.commonMixer,
  'status': l10n.danceEditorStatusLabel,
  'rating': l10n.danceEditorRatingLabel,
  'tunes': l10n.danceEditorTunesLabel,
  'tagIds': l10n.danceEditorTagsLabel,
  'customFields': l10n.danceEditorCustomFieldsLabel,
  'links': l10n.danceEditorLinksLabel,
  'sourceCitations': l10n.danceEditorPublishedSourcesLabel,
  'composedOn': l10n.danceEditorComposedLabel,
  'interpreterIds': l10n.danceEditorInterpretedByLabel,
  'interpretedOn': l10n.danceEditorInterpretedOnLabel,
  'revisedOn': l10n.danceEditorRevisedLabel,
  'provenance': l10n.syncConflictFieldProvenance,
};
