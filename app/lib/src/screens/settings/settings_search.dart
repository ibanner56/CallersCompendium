import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Theme;

import '../../../l10n/app_localizations.dart';
import '../../data/date_format_scope.dart';
import '../../data/event_rules_scope.dart';
import '../../data/horizontal_top_nav_scope.dart';
import '../../data/regional_formats.dart';
import '../../data/shorthand_mappings_scope.dart';
import '../../data/wording_lessons_scope.dart';
import '../../data/suggestions_scope.dart';
import '../../data/user_figures_scope.dart';
import '../../data/walkthrough_snippet_library_scope.dart';
import '../../sync/sync_scope.dart';
import '../../update/install_kind.dart';
import '../../update/update_scope.dart';
import 'settings_section.dart';

/// One row of [settingsSearchIndex]: a setting the user can find by name.
///
/// [label] is the row's own title, resolved from the ARB at search time so the
/// index needs no rebuild when the UI language changes. [keywords] are extra
/// lowercase English terms a user might type for this setting ("dark mode" for
/// the theme gallery); they supplement the localized label, which is what the
/// app actually shows.
///
/// [visible] covers the rows a section shows only in some states (an update
/// that was found, Custom Figures turned on). A result that opened a section
/// without its row would be a dead end, so the screen drops the invisible ones
/// ([isVisible]) before listing them.
@immutable
class SettingsSearchEntry {
  const SettingsSearchEntry(
    this.id,
    this.section,
    this.label, {
    this.keywords = const [],
    this.aliases,
    this.groups = const [],
    this.heading,
    this.detail,
    this.rowKey,
    this.visible,
    this.revealAlignment = 0.2,
  });

  /// Stable identifier for keys, tests and the index's own coverage check.
  final String id;

  /// The section that shows this setting.
  final SettingsSection section;

  /// The row's localized title, exactly as the pane shows it: choosing the
  /// result finds the row on screen by this text, unless [rowKey] is set.
  final String Function(AppLocalizations l10n) label;

  /// Extra lowercase English search terms.
  final List<String> keywords;

  /// Search-only words in the UI language, as one ARB string of
  /// comma-separated terms ([aliasesFor]). Never shown: a result lists only
  /// [label], its section and, where labels are shared, [heading] or [detail].
  final String Function(AppLocalizations l10n)? aliases;

  /// [aliases] in [l10n]'s language, split at commas, trimmed and lowercase.
  List<String> aliasesFor(AppLocalizations l10n) => [
    for (final alias in (aliases?.call(l10n) ?? '').split(_aliasSeparator))
      if (alias.trim().toLowerCase() case final term when term.isNotEmpty) term,
  ];

  /// What separates the terms of an alias list: a comma, or the ideographic
  /// and full-width commas a Japanese list may use.
  static final _aliasSeparator = RegExp('[,\u3001\uff0c]');

  /// The keys of the collapsible groups ([ExpansionTile]s) the row sits in,
  /// outermost first, which choosing the result opens (`revealSettingsRow`).
  /// A row that is itself a group's heading lists that group last, so the
  /// result opens it too. Empty for a row on the pane itself.
  final List<String> groups;

  /// The heading Settings shows above the row in its pane (a `SectionHeader`
  /// title), as an existing ARB string. A result names it after its section
  /// where another row of that section reads the same ([resultSubtitle]).
  ///
  /// Set only for Collection's rows today, the one section where labels are
  /// shared and a heading tells them apart; null everywhere else, including
  /// rows that sit under a heading, and for a row that is itself a heading. A
  /// new collision in another section needs its rows' headings added here:
  /// `settings_screen_test.dart` fails until each pair reads apart.
  final String Function(AppLocalizations l10n)? heading;

  /// The row's own subtitle, as an existing ARB string, for a row that shares
  /// its title with another row of its section under the same heading (the
  /// two Custom Figures rows in Glossary, which have none to tell them apart;
  /// maintainer, #3157). A result shows it where it would show [heading].
  final String Function(AppLocalizations l10n)? detail;

  /// The key of the row's widget, for a row whose title is not the only text
  /// in its pane that reads [label] (a share field named like a card field,
  /// a switch under a heading of the same name). Choosing the result finds the
  /// row by this key instead of by its title. `settings_screen_test.dart`
  /// fails for an entry without one whose title is not unique in its pane,
  /// for the rows its harness shows, in English, with every group open.
  final String? rowKey;

  /// Whether the row is on screen in [BuildContext]'s app state, for a row the
  /// section shows conditionally. Null means always shown, as most rows are;
  /// the predicate must use a lookup that registers a rebuild dependency
  /// (`UpdateScope.maybeOf`, `SyncScope.maybeOf` and
  /// `UserFiguresScope.shownCatalogOf` do), so the results follow the state.
  final bool Function(BuildContext context)? visible;

  /// Where in the pane the row comes to rest when the result is chosen, from
  /// 0 (the top) to 1 (the bottom), as `Scrollable.ensureVisible` takes it.
  /// Most rows rest a fifth of the way down, below what leads into them; a
  /// heading whose own content is tall rests at the top, so the first setting
  /// under it is on screen too (Collection card fields, with its example row,
  /// #3098).
  final double revealAlignment;

  /// Whether the row is on screen right now: [visible], else yes.
  bool isVisible(BuildContext context) => visible?.call(context) ?? true;
}

/// Every setting row Settings shows, for [searchSettings].
///
/// The index duplicates each row's title on purpose: the sections are
/// independent widgets that build only when selected (and, on the narrow
/// layout, not at all once a section page is pushed), so there is nothing
/// mounted to scan. `settings_search_test.dart` checks it against the panes'
/// source instead, in two directions: a row whose `title:` comes from the ARB
/// must be indexed here or named, with its reason, in that test's list of
/// titles that are not settings (group headings, status rows, dialog titles);
/// and every key indexed here must still appear in a pane. A row titled some
/// other way (a heading `Text`, a field's `labelText`, a button's label) is
/// held only by the second check, so adding one is still a manual obligation.
/// `settings_screen_test.dart` also chooses every result offered and checks
/// that its row comes to rest on screen, which holds each label (or
/// [SettingsSearchEntry.rowKey]) to its row and each
/// [SettingsSearchEntry.groups] key to a group around it; and, with every
/// group open, that each label without a row key names one row in its pane.
///
/// A row a section shows only in some states carries a visibility predicate
/// ([SettingsSearchEntry.visible]), so the result opens a section that really
/// shows it. Where that state lives only inside a section's own widget, with no
/// scope a predicate could read, the row is not indexed itself; its words are
/// keywords of the always-shown row that turns it on, so the search still finds
/// where it lives.
///
/// Order is section order, then source order within a section, which is also
/// the order results appear in.
final List<SettingsSearchEntry> settingsSearchIndex = [
  // General
  // The Language and Formats groups (`RegionalSettingsTiles`), at the top of
  // the pane. They were the Language & region section, whose name searched for
  // them, so "region" is a keyword of each setting.
  SettingsSearchEntry(
    'general.appLanguage',
    SettingsSection.general,
    (l) => l.settingsAppLanguageTitle,
    keywords: ['language', 'locale', 'translation', 'region', 'regional'],
  ),
  SettingsSearchEntry(
    'general.translationFeedback',
    SettingsSection.general,
    (l) => l.settingsTranslationFeedbackTitle,
    // 'email' finds the row under it, which is not indexed itself.
    keywords: [
      'language',
      'translation',
      'translate',
      'feedback',
      'wording',
      'correction',
      'email',
    ],
  ),
  SettingsSearchEntry(
    'general.dateFormat',
    SettingsSection.general,
    (l) => l.settingsDateFormatTitle,
    keywords: ['date format', 'dmy', 'iso', 'region', 'regional'],
  ),
  SettingsSearchEntry(
    'general.customDatePattern',
    SettingsSection.general,
    (l) => l.settingsDateFormatCustomPatternLabel,
    keywords: ['pattern', 'format string', 'custom date', 'region'],
    // The field shows only while Date format is Custom.
    visible: (context) =>
        DateFormatScope.of(context).pref == DateFormatPref.custom,
  ),
  SettingsSearchEntry(
    'general.firstDayOfWeek',
    SettingsSection.general,
    (l) => l.settingsFirstDayOfWeekTitle,
    keywords: ['week start', 'monday', 'calendar', 'region', 'regional'],
  ),
  SettingsSearchEntry(
    'general.reduceMotion',
    SettingsSection.general,
    (l) => l.settingsGeneralReduceMotionTitle,
    keywords: ['animations', 'motion', 'accessibility'],
  ),
  SettingsSearchEntry(
    'general.verboseFigures',
    SettingsSection.general,
    (l) => l.settingsGeneralVerboseFiguresTitle,
    keywords: ['spoken text', 'wording'],
  ),
  SettingsSearchEntry(
    'general.decimalTurns',
    SettingsSection.general,
    (l) => l.settingsGeneralDecimalTurnsTitle,
    keywords: ['fractions', 'turns', 'rotation'],
  ),
  SettingsSearchEntry(
    'general.confirmBeforeDelete',
    SettingsSection.general,
    (l) => l.settingsGeneralConfirmBeforeDeleteTitle,
    keywords: ['delete prompt', 'confirmation'],
  ),
  SettingsSearchEntry(
    'general.undoPrompt',
    SettingsSection.general,
    (l) => l.settingsGeneralUndoPromptTitle,
    keywords: ['undo', 'snackbar', 'how long'],
  ),
  SettingsSearchEntry(
    'general.deletedItemsRetention',
    SettingsSection.general,
    (l) => l.settingsGeneralSoftDeleteRetentionTitle,
    keywords: ['trash', 'purge', 'days kept'],
  ),
  SettingsSearchEntry(
    'general.importDances',
    SettingsSection.general,
    (l) => l.importDances,
    // The import sources by name (#3122): product and format names, the same
    // in every language.
    keywords: [
      'import',
      'import…',
      'bring in',
      'json',
      'ccshare',
      'csv',
      'spreadsheet',
      'excel',
      "the caller's box",
      'contradb',
      "caller's companion",
      'usr',
      'dance organiser',
      'dance organizer',
      'markdown',
      'text file',
    ],
  ),
  SettingsSearchEntry(
    'general.publishedCollections',
    SettingsSection.general,
    (l) => l.publishedCollectionsTitle,
    keywords: ['catalog', 'collections', 'download'],
  ),
  SettingsSearchEntry(
    'general.reparseCustomFigures',
    SettingsSection.general,
    (l) => l.settingsGeneralReparseCustomFiguresTitle,
    keywords: ['reparse', 'unrecognized figures', 'upgrade'],
  ),
  SettingsSearchEntry(
    'general.exportBackup',
    SettingsSection.general,
    (l) => l.backupExportTitle,
    keywords: ['save', 'backup file'],
  ),
  SettingsSearchEntry(
    'general.restoreBackup',
    SettingsSection.general,
    (l) => l.backupRestoreTitle,
    keywords: ['restore', 'replace data', 'load backup'],
  ),
  SettingsSearchEntry(
    'general.backupReminder',
    SettingsSection.general,
    (l) => l.backupReminderTitle,
    keywords: ['reminder', 'cadence'],
  ),
  SettingsSearchEntry(
    'general.exportDancesCsv',
    SettingsSection.general,
    (l) => l.settingsExportDancesCsvTitle,
    keywords: ['csv', 'spreadsheet', 'excel', 'export'],
  ),

  // Collection
  SettingsSearchEntry(
    'collection.sortIgnoreArticles',
    SettingsSection.collection,
    (l) => l.settingsGeneralSortIgnoreArticlesTitle,
    heading: (l) => l.settingsGeneralLibraryHeader,
    keywords: ['sorting', 'alphabetical', 'articles'],
  ),
  SettingsSearchEntry(
    'collection.capitalizeFigures',
    SettingsSection.collection,
    (l) => l.settingsGeneralCapitalizeFiguresTitle,
    heading: (l) => l.settingsGeneralLibraryHeader,
    keywords: ['uppercase', 'capitalization'],
  ),
  SettingsSearchEntry(
    'collection.numberedPartHeadings',
    SettingsSection.collection,
    (l) => l.settingsGeneralNumberedHeadingsTitle,
    heading: (l) => l.settingsGeneralLibraryHeader,
    keywords: ['part', 'figure', 'roman numerals'],
  ),
  SettingsSearchEntry(
    'collection.tags',
    SettingsSection.collection,
    (l) => l.settingsGeneralLibraryTagsTitle,
    heading: (l) => l.settingsGeneralLibraryHeader,
    rowKey: 'collection-library-tags',
    keywords: ['labels', 'categories'],
  ),
  SettingsSearchEntry(
    'collection.authors',
    SettingsSection.collection,
    (l) => l.settingsGeneralLibraryAuthorsTitle,
    heading: (l) => l.settingsGeneralLibraryHeader,
    rowKey: 'collection-library-authors',
    keywords: ['choreographers', 'creators'],
  ),
  SettingsSearchEntry(
    'collection.sources',
    SettingsSection.collection,
    (l) => l.settingsGeneralLibrarySourcesTitle,
    heading: (l) => l.settingsGeneralLibraryHeader,
    rowKey: 'collection-library-sources',
    keywords: ['publications', 'citations'],
  ),
  // The shared heading leads to the first form's control, not just its text.
  SettingsSearchEntry(
    'collection.figureCounts',
    SettingsSection.collection,
    (l) => l.settingsFigureCountFormatHeader,
    keywords: ['figure counts', 'count format', 'beats', 'bars'],
    rowKey: 'collection-figure-count-contra',
  ),
  SettingsSearchEntry(
    'collection.figureCountsContra',
    SettingsSection.collection,
    (l) => l.commonDanceFormContra,
    heading: (l) => l.settingsFigureCountFormatHeader,
    rowKey: 'collection-figure-count-contra',
  ),
  SettingsSearchEntry(
    'collection.figureCountsSquare',
    SettingsSection.collection,
    (l) => l.commonDanceFormSquare,
    heading: (l) => l.settingsFigureCountFormatHeader,
    rowKey: 'collection-figure-count-square',
  ),
  SettingsSearchEntry(
    'collection.figureCountsEcd',
    SettingsSection.collection,
    (l) => l.commonDanceFormEcd,
    heading: (l) => l.settingsFigureCountFormatHeader,
    rowKey: 'collection-figure-count-ecd',
  ),
  SettingsSearchEntry(
    'collection.savedSearches',
    SettingsSection.collection,
    (l) => l.settingsSavedSearchesHeader,
    keywords: ['saved searches', 'rename search', 'delete search'],
  ),
  SettingsSearchEntry(
    'collection.cardFields',
    SettingsSection.collection,
    (l) => l.settingsDefaultsCollectionCardHeader,
    rowKey: 'collection-card-fields-header',
    revealAlignment: 0,
    keywords: [
      'card',
      'tile',
      'list fields',
      'display',
      'row',
      'dance row',
      'dance rows',
      'list details',
    ],
  ),
  SettingsSearchEntry(
    'collection.cardAuthors',
    SettingsSection.collection,
    (l) => l.settingsDefaultsCollectionCardAuthors,
    heading: (l) => l.settingsDefaultsCollectionCardHeader,
    rowKey: 'collection-tile-field-authors',
  ),
  SettingsSearchEntry(
    'collection.cardCalledCount',
    SettingsSection.collection,
    (l) => l.settingsDefaultsCollectionCardCalledCount,
    heading: (l) => l.settingsDefaultsCollectionCardHeader,
    rowKey: 'collection-tile-field-calledCount',
    keywords: ['times called', 'plays', 'popularity'],
  ),
  SettingsSearchEntry(
    'collection.cardFormation',
    SettingsSection.collection,
    (l) => l.settingsDefaultsCollectionCardFormation,
    heading: (l) => l.settingsDefaultsCollectionCardHeader,
    rowKey: 'collection-tile-field-formation',
  ),
  SettingsSearchEntry(
    'collection.cardStatus',
    SettingsSection.collection,
    (l) => l.settingsDefaultsCollectionCardStatus,
    heading: (l) => l.settingsDefaultsCollectionCardHeader,
    rowKey: 'collection-tile-field-status',
  ),
  SettingsSearchEntry(
    'collection.cardLevel',
    SettingsSection.collection,
    (l) => l.settingsDefaultsCollectionCardLevel,
    heading: (l) => l.settingsDefaultsCollectionCardHeader,
    rowKey: 'collection-tile-field-level',
  ),
  SettingsSearchEntry(
    'collection.cardRating',
    SettingsSection.collection,
    (l) => l.settingsDefaultsCollectionCardRating,
    heading: (l) => l.settingsDefaultsCollectionCardHeader,
    rowKey: 'collection-tile-field-rating',
    keywords: ['stars', 'rating'],
  ),
  SettingsSearchEntry(
    'collection.cardTags',
    SettingsSection.collection,
    (l) => l.settingsDefaultsCollectionCardTags,
    heading: (l) => l.settingsDefaultsCollectionCardHeader,
    rowKey: 'collection-tile-field-tags',
  ),
  SettingsSearchEntry(
    'collection.cardCustomFields',
    SettingsSection.collection,
    (l) => l.settingsDefaultsCollectionCardCustomFields,
    heading: (l) => l.settingsDefaultsCollectionCardHeader,
    rowKey: 'collection-tile-field-customFields',
    keywords: ['custom', 'extra fields', 'user fields'],
  ),
  SettingsSearchEntry(
    'collection.shareFields',
    SettingsSection.collection,
    (l) => l.settingsDefaultsShareFieldsHeader,
    rowKey: 'collection-share-fields-header',
    keywords: ['share', 'shared fields', 'cdef'],
  ),
  SettingsSearchEntry(
    'collection.shareAuthors',
    SettingsSection.collection,
    (l) => l.settingsDefaultsShareFieldsAuthors,
    heading: (l) => l.settingsDefaultsShareFieldsHeader,
    rowKey: 'collection-share-field-authors',
  ),
  SettingsSearchEntry(
    'collection.shareFormation',
    SettingsSection.collection,
    (l) => l.settingsDefaultsShareFieldsFormation,
    heading: (l) => l.settingsDefaultsShareFieldsHeader,
    rowKey: 'collection-share-field-formation',
  ),
  SettingsSearchEntry(
    'collection.shareLevel',
    SettingsSection.collection,
    (l) => l.settingsDefaultsShareFieldsLevel,
    heading: (l) => l.settingsDefaultsShareFieldsHeader,
    rowKey: 'collection-share-field-level',
  ),
  SettingsSearchEntry(
    'collection.shareMixer',
    SettingsSection.collection,
    (l) => l.settingsDefaultsShareFieldsMixer,
    heading: (l) => l.settingsDefaultsShareFieldsHeader,
    rowKey: 'collection-share-field-mixer',
  ),
  SettingsSearchEntry(
    'collection.shareStatus',
    SettingsSection.collection,
    (l) => l.settingsDefaultsShareFieldsStatus,
    heading: (l) => l.settingsDefaultsShareFieldsHeader,
    rowKey: 'collection-share-field-status',
  ),
  SettingsSearchEntry(
    'collection.sharePhrase',
    SettingsSection.collection,
    (l) => l.settingsDefaultsShareFieldsPhraseStructure,
    heading: (l) => l.settingsDefaultsShareFieldsHeader,
    rowKey: 'collection-share-field-phraseStructure',
    keywords: ['phrase structure', 'phrasing'],
  ),
  SettingsSearchEntry(
    'collection.shareCallingNotes',
    SettingsSection.collection,
    (l) => l.settingsDefaultsShareFieldsCallingNotes,
    heading: (l) => l.settingsDefaultsShareFieldsHeader,
    rowKey: 'collection-share-field-callingNotes',
    keywords: ['notes', 'calling'],
  ),
  SettingsSearchEntry(
    'collection.shareWalkthrough',
    SettingsSection.collection,
    (l) => l.settingsDefaultsShareFieldsWalkthrough,
    heading: (l) => l.settingsDefaultsShareFieldsHeader,
    rowKey: 'collection-share-field-walkthrough',
    keywords: ['teach', 'walk-through'],
  ),
  SettingsSearchEntry(
    'collection.shareTunes',
    SettingsSection.collection,
    (l) => l.settingsDefaultsShareFieldsTunes,
    heading: (l) => l.settingsDefaultsShareFieldsHeader,
    rowKey: 'collection-share-field-tunes',
    keywords: ['tune', 'music', 'recording'],
  ),
  SettingsSearchEntry(
    'collection.shareHook',
    SettingsSection.collection,
    (l) => l.settingsDefaultsShareFieldsHook,
    heading: (l) => l.settingsDefaultsShareFieldsHeader,
    rowKey: 'collection-share-field-hook',
    keywords: ['tagline'],
  ),
  SettingsSearchEntry(
    'collection.shareSources',
    SettingsSection.collection,
    (l) => l.settingsDefaultsShareFieldsSources,
    heading: (l) => l.settingsDefaultsShareFieldsHeader,
    rowKey: 'collection-share-field-sources',
    keywords: ['attribution', 'credit'],
  ),
  SettingsSearchEntry(
    'collection.shareMusic',
    SettingsSection.collection,
    (l) => l.settingsDefaultsShareFieldsMusic,
    heading: (l) => l.settingsDefaultsShareFieldsHeader,
    rowKey: 'collection-share-field-music',
    keywords: ['meter', 'key', 'barnes', 'music'],
  ),
  SettingsSearchEntry(
    'collection.filters',
    SettingsSection.collection,
    (l) => l.settingsDefaultsCollectionFiltersHeader,
    rowKey: 'collection-filters-header',
    keywords: ['facets', 'filters', 'filter panel'],
  ),

  // Program
  SettingsSearchEntry(
    'program.venueEntityMode',
    SettingsSection.program,
    (l) => l.settingsGeneralVenueEntityModeTitle,
    keywords: ['venues', 'venue records', 'reusable'],
  ),
  SettingsSearchEntry(
    'program.manageVenues',
    SettingsSection.program,
    (l) => l.settingsGeneralManageVenuesTitle,
    keywords: ['venues', 'edit venues', 'venue list'],
  ),
  SettingsSearchEntry(
    'program.matrixExactCollision',
    SettingsSection.program,
    (l) => l.settingsGeneralMatrixExactCollisionTitle,
    keywords: ['collision', 'beat overlap', 'matrix'],
  ),
  SettingsSearchEntry(
    'program.autoCommit',
    SettingsSection.program,
    (l) => l.settingsProgramAutoCommitTitle,
    keywords: ['autosave', 'auto-save', 'save'],
  ),
  SettingsSearchEntry(
    'program.showPay',
    SettingsSection.program,
    (l) => l.settingsProgramShowPayTitle,
    keywords: ['pay', 'fee', 'money'],
  ),
  SettingsSearchEntry(
    'program.repeatedDances',
    SettingsSection.program,
    (l) => l.settingsProgramRepeatedDancesTitle,
    keywords: ['repeat', 'duplicate', 'twice', 'again'],
  ),
  SettingsSearchEntry(
    'program.matrixColumns',
    SettingsSection.program,
    (l) => l.settingsMatrixColumnsHeader,
    keywords: ['columns', 'matrix', 'configure'],
  ),
  SettingsSearchEntry(
    'program.manageEventRules',
    SettingsSection.program,
    (l) => l.eventRulesManageTitle,
    keywords: ['event rules', 'rules'],
    // Linked here only while Event rules is on (Experimental).
    visible: EventRulesEnabledScope.of,
  ),
  SettingsSearchEntry(
    'program.sharingTitle',
    SettingsSection.program,
    (l) => l.settingsSharingTitleTitle,
    keywords: ['share', 'title'],
  ),
  SettingsSearchEntry(
    'program.sharingCallerBand',
    SettingsSection.program,
    (l) => l.settingsSharingCallerBandTitle,
    keywords: ['share', 'caller', 'band'],
  ),
  SettingsSearchEntry(
    'program.sharingDateVenue',
    SettingsSection.program,
    (l) => l.settingsSharingDateVenueTitle,
    keywords: ['share', 'date', 'venue'],
  ),
  SettingsSearchEntry(
    'program.autoSizePerform',
    SettingsSection.program,
    (l) => l.settingsGeneralAutoSizePerformTitle,
    keywords: ['perform', 'cards', 'auto size'],
    aliases: (l) => l.settingsSearchAliasesTextSize,
  ),
  SettingsSearchEntry(
    'program.performTimer',
    SettingsSection.program,
    (l) => l.settingsShowIndividualPerformTimerTitle,
    keywords: ['timer', 'stopwatch', 'perform'],
  ),
  SettingsSearchEntry(
    'program.callerNotesInPerform',
    SettingsSection.program,
    (l) => l.settingsShowProgramSlotCallerNotesTitle,
    keywords: ['caller notes', 'notes', 'perform'],
  ),
  SettingsSearchEntry(
    'program.confirmPerformExit',
    SettingsSection.program,
    (l) => l.settingsConfirmPerformExitTitle,
    keywords: ['leave perform', 'exit perform', 'confirm'],
  ),
  SettingsSearchEntry(
    'program.performSwap',
    SettingsSection.program,
    (l) => l.settingsPerformSwapTitle,
    keywords: ['swap', 'replace dance', 'keep'],
  ),
  SettingsSearchEntry(
    'program.requirePerformedForHistory',
    SettingsSection.program,
    (l) => l.settingsGeneralRequirePerformedForHistoryTitle,
    keywords: ['performed', 'calling history'],
  ),
  SettingsSearchEntry(
    'program.requireEventDateForHistory',
    SettingsSection.program,
    (l) => l.settingsGeneralRequireEventDateForHistoryTitle,
    keywords: ['event date', 'history'],
  ),
  SettingsSearchEntry(
    'program.trackHistoryForAllCallers',
    SettingsSection.program,
    (l) => l.settingsGeneralTrackHistoryForAllCallersTitle,
    keywords: ['history', 'callers', 'track'],
  ),
  SettingsSearchEntry(
    'program.recencyRequireEventDate',
    SettingsSection.program,
    (l) => l.settingsRecencyRequireEventDateTitle,
    keywords: ['recency', 'dated programs'],
  ),
  SettingsSearchEntry(
    'program.recencyRequirePerformed',
    SettingsSection.program,
    (l) => l.settingsRecencyRequirePerformedTitle,
    keywords: ['recency', 'performed'],
  ),
  SettingsSearchEntry(
    'program.historyOrderIgnoreUndated',
    SettingsSection.program,
    (l) => l.settingsHistoryOrderIgnoreUndatedTitle,
    keywords: ['history order', 'undated', 'last called'],
  ),
  SettingsSearchEntry(
    'program.historyOrderIgnoreUnperformed',
    SettingsSection.program,
    (l) => l.settingsHistoryOrderIgnoreUnperformedTitle,
    keywords: ['history order', 'performed', 'last called'],
  ),
  SettingsSearchEntry(
    'program.venueCallCount',
    SettingsSection.program,
    (l) => l.settingsProgramVenueCallCountTitle,
    keywords: ['venue count', 'repeats', 'history'],
  ),
  SettingsSearchEntry(
    'program.showPerformedToggles',
    SettingsSection.program,
    (l) => l.settingsGeneralShowPerformedTogglesTitle,
    keywords: ['performed', 'toggles'],
  ),
  SettingsSearchEntry(
    'program.markAllSetsStatus',
    SettingsSection.program,
    (l) => l.settingsGeneralMarkAllSetsStatusTitle,
    keywords: ['mark all', 'bulk', 'status'],
  ),
  // The Calendar group (`CalendarSettingsTiles`), at the end of the pane. Its
  // At startup row shows only while Import calendar when the app starts is
  // on, a state the tiles read for themselves with no scope to depend on, so
  // that row's words are keywords of the switch that is always there.
  SettingsSearchEntry(
    'program.calendarAddress',
    SettingsSection.program,
    (l) => l.calendarAddressLabel,
    keywords: ['calendar', 'ical', 'ics', 'feed', 'events'],
  ),
  SettingsSearchEntry(
    'program.calendarWindow',
    SettingsSection.program,
    (l) => l.calendarWindowTitle,
    keywords: ['calendar', 'months', 'events'],
  ),
  SettingsSearchEntry(
    'program.calendarTitleFilter',
    SettingsSection.program,
    (l) => l.calendarTitleFilterTitle,
    keywords: ['calendar', 'filter', 'events'],
  ),
  SettingsSearchEntry(
    'program.calendarOnStartup',
    SettingsSection.program,
    (l) => l.calendarOnStartupTitle,
    keywords: ['calendar', 'at startup', 'report new events', 'drafts'],
  ),
  SettingsSearchEntry(
    'program.calendarPullNow',
    SettingsSection.program,
    (l) => l.calendarPullNowTitle,
    keywords: ['calendar', 'import events', 'refresh'],
  ),

  // Glossary & custom figures
  SettingsSearchEntry(
    'glossary.showGlossary',
    SettingsSection.glossary,
    (l) => l.settingsExperimentalShowGlossaryTitle,
    keywords: ['glossary', 'definitions', 'navigation'],
  ),
  SettingsSearchEntry(
    'glossary.showCustomFigures',
    SettingsSection.glossary,
    (l) => l.settingsExperimentalShowCustomFiguresTitle,
    rowKey: 'glossary-show-custom-figures',
    keywords: ['custom figures', 'own figures'],
  ),
  SettingsSearchEntry(
    'glossary.manageCustomFigures',
    SettingsSection.glossary,
    (l) => l.settingsExperimentalCustomFiguresManageTitle,
    detail: (l) => l.settingsExperimentalCustomFiguresManageSubtitle,
    rowKey: 'glossary-custom-figures-open',
    keywords: ['edit figures', 'manage figures'],
  ),

  // Appearance
  SettingsSearchEntry(
    'appearance.theme',
    SettingsSection.appearance,
    (l) => l.settingsAppearanceThemeHeader,
    rowKey: 'appearance-theme',
    keywords: [
      'theme',
      'colour',
      'dark mode',
      'light',
      'custom theme',
      'new theme',
    ],
  ),
  // Offered only on a desktop, as the Appearance section shows them.
  SettingsSearchEntry(
    'appearance.horizontalTopNav',
    SettingsSection.appearance,
    (l) => l.settingsAppearanceHorizontalNavTitle,
    keywords: ['top bar', 'navigation', 'tabs', 'rail', 'menu bar'],
    visible: _desktopNav,
  ),
  SettingsSearchEntry(
    'appearance.topNavSize',
    SettingsSection.appearance,
    (l) => l.settingsAppearanceTopNavSizeTitle,
    keywords: ['compact', 'icon size', 'tab size', 'navigation size'],
    visible: _desktopNav,
  ),
  SettingsSearchEntry(
    'appearance.colourDance',
    SettingsSection.appearance,
    (l) => l.settingsAppearanceColourDanceTitle,
    keywords: ['colour dance', 'tint', 'accent'],
  ),
  SettingsSearchEntry(
    'appearance.setListColourCoding',
    SettingsSection.appearance,
    (l) => l.settingsAppearanceSetListColorTitle,
    keywords: ['set list colours', 'colour coding'],
  ),
  SettingsSearchEntry(
    'appearance.formationColours',
    SettingsSection.appearance,
    (l) => l.settingsAppearanceFormationColoursTitle,
    keywords: ['formation colours', 'stage colours'],
  ),
  SettingsSearchEntry(
    'appearance.tagColours',
    SettingsSection.appearance,
    (l) => l.settingsAppearanceTagColoursTitle,
    rowKey: 'appearance-tag-colours',
    keywords: ['tag colours', 'labels'],
  ),
  SettingsSearchEntry(
    'appearance.danceSidePanel',
    SettingsSection.appearance,
    (l) => l.settingsAppearanceDanceSidePanelTitle,
    keywords: ['two columns', 'side panel', 'wide window', 'split', 'layout'],
  ),

  // Dialect
  // The dialect list: the presets and the caller's own dialects, the one
  // chosen being the role names the app shows (#3122). Its aliases carry the
  // role words, and "gents" and "ladies" too: searched for, never shown
  // (maintainer, 2026-12-18). Only role-neutral presets ship.
  SettingsSearchEntry(
    'dialect.library',
    SettingsSection.dialect,
    (l) => l.settingsDialectHeader,
    keywords: ['dialects', 'presets'],
    aliases: (l) => l.settingsSearchAliasesDialects,
    revealAlignment: 0,
  ),
  SettingsSearchEntry(
    'dialect.new',
    SettingsSection.dialect,
    (l) => l.settingsDialectNewButton,
    keywords: ['create dialect', 'terminology'],
  ),
  SettingsSearchEntry(
    'dialect.duplicateFrom',
    SettingsSection.dialect,
    (l) => l.settingsDialectDuplicateFrom,
    keywords: ['copy dialect', 'duplicate preset'],
  ),
  SettingsSearchEntry(
    'dialect.duplicateFromOtherForm',
    SettingsSection.dialect,
    (l) => l.settingsDialectDuplicateFromOtherForm,
    keywords: ['copy dialect', 'other dance type', 'ecd', 'square'],
  ),
  // Dance details & shorthands (`DanceDetailsAndShorthandsSection`).
  SettingsSearchEntry(
    'dialect.canonicalFigureText',
    SettingsSection.dialect,
    (l) => l.settingsDialectCanonicalFigureTextTitle,
    keywords: ['canonical', 'standard terms'],
  ),
  SettingsSearchEntry(
    'dialect.openInCanonical',
    SettingsSection.dialect,
    (l) => l.settingsDefaultsCanonicalTitle,
    keywords: ['canonical', 'dance details'],
  ),
  SettingsSearchEntry(
    'dialect.discouragedTerms',
    SettingsSection.dialect,
    (l) => l.settingsDialectCanonicalDiscouragedTermsTitle,
    keywords: ['discouraged', 'gendered terms', 'convert'],
  ),
  SettingsSearchEntry(
    'dialect.figureShorthands',
    SettingsSection.dialect,
    (l) => l.settingsDefaultsFigureShorthandsTitle,
    keywords: ['shorthand', 'abbreviations'],
    visible: (context) => ShorthandMappingsScope.maybeOf(context) != null,
  ),
  SettingsSearchEntry(
    'dialect.explainedLines',
    SettingsSection.dialect,
    (l) => l.explainedLinesTitle,
    keywords: [
      'unrecognized',
      'learn',
      'teach',
      'abbreviations',
      'free text',
      'brackets',
      'note',
    ],
    visible: (context) => WordingLessonsScope.maybeOf(context) != null,
  ),
  SettingsSearchEntry(
    'dialect.walkthroughSnippets',
    SettingsSection.dialect,
    (l) => l.settingsWalkthroughSnippetsTitle,
    keywords: ['walkthrough', 'snippets', 'teaching'],
    visible: (context) =>
        WalkthroughSnippetLibraryScope.maybeOf(context) != null,
  ),

  // Defaults
  SettingsSearchEntry(
    'defaults.collectionSort',
    SettingsSection.defaults,
    (l) => l.settingsDefaultsSortTitle,
    keywords: ['sort', 'ordering', 'default sort'],
  ),
  SettingsSearchEntry(
    'defaults.programSort',
    SettingsSection.defaults,
    (l) => l.settingsDefaultsProgramSortTitle,
    keywords: ['sort', 'program order'],
  ),
  SettingsSearchEntry(
    'defaults.program',
    SettingsSection.defaults,
    (l) => l.settingsDefaultsProgramHeader,
    keywords: ['program defaults', 'caller', 'band'],
  ),
  SettingsSearchEntry(
    'defaults.caller',
    SettingsSection.defaults,
    (l) => l.settingsDefaultsCallerLabel,
    groups: ['defaults-program-group'],
    keywords: ['caller', 'prefill'],
  ),
  SettingsSearchEntry(
    'defaults.band',
    SettingsSection.defaults,
    (l) => l.settingsDefaultsBandLabel,
    groups: ['defaults-program-group'],
    keywords: ['band', 'prefill'],
  ),
  SettingsSearchEntry(
    'defaults.import',
    SettingsSection.defaults,
    (l) => l.settingsDefaultsImportHeader,
    groups: ['defaults-import-group'],
    keywords: ['import tags', 'tags'],
  ),
  SettingsSearchEntry(
    'defaults.authoring',
    SettingsSection.defaults,
    (l) => l.settingsDefaultsAuthoringHeader,
    groups: ['defaults-authoring-group'],
    keywords: ['authoring', 'editor defaults'],
  ),
  SettingsSearchEntry(
    'defaults.difficultyLevel',
    SettingsSection.defaults,
    (l) => l.danceEditorLevelLabel,
    rowKey: 'defaults-difficulty-levels-section',
    groups: ['defaults-authoring-group', 'defaults-difficulty-levels-section'],
    keywords: ['difficulty', 'skill', 'levels'],
  ),
  SettingsSearchEntry(
    'defaults.form',
    SettingsSection.defaults,
    (l) => l.settingsDefaultsFormTitle,
    rowKey: 'defaults-dance-form',
    groups: ['defaults-authoring-group'],
  ),
  SettingsSearchEntry(
    'defaults.formation',
    SettingsSection.defaults,
    (l) => l.settingsDefaultsFormationTitle,
    rowKey: 'defaults-dance-formation',
    groups: ['defaults-authoring-group'],
  ),
  SettingsSearchEntry(
    'defaults.progression',
    SettingsSection.defaults,
    (l) => l.settingsDefaultsProgressionTitle,
    rowKey: 'defaults-dance-progression',
    groups: ['defaults-authoring-group'],
  ),
  SettingsSearchEntry(
    'defaults.phrase',
    SettingsSection.defaults,
    (l) => l.settingsDefaultsPhraseLabel,
    rowKey: 'defaults-dance-phrase-rows',
    groups: ['defaults-authoring-group'],
    keywords: ['phrase structure', 'phrasing'],
  ),
  SettingsSearchEntry(
    'defaults.startingFigures',
    SettingsSection.defaults,
    (l) => l.settingsDefaultsStartingFiguresTitle,
    groups: ['defaults-authoring-group'],
    keywords: ['template', 'first figures', 'new dance'],
  ),
  SettingsSearchEntry(
    'defaults.meanwhile',
    SettingsSection.defaults,
    (l) => l.settingsDefaultsMeanwhileTitle,
    groups: ['defaults-authoring-group'],
    keywords: ['sides'],
  ),
  SettingsSearchEntry(
    'defaults.modifier',
    SettingsSection.defaults,
    (l) => l.settingsDefaultsModifierTitle,
    groups: ['defaults-authoring-group'],
  ),
  SettingsSearchEntry(
    'defaults.moveDefaults',
    SettingsSection.defaults,
    (l) => l.settingsDefaultsMoveDefaultsTitle,
    groups: ['defaults-authoring-group'],
    keywords: ['move', 'per-move', 'move parameters'],
  ),
  SettingsSearchEntry(
    'defaults.aggressiveBeats',
    SettingsSection.defaults,
    (l) => l.settingsDefaultsAggressiveBeatsUpdateTitle,
    groups: ['defaults-authoring-group'],
    keywords: ['beats', 'recompute', 'aggressive'],
  ),
  SettingsSearchEntry(
    'defaults.programTemplates',
    SettingsSection.defaults,
    (l) => l.settingsProgramTemplatesTitle,
    groups: ['defaults-program-group'],
    keywords: ['template', 'program template', 'starting program'],
  ),
  SettingsSearchEntry(
    'defaults.defaultProgramTemplate',
    SettingsSection.defaults,
    (l) => l.settingsProgramTemplateDefaultTitle,
    groups: ['defaults-program-group'],
    keywords: ['template', 'new program'],
  ),
  SettingsSearchEntry(
    'defaults.addMove',
    SettingsSection.defaults,
    (l) => l.settingsDefaultsAddMoveButton,
    groups: ['defaults-authoring-group'],
    keywords: ['new move', 'add move'],
  ),
  SettingsSearchEntry(
    'defaults.userFigures',
    SettingsSection.defaults,
    (l) => l.settingsDefaultsUserFiguresTitle,
    groups: ['defaults-authoring-group'],
    keywords: ['custom figures', 'user figures'],
    // The rows link to the user's own figures, so Defaults shows them only
    // while Custom Figures is on and at least one of them decodes: a figure
    // whose definition does not decode has no defaults to link to.
    visible: (context) => UserFiguresScope.shownCatalogOf(
      context,
    ).figures.any((figure) => figure.definition != null),
  ),

  // Device Sync
  SettingsSearchEntry(
    'deviceSync.enable',
    SettingsSection.deviceSync,
    (l) => l.settingsSyncEnableTitle,
    keywords: ['sync', 'pair', 'devices', 'cloud'],
  ),
  SettingsSearchEntry(
    'deviceSync.wifiOnly',
    SettingsSection.deviceSync,
    (l) => l.settingsSyncWifiOnlyTitle,
    keywords: ['sync', 'wifi', 'mobile data'],
    visible: _syncEnabled,
  ),
  SettingsSearchEntry(
    'deviceSync.excludeImports',
    SettingsSection.deviceSync,
    (l) => l.settingsSyncExcludeImportsTitle,
    keywords: ['sync', 'imports', 'unused dances'],
    visible: _syncEnabled,
  ),
  SettingsSearchEntry(
    'deviceSync.connect',
    SettingsSection.deviceSync,
    (l) => l.settingsSyncConnectTitle,
    keywords: ['connect', 'pair', 'sync'],
    // The status row's button, while Device Sync is on and not yet connected.
    visible: (context) =>
        _syncEnabled(context) && !(SyncScope.maybeOf(context)?.paired ?? false),
  ),
  SettingsSearchEntry(
    'deviceSync.id',
    SettingsSection.deviceSync,
    (l) => l.settingsSyncIdTitle,
    keywords: ['sync phrase', 'passphrase'],
    visible: _syncPaired,
  ),
  SettingsSearchEntry(
    'deviceSync.now',
    SettingsSection.deviceSync,
    (l) => l.settingsSyncNowTitle,
    keywords: ['sync now', 'sync'],
    visible: _syncPaired,
  ),
  SettingsSearchEntry(
    'deviceSync.decisions',
    SettingsSection.deviceSync,
    (l) => l.syncReviewSettingsTitle,
    keywords: ['sync decisions', 'sync'],
    visible: _syncPaired,
  ),
  SettingsSearchEntry(
    'deviceSync.disconnect',
    SettingsSection.deviceSync,
    (l) => l.settingsSyncDisconnectTitle,
    keywords: ['disconnect', 'unpair', 'sync'],
    visible: _syncPaired,
  ),
  SettingsSearchEntry(
    'deviceSync.devices',
    SettingsSection.deviceSync,
    (l) => l.settingsSyncDevicesTitle,
    keywords: ['other devices', 'sync'],
    visible: _syncPaired,
  ),
  SettingsSearchEntry(
    'deviceSync.wipe',
    SettingsSection.deviceSync,
    (l) => l.settingsSyncWipeTitle,
    keywords: ['delete store', 'disconnect all', 'sync'],
    visible: _syncPaired,
  ),

  // Updates
  //
  // Which rows exist depends on the copy and on what the last check found
  // (`UpdatesSection.build`): a store copy gets one note in place of the check
  // and the beta channel, and the assisted download and portable rows appear
  // only once there is an update to download or a notice to show.
  SettingsSearchEntry(
    'updates.retirement',
    SettingsSection.updates,
    (l) => l.settingsUpdatesRetirementTitle,
    keywords: ['end of support', 'retired'],
    visible: (context) =>
        UpdateScope.maybeOf(context)?.retirementNotice != null,
  ),
  SettingsSearchEntry(
    'updates.store',
    SettingsSection.updates,
    (l) => l.settingsUpdatesStoreTitle,
    keywords: ['app store', 'store copy', 'installed from'],
    visible: (context) => UpdateScope.maybeOf(context)?.offersUpdates == false,
  ),
  SettingsSearchEntry(
    'updates.checkNow',
    SettingsSection.updates,
    (l) => l.settingsUpdatesCheckNowTitle,
    keywords: ['check for updates', 'refresh'],
    visible: _offersUpdates,
  ),
  SettingsSearchEntry(
    'updates.download',
    SettingsSection.updates,
    (l) => l.settingsUpdatesDownloadTitle,
    keywords: ['download', 'install', 'update'],
    visible: (context) =>
        UpdateScope.maybeOf(context)?.canAssistDownload ?? false,
  ),
  SettingsSearchEntry(
    'updates.portable',
    SettingsSection.updates,
    (l) => l.settingsUpdatesPortableTitle,
    keywords: ['portable', 'zip', 'download release'],
    visible: (context) {
      final controller = UpdateScope.maybeOf(context);
      return controller?.installKind == InstallKind.portable &&
          controller?.foundUpdate != null;
    },
  ),
  SettingsSearchEntry(
    'updates.betaChannel',
    SettingsSection.updates,
    (l) => l.settingsUpdatesBetaTitle,
    keywords: ['beta', 'prerelease', 'channel'],
    visible: _offersUpdates,
  ),
  SettingsSearchEntry(
    'updates.automaticChecks',
    SettingsSection.updates,
    (l) => l.settingsUpdatesAutoTitle,
    keywords: ['automatic', 'background check'],
  ),

  // Experimental
  //
  // Experimental is a pane of collapsible groups, in this order: Repertoire,
  // Dance validation, Suggestions, Event rules, Weekends and series, Calling
  // cards and Developer options. A row a group shows only while its feature is on
  // carries that feature's predicate.
  SettingsSearchEntry(
    'experimental.repertoire',
    SettingsSection.experimental,
    (l) => l.settingsExperimentalShowRepertoireTitle,
    rowKey: 'experimental-show-repertoire',
    groups: ['repertoire-section'],
    keywords: ['repertoire', 'statistics', 'most called'],
  ),
  SettingsSearchEntry(
    'experimental.checkChoreography',
    SettingsSection.experimental,
    (l) => l.settingsExperimentalCheckChoreographyTitle,
    groups: ['check-choreography-section'],
    keywords: [
      'dance validation',
      'validation',
      'choreography check',
      'check',
      'validate',
      'flow',
      'errors',
    ],
  ),
  SettingsSearchEntry(
    'experimental.suggestions',
    SettingsSection.experimental,
    (l) => l.settingsSuggestionsEnabledTitle,
    groups: ['suggestions-section'],
    keywords: ['suggestions', 'next dance', 'recommend'],
  ),
  SettingsSearchEntry(
    'experimental.suggestionsInPerformSwap',
    SettingsSection.experimental,
    (l) => l.settingsSuggestionsInPerformSwapTitle,
    groups: ['suggestions-section'],
    keywords: ['suggestions', 'swap', 'perform'],
    visible: SuggestionsEnabledScope.of,
  ),
  SettingsSearchEntry(
    'experimental.suggestionWeights',
    SettingsSection.experimental,
    (l) => l.settingsSuggestionsEditorTitle,
    groups: ['suggestions-section'],
    keywords: ['suggestions', 'weights', 'difficulty curve'],
  ),
  SettingsSearchEntry(
    'experimental.eventRules',
    SettingsSection.experimental,
    (l) => l.settingsExperimentalEventRulesTitle,
    groups: ['event-rules-section'],
    keywords: ['event rules', 'rules', 'becket'],
  ),
  SettingsSearchEntry(
    'experimental.eventRulesPerformSwap',
    SettingsSection.experimental,
    (l) => l.settingsEventRulesCheckPerformSwapTitle,
    groups: ['event-rules-section'],
    keywords: ['event rules', 'swap', 'perform'],
    visible: EventRulesEnabledScope.of,
  ),
  SettingsSearchEntry(
    'experimental.manageEventRules',
    SettingsSection.experimental,
    (l) => l.eventRulesManageTitle,
    groups: ['event-rules-section'],
    keywords: ['event rules', 'rules'],
    visible: EventRulesEnabledScope.of,
  ),
  SettingsSearchEntry(
    'experimental.eventRuleOrder',
    SettingsSection.experimental,
    (l) => l.eventRulesOrderTitle,
    groups: ['event-rules-section'],
    keywords: ['event rules', 'order', 'most used'],
    visible: EventRulesEnabledScope.of,
  ),
  SettingsSearchEntry(
    'experimental.series',
    SettingsSection.experimental,
    (l) => l.settingsExperimentalSeriesTitle,
    groups: ['weekends-and-series-section'],
    keywords: ['weekend', 'series', 'several programs'],
  ),
  SettingsSearchEntry(
    'experimental.callingCards',
    SettingsSection.experimental,
    (l) => l.settingsCallingCardsEnableTitle,
    groups: ['calling-card-section'],
    keywords: ['cards', 'print', 'export'],
  ),
  SettingsSearchEntry(
    'experimental.callingCardSize',
    SettingsSection.experimental,
    (l) => l.settingsCallingCardsSizeTitle,
    groups: ['calling-card-section'],
    keywords: ['cards', 'size', 'dimensions', 'index card'],
  ),
  SettingsSearchEntry(
    'experimental.callingCardSheets',
    SettingsSection.experimental,
    (l) => l.settingsCallingCardsSheetsTitle,
    groups: ['calling-card-section'],
    keywords: ['cards', 'paper', 'cut', 'print'],
  ),
  SettingsSearchEntry(
    'experimental.callingCardLandscape',
    SettingsSection.experimental,
    (l) => l.settingsCallingCardsLandscapeTitle,
    groups: ['calling-card-section'],
    keywords: ['cards', 'orientation', 'wide'],
  ),
  SettingsSearchEntry(
    'experimental.callingCardLayout',
    SettingsSection.experimental,
    (l) => l.settingsCallingCardsLayoutTitle,
    groups: ['calling-card-section'],
    keywords: ['cards', 'layout', 'what goes on a card'],
    aliases: (l) => l.settingsSearchAliasesTextSize,
  ),
  SettingsSearchEntry(
    'experimental.developerResetDatabase',
    SettingsSection.experimental,
    (l) => l.settingsDeveloperResetTitle,
    groups: ['developer-options-section'],
    keywords: ['reset', 'wipe', 'clean install'],
  ),

  // Diagnostics
  SettingsSearchEntry(
    'diagnostics.fullDetail',
    SettingsSection.diagnostics,
    (l) => l.diagnosticsFullDetailTitle,
    keywords: ['unredacted', 'raw log', 'privacy'],
  ),
  SettingsSearchEntry(
    'diagnostics.shareLog',
    SettingsSection.diagnostics,
    (l) => l.diagnosticsExportShareLogTitle,
    keywords: ['export', 'share', 'save log'],
  ),
  SettingsSearchEntry(
    'diagnostics.clearLog',
    SettingsSection.diagnostics,
    (l) => l.diagnosticsClearLogRowTitle,
    keywords: ['clear', 'delete log', 'reset'],
  ),

  // About
  SettingsSearchEntry(
    'about.userGuide',
    SettingsSection.about,
    (l) => l.settingsAboutUserGuideTitle,
    keywords: ['help', 'manual', 'guide'],
  ),
  SettingsSearchEntry(
    'about.viewSource',
    SettingsSection.about,
    (l) => l.settingsAboutViewSourceTitle,
    keywords: ['source code', 'repository', 'github'],
  ),
  SettingsSearchEntry(
    'about.viewLicenses',
    SettingsSection.about,
    (l) => l.settingsAboutViewLicensesTitle,
    keywords: ['licenses', 'credits', 'acknowledgements'],
  ),
];

/// Whether the Appearance section offers its Navigation rows: on a desktop
/// only, read from the ambient theme's platform as the section reads it.
bool _desktopNav(BuildContext context) =>
    isDesktopNavPlatform(Theme.of(context).platform);

/// Whether this copy checks for and installs its own updates
/// (`UpdateController.offersUpdates`): true on a downloaded build, false on a
/// store copy and where no [UpdateScope] is above the context.
bool _offersUpdates(BuildContext context) =>
    UpdateScope.maybeOf(context)?.offersUpdates ?? false;

/// Whether Device Sync is switched on, which is what shows the rest of its
/// rows.
bool _syncEnabled(BuildContext context) =>
    SyncScope.maybeOf(context)?.enabled ?? false;

/// Whether Device Sync is on and this device is connected to a store, which is
/// what shows the rows that act on that store (`DeviceSyncSection`).
bool _syncPaired(BuildContext context) {
  final sync = SyncScope.maybeOf(context);
  return sync != null && sync.enabled && sync.paired;
}

/// The settings [query] finds, in index order: those whose title, section
/// name, keywords or aliases ([SettingsSearchEntry.aliasesFor]) contain it,
/// and those where every word of it begins a word of them, or is a longer
/// form of one of four letters or more ("performance" finds "perform",
/// #3122). Empty for a blank query, which shows the normal section
/// navigation instead.
List<SettingsSearchEntry> searchSettings(
  AppLocalizations l10n, {
  required String query,
}) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return const [];
  final queryWords = _words(q);
  return [
    for (final entry in settingsSearchIndex)
      if (_matches(q, queryWords, [
        entry.label(l10n).toLowerCase(),
        settingsSectionLabelOf(l10n, entry.section).toLowerCase(),
        ...entry.keywords,
        ...entry.aliasesFor(l10n),
      ]))
        entry,
  ];
}

/// How a result reads under its label: the section's name, and, where another
/// row of the same section reads the same, the heading the row sits under,
/// as "Collection ▸ Collection card fields" (#3157).
///
/// [shown] is the subtitle's text and [spoken] its screen-reader label. They
/// differ only in the separator: a pointing triangle on screen (mirrored for a
/// right-to-left [direction]), which a screen reader would read out as a shape,
/// is a comma when spoken (the ideographic comma in Japanese). No string of
/// their own, so they add nothing to translate.
///
/// Whether a label is "shared" is decided per entry, not per query: against
/// every other row of the section in [l10n]'s language, shown or not. A row
/// then reads the same whatever the caller typed, and a row a state hides
/// (`visible`) still tells its twin apart.
({String shown, String spoken}) resultSubtitle(
  AppLocalizations l10n,
  SettingsSearchEntry entry, {
  TextDirection direction = TextDirection.ltr,
}) {
  final section = settingsSectionLabelOf(l10n, entry.section);
  final heading = (entry.heading ?? entry.detail)?.call(l10n);
  if (heading == null || !_labelIsShared(l10n, entry)) {
    return (shown: section, spoken: section);
  }
  final arrow = direction == TextDirection.rtl ? '\u25C2' : '\u25B8';
  final comma = l10n.localeName == 'ja' ? '\u3001' : ',';
  return (shown: '$section $arrow $heading', spoken: '$section$comma $heading');
}

/// Whether another entry of [entry]'s section has the same title, in [l10n]'s
/// language.
bool _labelIsShared(AppLocalizations l10n, SettingsSearchEntry entry) {
  final label = entry.label(l10n).trim().toLowerCase();
  return settingsSearchIndex.any(
    (other) =>
        other.id != entry.id &&
        other.section == entry.section &&
        other.label(l10n).trim().toLowerCase() == label,
  );
}

/// The shortest word that a longer query word is taken as a form of: "sort"
/// answers "sorting", but "key" does not answer "keyboard".
const _minStemLength = 4;

final _wordBreak = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

List<String> _words(String text) => [
  for (final word in text.split(_wordBreak))
    if (word.isNotEmpty) word,
];

bool _matches(String query, List<String> queryWords, List<String> terms) {
  if (terms.any((term) => term.contains(query))) return true;
  if (queryWords.isEmpty) return false;
  final words = {for (final term in terms) ..._words(term)};
  return queryWords.every(
    (queryWord) => words.any(
      (word) =>
          word.startsWith(queryWord) ||
          (word.length >= _minStemLength && queryWord.startsWith(word)),
    ),
  );
}
