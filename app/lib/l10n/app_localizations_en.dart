// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Caller\'s Compendium';

  @override
  String get danceEditorAddedMeanwhileAnnouncement =>
      'Added a meanwhile container.';

  @override
  String get danceEditorAddedModifierAnnouncement =>
      'Added a modifier container.';

  @override
  String get danceEditorAddedSequenceAnnouncement =>
      'Added a sequence container.';

  @override
  String get navCollection => 'Collection';

  @override
  String get settingsDefaultsMeanwhileTitle => 'Meanwhile defaults';

  @override
  String get settingsDefaultsMeanwhileSubtitle =>
      'The side figures seeded when you add a meanwhile container. Clear it for two blank sides; one configured side gets one blank companion. You can edit the container after insertion.';

  @override
  String get settingsDefaultsModifierTitle => 'Modifier defaults';

  @override
  String get settingsDefaultsModifierSubtitle =>
      'The figures seeded when you add a modifier container. Clear it for two blank figures; one configured figure gets one blank companion.';

  @override
  String get navPrograms => 'Programs';

  @override
  String get navSettings => 'Settings';

  @override
  String get navGlossary => 'Glossary';

  @override
  String get navGuide => 'Guide';

  @override
  String get navGuideTooltip => 'User guide';

  @override
  String get navSearch => 'Search';

  @override
  String navSearchTooltip(String hint) {
    return 'Search ($hint)';
  }

  @override
  String get menuFile => 'File';

  @override
  String get menuNewDance => 'New Dance';

  @override
  String get menuImportDances => 'Import Dances…';

  @override
  String get menuClose => 'Close';

  @override
  String get menuSettings => 'Settings…';

  @override
  String get menuView => 'View';

  @override
  String get menuWindow => 'Window';

  @override
  String get menuHelp => 'Help';

  @override
  String get menuUserGuide => 'User Guide';

  @override
  String get appBootstrapPreparing => 'Preparing your library';

  @override
  String get appBootstrapRebuildingIndex => 'Rebuilding search index';

  @override
  String appBootstrapRebuildingIndexProgress(int percent) {
    return 'Rebuilding search index… $percent%';
  }

  @override
  String get appBootstrapError => 'Couldn\'t prepare your library. Try again.';

  @override
  String get appBootstrapCopyDetails => 'Copy details';

  @override
  String get appBootstrapCopiedDetails => 'Copied';

  @override
  String get appBootstrapLogHint =>
      'Details were also written to the diagnostics log in the app\'s support folder.';

  @override
  String get appBootstrapReleasesLink => 'Open the Releases page';

  @override
  String get appBootstrapBugReportLink => 'Report a bug';

  @override
  String appBootstrapEmailLink(String address) {
    return 'Email $address';
  }

  @override
  String migrationDowngradeVersions(int fileVersion, int appVersion) {
    final intl.NumberFormat fileVersionNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String fileVersionString = fileVersionNumberFormat.format(
      fileVersion,
    );
    final intl.NumberFormat appVersionNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String appVersionString = appVersionNumberFormat.format(appVersion);

    return 'Your data uses storage format $fileVersionString. This version of the app reads up to format $appVersionString.';
  }

  @override
  String get migrationDowngradeMessage =>
      'This data was created by a newer version of Caller\'s Compendium. Update the app, then reopen it.';

  @override
  String get migrationRelocationBothExist =>
      'Caller\'s Compendium didn\'t start because it found saved data files in the new location and also in a folder an earlier version used. Nothing was changed or deleted. Keep the copy you want, move the other one out of the way, then reopen the app. The FAQ entry \"Where is my data stored?\" lists the locations.';

  @override
  String get migrationRelocationMultipleLegacy =>
      'Caller\'s Compendium didn\'t start because it found saved data in more than one folder used by earlier versions. Nothing was changed or deleted. Keep the copy you want, move the others out of the way, then reopen the app. The FAQ entry \"Where is my data stored?\" lists the locations.';

  @override
  String get migrationRelocationFailed =>
      'Caller\'s Compendium didn\'t start because it couldn\'t finish moving your saved data to its new location. Nothing was deleted. Free up space, close other programs that may be using it, or check the folder permissions, then reopen the app to try again.';

  @override
  String get migrationRelocationLegacyUnreachable =>
      'Caller\'s Compendium didn\'t start because it couldn\'t reach your Documents folder, where earlier versions kept your saved data. Nothing was changed or created. If Documents is on another drive or a network folder, reconnect it, then reopen the app. If you have no Documents folder, create an empty one, then reopen the app. The FAQ entry \"Where is my data stored?\" has more.';

  @override
  String get migrationRelocationCopiesHeading =>
      'Each copy\'s size and when it last changed (the larger, more recently changed copy is usually your library):';

  @override
  String get migrationRelocationCopyNewLocation => 'New location';

  @override
  String get migrationRelocationCopyDocuments => 'Documents folder';

  @override
  String get migrationRelocationCopyEarlierAppFolder =>
      'Earlier app data folder';

  @override
  String migrationRelocationCopyDetails(
    String location,
    int kilobytes,
    String date,
  ) {
    final intl.NumberFormat kilobytesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String kilobytesString = kilobytesNumberFormat.format(kilobytes);

    return '$location: $kilobytesString KB, last changed $date';
  }

  @override
  String migrationSnapshotAbortedMessage(String cause) {
    return 'Caller\'s Compendium didn\'t start because it couldn\'t create an automatic backup before making changes to your saved data. ${cause}Free up space (or fix the backups folder), then reopen the app — or reopen and choose to continue without a backup.';
  }

  @override
  String get migrationSnapshotCauseDiskFull =>
      'Your device appears to be low on storage space.';

  @override
  String get migrationSnapshotCauseUnwritableBackupsDir =>
      'Couldn\'t write to the automatic backups folder.';

  @override
  String get migrationSnapshotCauseDatabaseInUse =>
      'Another app has your library open, so a backup made now would miss your latest changes. Close any other app that has your library open, then try again.';

  @override
  String get migrationSnapshotInUseConsentBody =>
      'Before making changes to your saved data, Caller\'s Compendium makes an automatic backup so the changes can be undone if something goes wrong. Another app has your library open right now, so a backup made now would miss your latest changes.\n\nIf you continue without a backup and the changes are interrupted, some of your dances or programs could be lost. You can quit, close any other app that has your library open, and reopen Caller\'s Compendium to try again.';

  @override
  String get migrationSnapshotInUseAbortedMessage =>
      'Caller\'s Compendium didn\'t start because another app has your library open, so the automatic backup made before changing your saved data would miss your latest changes. Close any other app that has your library open, then reopen Caller\'s Compendium — or reopen it and choose to continue without a backup.';

  @override
  String get migrationSnapshotConsentTitle => 'Couldn\'t back up your data';

  @override
  String migrationSnapshotConsentBody(String cause) {
    return 'Before making changes to your saved data, Caller\'s Compendium makes an automatic backup so the changes can be undone if something goes wrong. That backup couldn\'t be created this time.$cause\n\nIf you continue without a backup and the changes are interrupted, some of your dances or programs could be lost. You can quit, free up space (or fix the backups folder), and reopen the app to try again.';
  }

  @override
  String get migrationSnapshotConsentQuit => 'Quit';

  @override
  String get migrationSnapshotConsentProceed => 'Proceed without a backup';

  @override
  String get migrationBelowFloorHeadline =>
      'This data is from a version too old to open';

  @override
  String migrationBelowFloorBody(String bridgeTag) {
    return 'Your data can be recovered. Install $bridgeTag, open the app once to let it update your data, then install this version again.\n\nIf you prefer to start fresh, use the options below — your current data will be lost.';
  }

  @override
  String migrationBelowFloorBodyAndroid(String bridgeTag) {
    return 'Your data is still on this device, but this version can\'t update it here. Don\'t uninstall the app: that deletes your data, and Android won\'t install $bridgeTag over this version anyway. To keep your data, choose Share a copy of your data and save the file outside the app, for example on a computer or a cloud drive. A computer with $bridgeTag can update it, and this app can then restore it: see How to update it on a computer.\n\nIf you prefer to start fresh, use the options below — your current data will be lost.';
  }

  @override
  String migrationBelowFloorBodyIos(String bridgeVersion) {
    return 'Your data is still on this device, but this version can\'t update it here. Don\'t delete the app: that deletes your data. To keep your data, choose Share a copy of your data and save the file outside the app, for example on a computer or a cloud drive. A computer with version $bridgeVersion can update it, and this app can then restore it: see How to update it on a computer.\n\nIf you use the TestFlight beta, you may not need a computer. In TestFlight, open Caller\'s Compendium and look under Previous Builds for version $bridgeVersion. If it\'s listed, install it, open the app once to let it update your data, then install the newest build again.\n\nIf you prefer to start fresh, use the options below — your current data will be lost.';
  }

  @override
  String get migrationBelowFloorShareCopy => 'Share a copy of your data';

  @override
  String get migrationBelowFloorShareBackup => 'Share a copy';

  @override
  String get migrationBelowFloorBackupKeptInApp =>
      'The backup is kept inside the app, where you can\'t open it. To keep a copy you can use on a computer, choose Share a copy before you reset.';

  @override
  String get migrationBelowFloorShareCopyFailedTitle => 'Couldn\'t make a copy';

  @override
  String get migrationBelowFloorShareCopyFailedBody =>
      'Nothing was shared, and your data hasn\'t been changed. Free up some space, then try again.';

  @override
  String get migrationBelowFloorShareSheetFailedTitle =>
      'Couldn\'t open the share sheet';

  @override
  String get migrationBelowFloorShareSheetFailedBody =>
      'The copy was made, but it couldn\'t be shared. Your data hasn\'t been changed. Try again.';

  @override
  String get migrationBelowFloorComputerGuide =>
      'How to update it on a computer';

  @override
  String migrationBelowFloorGetBridge(String bridgeTag) {
    return 'Get $bridgeTag';
  }

  @override
  String get migrationBelowFloorStartFresh => 'Start fresh instead';

  @override
  String get migrationBelowFloorBackUpAndReset => 'Back up + reset';

  @override
  String get migrationBelowFloorResetOnly => 'Reset only';

  @override
  String get migrationBelowFloorBackupFailedTitle => 'Backup failed';

  @override
  String get migrationBelowFloorBackupFailedBody =>
      'Couldn\'t write the backup, so your data hasn\'t been reset. Free up some space, then try again.';

  @override
  String get migrationBelowFloorResetConfirmTitle => 'Reset app data?';

  @override
  String get migrationBelowFloorResetConfirmBody =>
      'A backup has been saved. Resetting will replace your current data with a fresh, empty database.';

  @override
  String get migrationBelowFloorResetConfirmAction => 'Reset';

  @override
  String migrationBelowFloorBackupSavedAt(String backupPath) {
    return 'Backup saved to: $backupPath';
  }

  @override
  String migrationBelowFloorDiagnosticLogSavedAt(String logPath) {
    return 'Diagnostic log saved to: $logPath';
  }

  @override
  String get migrationBelowFloorResetOnlyConfirmBody =>
      'No backup will be made. Resetting will permanently delete all your current data and replace it with a fresh, empty database. This can\'t be undone.';

  @override
  String get migrationBelowFloorWipeFailedTitle => 'Reset failed';

  @override
  String get migrationBelowFloorWipeFailedBody =>
      'Couldn\'t delete the database file. Your data hasn\'t been changed. Try closing other apps that may be using the file, then try again.';

  @override
  String get confirmDeleteTitle => 'Delete?';

  @override
  String confirmDeleteBody(String itemLabel) {
    return '\"$itemLabel\" will be deleted. You can undo this.';
  }

  @override
  String confirmDeleteDancesBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dances will be deleted. You can undo this.',
      one: '1 dance will be deleted. You can undo this.',
    );
    return '$_temp0';
  }

  @override
  String confirmDeleteDancesNotShownBody(int count, int notShown) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count dances will be deleted, $notShown of them hidden by your search. You can undo this.',
      one: '1 dance will be deleted. Your search hides it. You can undo this.',
    );
    return '$_temp0';
  }

  @override
  String confirmDeleteProgramHistoryBody(String itemLabel, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dances will lose this program from their calling history.',
      one: '1 dance will lose this program from its calling history.',
    );
    return '\"$itemLabel\" will be deleted. $_temp0 You can undo this.';
  }

  @override
  String get colorEditHexInvalid => 'Enter six hex digits, like #804020.';

  @override
  String get colorEditHexLabel => 'Hex';

  @override
  String get colorEditChannelRed => 'Red';

  @override
  String get colorEditChannelGreen => 'Green';

  @override
  String get colorEditChannelBlue => 'Blue';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsGeneralTitle => 'General';

  @override
  String get settingsProgramTitle => 'Program';

  @override
  String get settingsAppearanceTitle => 'Appearance';

  @override
  String get settingsDialectTitle => 'Dialect';

  @override
  String get settingsDefaultsTitle => 'Defaults';

  @override
  String get settingsUpdatesTitle => 'Updates';

  @override
  String get settingsDiagnosticsTitle => 'Diagnostics';

  @override
  String get settingsExperimentalTitle => 'Experimental';

  @override
  String get settingsDeveloperOptionsHeader => 'Developer options';

  @override
  String get settingsDeveloperResetTitle => 'Reset database';

  @override
  String get settingsDeveloperResetSubtitle =>
      'Delete everything on this device and start over, as on a fresh install.';

  @override
  String get settingsDeveloperResetConfirmTitle => 'Reset the database?';

  @override
  String get settingsDeveloperResetConfirmBody =>
      'This permanently deletes your whole library on this device (every dance, program, setting and note) and restarts the app as if it had just been installed. This can\'t be undone.';

  @override
  String get settingsDeveloperResetConfirmSyncNote =>
      'This device is connected to a Device Sync store. It will first remove itself from the store so it isn\'t left behind as an orphaned device. Anything it has not yet synced to your other devices is lost.';

  @override
  String get settingsDeveloperResetConfirmCheckbox =>
      'I understand this can\'t be undone, and I\'ve already taken a backup if I want one.';

  @override
  String get settingsDeveloperResetConfirmAction => 'Reset database';

  @override
  String get settingsDeveloperResetLeaveFailed =>
      'Couldn\'t remove this device from the sync store, so nothing was reset. Check your connection and try again.';

  @override
  String get settingsDeveloperResetFailed =>
      'Couldn\'t reset the database. If this device was connected to a sync store, it has already left it.';

  @override
  String get settingsExperimentalPlaceholder =>
      'New features may appear here while they are still in development. These features are experimental and their results may be mixed.';

  @override
  String get settingsSearchLabel => 'Search settings';

  @override
  String get settingsSearchClear => 'Clear search';

  @override
  String get settingsSearchAliasesDialects =>
      'larks, robins, leads, follows, role names, roles, gents, ladies, preset, presets, active dialect, terminology, terms';

  @override
  String get settingsSearchAliasesTextSize =>
      'text size, font size, bigger text, larger text, smaller text, zoom';

  @override
  String settingsSearchNoMatches(String query) {
    return 'No settings match \"$query\".';
  }

  @override
  String get glossaryTitle => 'Glossary';

  @override
  String get glossarySearchHint => 'Search figures';

  @override
  String get glossaryFormEcdShort => 'ECD';

  @override
  String glossaryNoMatches(String query) {
    return 'No figures match \"$query\".';
  }

  @override
  String get glossarySelectPrompt => 'Select a figure to see its definition.';

  @override
  String get glossaryCopyAsOwnFigure => 'Copy to Custom Figures';

  @override
  String glossaryCustomCopiedFrom(String name) {
    return 'Copied from $name';
  }

  @override
  String get importCcTermsTitle => 'Terms in this file';

  @override
  String get importCcTermsIntro =>
      'Your Caller\'s Companion file has terms of its own. Choose which to add to your Glossary as terms. Each one\'s description starts as its definition: edit a term to change either, or its name.';

  @override
  String get importCcTermsNameTaken =>
      'A figure, shorthand or term already has this name. Rename it to add it, or leave it out.';

  @override
  String get importCcTermsNeedsDefinition =>
      'It has no definition. Edit it to give it one and add it.';

  @override
  String get importCcTermsIncomplete =>
      'It needs a name, a definition and a description. Edit it to fill them in and add it.';

  @override
  String get importCcTermsTooLong =>
      'It is longer than a Glossary entry can be. Edit it to shorten it and add it.';

  @override
  String get importCcTermsEditTitle => 'Edit term';

  @override
  String importCcTermsEditLabel(String name) {
    return 'Edit $name';
  }

  @override
  String get importCcTermsSkip => 'Skip';

  @override
  String importCcTermsConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count terms',
      one: 'Add 1 term',
      zero: 'Add terms',
    );
    return '$_temp0';
  }

  @override
  String importCcTermsAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Added $count terms to your Glossary.',
      one: 'Added 1 term to your Glossary.',
    );
    return '$_temp0';
  }

  @override
  String importCcTermsFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count terms couldn\'t be added: they\'re too long, or your Glossary is full.',
      one:
          '1 term couldn\'t be added: it\'s too long, or your Glossary is full.',
    );
    return '$_temp0';
  }

  @override
  String glossaryTermSource(String source) {
    return 'Source: $source';
  }

  @override
  String glossaryCustomShippedNameBody(String name) {
    return 'The app now has its own figure called $name. Rename yours, or switch your dances to the app\'s figure and remove yours.';
  }

  @override
  String get glossaryCustomRenameMine => 'Rename mine';

  @override
  String get glossaryCustomSwitchToShipped => 'Switch to the app\'s figure';

  @override
  String userFigureSwitchTitle(String name) {
    return 'Switch to $name';
  }

  @override
  String userFigureSwitchIntro(String name) {
    return 'Choose which of $name\'s parameters each of your figure\'s parameters becomes, and which of its values each of your options becomes. Every one must be chosen before you can switch.';
  }

  @override
  String userFigureSwitchParam(String param) {
    return 'Your $param becomes';
  }

  @override
  String userFigureSwitchChoice(String choice) {
    return 'Your $choice becomes';
  }

  @override
  String userFigureSwitchNoTarget(String name, String param) {
    return '$name has nothing your $param can become. Remove it from your figure first, or rename yours instead.';
  }

  @override
  String userFigureSwitchAllTaken(String name, String param) {
    return 'Each of $name\'s parameters your $param could become is already chosen for another of yours. Choose differently there first.';
  }

  @override
  String get userFigureSwitchAction => 'Switch';

  @override
  String userFigureSwitchConfirmTitle(String name) {
    return 'Switch to $name?';
  }

  @override
  String userFigureSwitchConfirmUses(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count dances use your figure, and will use $name instead. Yours is removed from your Glossary.',
      one:
          '1 dance uses your figure, and will use $name instead. Yours is removed from your Glossary.',
      zero:
          'No dance in your collection uses your figure. It\'s removed from your Glossary.',
    );
    return '$_temp0';
  }

  @override
  String get userFigureSwitchConfirmDefaults =>
      'Your default figures use it too, and switch the same way.';

  @override
  String userFigureSwitchConfirmKeepsWording(String name) {
    return 'Any use of a group of dancers that $name doesn\'t have keeps its wording instead.';
  }

  @override
  String userFigureSwitchConfirmShorthands(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Its $count shorthands will insert $name.',
      one: 'Its shorthand will insert $name.',
    );
    return '$_temp0';
  }

  @override
  String get userFigureSwitchFailed =>
      'Nothing was switched: your figure changed or is gone. Open it again to switch.';

  @override
  String get glossaryNoDefinition => 'No definition yet.';

  @override
  String glossaryVariantOf(String figure) {
    return 'A variant of $figure.';
  }

  @override
  String glossaryNameWithDetail(String name, String detail) {
    return '$name ($detail)';
  }

  @override
  String get glossaryExample => 'Example';

  @override
  String get glossaryParameters => 'Parameters';

  @override
  String get glossaryAlsoKnownAs => 'Also known as';

  @override
  String get settingsGlossaryTitle => 'Glossary & custom figures';

  @override
  String get settingsExperimentalShowGlossaryTitle => 'Show glossary';

  @override
  String get settingsExperimentalShowGlossarySubtitle =>
      'Adds a Glossary of the built-in figures to the navigation, between Programs and Settings.';

  @override
  String get settingsSyncHeader => 'Device Sync';

  @override
  String get settingsSyncIntro =>
      'Keep your library in step across your own devices. Device Sync is off until you turn it on, and nothing is sent anywhere while it is off.';

  @override
  String get settingsSyncExperimentalNote =>
      'Device Sync is experimental, so it may change before it becomes a regular feature.';

  @override
  String get settingsSyncEnableTitle => 'Turn on Device Sync';

  @override
  String get settingsSyncEnableSubtitle =>
      'Off by default. Turning this on does not send anything until you connect a store.';

  @override
  String get settingsSyncWifiOnlyTitle => 'Sync only on Wi-Fi';

  @override
  String get settingsSyncWifiOnlySubtitle =>
      'On by default. On a mobile-data connection sync waits until you are on Wi-Fi.';

  @override
  String get settingsSyncExcludeImportsTitle => 'Skip unused imported dances';

  @override
  String get settingsSyncExcludeImportsSubtitle =>
      'Off by default. Cuts what this device uploads if you have a large imported collection; a dance used in a program or linked from another dance is always included. Nothing is removed from your other devices, and turning it off uploads the skipped dances again.';

  @override
  String get settingsSyncStatusHeader => 'Status';

  @override
  String get settingsSyncIdTitle => 'Your sync phrase';

  @override
  String get settingsSyncIdMasked => 'Hidden';

  @override
  String get settingsSyncIdShow => 'Show sync phrase';

  @override
  String get settingsSyncIdHide => 'Hide sync phrase';

  @override
  String get settingsSyncIdCopy => 'Copy sync phrase';

  @override
  String get settingsSyncIdCopied =>
      'Sync phrase copied. Anyone who has it can open your shared library, so paste it only on a device you own.';

  @override
  String get settingsSyncIdCaution =>
      'Enter this on your other device to connect it. It is where your shared library lives, so anyone who has it can open that library: read everything you sync, change or delete any of it on every connected device, and delete the whole store from the server. Moving to a different phrase means moving every device to it.';

  @override
  String get settingsSyncStatusNotPaired => 'Not connected to a store yet.';

  @override
  String get settingsSyncStatusNeverSynced => 'Connected. Not synced yet.';

  @override
  String settingsSyncStatusLastSynced(String when) {
    return 'Last synced $when';
  }

  @override
  String settingsSyncEndpointStatus(String url) {
    return 'Syncing with $url';
  }

  @override
  String settingsSyncCustomEndpointStatus(String url) {
    return 'Syncing with a custom server: $url';
  }

  @override
  String settingsSyncMergedDuplicates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Found and merged $count duplicate dances.',
      one: 'Found and merged $count duplicate dance.',
    );
    return '$_temp0';
  }

  @override
  String get settingsSyncStatusSyncing => 'Syncing…';

  @override
  String get settingsSyncStatusFailed => 'Last sync failed.';

  @override
  String get settingsSyncStatusSettingsUnreadable =>
      'Device Sync\'s settings couldn\'t be read, so the settings shown here may be out of date, and Device Sync may be off even if you turned it on. Restart the app to try again.';

  @override
  String get syncRestoredCopyNotice =>
      'Device Sync is off because this library was restored from a device backup. Turn it back on under Settings ▸ Device Sync and this device will sync as a new device, not the one the backup came from.';

  @override
  String get settingsSyncFailureUnreachable =>
      'Couldn\'t reach the sync server.';

  @override
  String get settingsSyncFailureUnreachableAdvice =>
      'Check that this device is online. If you run your own server, check that it\'s running and that its address is right.';

  @override
  String get settingsSyncFailureTimedOut =>
      'The sync server took too long to answer.';

  @override
  String get settingsSyncFailureTimedOutAdvice =>
      'A slow or unsteady connection is the usual cause. Try again when the connection is stronger.';

  @override
  String get settingsSyncFailureServerError =>
      'The sync server ran into a problem of its own.';

  @override
  String get settingsSyncFailureServerErrorAdvice =>
      'Nothing is wrong with this device or your library. Wait a while and try again. If it keeps happening, let whoever runs the server know, and quote the details shown here.';

  @override
  String get settingsSyncFailureRateLimited =>
      'The sync server asked this device to slow down.';

  @override
  String get settingsSyncFailureRateLimitedAdvice =>
      'It has had too many requests in a short time. Wait a few minutes before trying again.';

  @override
  String get settingsSyncFailureStoreFull =>
      'The sync server can\'t store more right now.';

  @override
  String get settingsSyncFailureStoreFullAdvice =>
      'Changes from this device can\'t be stored until there is room. Turning on Skip unused imported dances can cut what this device uploads. If you run your own server, raise its storage limit or free up disk space.';

  @override
  String get settingsSyncFailureTooLarge =>
      'Something this device tried to upload is larger than the sync server accepts.';

  @override
  String get settingsSyncFailureTooLargeAdvice =>
      'If you have a large imported collection, turning on Skip unused imported dances may bring it under the limit. If you run your own server, check its upload size limit.';

  @override
  String get settingsSyncFailureRejected =>
      'The sync server refused what this device sent.';

  @override
  String get settingsSyncFailureRejectedAdviceDefaultServer =>
      'This version of the app is newer than the sync server. Your changes are saved here and will sync once the server is updated.';

  @override
  String get settingsSyncFailureRejectedAdviceCustomServer =>
      'Update your sync server to match this version of the app.';

  @override
  String get settingsSyncStatusWaiting =>
      'Waiting to sync. Your changes are saved here.';

  @override
  String get settingsSyncQuotaNearlyFull => 'Your sync store is almost full.';

  @override
  String get settingsSyncQuotaExcludeImports => 'Skip unused imported dances';

  @override
  String settingsSyncNoticeNewerVersionItems(String items) {
    return 'Another device is using a newer version of the app. Update the app on this device to receive $items. Editing them here before you update may discard the other device\'s changes to them.';
  }

  @override
  String settingsSyncNoticeCountDance(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dances',
      one: '1 dance',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountProgram(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programs',
      one: '1 program',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountChoreographer(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count authors',
      one: '1 author',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountTag(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tags',
      one: '1 tag',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountCustomField(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count custom fields',
      one: '1 custom field',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountDifficulty(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count difficulty levels',
      one: '1 difficulty level',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountPublishedSource(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count published sources',
      one: '1 published source',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountVenue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count venues',
      one: '1 venue',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountSetting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count settings',
      one: '1 setting',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountGlossaryEntry(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count of your own figures',
      one: '1 of your own figures',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountFigureNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'your notes on $count figures',
      one: 'your notes on 1 figure',
    );
    return '$_temp0';
  }

  @override
  String get settingsSyncNoticeNewerVersionUncounted =>
      'Another device is using a newer version of the app. Update the app on this device to receive its changes. Editing something here that it changed, before you update, may discard its changes.';

  @override
  String settingsSyncNoticeKeptNewerItems(String items) {
    return 'Kept for a newer version of the app: $items. These still sync, with details this version can\'t show. Update the app on this device to see them.';
  }

  @override
  String get settingsSyncCopyDetails => 'Copy details';

  @override
  String get settingsSyncDetailsCopied => 'Details copied.';

  @override
  String get settingsSyncFailureAccessDenied =>
      'The sync server didn\'t accept this device\'s sync phrase.';

  @override
  String get settingsSyncFailureAccessDeniedAdvice =>
      'Check the phrase against the one on your other device, and check that the server address is right.';

  @override
  String get settingsSyncFailureUnexpectedResponse =>
      'The sync server sent a reply this app couldn\'t use.';

  @override
  String get settingsSyncFailureUnexpectedResponseAdvice =>
      'If you run your own server, check its address and that it\'s a version this app supports. Otherwise, update the app and try again later.';

  @override
  String get settingsSyncFailurePeerUnavailable =>
      'Couldn\'t read what one of your other devices last shared.';

  @override
  String get settingsSyncFailurePeerUnavailableAdvice =>
      'Connecting to a store needs the latest list from every device on it. Open the app on your other devices and let them sync, then try again. If a device is gone for good, remove it under Other devices.';

  @override
  String get settingsSyncFailureInternal =>
      'Syncing stopped because of a problem inside the app.';

  @override
  String get settingsSyncFailureInternalAdvice =>
      'This isn\'t a problem with your connection or the server. Try again. If it keeps happening, export the log from Settings ▸ Diagnostics and include it when you report the problem.';

  @override
  String settingsSyncFailureStep(String step) {
    String _temp0 = intl.Intl.selectLogic(step, {
      'lookup': 'Stopped while looking up the store.',
      'download': 'Stopped while downloading from your other devices.',
      'upload': 'Stopped while uploading this device\'s changes.',
      'publish': 'Stopped while publishing this device\'s changes.',
      'createStore': 'Stopped while creating the store.',
      'other': 'Stopped partway through.',
    });
    return '$_temp0';
  }

  @override
  String settingsSyncFailureStatusCode(int code) {
    return 'Server status code: $code.';
  }

  @override
  String settingsSyncFailureDetails(String details) {
    return 'Details: $details';
  }

  @override
  String commonSyncFailed(String explanation) {
    return 'Sync didn\'t finish. $explanation';
  }

  @override
  String settingsSyncNoticeAffected(String records) {
    return 'Affects: $records';
  }

  @override
  String get settingsSyncNoticeListSeparator => ', ';

  @override
  String get commonListSeparator => ', ';

  @override
  String get commonClauseSeparator => '; ';

  @override
  String commonSentencePair(String first, String second) {
    return '$first $second';
  }

  @override
  String settingsSyncNoticeRecordNamed(String kind, String name) {
    return '$kind \"$name\"';
  }

  @override
  String settingsSyncNoticeRecordNotHere(String kind) {
    return '$kind not on this device';
  }

  @override
  String settingsSyncNoticeRecordNewerFigures(String kind, String name) {
    return '$kind \"$name\" (has figures only a newer version can read)';
  }

  @override
  String settingsSyncNoticeRecordNotHereNewerFigures(String kind) {
    return '$kind not on this device (has figures only a newer version can read)';
  }

  @override
  String settingsSyncNoticeAffectedMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'and $count more',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeFromDevices(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'From $count other devices.',
      one: 'From 1 other device.',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncDevicesFailedBecause(String explanation) {
    return 'Couldn\'t load the device list. $explanation';
  }

  @override
  String settingsSyncAdminFailedBecause(String message, String explanation) {
    return '$message $explanation';
  }

  @override
  String get settingsSyncStatusStaleStore =>
      'This store was replaced by another device since your last sync. The next sync will join the new one.';

  @override
  String get settingsSyncStatusStoreUnavailable =>
      'This store may have expired from inactivity or been removed.';

  @override
  String get settingsSyncStatusStoreNotFound =>
      'No store has this sync phrase. Check it against your other device.';

  @override
  String get settingsSyncStatusPaused =>
      'Sync is paused because the store this device used no longer exists. Tap Sync now to decide again.';

  @override
  String get settingsSyncNoticeDivergence =>
      'Some items were changed on two devices at the same moment and still differ. If they\'re listed under Sync decisions, choose there; otherwise edit one of them to settle it.';

  @override
  String get syncConflictTitle => 'Choose which version to keep';

  @override
  String get syncConflictIntro =>
      'These were changed on more than one device, and the app can\'t tell which change should win. Both versions are kept until you choose.';

  @override
  String get syncConflictThisDevice => 'This device';

  @override
  String get syncConflictOtherDevice => 'Another device';

  @override
  String syncConflictOtherDeviceNumbered(int number) {
    return 'Another device ($number)';
  }

  @override
  String get syncConflictKeepAllThisDevice => 'Keep all from this device';

  @override
  String get syncConflictKeepAllOtherDevice => 'Keep all from the other device';

  @override
  String get syncConflictApply => 'Keep selected';

  @override
  String get syncConflictDecideLater => 'Cancel';

  @override
  String get syncConflictShowDifferences => 'Show differences';

  @override
  String syncConflictChangedAt(String when) {
    return 'Changed $when';
  }

  @override
  String get syncConflictOnlyHereHeader => 'Only on this device';

  @override
  String get syncConflictOnlyThereHeader => 'Only on the other device';

  @override
  String get syncConflictDifferentHeader => 'Different on each device';

  @override
  String syncConflictSameCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more are the same on both',
      one: '1 more is the same on both',
    );
    return '$_temp0';
  }

  @override
  String syncConflictSummaryOnlyHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count only on this device',
      one: '1 only on this device',
    );
    return '$_temp0';
  }

  @override
  String syncConflictSummaryOnlyThere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count only on the other device',
      one: '1 only on the other device',
    );
    return '$_temp0';
  }

  @override
  String syncConflictSummaryChanged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count different',
      one: '1 different',
    );
    return '$_temp0';
  }

  @override
  String syncConflictDiffersInFields(String fields) {
    return 'Differs in: $fields';
  }

  @override
  String syncConflictComparedWith(String version) {
    return 'Compared with $version';
  }

  @override
  String get syncConflictNothingToShow =>
      'These versions differ only in details this view doesn\'t show.';

  @override
  String get syncConflictFiguresUnreadable =>
      'The figures can\'t be compared here.';

  @override
  String get syncConflictSlotsReordered =>
      'The same dances, in a different order.';

  @override
  String get syncConflictSlotsDetailsDiffer =>
      'The same dances, with different details such as timings or alternates.';

  @override
  String get syncConflictUnknownItem => 'Not on this device';

  @override
  String syncConflictVersionLine(String device, String value) {
    return '$device: $value';
  }

  @override
  String syncConflictFieldValue(String field, String value) {
    return '$field: $value';
  }

  @override
  String get syncConflictFieldName => 'Name';

  @override
  String get syncConflictCombineBoth => 'Combine both';

  @override
  String syncConflictCombineSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Keeps all $count items from both devices',
      one: 'Keeps the 1 item from both devices',
    );
    return '$_temp0';
  }

  @override
  String syncConflictCombineOverLimit(int count, int limit) {
    return 'Can\'t combine: together these would be $count, and this list holds at most $limit.';
  }

  @override
  String get syncConflictCombineSnippetVersions =>
      'Some older wordings of your snippets will be lost: together there are more than the app can keep.';

  @override
  String get syncConflictCombinePickEach =>
      'Both devices changed these. For each, choose which to keep:';

  @override
  String get syncConflictCombineUnavailable =>
      'These can\'t be combined, so nothing was changed.';

  @override
  String get syncConflictCombineOverLimitError =>
      'Together these would be more than the app can keep, so nothing was changed.';

  @override
  String get syncConflictVersionsChanged =>
      'Some of these versions have changed, so nothing was saved. Check your choices and save again. If that fails, sync first.';

  @override
  String get syncConflictNotApplied =>
      'This device couldn\'t store one of the versions you picked, so nothing was saved. It may refer to something this device doesn\'t have.';

  @override
  String get syncConflictSaved => 'Your choices are saved.';

  @override
  String get syncConflictUndo => 'Undo';

  @override
  String get syncConflictReconsiderIntro =>
      'Choose again between the versions you had. Nothing changes until you save.';

  @override
  String get syncConflictUndoChanged =>
      'Something newer arrived after you chose, so nothing was changed.';

  @override
  String get syncConflictFieldProvenance => 'Origin';

  @override
  String get syncConflictFieldColour => 'Color';

  @override
  String get syncConflictThemeBrightness => 'Light or dark';

  @override
  String syncConflictFigureWalkthrough(String text) {
    return 'walkthrough: $text';
  }

  @override
  String syncConflictFigureWording(String text) {
    return 'wording: $text';
  }

  @override
  String syncConflictFigureDetailsDiffer(String figure) {
    return '$figure (other details differ)';
  }

  @override
  String get syncConflictLinkInGroup => 'in the related-dance group';

  @override
  String get syncConflictValueNotSet => 'Not set';

  @override
  String get syncConflictValueOn => 'On';

  @override
  String get syncConflictValueOff => 'Off';

  @override
  String syncConflictValueItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
      zero: 'None',
    );
    return '$_temp0';
  }

  @override
  String syncConflictValueNamesAndMore(String names, int count) {
    return '$names and $count more';
  }

  @override
  String get syncConflictNone => 'Nothing needs choosing right now.';

  @override
  String get syncConflictClockWrong =>
      'This device\'s date and time look wrong, so your choice couldn\'t be saved. Correct the date and time, then try again.';

  @override
  String get syncConflictFailed => 'Your choice couldn\'t be saved. Try again.';

  @override
  String get syncSettingActiveCustomTheme => 'Custom theme in use';

  @override
  String get syncSettingActiveDialect => 'Dialect in use';

  @override
  String get syncSettingLastCollectionSort => 'Collection sort (last used)';

  @override
  String get syncSettingLastCollectionSortDirection =>
      'Collection sort direction (last used)';

  @override
  String get syncSettingLastProgramSort => 'Programs sort (last used)';

  @override
  String get syncSettingLastProgramSortDirection =>
      'Programs sort direction (last used)';

  @override
  String get syncSettingDefaultCollectionSortDirection =>
      'Collection sort direction (default)';

  @override
  String get syncSettingDefaultProgramSortDirection =>
      'Programs sort direction (default)';

  @override
  String get syncSettingPerformStageTheme => 'Stage theme in Perform mode';

  @override
  String settingsSyncConflictsSubtitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items were changed on two devices and need your choice.',
      one: '1 item was changed on two devices and needs your choice.',
    );
    return '$_temp0';
  }

  @override
  String get settingsSyncConflictsCheckFailed =>
      'Couldn\'t check for conflicts. Try again.';

  @override
  String commonSyncNowConflictsTooltip(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sync now ($count items need your choice)',
      one: 'Sync now (1 item needs your choice)',
    );
    return '$_temp0';
  }

  @override
  String get settingsSyncNoticeKeptLocalCreation =>
      'Something created on this device would have been removed by another device that had never seen it. It was kept here instead.';

  @override
  String get settingsSyncNoticeQuarantinedLocal =>
      'Some items on this device have a date the app can\'t trust, so they aren\'t being sent to your other devices. Check this device\'s date and time, then edit one of the items to give it a fresh date.';

  @override
  String get settingsSyncNoticeWithheldUnreadable =>
      'Some dances on this device have saved figures or tunes the app can\'t read, so they aren\'t being sent to your other devices. Nothing has been deleted — open one and enter its figures or tunes again to include it.';

  @override
  String get settingsSyncNoticeTooLarge =>
      'Some items on this device hold too much to sync, so your other devices don\'t have your latest version of them, and changes made to them there don\'t arrive here. Anything that uses them may wait too. Shorten their notes or other long text to sync them again. If you deleted a dance or program, delete it permanently.';

  @override
  String settingsSyncNoticeOverLimitText(
    int short,
    int link,
    int long,
    int run,
  ) {
    final intl.NumberFormat shortNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String shortString = shortNumberFormat.format(short);
    final intl.NumberFormat linkNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String linkString = linkNumberFormat.format(link);
    final intl.NumberFormat longNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String longString = longNumberFormat.format(long);
    final intl.NumberFormat runNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String runString = runNumberFormat.format(run);

    return 'Some items on this device have text that\'s too long to sync, or that looks like a picture or file saved as text. Your other devices may not have your latest version of them, and anything that uses them may wait too. Shorten names and other short text to $shortString characters, notes to $longString and web links to $linkString, and remove any run of more than $runString letters and numbers without a space. If you deleted a dance or program, delete it permanently.';
  }

  @override
  String get settingsSyncNoticeSkippedRecord =>
      'Some records from another device couldn\'t be used and were skipped. Check that your other devices are running the same app version, then sync again.';

  @override
  String get settingsSyncNoticeClock =>
      'Another device\'s clock looks far off from this one\'s. Check the date and time on your devices — sync uses them to decide which edit is newer.';

  @override
  String get settingsSyncNoticeDeferredInbound =>
      'An update from another device arrived while you were editing the same record, so it wasn\'t applied. The next sync picks it up.';

  @override
  String settingsSyncNoticePeerNotTaking(int count, String tag) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Device $tag is syncing but isn\'t taking $count changes from this device. They\'re safe here. That device may need an app update, or this device\'s date and time may be wrong.',
      one:
          'Device $tag is syncing but isn\'t taking 1 change from this device. The change is safe here. That device may need an app update, or this device\'s date and time may be wrong.',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeAwaitingDevice(String tag) {
    return 'Some new kinds of data on this device will start syncing once device $tag is updated to the latest version of the app, or removed from Other devices. They\'re safe here.';
  }

  @override
  String get settingsSyncNoticeNeedsYou => 'Needs you';

  @override
  String get settingsSyncNoticeSeeDevices => 'See other devices';

  @override
  String get settingsSyncNotBackup =>
      'Sync is not a backup. A store that goes unused for 30 days is removed, so keep making file backups.';

  @override
  String get settingsSyncExpiryWarning =>
      'This store has not synced for a while and will be removed after 30 days without use. Open the app on a connected device and sync to keep it.';

  @override
  String get settingsSyncNowTitle => 'Sync now';

  @override
  String get settingsSyncDisconnectTitle => 'Disconnect this device';

  @override
  String get settingsSyncDisconnectSubtitle =>
      'Stop syncing here. Your library stays as it is, here and on your other devices.';

  @override
  String get settingsSyncDisconnectConfirmTitle => 'Disconnect this device?';

  @override
  String get settingsSyncDisconnectConfirmBody =>
      'This device will stop syncing and forget its sync phrase. Your library on this device stays as it is, and so do your other devices. Disconnecting removes this device from the sync store if your other devices already have everything from it. If they don\'t, it stays listed under Other devices until you remove it there. To reconnect later you\'ll need the phrase, so make sure you have it.';

  @override
  String get settingsSyncDisconnectConfirmAction => 'Disconnect';

  @override
  String get settingsSyncDisconnectFailed =>
      'Couldn\'t disconnect this device. It is still connected; try again.';

  @override
  String get settingsSyncDevicesTitle => 'Other devices';

  @override
  String get settingsSyncDevicesSubtitle =>
      'See what else is connected to this store, and remove a device you no longer use.';

  @override
  String get settingsSyncDevicesScreenTitle => 'Other devices';

  @override
  String get settingsSyncDevicesCaution =>
      'Each device makes up its own random identifier, and a new one every time it connects, so devices are shown here by a short tag from that identifier rather than by name. This device isn\'t in the list; its own tag is below, so you can find it on your other devices. If you aren\'t sure which one to remove, it\'s safe to leave it: a device you remove can connect again with the sync phrase.';

  @override
  String settingsSyncDevicesThisDevice(String tag) {
    return 'This device: $tag';
  }

  @override
  String settingsSyncDeviceTag(String tag) {
    return 'Device $tag';
  }

  @override
  String get settingsSyncDeviceLastSharedToday => 'Last shared changes today';

  @override
  String settingsSyncDeviceLastSharedDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Last shared changes $count days ago',
      one: 'Last shared changes yesterday',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncDeviceLastSharedWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Last shared changes about $count weeks ago',
      one: 'Last shared changes about a week ago',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncDeviceWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes from this device are waiting for it.',
      one: '1 change from this device is waiting for it.',
    );
    return '$_temp0';
  }

  @override
  String get settingsSyncDevicesEmptyTitle => 'No other devices yet';

  @override
  String get settingsSyncDevicesEmptyBody =>
      'Other devices connected to this store will appear here.';

  @override
  String get settingsSyncDevicesFailed =>
      'Couldn\'t load the device list. Check your connection and try again.';

  @override
  String get settingsSyncDevicesStoreMissing =>
      'This store is no longer on the server, so there are no devices to show.';

  @override
  String get settingsSyncDevicesRetry => 'Try again';

  @override
  String get settingsSyncDeviceRemoveTooltip => 'Remove this device';

  @override
  String get settingsSyncDeviceRemoveTitle => 'Remove this device?';

  @override
  String get settingsSyncDeviceRemoveBody =>
      'The store drops this device\'s list of what it shared and frees the place it was using. Nothing is deleted from that device, and nothing is deleted from yours. This is for a device that\'s genuinely gone: removing one doesn\'t disconnect it, so a device that\'s still running will publish its list again the next time it syncs, and any device can reconnect with the sync phrase.';

  @override
  String get settingsSyncDeviceRemoveAction => 'Remove';

  @override
  String get settingsSyncDeviceRemoveFailed =>
      'Couldn\'t remove that device. It is still connected; try again.';

  @override
  String get settingsSyncWipeTitle =>
      'Disconnect all devices and delete the store';

  @override
  String get settingsSyncWipeSubtitle =>
      'Remove everything this store holds, for every device at once. This can\'t be undone.';

  @override
  String get settingsSyncWipeConfirmTitle =>
      'Delete this store from the server?';

  @override
  String get settingsSyncWipeConfirmBody =>
      'Everything the store holds is deleted from the server, for every device at once. This can\'t be undone. Your library stays on this device and on each of your other devices — but anything that had only ever reached another device through syncing will not arrive here. This device disconnects and forgets its sync phrase; your other devices will find the store gone the next time they sync, and will offer to set up a new phrase. Use this when you want to stop using this store\'s address: it is the only thing that removes what the store holds straight away. To keep syncing, set up a new phrase on each device — reconnecting with the old one puts a new store back at the same address.';

  @override
  String get settingsSyncWipeConfirmAction => 'Delete the store';

  @override
  String get settingsSyncWipeFailed =>
      'Couldn\'t delete the store, or couldn\'t confirm it was deleted. This device is still connected. Check your other devices before trying again.';

  @override
  String get settingsSyncWipeDetachFailed =>
      'The store was deleted from the server, but this device couldn\'t disconnect from it. The store is gone and can\'t be brought back. Use Disconnect this device to finish.';

  @override
  String get settingsSyncWipeDetachFailedTitle =>
      'Store deleted, this device still connected';

  @override
  String get settingsSyncMeteredRouted =>
      'You are on a mobile-data connection and Sync only on Wi-Fi is on. Turn that setting off below to sync now.';

  @override
  String get settingsSyncOffline =>
      'No connection right now. Sync will run at the next opportunity.';

  @override
  String get settingsSyncNotPairedNow => 'Connect a store before syncing.';

  @override
  String get commonSyncNowTooltip => 'Sync now';

  @override
  String get commonSyncMeteredBlocked =>
      'You are on a mobile-data connection, and Sync only on Wi-Fi is on for this device.';

  @override
  String get commonSyncSettings => 'Sync settings';

  @override
  String get settingsSyncConnectTitle => 'Connect';

  @override
  String get settingsSyncPairingTitle => 'Connect Device Sync';

  @override
  String get settingsSyncPairingChooseHeading =>
      'Is this the first device, or are you adding another?';

  @override
  String get settingsSyncPairingCreateTitle => 'Create a new store';

  @override
  String get settingsSyncPairingCreateSubtitle =>
      'Start fresh. You\'ll get a phrase to read to your other devices.';

  @override
  String get settingsSyncPairingConnectTitle => 'Connect to an existing store';

  @override
  String get settingsSyncPairingConnectSubtitle =>
      'Enter the phrase shown on the device you already set up.';

  @override
  String get settingsSyncPairingYourPhrase => 'Your sync phrase';

  @override
  String get settingsSyncPairingYourPhraseHelper =>
      'Four words separated by hyphens. Keep the generated phrase or type your own.';

  @override
  String get settingsSyncPairingRegenerate => 'Generate a different phrase';

  @override
  String get settingsSyncPairingPersonalInfoTitle =>
      'Don\'t put personal information in the phrase';

  @override
  String get settingsSyncPairingPersonalInfoBody =>
      'If you type your own phrase, keep names, addresses, birthdays and anything else about you out of it. The phrase goes to the server with every request, and it gets read aloud or typed on each device you connect, so treat it like something written on the outside of a box rather than anywhere to put private details.';

  @override
  String get settingsSyncPairingWeakPhraseTitle =>
      'This phrase may be easy to guess';

  @override
  String get settingsSyncPairingWeakPhraseBody =>
      'Anyone who guesses it can read and change everything you sync. A generated phrase is much harder to guess. You can use this one anyway.';

  @override
  String get settingsSyncPairingEnterPhrase => 'Sync phrase';

  @override
  String get settingsSyncPairingEnterPhraseHint => 'word-word-word-word';

  @override
  String get settingsSyncPairingEndpointLabel => 'Server';

  @override
  String get settingsSyncPairingEndpointHelper =>
      'Leave this as it is unless you run your own sync server.';

  @override
  String get settingsSyncPairingInvalidPhrase =>
      'That doesn\'t look like a complete sync phrase.';

  @override
  String get settingsSyncPairingInvalidEndpoint =>
      'That isn\'t a valid server address. Use an https:// address with no username, ? or # part (plain http:// works only for localhost or 127.0.0.1).';

  @override
  String get settingsSyncPairingNotFound =>
      'No store has that phrase. Check it against the other device and try again.';

  @override
  String get settingsSyncPairingAlreadyInUse =>
      'That phrase is already in use by another store. Generate a different one.';

  @override
  String settingsSyncPairingCustomEndpointTitle(String host) {
    return 'Custom server: $host';
  }

  @override
  String get settingsSyncPairingCustomEndpointBody =>
      'This is not the default Device Sync server. Whoever runs it can read, change and delete everything you sync, so only use a server you trust.';

  @override
  String get settingsSyncPairingSharingTitle => 'Sharing is not collaboration';

  @override
  String get settingsSyncPairingSharingBody =>
      'A second person can use this same phrase on their device. If you both edit the same dance or program at the same time, one edit silently overwrites the other — there\'s no warning and no way to combine them.';

  @override
  String get settingsSyncPairingNewerDataTitle =>
      'Every device needs an up-to-date app';

  @override
  String get settingsSyncPairingNewerDataBody =>
      'This version syncs some things that earlier versions of the app can\'t read. Update each device before you connect it: one running an earlier version may not be able to connect. Until every connected device is up to date, those things aren\'t sent to your other devices.';

  @override
  String get settingsSyncPairingBearerTitle =>
      'Anyone with this phrase can open your library';

  @override
  String get settingsSyncPairingBearerBody =>
      'The phrase is where your shared library lives, not a password in front of it — there is nothing to sign in to. Anyone you give it to, and anyone who simply comes by it, can open that library from their own device: read everything you sync, change or delete any of it everywhere it has reached, and delete the whole thing from the server. There is no version of a phrase that does less.';

  @override
  String get settingsSyncPairingCredentialTitle =>
      'There is no copy of this phrase, and no taking it back';

  @override
  String get settingsSyncPairingCredentialBody =>
      'Nothing else anywhere knows this phrase, so if you lose it the library at that address stays where it is and no one can reach it again. Telling someone the phrase also can\'t be untold. Moving your devices to a new phrase only starts a second library somewhere else: the first one is still there, and anyone who kept the old phrase can still open and change it. Deleting the store is the only thing that takes it away at once.';

  @override
  String get settingsSyncPairingBackupOfferTitle =>
      'Back up your library first?';

  @override
  String get settingsSyncPairingBackupOfferBody =>
      'This is optional and only for your own safekeeping — connecting itself does not back anything up.';

  @override
  String get settingsSyncPairingBackupOfferAccept => 'Back up now';

  @override
  String get settingsSyncPairingBackupOfferSkip => 'Not now';

  @override
  String get settingsSyncPairingContinue => 'Continue';

  @override
  String get settingsSyncPairingComplete => 'Connected';

  @override
  String get settingsSyncPairingCompleteBody =>
      'Your library is connected, and the first sync has finished.';

  @override
  String get settingsSyncPairingCompleteFailed =>
      'Your library is connected, but the first sync didn\'t finish. It will try again on its own.';

  @override
  String get settingsSyncPairingCompleteMetered =>
      'Your library is connected. The first sync is waiting for Wi-Fi, because Sync only on Wi-Fi is on.';

  @override
  String get settingsSyncPairingCompleteOffline =>
      'Your library is connected. The first sync will run once you\'re back online.';

  @override
  String get settingsSyncPairingCompletePending =>
      'Your library is connected. The first sync hasn\'t run yet; it will run the next time this device syncs.';

  @override
  String get settingsSyncReplacementTitle => 'This store is no longer there';

  @override
  String get settingsSyncReplacementBody =>
      'The store this device used to sync with is no longer there. It may have expired through inactivity, or it may have been removed. To stop using this store\'s address, set up a new phrase: this device disconnects, and you then create a new store or connect to one you\'ve set up on another device. Do this on each of your devices. Reconnect instead creates a new store at the same address, with the same phrase, and sends your whole library there; if another device has already done that, this device joins that store.';

  @override
  String get settingsSyncReplacementConfirm => 'Reconnect';

  @override
  String get settingsSyncReplacementNewPhrase => 'Set up with a new phrase';

  @override
  String get settingsSyncReplacementCancel => 'Not now';

  @override
  String get settingsSyncReplacementFailed =>
      'The last attempt to reconnect did not go through. You can try again, or choose Not now and decide later.';

  @override
  String get settingsAboutTitle => 'About';

  @override
  String get commonSystemDefault => 'System default';

  @override
  String get settingsRegionalFormatsHeader => 'Formats';

  @override
  String get settingsRegionalLanguageHeader => 'Language';

  @override
  String get settingsDateFormatTitle => 'Date format';

  @override
  String settingsDateFormatSubtitle(String example) {
    return 'How program event dates appear. Example: $example';
  }

  @override
  String get settingsDateFormatYmd => 'Year-month-day (2026-07-15)';

  @override
  String get settingsDateFormatDmy => 'Day/month/year (15/07/2026)';

  @override
  String get settingsDateFormatMdy => 'Month/day/year (07/15/2026)';

  @override
  String get settingsDateFormatCustom => 'Custom…';

  @override
  String get settingsDateFormatCustomPatternLabel => 'Custom date pattern';

  @override
  String get settingsDateFormatCustomPatternHint => 'MM.DD.YY';

  @override
  String get settingsDateFormatCustomLegend =>
      'Tokens: yyyy or yy = year, MM = month (MMM = short name, MMMM = full name), d or dd = day. Separators: - / . , or space.';

  @override
  String get settingsDateFormatCustomInvalid =>
      'Unrecognized pattern — using the system default until it\'s corrected.';

  @override
  String get settingsFirstDayOfWeekTitle => 'First day of week';

  @override
  String get settingsFirstDayOfWeekSubtitle =>
      'Which day the week starts on in the app\'s own date views, such as the Programs list\'s this-week strip.';

  @override
  String get settingsFirstDayOfWeekSunday => 'Sunday';

  @override
  String get settingsFirstDayOfWeekMonday => 'Monday';

  @override
  String get settingsFirstDayOfWeekSaturday => 'Saturday';

  @override
  String get settingsAppLanguageTitle => 'App language';

  @override
  String get settingsAppLanguageSubtitle =>
      'Choose the language of the app\'s interface.';

  @override
  String get settingsTranslationFeedbackTitle => 'Correct a translation';

  @override
  String get settingsTranslationFeedbackSubtitle =>
      'Translations are machine-generated, so some wording may be wrong. Opens a form on GitHub.';

  @override
  String get settingsAboutHelpHeader => 'Help';

  @override
  String get settingsAboutUserGuideTitle => 'User guide';

  @override
  String get settingsAboutUserGuideSubtitle =>
      'Read the built-in guides — getting started, dialects, imports, and more. Works offline.';

  @override
  String get settingsAboutLicenseHeader => 'License';

  @override
  String get settingsAboutLicenseBody =>
      'Caller\'s Compendium is free software, licensed under the GNU Affero General Public License, version 3 (AGPL-3.0-only). You are free to use, study, share, and modify it under that license. Because the AGPL requires it, the complete corresponding source code is offered to everyone who uses the app.';

  @override
  String get settingsAboutViewSourceTitle => 'View source on GitHub';

  @override
  String get settingsAboutFontsHeader => 'Fonts';

  @override
  String get settingsAboutFontsBody =>
      'This app bundles the following typefaces, each under the license named with it. The full license texts are available under \"View licenses\" below.';

  @override
  String get settingsAboutFontFrauncesSubtitle =>
      'SIL Open Font License 1.1 · © The Fraunces Project Authors — display and headings';

  @override
  String get settingsAboutFontAtkinsonSubtitle =>
      'SIL Open Font License 1.1 · © Braille Institute of America, Inc. — body, UI and Perform mode';

  @override
  String get settingsAboutFontRobotoSubtitle =>
      'SIL Open Font License 1.1 · © The Roboto Project Authors — fallback';

  @override
  String get settingsAboutFontDejaVuSubtitle =>
      'Bitstream Vera license · © Bitstream, Inc. and Tavmjong Bah — diagrams';

  @override
  String get settingsAboutThemesHeader => 'Themes';

  @override
  String get settingsAboutThemesBody =>
      'Several optional color themes are inspired by popular code-editor palettes — One Dark, Dracula, Nord, Tokyo Night, Gruvbox, and Catppuccin among them — re-derived and contrast-tuned for this app. Theme names are used only to credit that inspiration.';

  @override
  String get settingsAboutDanceDataHeader => 'Dance data';

  @override
  String get settingsAboutDanceDataBody =>
      'Dance data draws on The Caller\'s Box (Chris Page and Michael Dyck), whose collection is published under the Creative Commons Attribution-NonCommercial license (CC BY-NC), with gratitude.';

  @override
  String get settingsAboutLicensesHeader => 'Licenses';

  @override
  String get settingsAboutViewLicensesTitle => 'View licenses';

  @override
  String get settingsAboutViewLicensesSubtitle =>
      'Full open-source license texts, including the bundled fonts.';

  @override
  String get settingsAboutLegalese =>
      '© The Caller\'s Compendium contributors. Licensed under AGPL-3.0-only.';

  @override
  String get settingsAboutTagline =>
      'Your caller\'s box, in the palm of your hand';

  @override
  String settingsAboutVersion(String version, String codename) {
    return 'Version $version, \"$codename\"';
  }

  @override
  String settingsAboutVersionLine(
    String appName,
    String codename,
    String license,
  ) {
    return '$appName · \"$codename\" · $license';
  }

  @override
  String get settingsUpdatesHeader => 'Updates';

  @override
  String get settingsUpdatesCheckNowTitle => 'Check for updates';

  @override
  String settingsUpdatesStatusIdle(String version) {
    return 'You\'re on version $version.';
  }

  @override
  String get settingsUpdatesStatusChecking => 'Checking…';

  @override
  String settingsUpdatesStatusNoUpdate(String version) {
    return 'No update found. You\'re on version $version.';
  }

  @override
  String settingsUpdatesStatusCouldNotCheck(String version) {
    return 'Couldn\'t check for updates right now. You\'re on version $version.';
  }

  @override
  String get settingsUpdatesStatusNewerFormat =>
      'A newer version is available from the Releases page.';

  @override
  String settingsUpdatesStatusAvailable(String version) {
    return 'Version $version is available. See the banner to view it.';
  }

  @override
  String get settingsUpdatesChannelHeader => 'Channel';

  @override
  String get settingsUpdatesBetaTitle => 'Beta channel';

  @override
  String get settingsUpdatesBetaSubtitle =>
      'Receive pre-release beta updates. Off means stable releases only.';

  @override
  String get settingsUpdatesAutoHeader => 'Automatic checks';

  @override
  String get settingsUpdatesAutoTitle => 'Check automatically';

  @override
  String get settingsUpdatesAutoSubtitle =>
      'Check for a newer version in the background when the app starts. Off by default.';

  @override
  String get settingsUpdatesAutoStoreSubtitle =>
      'Look for an end-of-support date for this version in the background when the app starts. Off by default.';

  @override
  String get settingsUpdatesPrivacyNote =>
      'The update check downloads a small version file over HTTPS and nothing else — no data about you, your device, or your usage is ever sent. Nothing is downloaded or installed automatically: you choose when to download an update, it is verified before it opens, and your system installer completes the install.';

  @override
  String get settingsUpdatesDownloadingTitle => 'Downloading update';

  @override
  String get settingsUpdatesDownloadingIndeterminate => 'Downloading…';

  @override
  String settingsUpdatesDownloadingPercent(int percent) {
    return 'Downloading… $percent%';
  }

  @override
  String get settingsUpdatesVerifyingTitle => 'Verifying download';

  @override
  String get settingsUpdatesVerifyingSubtitle =>
      'Checking that the download is complete and unchanged…';

  @override
  String get settingsUpdatesHandoffTitle => 'Preparing the installer';

  @override
  String get settingsUpdatesHandoffSubtitle =>
      'Handing the verified update to your system…';

  @override
  String get settingsUpdatesCompletedTitle => 'Update downloaded';

  @override
  String get settingsUpdatesCompletedSubtitle =>
      'Follow your system installer to finish updating.';

  @override
  String get settingsUpdatesCompletedSubtitleRevealed =>
      'Verified and revealed in your file manager — run the installer to finish updating.';

  @override
  String get settingsUpdatesMacosReadyTitle => 'Update and restart';

  @override
  String get settingsUpdatesMacosReadySubtitle =>
      'Your update is ready. Mount the disk image and close the app so you can replace it in Applications.';

  @override
  String get settingsUpdatesStoreTitle => 'Updates come from your app store';

  @override
  String get settingsUpdatesStoreSubtitle =>
      'This copy was installed from an app store, so the store updates it. The app only looks for an end-of-support date, never for a new version.';

  @override
  String get settingsUpdatesPortableTitle =>
      'Portable copy: download the new archive';

  @override
  String get settingsUpdatesPortableSubtitle =>
      'This copy runs from an unpacked archive, so the app can\'t install the update for you. Download the new zip or tar.gz from the release and unpack it.';

  @override
  String get settingsUpdatesDownloadTitle => 'Download & install update';

  @override
  String get settingsUpdatesDownloadError =>
      'Couldn\'t download the update. Try again.';

  @override
  String settingsUpdatesDownloadSubtitle(String version) {
    return 'Download version $version, verify it, then open your installer. The app never replaces itself in place.';
  }

  @override
  String get settingsDialectHeader => 'Dialects';

  @override
  String get settingsDialectFormHelper =>
      'Each dance type has its own dialects. Choose a type to see and set up its dialects.';

  @override
  String get settingsDialectDanceDetailsHeader => 'Dance details & shorthands';

  @override
  String get settingsDialectCanonicalFigureTextTitle => 'Canonical figure text';

  @override
  String get settingsDialectCanonicalFigureTextSubtitle =>
      'When on, dance details can show canonical role and move names, and the Canonical switch is available on non-canonical dialects. Off by default.';

  @override
  String get settingsDialectCanonicalDiscouragedTermsTitle =>
      'Auto-convert all discouraged terms';

  @override
  String get settingsDialectCanonicalDiscouragedTermsSubtitle =>
      'When on, dance details, notes, and exports use canonical wording for supported discouraged terms. Saved text and entry fields are unchanged. On by default.';

  @override
  String get settingsDialectNewButton => 'New dialect';

  @override
  String get settingsDialectNewDefaultName => 'My dialect';

  @override
  String get settingsDialectCreateConfirm => 'Create';

  @override
  String get settingsDialectDuplicateFrom => 'Duplicate from…';

  @override
  String get settingsDialectDuplicateFromOtherForm =>
      'Duplicate from another type…';

  @override
  String get settingsDialectDuplicateFromOtherFormEmpty =>
      'No other dance type has a dialect of your own yet.';

  @override
  String get settingsDialectRenameTitle => 'Rename dialect';

  @override
  String get settingsDialectRename => 'Rename';

  @override
  String get settingsDialectEditTerms => 'Edit terms';

  @override
  String get settingsDialectDuplicateToCustomize => 'Duplicate to customize';

  @override
  String settingsDialectEditConflictSnack(String name) {
    return '\"$name\" was renamed or deleted while you were editing it, so your changes were not saved.';
  }

  @override
  String get settingsDialectActionsTooltip => 'Dialect actions';

  @override
  String get settingsDialectPresetBadge => 'Preset';

  @override
  String get settingsDialectNameLabel => 'Name';

  @override
  String get settingsAppearanceThemeHeader => 'Theme';

  @override
  String get settingsAppearanceCustomThemesHeader => 'Custom themes';

  @override
  String get appThemeGroupSystem => 'System';

  @override
  String get appThemeGroupDefault => 'Default';

  @override
  String get appThemeGroupLight => 'Light';

  @override
  String get appThemeGroupDark => 'Dark';

  @override
  String get themeScreenSearchHint => 'Search themes…';

  @override
  String get themeScreenClearSearchTooltip => 'Clear search';

  @override
  String get themeScreenNoMatches => 'No themes match your search.';

  @override
  String themeScreenResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count themes',
      one: '1 theme',
    );
    return '$_temp0';
  }

  @override
  String get themeScreenNewCustomTheme => 'Custom theme';

  @override
  String get themeScreenNewCustomThemeSemantic => 'New custom theme';

  @override
  String get appThemeKeywordRed => 'red, crimson, scarlet, coral';

  @override
  String get appThemeKeywordOrange => 'orange, amber, copper';

  @override
  String get appThemeKeywordYellow => 'yellow, gold, mustard';

  @override
  String get appThemeKeywordGreen => 'green, sage, olive, forest';

  @override
  String get appThemeKeywordTeal => 'teal, cyan, turquoise, aqua, mint';

  @override
  String get appThemeKeywordBlue => 'blue, navy, azure, sky';

  @override
  String get appThemeKeywordPurple => 'purple, violet, lilac, lavender, mauve';

  @override
  String get appThemeKeywordPink => 'pink, magenta, rose, fuchsia';

  @override
  String get appThemeKeywordBrown => 'brown, beige, tan, cream, sepia';

  @override
  String get appThemeKeywordGrey => 'grey, gray, charcoal, slate, silver';

  @override
  String get appThemeKeywordWarm => 'warm, cozy, earthy';

  @override
  String get appThemeKeywordCool => 'cool, cold, icy, arctic, frosty';

  @override
  String get appThemeKeywordPastel => 'pastel, soft, candy';

  @override
  String get appThemeKeywordVivid => 'vivid, saturated, neon, bold';

  @override
  String get appThemeKeywordMuted => 'muted, subdued, calm, gentle';

  @override
  String get appThemeKeywordRetro => 'retro, vintage, classic';

  @override
  String get appThemeKeywordAccessible =>
      'accessible, legible, readable, contrast';

  @override
  String get appThemeKeywordAutomatic => 'automatic, auto, device, follow';

  @override
  String get appThemeLabelSystem => 'System';

  @override
  String get appThemeLabelLight => 'Light';

  @override
  String get appThemeLabelDark => 'Dark';

  @override
  String get appThemeLabelSoftDark => 'Soft dark';

  @override
  String get appThemeLabelHighContrast => 'High contrast';

  @override
  String get appThemeDescriptionSystem => 'Match the device light/dark setting';

  @override
  String get appThemeDescriptionLight => 'Warm light palette';

  @override
  String get appThemeDescriptionDark => 'Warm dark palette';

  @override
  String get appThemeDescriptionSoftDark =>
      'Warm dark on a softer, lighter canvas';

  @override
  String get appThemeDescriptionHighContrast =>
      'Maximum contrast for dim rooms and low vision';

  @override
  String get appThemeDescriptionBlulocoLight =>
      'Crisp cool-neutral canvas with vivid jewel tones';

  @override
  String get appThemeDescriptionOneDarkPro =>
      'One Dark Pro, the popular editor theme';

  @override
  String get appThemeDescriptionMonokai =>
      'One Monokai — Monokai syntax on charcoal';

  @override
  String get appThemeDescriptionNoctis => 'The original deep teal Noctis night';

  @override
  String get appThemeDescriptionGithubLight => 'GitHub\'s clean neutral light';

  @override
  String get appThemeDescriptionCatppuccinLatte =>
      'Soft pastel light, community favorite';

  @override
  String get appThemeDescriptionGruvboxLight =>
      'Warm retro cream and earth tones';

  @override
  String get appThemeDescriptionEverforestLight =>
      'Gentle green, easy on the eyes';

  @override
  String get appThemeDescriptionRosePineDawn =>
      'Muted rose and iris on warm paper';

  @override
  String get appThemeDescriptionAyuLight =>
      'Bright, minimal light with amber accents';

  @override
  String get appThemeDescriptionTokyoNightLight =>
      'Crisp indigo daylight, Tokyo Night\'s day';

  @override
  String get appThemeDescriptionNordLight => 'Cool arctic snow-storm neutrals';

  @override
  String get appThemeDescriptionKanagawaLotus =>
      'Warm sumi-e paper with ink accents';

  @override
  String get appThemeDescriptionDracula =>
      'The classic purple-on-charcoal favorite';

  @override
  String get appThemeDescriptionNord => 'Cool arctic blues, understated';

  @override
  String get appThemeDescriptionTokyoNight =>
      'Neon indigo city-at-night palette';

  @override
  String get appThemeDescriptionGruvboxDark => 'Warm retro amber on charcoal';

  @override
  String get appThemeDescriptionCatppuccinMocha =>
      'Cozy pastel dark, community favorite';

  @override
  String get appThemeDescriptionGithubDark => 'GitHub\'s neutral dark';

  @override
  String get appThemeDescriptionEverforestDark =>
      'Soft forest green, low fatigue';

  @override
  String get appThemeDescriptionRosePine => 'Muted rose and iris in the dark';

  @override
  String get appThemeDescriptionAyuMirage => 'Smooth slate with amber accents';

  @override
  String get appThemeDescriptionCutiePro => 'Playful dark pastel, pink-forward';

  @override
  String get appThemeDescriptionPinkAsHeck => 'Unapologetic hot pink on berry';

  @override
  String get appThemeDescriptionVitesseLight =>
      'Modern muted sage, teal and rose';

  @override
  String get appThemeDescriptionZenburn => 'The classic low-contrast warm gray';

  @override
  String get appThemeDescriptionShadesOfPurple => 'Bold gold on deep indigo';

  @override
  String get appThemeDescriptionCatppuccinFrappe =>
      'Lighter blue-gray pastel Catppuccin';

  @override
  String get appThemeDescriptionSynthwave84 => 'Glowing neon on retro purple';

  @override
  String get appThemeDescriptionNoctisLilac => 'Gentle lilac Noctis daylight';

  @override
  String get themeEditorGroupPrimary => 'Primary';

  @override
  String get themeEditorGroupSecondary => 'Secondary';

  @override
  String get themeEditorGroupTertiary => 'Tertiary';

  @override
  String get themeEditorGroupError => 'Error';

  @override
  String get themeEditorGroupSurfaceText => 'Surface & text';

  @override
  String get themeEditorGroupSurfaceContainers => 'Surface containers';

  @override
  String get themeEditorGroupOutlineEffects => 'Outline & effects';

  @override
  String get themeEditorRolePrimary => 'Primary';

  @override
  String get themeEditorRoleOnPrimary => 'On primary';

  @override
  String get themeEditorRolePrimaryContainer => 'Primary container';

  @override
  String get themeEditorRoleOnPrimaryContainer => 'On primary container';

  @override
  String get themeEditorRoleSecondary => 'Secondary';

  @override
  String get themeEditorRoleOnSecondary => 'On secondary';

  @override
  String get themeEditorRoleSecondaryContainer => 'Secondary container';

  @override
  String get themeEditorRoleOnSecondaryContainer => 'On secondary container';

  @override
  String get themeEditorRoleTertiary => 'Tertiary';

  @override
  String get themeEditorRoleOnTertiary => 'On tertiary';

  @override
  String get themeEditorRoleTertiaryContainer => 'Tertiary container';

  @override
  String get themeEditorRoleOnTertiaryContainer => 'On tertiary container';

  @override
  String get themeEditorRoleError => 'Error';

  @override
  String get themeEditorRoleOnError => 'On error';

  @override
  String get themeEditorRoleErrorContainer => 'Error container';

  @override
  String get themeEditorRoleOnErrorContainer => 'On error container';

  @override
  String get themeEditorRoleSurface => 'Surface';

  @override
  String get themeEditorRoleOnSurface => 'On surface';

  @override
  String get themeEditorRoleOnSurfaceVariant => 'On surface variant';

  @override
  String get themeEditorRoleInverseSurface => 'Inverse surface';

  @override
  String get themeEditorRoleOnInverseSurface => 'On inverse surface';

  @override
  String get themeEditorRoleInversePrimary => 'Inverse primary';

  @override
  String get themeEditorRoleSurfaceContainerLowest => 'Container lowest';

  @override
  String get themeEditorRoleSurfaceContainerLow => 'Container low';

  @override
  String get themeEditorRoleSurfaceContainer => 'Container';

  @override
  String get themeEditorRoleSurfaceContainerHigh => 'Container high';

  @override
  String get themeEditorRoleSurfaceContainerHighest => 'Container highest';

  @override
  String get themeEditorRoleOutline => 'Outline';

  @override
  String get themeEditorRoleOutlineVariant => 'Outline variant';

  @override
  String get themeEditorRoleSurfaceTint => 'Surface tint';

  @override
  String get themeEditorRoleShadow => 'Shadow';

  @override
  String get themeEditorRoleScrim => 'Scrim';

  @override
  String get themeEditorPairOnPrimary => 'Text on primary';

  @override
  String get themeEditorPairOnPrimaryContainer => 'Text on primary container';

  @override
  String get themeEditorPairOnSecondary => 'Text on secondary';

  @override
  String get themeEditorPairOnSecondaryContainer =>
      'Text on secondary container';

  @override
  String get themeEditorPairOnTertiary => 'Text on tertiary';

  @override
  String get themeEditorPairOnTertiaryContainer => 'Text on tertiary container';

  @override
  String get themeEditorPairOnError => 'Text on error';

  @override
  String get themeEditorPairOnErrorContainer => 'Text on error container';

  @override
  String get themeEditorPairOnSurface => 'Body text on surface';

  @override
  String get themeEditorPairOnSurfaceVariant => 'Secondary text on surface';

  @override
  String get themeEditorPairOnInverseSurface => 'Text on inverse surface';

  @override
  String get themeEditorPairOutline => 'Outline on surface';

  @override
  String get settingsAppearanceNavigationHeader => 'Navigation';

  @override
  String get settingsAppearanceHorizontalNavTitle =>
      'Horizontal navigation bar';

  @override
  String get settingsAppearanceHorizontalNavSubtitle =>
      'Place the main sections in a bar across the top of the window instead of down the left. Only desktop windows wide enough for the side rail are affected.';

  @override
  String get settingsAppearanceTopNavSizeTitle => 'Navigation bar size';

  @override
  String get settingsAppearanceTopNavSizeCompact => 'Compact';

  @override
  String get settingsAppearanceTopNavSizeMedium => 'Medium';

  @override
  String get settingsAppearanceTopNavSizeFull => 'Full size';

  @override
  String get settingsAppearanceEasterEggsHeader => 'Easter eggs';

  @override
  String get settingsAppearanceSetListsHeader => 'Set lists';

  @override
  String get settingsAppearanceFormationColoursHeader => 'Formation colors';

  @override
  String get settingsAppearanceColourDanceTitle =>
      'Color-named dances tint the theme';

  @override
  String get settingsAppearanceColourDanceSubtitle =>
      'A playful surprise: when you open a dance whose title names a color — like Baby Rose or Blue Boy — its view is tinted that color. Off by default, and it steps aside when a high-contrast theme is active so readability always wins.';

  @override
  String get settingsAppearanceSetListColorTitle => 'Color-code set-list rows';

  @override
  String get settingsAppearanceSetListColorSubtitle =>
      'Tint each dance row by its formation family (contra, mixer, square, …) — unless you have given that formation its own color, which wins. Dances marked as mixers always get the mixer tint, regardless of formation. The formation is always shown as text too, so rows stay readable without color.';

  @override
  String get settingsAppearanceFormationColoursTitle =>
      'Formation label colors';

  @override
  String get settingsAppearanceFormationColoursSubtitle =>
      'Highlight individual formations in your own colors — e.g. Becket (CW) in yellow, Becket (CCW) in pink — on dance cards, dance detail, the Perform header, and set-list rows.';

  @override
  String get settingsAppearanceSelectedBadge => 'Selected';

  @override
  String get settingsAppearancePreviewHeading => 'Aa preview';

  @override
  String get settingsAppearancePreviewBody => 'Body text sample';

  @override
  String get settingsAppearanceNewThemeDefaultName => 'My theme';

  @override
  String settingsAppearanceCustomThemeSemantic(String name) {
    return 'Custom theme $name';
  }

  @override
  String get settingsAppearanceThemeActionsTooltip => 'Theme actions';

  @override
  String get settingsDefaultsProgramHeader => 'Program defaults';

  @override
  String get settingsDefaultsCallerLabel => 'Default caller';

  @override
  String get settingsDefaultsPrefilledHelper =>
      'Prefilled into new programs; editable per program.';

  @override
  String get settingsDefaultsStartingProgramTitle => 'Starting program';

  @override
  String get settingsDefaultsStartingProgramPickerTitle => 'Add a dance';

  @override
  String get settingsDefaultsStartingProgramTextLabel => 'Note text';

  @override
  String get settingsDefaultsStartingProgramNoteLabel =>
      'Caller note (optional)';

  @override
  String get settingsDefaultsStartingProgramUnavailableDance =>
      'This dance is no longer available';

  @override
  String get settingsDefaultsDifficultyLevelEmpty =>
      'A difficulty level needs a name.';

  @override
  String settingsDefaultsDifficultyLevelDuplicate(String label) {
    return 'A level named \"$label\" already exists.';
  }

  @override
  String settingsDefaultsDifficultyLevelInUse(String label, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dances use $label. Change them first.',
      one: '1 dance uses $label. Change it first.',
    );
    return '$_temp0';
  }

  @override
  String get settingsDefaultsDifficultyLevelActionFailed =>
      'Couldn\'t save the difficulty levels. Try again.';

  @override
  String settingsDefaultsDifficultyLevelDeleted(String label) {
    return 'Deleted $label.';
  }

  @override
  String get settingsDefaultsBandLabel => 'Default band';

  @override
  String get settingsDefaultsDisplayHeader => 'Display defaults';

  @override
  String get settingsDefaultsSortTitle => 'Collection sort order';

  @override
  String get settingsDefaultsSortSubtitle =>
      'How the Collection is sorted when you open it. You can still change the sort while browsing.';

  @override
  String get settingsDefaultsSortLastUsed => 'Last used';

  @override
  String get settingsDefaultsProgramSortTitle => 'Programs sort order';

  @override
  String get settingsDefaultsProgramSortSubtitle =>
      'How the Programs list is sorted when you open it. You can still change the sort while browsing.';

  @override
  String get settingsDefaultsSortLastUsedSubtitle =>
      'Opens with the sort and direction you last used.';

  @override
  String get settingsDefaultsSortAscending => 'Ascending';

  @override
  String get settingsDefaultsSortDescending => 'Descending';

  @override
  String get settingsDefaultsCanonicalTitle =>
      'Open dance details in canonical terms';

  @override
  String get settingsDefaultsCanonicalSubtitle =>
      'When Canonical figure text is on, a dance opens showing canonical role and move names instead of your active dialect. When it is off, details open in your active dialect and this preference is retained.';

  @override
  String get settingsDefaultsCollectionCardHeader => 'Collection card fields';

  @override
  String get settingsDefaultsCollectionCardSubtitle =>
      'Choose which details appear on each dance row. All fields are shown by default.';

  @override
  String get settingsCollectionRowExampleLabel =>
      'Example only · not in your collection';

  @override
  String get settingsCollectionRowExampleSemantics =>
      'Example row, not in your collection. It shows how your settings change a dance row.';

  @override
  String get settingsCollectionRowExampleWarningsNote =>
      'Warnings about unreadable figures always show.';

  @override
  String get settingsCollectionRowExampleTitle => 'Sample reel';

  @override
  String get settingsCollectionRowExampleAuthor => 'A. Sample';

  @override
  String get settingsCollectionRowExampleTag => 'Sample';

  @override
  String get settingsCollectionRowExampleCustomField => 'Key';

  @override
  String get settingsCollectionRowExampleCustomFieldValue => 'G';

  @override
  String get settingsDefaultsCollectionCardAuthors => 'Authors';

  @override
  String get settingsDefaultsCollectionCardCalledCount => 'Times called';

  @override
  String get settingsDefaultsCollectionCardFormation => 'Formation';

  @override
  String get settingsDefaultsCollectionCardStatus => 'Status';

  @override
  String get settingsDefaultsCollectionCardLevel => 'Level';

  @override
  String get settingsDefaultsCollectionCardRating => 'Rating';

  @override
  String get settingsDefaultsCollectionCardTags => 'Tags';

  @override
  String get settingsDefaultsCollectionCardCustomFields => 'Custom fields';

  @override
  String get settingsDefaultsShareFieldsHeader => 'Shared dance fields';

  @override
  String get settingsDefaultsShareFieldsSubtitle =>
      'Choose which details appear when you share, copy, or export a program or dance. Tunes, the hook, and sources are hidden until you turn them on; everything else is shown by default.';

  @override
  String get settingsDefaultsShareFieldsAuthors => 'Authors';

  @override
  String get settingsDefaultsShareFieldsFormation => 'Formation';

  @override
  String get settingsDefaultsShareFieldsLevel => 'Level';

  @override
  String get settingsDefaultsShareFieldsMixer => 'Mixer';

  @override
  String get settingsDefaultsShareFieldsStatus => 'Status';

  @override
  String get settingsDefaultsShareFieldsPhraseStructure => 'Phrase';

  @override
  String get settingsDefaultsShareFieldsCallingNotes => 'Calling notes';

  @override
  String get settingsDefaultsShareFieldsWalkthrough => 'Walkthrough';

  @override
  String get settingsDefaultsShareFieldsTunes => 'Tunes';

  @override
  String get settingsDefaultsShareFieldsHook => 'Hook';

  @override
  String get settingsDefaultsShareFieldsSources => 'Sources';

  @override
  String get settingsDefaultsShareFieldsMusic => 'Meter, key, tempo and Barnes';

  @override
  String get settingsDefaultsCollectionFiltersHeader => 'Collection filters';

  @override
  String get settingsDefaultsCollectionFiltersSubtitle =>
      'Choose which filters appear when you filter the Collection and when you pick dances for a program. All filters are shown by default. Hiding a filter clears its selection.';

  @override
  String get settingsDefaultsImportHeader => 'Import defaults';

  @override
  String get settingsDefaultsImportTagsTitle => 'Tags for imported dances';

  @override
  String get settingsDefaultsImportTagsSubtitle =>
      'Added to each new dance an import creates, including dances from a file someone shared with you. Dances created for a program\'s slots while importing a program are not tagged.';

  @override
  String get settingsDefaultsImportTagsEmpty =>
      'You have no tags yet. Add one to a dance in the editor, then pick it here.';

  @override
  String get settingsDefaultsAuthoringHeader => 'Dance-authoring defaults';

  @override
  String get settingsDefaultsFreeTextEntryTitle => 'Free-text entry';

  @override
  String get settingsDefaultsAggressiveBeatsUpdateTitle =>
      'Aggressively recompute figure beats';

  @override
  String get settingsDefaultsAggressiveBeatsUpdateSubtitle =>
      'When on, changing a figure\'s move or a param that affects timing recalculates its beat count immediately — even overwriting a beat count you typed in by hand. When off (default), a beat count you\'ve edited is only changed automatically when you switch a balance option on or off, which adds or removes 4 beats.';

  @override
  String get settingsDefaultsFigureShorthandsTitle => 'Figure shorthands';

  @override
  String get settingsDefaultsFigureShorthandsEmptySubtitle =>
      'Map short tokens to one or more figures you can insert during free-text entry.';

  @override
  String settingsDefaultsFigureShorthandsCountSubtitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count shorthands defined.',
      one: '1 shorthand defined.',
    );
    return '$_temp0';
  }

  @override
  String get settingsDefaultsFormTitle => 'Type';

  @override
  String get settingsDefaultsFormSubtitle =>
      'The dance type a new dance starts as. You can still change it per dance.';

  @override
  String get settingsDefaultsFormLastUsed => 'Last used';

  @override
  String get settingsDefaultsFormationTitle => 'Formation';

  @override
  String get settingsDefaultsFormationSubtitle =>
      'The formation a new dance starts in. You can still change it per dance.';

  @override
  String get settingsDefaultsProgressionTitle => 'Progression';

  @override
  String get settingsDefaultsProgressionSubtitle =>
      'The progression a new dance starts with. You can still change it per dance.';

  @override
  String get settingsDefaultsPhraseLabel => 'Default phrase structure';

  @override
  String get settingsDefaultsPhraseHelper =>
      'Seeded into new dances. Blank = standard 4×16 (A1 A2 B1 B2); else e.g. 6*8*2.';

  @override
  String get settingsDefaultsStartingFiguresTitle => 'Starting figures';

  @override
  String get settingsDefaultsStartingFiguresSubtitle =>
      'The figures a new dance starts with. Defaults to eight stand stills (8 beats each); clear it for a blank new dance. Editable per dance.';

  @override
  String get settingsDefaultsMoveDefaultsTitle => 'Move defaults';

  @override
  String get settingsDefaultsUserFiguresTitle => 'Custom Figures defaults';

  @override
  String get settingsDefaultsUserFiguresSubtitle =>
      'Each of your figures keeps its own defaults: the values it starts with and its beats. Choose one to change them.';

  @override
  String get settingsDefaultsMoveDefaultsSubtitle =>
      'Preferred parameter values applied when you insert a move while entering a dance. These override that move\'s built-in defaults; you can still change any parameter on the figure afterward. Unset moves and parameters use the built-in defaults.';

  @override
  String get settingsDefaultsAddMoveButton => 'Add move default';

  @override
  String get settingsDefaultsRemoveMoveTooltip => 'Remove';

  @override
  String get settingsDefaultsMoveGone => 'This move is no longer available.';

  @override
  String get settingsDefaultsMoveNoParams =>
      'This move has no parameters to default.';

  @override
  String get settingsFormationColoursTitle => 'Formation colors';

  @override
  String get settingsFormationColoursIntro =>
      'Give a formation its own color to fill its dances\' icons on dance list rows, to highlight its label in dance detail and the Perform header, and to color its set-list rows (mixers keep the mixer color). While you select several dances, those icons are checkboxes, so a small dot before the formation shows the color instead. Only the formations you customize are highlighted; the rest show their label as usual. The formation is always shown as text too, so labels stay readable without color.';

  @override
  String get settingsFormationColoursListHeader => 'Formations';

  @override
  String get settingsFormationColoursCustom => 'Custom color';

  @override
  String get settingsFormationColoursNotCustomised => 'Not customized';

  @override
  String get settingsFormationColoursNotCustomisedSetLists =>
      'Not customized · set lists use the family color';

  @override
  String settingsFormationColoursResetTooltip(String label) {
    return 'Remove the color from $label';
  }

  @override
  String get settingsAppearanceTagColoursHeader => 'Tag colors';

  @override
  String get settingsAppearanceTagColoursTitle => 'Tag colors';

  @override
  String get settingsAppearanceTagColoursSubtitle =>
      'Give a tag its own color to make it stand out on dance cards and dance detail. The tag\'s name is always shown too, so tags stay readable without color.';

  @override
  String get settingsTagColoursEmptyTitle => 'No tags yet';

  @override
  String get settingsTagColoursEmptyBody =>
      'Add a tag to a dance and it will appear here.';

  @override
  String get settingsTagColoursSaveError =>
      'Couldn\'t save that color. Try again.';

  @override
  String get settingsTagColoursLoadError =>
      'Couldn\'t load your tags. Nothing was changed. Try again.';

  @override
  String get tagManagerTitle => 'Tags';

  @override
  String get tagManagerSearchHint => 'Search tags';

  @override
  String get tagManagerNameLabel => 'Tag name';

  @override
  String get tagManagerShowDances => 'Show dances';

  @override
  String get tagManagerColour => 'Color…';

  @override
  String get tagManagerRemoveColour => 'Remove color';

  @override
  String tagManagerDeletedSnack(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Deleted \"$name\" from $count dances',
      one: 'Deleted \"$name\" from 1 dance',
      zero: 'Deleted \"$name\"',
    );
    return '$_temp0';
  }

  @override
  String tagManagerRenamedSnack(String from, String to) {
    return 'Renamed \"$from\" to \"$to\"';
  }

  @override
  String tagManagerMergedSnack(String from, String into) {
    return 'Merged \"$from\" into \"$into\"';
  }

  @override
  String tagManagerMergedSeveralSnack(int count, String into) {
    return 'Combined $count tags into \"$into\"';
  }

  @override
  String get authorManagerTitle => 'Authors';

  @override
  String get authorManagerSearchHint => 'Search authors';

  @override
  String get authorManagerNameLabel => 'Author name';

  @override
  String get authorManagerEmptyTitle => 'No authors yet';

  @override
  String get authorManagerEmptyBody =>
      'Authors you credit on a dance appear here.';

  @override
  String get authorManagerLoadError =>
      'Couldn\'t load your authors. Nothing was changed. Try again.';

  @override
  String authorManagerMergedSeveralSnack(int count, String into) {
    return 'Combined $count authors into \"$into\"';
  }

  @override
  String get sourceManagerTitle => 'Sources';

  @override
  String get sourceManagerSearchHint => 'Search sources';

  @override
  String get sourceManagerTitleLabel => 'Source title';

  @override
  String get sourceManagerEmptyTitle => 'No sources yet';

  @override
  String get sourceManagerEmptyBody =>
      'Books and websites you cite on a dance appear here.';

  @override
  String get sourceManagerLoadError =>
      'Couldn\'t load your sources. Nothing was changed. Try again.';

  @override
  String get libraryManagerClearSearch => 'Clear search';

  @override
  String get libraryManagerNotUsed => 'Not used';

  @override
  String get libraryManagerSortTooltip => 'Sort';

  @override
  String get libraryManagerSortByName => 'Name';

  @override
  String get libraryManagerSortByDanceCount => 'Number of dances';

  @override
  String get libraryManagerNoMatches => 'Nothing matches your search.';

  @override
  String libraryManagerDanceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dances',
      one: '1 dance',
      zero: 'Not used',
    );
    return '$_temp0';
  }

  @override
  String libraryManagerActionsTooltip(String name) {
    return 'Actions for $name';
  }

  @override
  String get libraryManagerRename => 'Rename';

  @override
  String libraryManagerRenameTitle(String name) {
    return 'Rename \"$name\"';
  }

  @override
  String get libraryManagerMergeInto => 'Merge into…';

  @override
  String libraryManagerMergePickerTitle(String name) {
    return 'Merge \"$name\" into…';
  }

  @override
  String get libraryManagerMergeOfferTitle => 'Name already in use';

  @override
  String libraryManagerMergeOfferOne(String existing, String from) {
    return '\"$existing\" already exists. Merge \"$from\" into it?';
  }

  @override
  String libraryManagerMergeOfferOneRenamed(
    String existing,
    String from,
    String name,
  ) {
    return '\"$existing\" already exists. Merge \"$from\" into it and call it \"$name\"?';
  }

  @override
  String libraryManagerMergeOfferSeveral(String name, String from) {
    return 'More than one entry is already called \"$name\". Choose the one to merge \"$from\" into; the others are merged into it too.';
  }

  @override
  String get libraryManagerMerge => 'Merge';

  @override
  String libraryManagerUndoConflict(String name) {
    return 'Couldn\'t undo: \"$name\" is now used by another entry.';
  }

  @override
  String get libraryManagerEditFailed =>
      'Couldn\'t save that change. Try again.';

  @override
  String get libraryManagerEditDetails => 'Edit details…';

  @override
  String libraryManagerRenamedSnack(String from, String to) {
    return 'Renamed \"$from\" to \"$to\"';
  }

  @override
  String libraryManagerMergedSnack(String from, String into) {
    return 'Merged \"$from\" into \"$into\"';
  }

  @override
  String libraryManagerDeletedSnack(String name) {
    return 'Deleted \"$name\"';
  }

  @override
  String libraryManagerMergeConfirmTitle(String from, String into) {
    return 'Merge \"$from\" into \"$into\"?';
  }

  @override
  String get libraryManagerMergeDropsHeading =>
      'These details differ. The merged entry keeps its own, and these are dropped:';

  @override
  String libraryManagerMergeDroppedLine(String field, String value) {
    return '$field: $value';
  }

  @override
  String get settingsGeneralLibraryHeader => 'Dances';

  @override
  String get settingsGeneralSortIgnoreArticlesTitle =>
      'Ignore leading articles when sorting';

  @override
  String get settingsGeneralSortIgnoreArticlesSubtitle =>
      'When on, the dance list alphabetizes titles ignoring a leading \"the\", \"a\", or \"an\" — so \"The Nice Combination\" files under N. Turn off to sort by the literal title.';

  @override
  String get settingsGeneralVenuesHeader => 'Venues';

  @override
  String get settingsGeneralVenueEntityModeTitle =>
      'Use reusable venue records';

  @override
  String get settingsGeneralVenueEntityModeSubtitle =>
      'Turn venues into reusable records with address, contacts, and schedule that many programs can share and you edit in one place. When off, a program\'s venue is a simple free-text field. Switching is lossless — your typed venue and any linked record are both kept.';

  @override
  String get settingsGeneralManageVenuesTitle => 'Manage venues';

  @override
  String get settingsGeneralManageVenuesSubtitle =>
      'Browse, edit, and delete your reusable venue records.';

  @override
  String get settingsGeneralProgramsHeader => 'Programs';

  @override
  String get settingsSharingHeader => 'Sharing';

  @override
  String get settingsSharingTitleTitle =>
      'Include program title when sharing a set list';

  @override
  String get settingsSharingCallerBandTitle =>
      'Include caller and band when sharing a set list';

  @override
  String get settingsSharingDateVenueTitle =>
      'Include date, times and venue when sharing a set list';

  @override
  String get settingsSharingSubtitle =>
      'These choices affect only copied or shared set-list text. Shared program files omit pay and the program\'s Perform dialect.';

  @override
  String get settingsGeneralMatrixExactCollisionTitle =>
      'Flag exact beat overlap only';

  @override
  String get settingsGeneralMatrixExactCollisionSubtitle =>
      'In the programming matrix, only flag a repeated move between two back-to-back dances when its beats actually overlap — not just when it lands in the same named phrase (A1, A2, B1, B2…). Turn off to flag any repeat in the same phrase, even if the beats themselves don\'t overlap.';

  @override
  String get settingsProgramAutoCommitTitle => 'Auto-save program changes';

  @override
  String get settingsProgramAutoCommitSubtitle =>
      'When on, valid changes are saved as you work, so leaving the editor does not ask whether to discard them. Turn off to save programs explicitly.';

  @override
  String get settingsProgramShowPayTitle => 'Show pay';

  @override
  String get settingsProgramShowPaySubtitle =>
      'When off, the editor, summary and programs spreadsheet hide pay. Pay already entered is kept, and shows again when you turn this back on.';

  @override
  String get settingsProgramRepeatedDancesTitle => 'Repeated dances';

  @override
  String get settingsProgramRepeatedDancesSubtitle =>
      'What the program builder does when you add a dance the program already has.';

  @override
  String get settingsProgramRepeatedDancesAsk => 'Ask first';

  @override
  String get settingsProgramRepeatedDancesMark => 'Mark in the list';

  @override
  String get settingsProgramRepeatedDancesAdd => 'Just add it';

  @override
  String get settingsMatrixColumnsHeader => 'Matrix columns';

  @override
  String get settingsMatrixColumnsSubtitle =>
      'Reorder, rename, or remove the columns shown in the programming matrix. Changes apply to every program.';

  @override
  String settingsMatrixColumnsDragToReorder(String label) {
    return 'Drag to reorder $label column';
  }

  @override
  String get settingsMatrixColumnsRenamedBadge => 'Renamed';

  @override
  String get settingsMatrixColumnsRenameTooltip => 'Rename column';

  @override
  String get settingsMatrixColumnsRemoveTooltip => 'Remove column';

  @override
  String get settingsMatrixColumnsRestoreTooltip => 'Restore column';

  @override
  String get settingsMatrixColumnsRenameTitle => 'Rename column';

  @override
  String get settingsMatrixColumnsRenameLabel => 'Column label';

  @override
  String get settingsMatrixColumnsResetRemoved => 'Restore removed columns';

  @override
  String get settingsMatrixColumnsResetTrue => 'Restore all defaults';

  @override
  String get settingsMatrixColumnsResetTrueTitle => 'Restore all defaults?';

  @override
  String get settingsMatrixColumnsResetTrueBody =>
      'This clears every column reorder, rename, and removal — including any custom columns — and returns the matrix to its default columns. This can\'t be undone.';

  @override
  String get settingsMatrixColumnsResetTrueConfirm => 'Restore defaults';

  @override
  String get settingsMatrixColumnsParameterizedAdd =>
      'Add parameterized column';

  @override
  String get settingsMatrixColumnsParameterizedTitle =>
      'Add parameterized column';

  @override
  String get settingsMatrixColumnsParameterizedEditTitle =>
      'Edit parameterized column';

  @override
  String get settingsMatrixColumnsParameterizedMove => 'Move';

  @override
  String get settingsMatrixColumnsParameterizedConstraints =>
      'Exact parameters to match';

  @override
  String get settingsMatrixColumnsParameterizedNoParams =>
      'This move has no parameters.';

  @override
  String get settingsMatrixColumnsParameterizedLabel => 'Column name';

  @override
  String get settingsMatrixColumnsParameterizedEdit => 'Edit matching details';

  @override
  String get settingsMatrixColumnsParameterizedDelete =>
      'Delete parameterized column';

  @override
  String get settingsMatrixColumnsCompoundAdd => 'Add compound column';

  @override
  String get settingsMatrixColumnsCompoundTitle => 'Add compound column';

  @override
  String get settingsMatrixColumnsCompoundEditTitle => 'Edit compound column';

  @override
  String get settingsMatrixColumnsCompoundSteps => 'Steps';

  @override
  String get settingsMatrixColumnsCompoundMove => 'Move';

  @override
  String get settingsMatrixColumnsCompoundParameters => 'Exact parameters';

  @override
  String get settingsMatrixColumnsCompoundAddStep => 'Add step';

  @override
  String get settingsMatrixColumnsCompoundRemoveStep => 'Remove step';

  @override
  String get settingsMatrixColumnsCompoundMoveUp => 'Move step earlier';

  @override
  String get settingsMatrixColumnsCompoundMoveDown => 'Move step later';

  @override
  String get settingsMatrixColumnsCompoundLabel => 'Column name';

  @override
  String get settingsMatrixColumnsCompoundEdit => 'Edit sequence';

  @override
  String get settingsMatrixColumnsCompoundDelete => 'Delete compound column';

  @override
  String get settingsGeneralPerformanceHeader => 'Perform mode';

  @override
  String get settingsGeneralAutoSizePerformTitle => 'Auto-size Perform cards';

  @override
  String get settingsGeneralAutoSizePerformSubtitle =>
      'Scale each card to fit the screen, but never below your usual text size: a longer dance or slot scrolls instead. Turn off to set the size yourself with A- / A+.';

  @override
  String get settingsShowIndividualPerformTimerTitle =>
      'Show timer when performing one dance';

  @override
  String get settingsShowIndividualPerformTimerSubtitle =>
      'Show elapsed time while performing a single dance. The timer starts when it appears and can be paused.';

  @override
  String get settingsConfirmPerformExitTitle =>
      'Confirm before leaving Perform mode';

  @override
  String get settingsConfirmPerformExitSubtitle =>
      'Ask before the close button or Back takes you out of Perform mode. Turn this off to leave in one tap; Perform mode for a program keeps your place either way.';

  @override
  String get settingsShowProgramSlotCallerNotesTitle =>
      'Show caller notes when performing a program';

  @override
  String get settingsShowProgramSlotCallerNotesSubtitle =>
      'Show non-empty per-slot caller notes above the dance title when you perform a program.';

  @override
  String get settingsCallingHistoryWhatCountsHeader =>
      'Calling history: what counts';

  @override
  String get settingsGeneralRequirePerformedForHistoryTitle =>
      'Require \"mark performed\" for calling history';

  @override
  String get settingsGeneralRequirePerformedForHistorySubtitle =>
      'Decides what counts as called. When on, only slots marked performed count anywhere calling history is read: the history list, the ×N call count, the Called filter and the Last called sort. When off, a slot counts as soon as its program contains the dance. A slot this leaves out stays out, whatever the dating and sort settings say.';

  @override
  String get settingsGeneralShowPerformedTogglesTitle =>
      'Show mark-performed toggles';

  @override
  String get settingsGeneralShowPerformedTogglesSubtitle =>
      'When on, each dance in a program\'s view has a toggle to mark it performed or not, without opening the editor. When off, rows only show whether a dance was performed.';

  @override
  String get settingsGeneralMarkAllSetsStatusTitle =>
      'Mark all performed sets the status';

  @override
  String get settingsGeneralMarkAllSetsStatusSubtitle =>
      'When on, Mark all performed also sets the program status to Performed, and Undo puts both back. When off, the status stays as it was.';

  @override
  String get settingsGeneralRequireEventDateForHistoryTitle =>
      'Require an event date for calling history';

  @override
  String get settingsGeneralRequireEventDateForHistorySubtitle =>
      'Decides what counts as called. When on, a program with no event date counts nowhere calling history is read until you give it one. Duplicated and received programs arrive without a date. When off, a program counts whether or not it has a date. A program this leaves out stays out, whatever the dating and sort settings say.';

  @override
  String get settingsCallingHistoryDateSortHeader =>
      'Calling history: how to date and sort';

  @override
  String get settingsCallingHistoryProgramControlsHeader =>
      'Calling history: controls on a program';

  @override
  String get settingsRecencyRequireEventDateTitle =>
      'Recency only counts dated programs';

  @override
  String get settingsRecencyRequireEventDateSubtitle =>
      'Changes only the Called filter\'s time windows, never the counts. When on, a program with no event date falls in no window, though its dances still count as called. When off, an undated program is dated by when its slot was marked performed, else by when it was last edited.';

  @override
  String get settingsRecencyRequirePerformedTitle =>
      'Recency only counts slots marked performed';

  @override
  String get settingsRecencyRequirePerformedSubtitle =>
      'Changes only the Called filter\'s time windows, never the counts. When on, a slot not marked performed falls in no window, though it still counts as called. Until you set this yourself, it follows the require-performed setting above.';

  @override
  String get settingsHistoryOrderIgnoreUndatedTitle =>
      'History order and Last called ignore undated programs';

  @override
  String get settingsHistoryOrderIgnoreUndatedSubtitle =>
      'Changes only the order of a dance\'s history and the Last called sort, never the counts. When on, a program with no event date is listed after the dated ones and gives no Last called date. When off, it is ordered by when its slot was marked performed, else by when it was last edited.';

  @override
  String get settingsHistoryOrderIgnoreUnperformedTitle =>
      'History order and Last called ignore slots not marked performed';

  @override
  String get settingsHistoryOrderIgnoreUnperformedSubtitle =>
      'Changes only the order of a dance\'s history and the Last called sort, never the counts. When on, a slot not marked performed is listed after the others and gives no Last called date. When off, it is ordered by its program\'s date.';

  @override
  String get settingsGeneralTrackHistoryForAllCallersTitle =>
      'Track calling history for all callers';

  @override
  String get settingsGeneralTrackHistoryForAllCallersSubtitle =>
      'When off and a default caller is set, calling history and counts include programs led by that caller plus any programs with no caller recorded (treated as your own). When on — or when no default caller is set — every program that contains the dance is tracked.';

  @override
  String get settingsProgramVenueCallCountTitle =>
      'Repeated venues in calling history';

  @override
  String get settingsProgramVenueCallCountSubtitle =>
      'Show the top venues where a dance was called more than once. Choose Don\'t show to hide this summary.';

  @override
  String settingsProgramVenueCallCountOption(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count venues',
      one: '1 venue',
      zero: 'Don\'t show',
    );
    return '$_temp0';
  }

  @override
  String get settingsAppearanceDancePagesHeader => 'Dance pages';

  @override
  String get settingsAppearanceDanceSidePanelTitle =>
      'Dance details beside the figures';

  @override
  String get settingsAppearanceDanceSidePanelSubtitle =>
      'On a wide window, a dance\'s page shows its figures in one column and its notes, walkthrough, tunes, links and history beside them, and the dance editor shows the title and figures in one column and the credits, formation, music and notes beside them. Narrow windows and phones are unchanged.';

  @override
  String get settingsFigureCountFormatHeader => 'Figure counts';

  @override
  String get settingsFigureCountFormatDescription =>
      'How each figure\'s count is written before it in the dance view, the figure editor and Perform mode. Screen readers, exports and printouts still give the count in words.';

  @override
  String get settingsFigureCountFormatBeats => 'Beats: 8 beats';

  @override
  String get settingsFigureCountFormatNumber => 'Number: 8';

  @override
  String get settingsFigureCountFormatParenthesized => 'In brackets: (8)';

  @override
  String get settingsFigureCountFormatBars => 'Bars: 4 bars';

  @override
  String get settingsFigureCountFormatBarRange => 'Bar numbers: 5–8';

  @override
  String get settingsGeneralCapitalizeFiguresTitle => 'Capitalize figures';

  @override
  String get settingsGeneralCapitalizeFiguresSubtitle =>
      'When on, each figure in the dance view, Perform mode and the figure editor starts with a capital letter (\"Neighbors allemande left\"). When off, figures are shown as written; built-in figures start in lower case, as in ContraDB. Only how figures look in those places changes; exports, search, sync comparisons and screen-reader wording are unaffected.';

  @override
  String get settingsGeneralNumberedHeadingsTitle =>
      'Show numbered headings one way';

  @override
  String get settingsGeneralNumberedHeadingsSubtitle =>
      'When on, headings that number a dance\'s parts, such as \"Second Figure\" or \"II\", all read \"Part 2\" in the dance view, Perform mode and print. Other headings keep their words, and so do all of a dance\'s headings when its numbers don\'t run 1, 2, 3. When off, headings are shown as written. The dance itself, text and file exports, and sync comparisons are unaffected.';

  @override
  String get settingsGeneralLibraryTagsTitle => 'Tags';

  @override
  String get settingsGeneralLibraryTagsSubtitle =>
      'Rename, merge, color and delete your tags.';

  @override
  String get settingsGeneralLibraryAuthorsTitle => 'Authors';

  @override
  String get settingsGeneralLibraryAuthorsSubtitle =>
      'Rename, merge and delete authors, and edit their details.';

  @override
  String get settingsGeneralLibrarySourcesTitle => 'Sources';

  @override
  String get settingsGeneralLibrarySourcesSubtitle =>
      'Rename, merge and delete sources, and edit their details.';

  @override
  String get settingsGeneralAccessibilityHeader => 'Accessibility';

  @override
  String get settingsGeneralReduceMotionTitle => 'Reduce motion';

  @override
  String get settingsGeneralReduceMotionSubtitle =>
      'Dampen or skip non-essential animations, such as animated scrolling when moving between search results or figures.';

  @override
  String get settingsGeneralVerboseFiguresTitle =>
      'Always show verbose figure text';

  @override
  String get settingsGeneralVerboseFiguresSubtitle =>
      'Show the full spoken-style figure wording on screen in the dance view, not only to screen readers. Turn off for the terse notation.';

  @override
  String get settingsGeneralDecimalTurnsTitle => 'Show turns as decimals';

  @override
  String get settingsGeneralDecimalTurnsSubtitle =>
      'Show turn and rotation amounts as decimals (0.75) instead of fractions (¾). Screen-reader wording is unaffected.';

  @override
  String get settingsGeneralConfirmBeforeDeleteTitle => 'Confirm before delete';

  @override
  String get settingsGeneralConfirmBeforeDeleteSubtitle =>
      'Ask before deleting saved items you can restore. Difficulty levels and swipe deletes skip this prompt. Deletes that can\'t be undone always ask first.';

  @override
  String get settingsGeneralUndoPromptTitle => 'Undo prompt';

  @override
  String get settingsGeneralUndoPromptSubtitle =>
      'How long Undo stays on screen after you delete or change something. It also stays while you point at it or move to it with the keyboard.';

  @override
  String settingsGeneralUndoPromptSeconds(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds seconds',
      one: '1 second',
    );
    return '$_temp0';
  }

  @override
  String get settingsGeneralUndoPromptUntilClosed => 'Until I close it';

  @override
  String get settingsGeneralDeletedItemsHeader => 'Recently deleted';

  @override
  String get settingsGeneralSoftDeleteRetentionTitle =>
      'Keep recently deleted items for';

  @override
  String get settingsGeneralSoftDeleteRetentionSubtitle =>
      'Deleted dances and programs are kept for this long before being permanently removed on app launch. With Device Sync this applies on all your devices: a shared item is cleared everywhere, leaving only a small deletion record. Never keeps them until you purge manually.';

  @override
  String settingsGeneralSoftDeleteRetentionDays(int days) {
    return '$days days';
  }

  @override
  String get settingsGeneralSoftDeleteRetentionNever => 'Never';

  @override
  String get syncReviewSettingsTitle => 'Sync decisions';

  @override
  String get syncReviewSettingsSubtitle =>
      'Decide how conflicts between your devices are resolved when sync cannot settle them on its own.';

  @override
  String get syncReviewTitle => 'Sync decisions';

  @override
  String get syncReviewLoading => 'Loading sync decisions';

  @override
  String get syncReviewEmpty => 'There are no sync decisions waiting for you.';

  @override
  String get syncReviewIntro =>
      'These items need a decision before a change from another device can be applied.';

  @override
  String get syncReviewLoadFailed =>
      'Couldn\'t load the sync decisions. Try again.';

  @override
  String get syncReviewResolved => 'Sync decision applied.';

  @override
  String get syncReviewActionFailed =>
      'Couldn\'t apply that sync decision. The item was kept, so you can try again.';

  @override
  String get syncReviewKindChoreographer => 'Author';

  @override
  String get syncReviewKindTag => 'Tag';

  @override
  String get syncReviewKindCustomField => 'Custom field';

  @override
  String get syncReviewKindDifficulty => 'Difficulty level';

  @override
  String get syncReviewKindDance => 'Dance';

  @override
  String get syncReviewKindProgram => 'Program';

  @override
  String get syncReviewKindPublishedSource => 'Published source';

  @override
  String get syncReviewKindVenue => 'Venue';

  @override
  String get syncReviewKindSetting => 'Setting';

  @override
  String get syncReviewKindGlossaryEntry => 'Your figure';

  @override
  String get syncReviewKindFigureNote => 'Your notes on a figure';

  @override
  String syncConflictFigureNoteTitle(String figure) {
    return 'Your notes on $figure';
  }

  @override
  String syncReviewLocalRecord(String id) {
    return 'On this device: $id';
  }

  @override
  String syncReviewPeerRecord(String identity) {
    return 'From the other device: $identity';
  }

  @override
  String get syncReviewTombstoneReason =>
      'Another device deleted a matching item that this device created.';

  @override
  String get syncReviewDanceAmbiguityReason =>
      'Live dances have the same title but different choreography.';

  @override
  String get syncReviewRenameCollisionReason =>
      'Another device renamed this record to a name a different record here already uses.';

  @override
  String get syncReviewMergeDiscardsContactsTitle => 'Merge these authors?';

  @override
  String get syncReviewMergeDiscardsContactsBody =>
      'Only one record will be kept. The email address, location, and deceased marker on the other one are stored only on this device and will be lost. This can\'t be undone.';

  @override
  String get syncReviewCounterpartDeleted =>
      'The other record was deleted, so these two cannot be merged. Use Keep both to give it a different name.';

  @override
  String get syncReviewUnsupportedReason =>
      'This sync conflict is retained for now; no safe action is available here.';

  @override
  String get syncReviewUnsupportedAction =>
      'Keep this item for now; a later sync or app update may be able to handle it.';

  @override
  String get syncReviewMergeAction => 'Merge';

  @override
  String get syncReviewKeepBothAction => 'Keep both';

  @override
  String get syncReviewKeepBothTitle => 'Choose a new local name';

  @override
  String get syncReviewNewNameLabel => 'New local name';

  @override
  String get syncReviewNameRequired => 'Enter a name.';

  @override
  String get syncReviewNameNotDistinct => 'Choose a different name.';

  @override
  String get syncReviewCandidateInvalid =>
      'The saved change from another device is not valid, so it was kept.';

  @override
  String get syncReviewCandidateChanged =>
      'The saved change from another device is no longer current, so it was kept.';

  @override
  String get syncReviewTargetMissing =>
      'The local record is no longer available, so the decision was kept.';

  @override
  String get syncReviewCandidateAlreadyPresent =>
      'The item from the other device is already here, so the decision was kept.';

  @override
  String get settingsGeneralImportHeader => 'Import';

  @override
  String get settingsGeneralImportDancesSubtitle =>
      'Bring dances into your collection from The Caller\'s Box or ContraDB, a spreadsheet or text file, a Caller\'s Compendium file, or a Caller\'s Companion or Dance Organiser library. You review every dance and confirm before anything is added.';

  @override
  String get settingsGeneralImportEllipsisAction => 'Import…';

  @override
  String get settingsGeneralReparseCustomFiguresTitle =>
      'Re-check unrecognized figures';

  @override
  String get settingsGeneralReparseCustomFiguresSubtitle =>
      'Re-check imported dances whose figures were kept as unrecognized figures only because they couldn\'t be recognized at import time. If the app can now recognize them, they are upgraded in place — your tags, ratings, and notes are preserved. You preview and confirm before anything changes.';

  @override
  String get settingsGeneralReparseCustomFiguresAction => 'Re-check…';

  @override
  String get settingsGeneralBackupRestoreHeader => 'Backup & restore';

  @override
  String get backupExported => 'Backup exported.';

  @override
  String get backupExportFailed =>
      'Couldn\'t export a backup. Your data is unchanged. Try again.';

  @override
  String get backupRestoreIntegrityFailed =>
      'This backup failed its safety check, so it may be damaged or was changed after it was exported. The restore was canceled and your data is unchanged.';

  @override
  String get backupRestoreIncompatibleVersion =>
      'This backup contains items this version of the app can\'t read (it may be from a newer version), so the restore was canceled. Your data is unchanged.';

  @override
  String get backupRestoreMissingAppSection =>
      'This backup doesn\'t include your app settings, themes or dialects, so it can\'t replace your current data. The restore was canceled and your data is unchanged.';

  @override
  String get backupRestoreInvalidFile =>
      'Couldn\'t restore: the file isn\'t a valid backup. Your data is unchanged.';

  @override
  String backupRestoreSkippedProblems(int count) {
    return 'Backup restored with $count problem(s) skipped.';
  }

  @override
  String get backupRestored => 'Backup restored.';

  @override
  String backupRestoreRemovedEventRules(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count event rules were deleted, because the backup doesn\'t have their saved searches.',
      one:
          '1 event rule was deleted, because the backup doesn\'t have its saved search.',
    );
    return '$_temp0';
  }

  @override
  String get backupRestoreFailed => 'Couldn\'t restore the backup. Try again.';

  @override
  String get backupRestoreSettingsFailed =>
      'Your dances and programs were restored, but applying your saved settings failed. Your restored content is safe — you can try applying them again.';

  @override
  String get backupRestoreSettingsRetryAction => 'Try again';

  @override
  String get backupRestoreSettingsRetried => 'Settings applied.';

  @override
  String get backupExportTitle => 'Export a backup';

  @override
  String get backupExportSubtitle =>
      'Save your entire library to a single JSON file you can keep safe or move to another device. It holds your dances, programs, custom fields, dialects, themes and settings.';

  @override
  String get backupExportAction => 'Export';

  @override
  String get backupRestoreTitle => 'Restore from a backup';

  @override
  String get backupRestoreSubtitle =>
      'Replace everything currently in the app with the contents of a backup file. This can\'t be undone.';

  @override
  String get backupRestoreAction => 'Restore';

  @override
  String get backupReminderTitle => 'Backup reminder';

  @override
  String get backupLastBackupNever => 'Last backup: never';

  @override
  String backupLastBackupDate(String date) {
    return 'Last backup: $date';
  }

  @override
  String get backupReminderOff => 'Off';

  @override
  String get backupReminderWeekly => 'Weekly';

  @override
  String get backupReminderMonthly => 'Monthly';

  @override
  String get backupOverdueHint =>
      'It\'s been a while since your last backup — consider exporting one now.';

  @override
  String get backupReminderBannerText =>
      'Your backup is overdue. Export one now to keep your library safe.';

  @override
  String get backupReminderBannerExport => 'Export backup';

  @override
  String get backupReminderBannerNotNow => 'Not now';

  @override
  String get backupRestoreDialogBody =>
      'Restoring replaces everything currently in the app — your collection, programs, dialects, themes, and settings — with the backup\'s contents. This can\'t be undone.';

  @override
  String get backupRestoreDialogSyncNote =>
      'This device is connected to Device Sync. Anything Device Sync carries that was changed after this backup was made, on any device you sync with, comes back from that device at the next sync, including changes made here and already synced. Everything else takes the backup\'s version.';

  @override
  String get backupChooseFileAction => 'Choose file…';

  @override
  String get backupChooseFileFailed =>
      'Couldn\'t read that file. Choose it again, or pick another file.';

  @override
  String get backupPasteJsonLabel => 'Or paste backup JSON';

  @override
  String get backupReplaceAllDataAction => 'Replace all data';

  @override
  String backupFileSummary(String date, int dances, int programs, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      dances,
      locale: localeName,
      other: '$dances dances',
      one: '$dances dance',
    );
    String _temp1 = intl.Intl.pluralLogic(
      programs,
      locale: localeName,
      other: '$programs programs',
      one: '$programs program',
    );
    return 'Backup from $date: $_temp0, $_temp1, $size';
  }

  @override
  String backupFileIntegrityFailed(String size) {
    return 'This file can\'t be restored: it failed its safety check, so it may be damaged or was changed after it was exported ($size). Choose another file.';
  }

  @override
  String backupFileUnreadable(String size) {
    return 'This file can\'t be restored: it isn\'t a backup this app can read ($size). Choose another file.';
  }

  @override
  String get backupFileClearAction => 'Clear';

  @override
  String backupFileTooLarge(String sizeMb, String limitMb) {
    return 'That file is too large to be a Caller\'s Compendium backup ($sizeMb MB; limit $limitMb MB). Your data is unchanged.';
  }

  @override
  String backupExportTooLarge(String sizeMb, String limitMb) {
    return 'Your library is too large to export as a single backup ($sizeMb MB; limit $limitMb MB), so nothing was saved. Your data is unchanged.';
  }

  @override
  String backupExportDiskFull(String neededMb, String freeMb) {
    return 'There isn\'t enough free space to replace this backup ($neededMb MB needed; $freeMb MB free), so nothing was saved. Your earlier backup is unchanged.';
  }

  @override
  String get backupExportInProgress => 'Preparing your backup…';

  @override
  String get backupRestorePreparing => 'Reading the backup…';

  @override
  String backupRestoreProgress(int done, int total) {
    return 'Restoring $done of $total…';
  }

  @override
  String get diagnosticsNoDiagnosticsToExport => 'No diagnostics to export.';

  @override
  String get diagnosticsScrubbedExportUnavailable =>
      'Couldn\'t prepare a safe (scrubbed) export, so nothing was saved. Try again, or use full detail deliberately.';

  @override
  String get diagnosticsLogExported => 'Diagnostics log exported.';

  @override
  String get diagnosticsExportCancelled => 'Export canceled.';

  @override
  String get diagnosticsExportFailed =>
      'Couldn\'t export the diagnostics log. Try again.';

  @override
  String get diagnosticsClearFailed =>
      'Couldn\'t clear the diagnostics log. Try again.';

  @override
  String get diagnosticsClearLogTitle => 'Clear diagnostics log?';

  @override
  String get diagnosticsClearLogBody =>
      'This permanently deletes the local crash log from this device. This can\'t be undone.';

  @override
  String get diagnosticsClearAction => 'Clear';

  @override
  String get diagnosticsLogCleared => 'Diagnostics log cleared.';

  @override
  String get diagnosticsHeader => 'Diagnostics';

  @override
  String get diagnosticsIntro =>
      'When something goes wrong, the app records a technical note to a local log on this device to help diagnose the problem. It is never sent anywhere — there is no telemetry. You can export it to attach to a bug report, or clear it at any time.';

  @override
  String get diagnosticsRecentEntriesHeader => 'Recent entries';

  @override
  String get diagnosticsReadFailedTitle => 'Couldn\'t read the diagnostics log';

  @override
  String get diagnosticsReadFailedSubtitle =>
      'The local log may be inaccessible on this device. You can still try to export or clear it.';

  @override
  String get diagnosticsEmptyTitle => 'No errors recorded';

  @override
  String get diagnosticsEmptySubtitle =>
      'Nothing has been captured on this device.';

  @override
  String get diagnosticsExportHeader => 'Export';

  @override
  String get diagnosticsFullDetailTitle =>
      'Include full detail (may contain your content)';

  @override
  String get diagnosticsFullDetailSubtitle =>
      'Off by default. When off, the export removes your content, file paths, emails, and phone numbers.';

  @override
  String get diagnosticsExportShareLogTitle => 'Export / share log';

  @override
  String get diagnosticsExportShareFullSubtitle =>
      'Shares the full, unredacted log.';

  @override
  String get diagnosticsExportShareScrubbedSubtitle =>
      'Shares a scrubbed copy safe to attach to a bug report.';

  @override
  String get diagnosticsClearLogRowTitle => 'Clear log';

  @override
  String get diagnosticsClearLogRowSubtitle =>
      'Delete the local crash log from this device.';

  @override
  String get crashFallbackTitle => 'Couldn\'t show this part of the app';

  @override
  String get crashFallbackBody =>
      'This part of the app hit an unexpected error. The details were saved to a local diagnostics log (Settings ▸ Diagnostics) that the app never sends anywhere. Go back and try again.';

  @override
  String get crashFallbackCopied => 'Copied';

  @override
  String get crashFallbackCopyDetails => 'Copy details';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonDiscardChangesTitle => 'Discard changes?';

  @override
  String get commonDiscardChangesBody => 'You have unsaved changes.';

  @override
  String get commonKeepEditing => 'Keep editing';

  @override
  String get commonDiscard => 'Discard';

  @override
  String get commonContinue => 'Continue';

  @override
  String get commonUndo => 'Undo';

  @override
  String get commonUndoFailed =>
      'Couldn\'t undo that. Check the result, then try again.';

  @override
  String commonUndoAlsoRestores(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Undo also reverses $count earlier changes.',
      one: 'Undo also reverses 1 earlier change.',
    );
    return '$_temp0';
  }

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonDuplicate => 'Duplicate';

  @override
  String commonDuplicateTitleSuffix(String title) {
    return '$title (copy)';
  }

  @override
  String get commonYes => 'Yes';

  @override
  String get commonNo => 'No';

  @override
  String get commonOk => 'OK';

  @override
  String get commonApply => 'Apply';

  @override
  String get commonCouldntOpenLink => 'Couldn\'t open link';

  @override
  String get commonProgression => 'Progression';

  @override
  String get commonDanceFormContra => 'Contra';

  @override
  String get commonDanceFormEcd => 'English (ECD)';

  @override
  String get commonDanceFormSquare => 'Square';

  @override
  String get commonProgressionNone => 'No progression';

  @override
  String get commonProgressionSingle => 'Single';

  @override
  String get commonProgressionDouble => 'Double';

  @override
  String get commonProgressionTriple => 'Triple';

  @override
  String get commonProgressionQuadruple => 'Quadruple';

  @override
  String get commonProgressionOther => 'Other';

  @override
  String get commonDanceStatusActive => 'Active';

  @override
  String get commonDanceStatusDeprecated => 'Deprecated';

  @override
  String get commonDanceStatusBroken => 'Broken';

  @override
  String get commonDanceStatusDraft => 'Draft';

  @override
  String get commonDanceStatusVariation => 'Variation';

  @override
  String get commonDanceLevelBeginner => 'Beginner';

  @override
  String get commonDanceLevelIntermediate => 'Intermediate';

  @override
  String get commonDanceLevelAdvanced => 'Advanced';

  @override
  String get commonFormationDupleImproper => 'Improper';

  @override
  String get commonFormationProgressedImproper => 'Progressed improper';

  @override
  String get commonFormationReverseProgressionImproper =>
      'Reverse progression improper';

  @override
  String get commonFormationBecketCw => 'Becket (CW)';

  @override
  String get commonFormationBecketCcw => 'Becket (CCW)';

  @override
  String get commonFormationDupleProper => 'Proper';

  @override
  String get commonFormationDupleIndecent => 'Indecent';

  @override
  String get commonFormationTripleMinor => 'Triple minor';

  @override
  String get commonFormationThreeFaceThree => 'Three-face-three';

  @override
  String get commonFormationFourFaceFour => 'Four-face-four';

  @override
  String get commonFormationCircleMixer => 'Circle mixer';

  @override
  String get commonFormationSicilianCircle => 'Sicilian circle';

  @override
  String get commonFormationScatterMixer => 'Scatter mixer';

  @override
  String get commonFormationLongways => 'Longways';

  @override
  String get commonFormationTriplet => 'Triplet';

  @override
  String get commonFormationGrid => 'Grid';

  @override
  String get commonFormationQuadruplet => 'Quadruplet';

  @override
  String get commonFormationOther => 'Other';

  @override
  String commonFormationWithDetail(String shape, String detail) {
    return '$shape — $detail';
  }

  @override
  String get commonFormationDupleMinor => 'Duple minor';

  @override
  String get commonFormationThreeCoupleLongways => 'Three-couple longways';

  @override
  String get commonFormationFourCoupleLongways => 'Four-couple longways';

  @override
  String get commonFormationFiveCoupleLongways => 'Five-couple longways';

  @override
  String get commonFormationSixCoupleLongways => 'Six-couple longways';

  @override
  String get commonFormationCircle => 'Circle';

  @override
  String get commonFormationSquare => 'Square';

  @override
  String get commonFormationTwoCoupleSet => 'Two-couple set';

  @override
  String commonFormationImproperFlag(String shape) {
    return '$shape, improper';
  }

  @override
  String commonFormationWithFact(String formation, String fact) {
    return '$formation, $fact';
  }

  @override
  String commonFormationSetOfCouples(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count couples',
      one: '$count couple',
    );
    return '$_temp0';
  }

  @override
  String commonFormationSetOfTrios(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count trios',
      one: '$count trio',
    );
    return '$_temp0';
  }

  @override
  String commonFormationSetOfPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dancers',
      one: '$count dancer',
    );
    return '$_temp0';
  }

  @override
  String get commonFormationTrios => 'trios';

  @override
  String get commonFormationSingleDancers => 'single dancers';

  @override
  String get commonFormationAsManyAsWill => 'for as many as will';

  @override
  String commonFormationMinorSets(int count) {
    return 'minor sets of $count';
  }

  @override
  String commonFormationCouplesImproper(String couples) {
    return '$couples improper';
  }

  @override
  String commonFormationCouplesNumbered(int number) {
    return '${number}s';
  }

  @override
  String commonFormationCouplesPair(String first, String last) {
    return '$first and $last';
  }

  @override
  String commonFormationFinishing(String order) {
    return 'finishing $order';
  }

  @override
  String get danceEditorMeterLabel => 'Meter';

  @override
  String get danceEditorMusicalKeyLabel => 'Key';

  @override
  String get danceEditorMeterHint => 'e.g. 3/2';

  @override
  String get danceEditorMusicalKeyHint => 'e.g. G minor';

  @override
  String get danceEditorAlternateTitlesLabel => 'Other titles';

  @override
  String get danceEditorAlternateTitlesHelper =>
      'One per line. A title search finds the dance by any of them.';

  @override
  String get danceEditorBarnesReferenceLabel => 'Barnes reference';

  @override
  String get danceEditorBarnesReferenceHint => 'e.g. BIII p. 92, or NiB';

  @override
  String get danceEditorTempoLabel => 'Tempo';

  @override
  String get danceEditorTempoSuffix => 'BPM';

  @override
  String danceEditorTempoOutOfRange(int min, int max) {
    return 'Enter a tempo from $min to $max beats per minute, or leave it empty';
  }

  @override
  String get danceEditorBeatsPerBarLabel => 'Counted in';

  @override
  String get danceEditorBeatsPerBarSuffix => 'beats a bar';

  @override
  String danceEditorBeatsPerBarOutOfRange(int min, int max) {
    return 'Enter a number of beats from $min to $max, or leave it empty to count by the meter';
  }

  @override
  String danceAlsoKnownAs(String titles) {
    return 'Also known as $titles';
  }

  @override
  String get danceAlsoKnownAsSeparator => '; ';

  @override
  String get danceSectionBarnes => 'Barnes books';

  @override
  String danceAuthorsWithYear(String names, String year) {
    return '$names ($year)';
  }

  @override
  String danceComposedYear(String year) {
    return 'Composed $year';
  }

  @override
  String danceInterpretedBy(String names) {
    return 'Interpreted by $names';
  }

  @override
  String danceInterpretedByWithYear(String names, String year) {
    return 'Interpreted by $names ($year)';
  }

  @override
  String danceInterpretedYear(String year) {
    return 'Interpreted $year';
  }

  @override
  String danceBarnesValue(String reference) {
    return 'Barnes: $reference';
  }

  @override
  String danceTempoValue(int bpm) {
    return 'Tempo: $bpm BPM';
  }

  @override
  String danceCountedInValue(int beats) {
    return 'Counted in $beats';
  }

  @override
  String danceMeterValue(String meter) {
    return 'Meter: $meter';
  }

  @override
  String danceMusicalKeyValue(String key) {
    return 'Key: $key';
  }

  @override
  String get commonMixedLevel => 'Mixed level';

  @override
  String get commonMixer => 'Mixer';

  @override
  String commonShowDancesTaggedTooltip(String tagName) {
    return 'Add \"$tagName\" to the Collection filters';
  }

  @override
  String commonDeletedSnack(String title) {
    return '\"$title\" deleted.';
  }

  @override
  String get commonCantBeUndone => 'This can\'t be undone.';

  @override
  String get importGapMessage =>
      'Couldn\'t recognize this call — kept exactly as written as an unrecognized figure.';

  @override
  String get importGapDialogTitle => 'Unrecognized figure';

  @override
  String get importGapSemanticLabel =>
      'Unrecognized figure. Kept exactly as written.';

  @override
  String get collectionScreenTitle => 'Collection';

  @override
  String get collectionNewDance => 'New dance';

  @override
  String get collectionSelectDancesTooltip => 'Select dances';

  @override
  String get collectionRowDisplayMenuItem => 'Row display…';

  @override
  String get collectionManageCustomFieldsTooltip => 'Manage custom fields';

  @override
  String get collectionRecentlyDeletedTooltip => 'Recently deleted';

  @override
  String collectionSortByTooltip(String sortLabel) {
    return 'Sort by ($sortLabel)';
  }

  @override
  String get collectionSortRelevance => 'Best match';

  @override
  String get collectionSortTitle => 'Title';

  @override
  String get collectionSortAuthor => 'Author';

  @override
  String get collectionSortRecentlyAdded => 'Recently added';

  @override
  String get collectionSortLastCalled => 'Last called';

  @override
  String get collectionSortAscendingTooltip => 'Ascending (tap for descending)';

  @override
  String get collectionSortDescendingTooltip =>
      'Descending (tap for ascending)';

  @override
  String get collectionGroupByCategoryTooltip => 'Group by category';

  @override
  String collectionGroupByCategoryActiveTooltip(String tag) {
    return 'Grouped by $tag';
  }

  @override
  String get collectionGroupByNone => 'No grouping';

  @override
  String get collectionGroupByHeader => 'Category';

  @override
  String get collectionGroupOther => 'Other';

  @override
  String collectionGroupSectionSemantics(String label, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dances',
      one: '1 dance',
    );
    return '$label, $_temp0';
  }

  @override
  String collectionGroupSectionSelectedSemantics(
    String label,
    int count,
    int selected,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dances',
      one: '1 dance',
    );
    return '$label, $_temp0, $selected selected';
  }

  @override
  String get collectionExitSelectionTooltip => 'Exit selection';

  @override
  String collectionSelectedCount(int count) {
    return '$count selected';
  }

  @override
  String collectionSelectAllTooltip(int count) {
    return 'Select all $count';
  }

  @override
  String collectionDeselectAllTooltip(int count) {
    return 'Deselect all $count';
  }

  @override
  String collectionSelectionNotShown(int selected, int hidden) {
    return '$selected selected ($hidden not shown)';
  }

  @override
  String get collectionDeselectNotShown => 'Deselect those not shown';

  @override
  String get collectionAddTags => 'Add tags';

  @override
  String get collectionRemoveTags => 'Remove tags';

  @override
  String get collectionSetLevel => 'Set level';

  @override
  String get collectionSearchFieldLabel => 'Search dances';

  @override
  String get collectionSearchFieldHint =>
      'Search titles, authors, figures, notes…';

  @override
  String get collectionSearchScopeLabel => 'Search in';

  @override
  String get collectionSearchScopeOmni => 'All fields';

  @override
  String get collectionSearchScopeTitle => 'Title';

  @override
  String get collectionSearchScopeAuthor => 'Author';

  @override
  String get collectionSearchScopeFigure => 'Figure';

  @override
  String get collectionClearSearchTooltip =>
      'Clear text, filters, By phrase and Advanced';

  @override
  String get collectionLoadError =>
      'Couldn\'t load the collection. Nothing was changed. Try again.';

  @override
  String collectionDuplicatedSnack(String title) {
    return 'Duplicated as \"$title\".';
  }

  @override
  String get collectionEmptyBody =>
      'Add or import a dance to get started — or turn on Online search above to import from an online source.';

  @override
  String get collectionEmptyTitle => 'Your collection is empty';

  @override
  String get collectionImportCardTitle => 'Bring your dances in';

  @override
  String get collectionImportCardBody =>
      'Import dances you already have, or write your first one. \"The Baby Rose\" is here as a sample to look around with.';

  @override
  String get collectionBrowsePublishedCollections =>
      'Browse published collections';

  @override
  String get collectionFiltersTitle => 'Filters';

  @override
  String collectionFiltersActive(int count) {
    return 'Filters ($count active)';
  }

  @override
  String get collectionByPhraseTitle => 'By phrase';

  @override
  String collectionByPhraseActive(int count) {
    return 'By phrase ($count active)';
  }

  @override
  String get collectionAdvancedTitle => 'Advanced';

  @override
  String get collectionAdvancedActive => 'Advanced (on)';

  @override
  String searchToolActiveCount(String tool, int count) {
    return '$tool · $count';
  }

  @override
  String searchCriterionLabel(String facet, String value) {
    return '$facet: $value';
  }

  @override
  String searchCriterionRemove(String criterion) {
    return 'Remove $criterion';
  }

  @override
  String searchCriteriaMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count more',
    );
    return '$_temp0';
  }

  @override
  String searchCriteriaMoreSemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more not shown. Show them',
      one: '1 more not shown. Show it',
    );
    return '$_temp0';
  }

  @override
  String get searchCriteriaAdvancedSemantics =>
      'Advanced search is on. Edit it';

  @override
  String get searchCriteriaByPhraseSemantics =>
      'By phrase search is on. Edit it';

  @override
  String get searchCriterionTag => 'Tag';

  @override
  String get searchCriterionTune => 'Tune';

  @override
  String searchCriterionTempoRange(int min, int max) {
    return '$min–$max BPM';
  }

  @override
  String searchCriterionTempoAtLeast(int min) {
    return '$min BPM or faster';
  }

  @override
  String searchCriterionTempoAtMost(int max) {
    return '$max BPM or slower';
  }

  @override
  String searchCriterionOpValue(String op, String value) {
    return '$op $value';
  }

  @override
  String searchCriterionNumberRange(String lo, String hi) {
    return '$lo–$hi';
  }

  @override
  String searchCriterionRemoved(String criterion) {
    return '$criterion removed';
  }

  @override
  String searchCriterionRatingSpoken(int min) {
    String _temp0 = intl.Intl.pluralLogic(
      min,
      locale: localeName,
      other: 'at least $min stars',
      one: 'at least 1 star',
    );
    return '$_temp0';
  }

  @override
  String searchCriterionTempoRangeSpoken(int min, int max) {
    return '$min to $max BPM';
  }

  @override
  String searchCriterionNumberRangeSpoken(String lo, String hi) {
    return '$lo to $hi';
  }

  @override
  String searchCriterionLessThan(String value) {
    return 'less than $value';
  }

  @override
  String searchCriterionGreaterThan(String value) {
    return 'greater than $value';
  }

  @override
  String searchCriterionEqualTo(String value) {
    return 'equal to $value';
  }

  @override
  String collectionDanceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dances',
      one: '1 dance',
    );
    return '$_temp0';
  }

  @override
  String get collectionSearchError =>
      'Couldn\'t run the search. Nothing was changed. Try again.';

  @override
  String collectionSavedNotInResults(String title) {
    return 'Not in these results: $title. Your search or filters leave it out.';
  }

  @override
  String get collectionNoResults => 'No dances match your search.';

  @override
  String get collectionBatchNoChanges => 'No changes';

  @override
  String collectionBatchTagged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tagged $count dances',
      one: 'Tagged 1 dance',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchUntagged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Removed tags from $count dances',
      one: 'Removed tags from 1 dance',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchLevelSet(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Set level on $count dances',
      one: 'Set level on 1 dance',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchLevelCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cleared level on $count dances',
      one: 'Cleared level on 1 dance',
    );
    return '$_temp0';
  }

  @override
  String get collectionBatchMore => 'More batch actions';

  @override
  String get collectionSetRating => 'Set rating';

  @override
  String get collectionSetStatus => 'Set status';

  @override
  String get collectionAddTunes => 'Add tunes';

  @override
  String get collectionClearTunes => 'Clear tunes';

  @override
  String get collectionEditCustomField => 'Edit custom field';

  @override
  String collectionBatchRatingSet(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Set rating on $count dances',
      one: 'Set rating on 1 dance',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchRatingCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cleared rating on $count dances',
      one: 'Cleared rating on 1 dance',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchStatusSet(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Set status on $count dances',
      one: 'Set status on 1 dance',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchTunesAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Added tunes to $count dances',
      one: 'Added tunes to 1 dance',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchTunesCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cleared tunes from $count dances',
      one: 'Cleared tunes from 1 dance',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchCustomFieldSet(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Updated field on $count dances',
      one: 'Updated field on 1 dance',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchCustomFieldCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cleared field on $count dances',
      one: 'Cleared field on 1 dance',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Deleted $count dances',
      one: 'Deleted 1 dance',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchDeletedAnnouncement(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Deleted $count dances. Restore them from Recently deleted.',
      one: 'Deleted 1 dance. Restore it from Recently deleted.',
    );
    return '$_temp0';
  }

  @override
  String collectionSelectDanceLabel(String title) {
    return 'Select $title';
  }

  @override
  String collectionCalledBadge(int count) {
    return '×$count';
  }

  @override
  String collectionCalledBadgeSemantic(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count counted appearances',
      one: '1 counted appearance',
    );
    return '$_temp0';
  }

  @override
  String collectionRatingSemantic(int rating) {
    return 'Rating: $rating of 5 stars';
  }

  @override
  String collectionRowActionsSemantic(String title) {
    return 'Actions for $title';
  }

  @override
  String get collectionSplitEmptyTitle => 'Select a dance';

  @override
  String get collectionSplitEmptySubtitle =>
      'Choose a dance from the list to view its details.';

  @override
  String get collectionFacetType => 'Type';

  @override
  String get collectionFacetFormation => 'Formation';

  @override
  String get collectionFacetStatus => 'Status';

  @override
  String get collectionFacetCallStatus => 'Calling history';

  @override
  String get collectionFacetCalled => 'Called';

  @override
  String get collectionFacetNotCalled => 'Not called';

  @override
  String get collectionFacetHistoryInert => 'Applies with Called or Not called';

  @override
  String get collectionFacetVenue => 'At venue';

  @override
  String get collectionFacetVenueAny => 'Any venue';

  @override
  String get collectionFacetVenueUnnamed => 'Unnamed venue';

  @override
  String get collectionFacetVenueClear => 'Clear venue';

  @override
  String get collectionFacetVenueSheetTitle => 'Venue';

  @override
  String collectionFacetVenuePrograms(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programs',
      one: '1 program',
    );
    return '$_temp0';
  }

  @override
  String get collectionFacetVenueTyped => 'typed';

  @override
  String get collectionFacetWithin => 'Within';

  @override
  String get collectionFacetWithinAnyTime => 'Any time';

  @override
  String get collectionFacetWithinNever => 'Never called';

  @override
  String collectionFacetWithinMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count months',
      one: '1 month',
    );
    return '$_temp0';
  }

  @override
  String collectionFacetWithinMonthsSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count months, saved',
      one: '1 month, saved',
    );
    return '$_temp0';
  }

  @override
  String get collectionFacetWithinSince => 'Since a date…';

  @override
  String collectionFacetWithinSinceDate(String date) {
    return 'Since $date';
  }

  @override
  String get collectionFacetLevel => 'Level';

  @override
  String get collectionFacetMinRating => 'Minimum rating';

  @override
  String collectionFacetMinRatingChip(int min) {
    return '≥$min★';
  }

  @override
  String get collectionFacetTags => 'Tags';

  @override
  String get collectionFacetUntagged => 'Untagged';

  @override
  String get collectionFacetTagsMatchLabel => 'Match tags';

  @override
  String get collectionFacetTagsMatchAll => 'All tags';

  @override
  String get collectionFacetTagsMatchAllTooltip =>
      'Show dances that have every selected tag';

  @override
  String get collectionFacetTagsMatchAny => 'Any tag';

  @override
  String get collectionFacetTagsMatchAnyTooltip =>
      'Show dances that have at least one selected tag';

  @override
  String get collectionFacetMeter => 'Meter';

  @override
  String get collectionFacetMusicalKey => 'Key';

  @override
  String get collectionFacetTempo => 'Tempo';

  @override
  String get collectionFacetSource => 'Source';

  @override
  String get collectionFacetAuthor => 'Author';

  @override
  String get collectionFacetNone =>
      'No filters available for this collection yet.';

  @override
  String get collectionFacetAllHidden =>
      'All filters are hidden. You can show them again in Settings ▸ Collection.';

  @override
  String get collectionFacetMissingValue => 'Not in your library';

  @override
  String get collectionFacetStaleFields => 'Deleted or changed custom fields';

  @override
  String collectionFacetStaleFieldValue(String field, String value) {
    return '$field: $value';
  }

  @override
  String get collectionFacetClear => 'Clear filters';

  @override
  String collectionFacetRemoveAuthor(String name) {
    return 'Remove $name';
  }

  @override
  String get collectionFacetAuthorSearchHint => 'Search authors…';

  @override
  String get collectionFacetTunes => 'Tunes';

  @override
  String get collectionFacetTunesSearchHint => 'Search or add a tune…';

  @override
  String collectionFacetAddTune(String name) {
    return 'Add \"$name\"';
  }

  @override
  String collectionFacetRemoveTune(String name) {
    return 'Remove $name';
  }

  @override
  String get collectionFacetOpContains => 'contains';

  @override
  String get collectionFacetOpEquals => 'equals';

  @override
  String collectionFacetTextHint(String label) {
    return 'Filter by $label…';
  }

  @override
  String get collectionFacetTextClearTooltip => 'Clear filter';

  @override
  String get collectionFacetNumOpEq => '=';

  @override
  String get collectionFacetNumOpLt => '<';

  @override
  String get collectionFacetNumOpGt => '>';

  @override
  String get collectionFacetNumOpBetween => 'between';

  @override
  String get collectionFacetNumFrom => 'From';

  @override
  String get collectionFacetNumValue => 'Value';

  @override
  String get collectionFacetNumTo => 'To';

  @override
  String get collectionByPhraseOrdinalFirst => 'first phrase';

  @override
  String get collectionByPhraseOrdinalSecond => 'second phrase';

  @override
  String get collectionByPhraseOrdinalThird => 'third phrase';

  @override
  String get collectionByPhraseOrdinalFourth => 'fourth phrase';

  @override
  String collectionByPhraseOrdinalN(int number) {
    return 'phrase $number';
  }

  @override
  String collectionByPhraseCaption(String ordinal, String label) {
    return '$ordinal (usually $label)';
  }

  @override
  String get collectionByPhraseContains => 'Contains';

  @override
  String get collectionByPhraseMustNotContain => 'Must not contain';

  @override
  String collectionByPhraseFieldMatch(String caption) {
    return 'Contains, $caption';
  }

  @override
  String collectionByPhraseFieldExclude(String caption) {
    return 'Must not contain, $caption';
  }

  @override
  String collectionByPhraseRemoveMove(String move, String field) {
    return 'Remove $move from $field';
  }

  @override
  String get collectionQueryMatchLabel => 'Match';

  @override
  String get collectionQueryGroupAll => 'All of';

  @override
  String get collectionQueryGroupAny => 'Any of';

  @override
  String get collectionQueryGroupNone => 'None of';

  @override
  String get collectionQueryTheseConditions => 'these conditions';

  @override
  String get collectionQueryRemoveGroup => 'Remove group';

  @override
  String get collectionQueryEmptyGroup => 'No conditions yet — add one below.';

  @override
  String get collectionQueryAddCondition => 'Add a condition';

  @override
  String get collectionQueryHasFigure => 'Has figure';

  @override
  String get collectionQueryHasTag => 'Has tag';

  @override
  String collectionQueryHasTagUnavailable(String source) {
    return 'Has tag (not available on $source)';
  }

  @override
  String get collectionQueryAnyFigure => 'Any figure';

  @override
  String get collectionQueryTagLabel => 'Tag';

  @override
  String get collectionQueryTagHint => 'Choose a tag';

  @override
  String get collectionQueryRemoveTag => 'Remove tag';

  @override
  String get collectionQuerySequenceThen => 'Sequence (then)';

  @override
  String get collectionQueryConditionGroup => 'Condition group';

  @override
  String get collectionQueryAddButton => 'Add';

  @override
  String get collectionQueryRemoveFigure => 'Remove figure';

  @override
  String get collectionQueryThenFirst => 'First';

  @override
  String get collectionQueryThenConnector => 'then';

  @override
  String get collectionQueryThenNext => 'Next';

  @override
  String get collectionQueryRemoveSequence => 'Remove sequence';

  @override
  String get collectionQueryGroupFigures => 'Group figures';

  @override
  String get collectionQueryFigureGroupMatch => 'Figure group match';

  @override
  String get collectionQueryOfTheseFigures => 'of these figures';

  @override
  String get collectionQuerySingleFigure => 'Single figure';

  @override
  String get collectionQueryAddFigure => 'Add figure';

  @override
  String get collectionQueryRemoveFigureGroup => 'Remove figure group';

  @override
  String get collectionQueryMoveLabel => 'Move';

  @override
  String get collectionQueryMoveHint => 'e.g. swing';

  @override
  String get collectionQuerySectionLabel => 'Section';

  @override
  String get collectionQueryAnySection => 'Any section';

  @override
  String collectionQueryAnyParam(String param) {
    return 'Any $param';
  }

  @override
  String collectionQueryParamNotOffered(String param, String value) {
    return '$param: $value (not offered)';
  }

  @override
  String get collectionBatchLevelUnspecified => 'Unspecified (clear)';

  @override
  String get collectionBatchLevelConfirm => 'Set';

  @override
  String get collectionBatchTagEmptyAdd => 'No tags yet. Create one below.';

  @override
  String get collectionBatchTagEmptyRemove =>
      'The selected dances have no tags to remove.';

  @override
  String get collectionCreateTagLabel => 'Create a tag';

  @override
  String get collectionCreateTagButton => 'Create tag';

  @override
  String get collectionBatchApplyError =>
      'Couldn\'t apply the batch changes. Try again.';

  @override
  String get collectionBatchTagAddConfirm => 'Add';

  @override
  String get collectionBatchTagRemoveConfirm => 'Remove';

  @override
  String collectionBatchRatingStars(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stars',
      one: '1 star',
    );
    return '$_temp0';
  }

  @override
  String get collectionBatchRatingUnrated => 'Unrated (clear)';

  @override
  String get collectionBatchRatingConfirm => 'Set';

  @override
  String get collectionBatchStatusConfirm => 'Set';

  @override
  String get collectionBatchTunesFieldLabel => 'Add a tune';

  @override
  String get collectionBatchTunesAddButton => 'Add tune to list';

  @override
  String get collectionBatchTunesEmpty =>
      'Type a tune name and add it to the list.';

  @override
  String collectionBatchTunesRemove(String tune) {
    return 'Remove $tune from list';
  }

  @override
  String get collectionBatchTunesConfirm => 'Add';

  @override
  String get collectionBatchClearTunesConfirmTitle => 'Clear tunes?';

  @override
  String get collectionBatchClearTunesConfirmBody =>
      'This removes all tunes from the selected dances. You can undo it afterwards.';

  @override
  String get collectionBatchClearTunesConfirmButton => 'Clear tunes';

  @override
  String get collectionBatchCustomFieldKeyLabel => 'Field';

  @override
  String get collectionBatchCustomFieldClearOption => 'Clear this field';

  @override
  String get collectionBatchCustomFieldEmpty =>
      'No custom fields are defined yet.';

  @override
  String get collectionBatchCustomFieldNumberInvalid => 'Enter a number';

  @override
  String get collectionBatchCustomFieldConfirm => 'Apply';

  @override
  String get danceFiguresEmpty => 'No figures yet.';

  @override
  String danceFigureBeats(int beats) {
    String _temp0 = intl.Intl.pluralLogic(
      beats,
      locale: localeName,
      other: '$beats beats',
      one: '1 beat',
    );
    return '$_temp0';
  }

  @override
  String danceFigureNotCounted(String count) {
    return '$count, not counted';
  }

  @override
  String exportNamedPhrases(String order, String bars) {
    return '$order ($bars)';
  }

  @override
  String exportPhrasesOfBars(int phrases, String bars) {
    String _temp0 = intl.Intl.pluralLogic(
      phrases,
      locale: localeName,
      other: '$phrases phrases',
      one: '1 phrase',
    );
    return '$_temp0 of $bars';
  }

  @override
  String exportBarsOfBeats(String bars, int beats) {
    String _temp0 = intl.Intl.pluralLogic(
      beats,
      locale: localeName,
      other: '$beats beats',
      one: '1 beat',
    );
    return '$bars of $_temp0';
  }

  @override
  String get exportNamedPhraseSeparator => ', ';

  @override
  String get exportLabelSeparator => ': ';

  @override
  String danceFigureBars(String bars, int halfBars, int wholeBars) {
    String _temp0 = intl.Intl.pluralLogic(
      halfBars,
      locale: localeName,
      other: '$bars bars',
      two: '$bars bar',
      one: '$bars bar',
    );
    return '$_temp0';
  }

  @override
  String danceFigureCountParenthesized(int beats) {
    return '($beats)';
  }

  @override
  String danceFigureBarRange(int first, int last) {
    return '$first–$last';
  }

  @override
  String danceFigureBarRangeSemantic(int first, int last) {
    return 'bars $first to $last';
  }

  @override
  String danceFigureBarSemantic(int bar) {
    return 'bar $bar';
  }

  @override
  String get danceEditorBarsLabel => 'Bars';

  @override
  String get danceEditorStepUntimed => 'No timing of its own';

  @override
  String danceEditorBarsRangeError(int max) {
    return 'Enter whole or half bars, up to $max';
  }

  @override
  String danceEditorBarsSpanRangeError(String min, int max) {
    return 'Enter from $min to $max bars';
  }

  @override
  String danceEditorHalfBarRefused(int beatsPerBar) {
    return 'Whole bars only, with $beatsPerBar beats to the bar';
  }

  @override
  String danceEditorMeterFigureBarsKept(int beatsPerBar) {
    String _temp0 = intl.Intl.pluralLogic(
      beatsPerBar,
      locale: localeName,
      other: '$beatsPerBar beats',
      one: '1 beat',
    );
    return 'Figure counts changed so each figure keeps its bars, now with $_temp0 to the bar.';
  }

  @override
  String danceEditorMeterFigureBarsNotKept(int beatsPerBar) {
    String _temp0 = intl.Intl.pluralLogic(
      beatsPerBar,
      locale: localeName,
      other: '$beatsPerBar beats',
      one: '1 beat',
    );
    return 'Figure counts not changed: not every figure could keep its bars exactly, so they now read in bars of $_temp0. Check them.';
  }

  @override
  String get danceEditorPhraseFigureBarsKept =>
      'Figure counts changed so each figure keeps its bars.';

  @override
  String get danceEditorPhraseFigureBarsNotKept =>
      'Figure counts not changed: not every figure could keep its bars exactly, so they now read in each phrase\'s bars. Check them.';

  @override
  String get danceEditorSequenceSpanLabel => 'Bars for all';

  @override
  String get danceEditorSequenceSpanEmptyHelp =>
      'Leave empty to add up the steps\' bars, or give the bars the whole sequence takes, as in \"A, B and C in bars 1–4\".';

  @override
  String get danceEditorSequenceSpanHelp =>
      'The steps share these bars, and each may leave its own bars empty.';

  @override
  String danceEditorSequenceSpanMismatch(String steps, String span) {
    return 'The steps take $steps, but the sequence takes $span.';
  }

  @override
  String danceEditorSequenceSpanNoRoom(String steps, String span) {
    return 'The steps with bars of their own take $steps of the sequence\'s $span, leaving none for the rest.';
  }

  @override
  String get danceEditorSequenceSpanBeatsLabel => 'Beats for all';

  @override
  String get danceEditorSequenceSpanBeatsEmptyHelp =>
      'Leave empty to add up the steps\' beats, or give the beats the whole sequence takes, as in \"forward again and swing (8)\".';

  @override
  String get danceEditorSequenceSpanBeatsHelp =>
      'The steps share these beats, and each may leave its own beats empty.';

  @override
  String danceEditorSequenceSpanBeatsNoRoom(String steps, String span) {
    return 'The steps with beats of their own take $steps of the sequence\'s $span, leaving none for the rest.';
  }

  @override
  String danceEditorSequenceOverPhraseTimed(String length, String limit) {
    return 'This sequence is $length, longer than its phrase ($limit).';
  }

  @override
  String get danceFigureProgressionSemantic => 'progression';

  @override
  String danceFigureNote(String note) {
    return 'note: $note';
  }

  @override
  String get danceScreenTitle => 'Dance';

  @override
  String get danceNotFound => 'Dance not found.';

  @override
  String get danceLoadError =>
      'Couldn\'t load this dance. Nothing was changed. Try again.';

  @override
  String get danceEditFab => 'Edit';

  @override
  String get danceDuplicateTooltip => 'Duplicate dance';

  @override
  String get danceDeleteTooltip => 'Delete dance';

  @override
  String get danceMoreActions => 'More actions';

  @override
  String danceDialectMenuHeading(String danceType) {
    return 'Dialect for every $danceType dance';
  }

  @override
  String get danceManageDialects => 'Manage dialects…';

  @override
  String get programsMoreActions => 'More actions';

  @override
  String get programsFormMatchLabel => 'Match types';

  @override
  String get programsFormMatchOnly => 'Only';

  @override
  String get programsFormMatchOnlyTooltip =>
      'Programs of only the chosen types';

  @override
  String get programsFormMatchIncludes => 'Includes';

  @override
  String get programsFormMatchIncludesTooltip =>
      'Programs that have the chosen type';

  @override
  String get danceSectionFigures => 'Figures';

  @override
  String get danceSectionCallingNotes => 'Calling notes';

  @override
  String get danceSectionWalkthrough => 'Walkthrough';

  @override
  String get danceFiguresUnreadable => 'These figures can\'t be read.';

  @override
  String get danceTunesUnreadable => 'These tunes can\'t be read.';

  @override
  String get danceUnreadableReassurance =>
      'Nothing has been deleted. What was saved is kept exactly as it is, and editing anything else about this dance will not replace it.';

  @override
  String get danceEditorFiguresUnreadable =>
      'The saved figures can\'t be read, so they are not shown here. They are kept as they are unless you add figures yourself.';

  @override
  String get danceEditorTunesUnreadable =>
      'The saved tunes can\'t be read, so they are not shown here. They are kept as they are unless you add tunes of your own.';

  @override
  String get danceListUnreadableBadge => 'Can\'t be read';

  @override
  String danceRowMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count more',
    );
    return '$_temp0';
  }

  @override
  String danceRowMoreSemantics(int count, String title, String hidden) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show $count more for $title: $hidden',
      one: 'Show 1 more for $title: $hidden',
    );
    return '$_temp0';
  }

  @override
  String get danceRowShowLess => 'Show less';

  @override
  String danceRowShowLessSemantics(String title) {
    return 'Show fewer details for $title';
  }

  @override
  String get danceSectionTunes => 'Tunes';

  @override
  String get danceSectionLinks => 'Links';

  @override
  String danceSectionLinksFolded(int count) {
    return 'Links ($count)';
  }

  @override
  String get danceMissingRelated => '(missing dance)';

  @override
  String get danceSectionPublishedSources => 'Published sources';

  @override
  String get danceSectionCustomFields => 'Custom fields';

  @override
  String get danceSectionCallingHistory => 'Calling history';

  @override
  String callingHistoryEventDate(String date) {
    return 'Event date: $date';
  }

  @override
  String callingHistoryMarkedDate(String date) {
    return 'Marked date: $date';
  }

  @override
  String callingHistoryEditedDate(String date) {
    return 'Program last edited: $date';
  }

  @override
  String get callingHistoryAbout => 'About calling history';

  @override
  String get callingHistorySettings => 'Calling history settings';

  @override
  String get callingHistoryCountMeaning =>
      '×N counts included program slots, not confirmed performances. The same dance can count more than once in one program.';

  @override
  String get callingHistoryDateMeaning =>
      'Dates show the event day first, otherwise the marked day, otherwise the program\'s last edit. An absent mark does not mean the dance was not performed.';

  @override
  String get callingHistoryRequireMarksHelp =>
      'To count only marked slots, turn on Require \"mark performed\" for calling history. This changes inclusion; it does not add or remove marks.';

  @override
  String get callingHistoryRequireMarksOnHelp =>
      'Require \"mark performed\" for calling history is on, so only marked slots count. This changes inclusion; it does not add or remove marks.';

  @override
  String get callingHistoryPrimaryRule =>
      'Primary slots count without a performed mark; alternates count only when marked.';

  @override
  String get callingHistoryMarkedRule => 'Only slots marked performed count.';

  @override
  String get callingHistoryEventRequired => 'An event date is required.';

  @override
  String get callingHistoryEventOptional => 'An event date is not required.';

  @override
  String get callingHistoryAllCallers => 'Caller scope: all callers.';

  @override
  String callingHistoryNamedCaller(String caller) {
    return 'Caller scope: $caller and unattributed programs.';
  }

  @override
  String get callingHistoryConfiguredCaller =>
      'Caller scope follows Calling history settings.';

  @override
  String callingHistoryPolicy(
    String inclusion,
    String eventGate,
    String callerScope,
  ) {
    return '$inclusion $eventGate $callerScope';
  }

  @override
  String callingHistoryBadgeExplanation(String countLabel, String policy) {
    return '$countLabel. $policy See About calling history in the dance\'s detail view.';
  }

  @override
  String get danceCallingHistoryEmpty => 'Not yet included in any program.';

  @override
  String danceCallingHistoryNoneCounts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'In $count programs, but none of them counts under your calling history settings.',
      one:
          'In 1 program, but it doesn\'t count under your calling history settings.',
    );
    return '$_temp0 About calling history explains why.';
  }

  @override
  String get danceCallingHistoryError =>
      'Couldn\'t load the calling history. Nothing was changed. Try again.';

  @override
  String danceVenueCallCount(int count, String venue) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Called $count times at $venue',
      one: 'Called 1 time at $venue',
    );
    return '$_temp0';
  }

  @override
  String get danceShowCanonicalTerms => 'Show canonical terms';

  @override
  String get danceCanonicalToggleLabel => 'Canonical';

  @override
  String get danceRoleTermsOverrideNote =>
      'Shown with larks and robins: the author has asked that this dance only ever be called with those role terms, so your dialect\'s role terms are not used here.';

  @override
  String danceProvenanceVia(String source) {
    return 'via $source';
  }

  @override
  String get danceProvenanceSourceManual => 'manual entry';

  @override
  String get danceProvenanceFromManual => 'manual entry';

  @override
  String get danceProvenanceViaPublishedCollection => 'a published collection';

  @override
  String get danceProvenanceSourceJson => 'JSON import';

  @override
  String get danceLinkKindVideo => 'video';

  @override
  String get danceLinkKindSource => 'source link';

  @override
  String get danceLinkKindLink => 'link';

  @override
  String danceOpenLinkSemantic(String kind, String display) {
    return 'Open $kind: $display';
  }

  @override
  String danceOpenProgramSemantic(String title, String details) {
    return 'Open program: $title, $details';
  }

  @override
  String danceHalfStatsFirstHalf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Called $count times in the first half',
      one: 'Called 1 time in the first half',
    );
    return '$_temp0';
  }

  @override
  String danceHalfStatsSecondHalf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times in the second half',
      one: '1 time in the second half',
    );
    return '$_temp0';
  }

  @override
  String danceHalfStatsOpened(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'opened the first half $count times',
      one: 'opened the first half 1 time',
    );
    return '$_temp0';
  }

  @override
  String danceHalfStatsClosed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'closed the evening (last dance of the second half) $count times',
      one: 'closed the evening (last dance of the second half) 1 time',
    );
    return '$_temp0';
  }

  @override
  String danceHalfStatsSemanticLabel(String description) {
    return 'Half breakdown: $description';
  }

  @override
  String get danceSourceUnknown => '(unknown source)';

  @override
  String danceSourcePage(String page) {
    return 'p. $page';
  }

  @override
  String danceSourceNumber(String number) {
    return 'no. $number';
  }

  @override
  String danceOpenSourceLinkSemantic(String title) {
    return 'Open source link: $title';
  }

  @override
  String danceSourceSemanticPrefix(String title) {
    return 'Source: $title';
  }

  @override
  String danceOpenDanceCrossRefSemantic(String title) {
    return 'Open dance: $title';
  }

  @override
  String get commonAddToProgram => 'Add to program';

  @override
  String get programsEmptyTitle => 'No programs yet';

  @override
  String get programsAddToProgramEmptyBody =>
      'Create a program to start building a set list.';

  @override
  String get programsCreateWithDance => 'Create a new program with this dance';

  @override
  String programsAddDanceToProgramSemantic(
    String danceTitle,
    String programTitle,
    String details,
  ) {
    return 'Add \"$danceTitle\" to $programTitle, $details';
  }

  @override
  String get programsDanceInThisProgram => 'In this program';

  @override
  String programsDanceInThisProgramCount(int count) {
    return 'In this program ×$count';
  }

  @override
  String get programsAddAgainTitle => 'Already in this program';

  @override
  String programsAddAgainBody(
    String danceTitle,
    String programTitle,
    int count,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '\"$danceTitle\" is already in \"$programTitle\" $count times. Add it again?',
      one: '\"$danceTitle\" is already in \"$programTitle\". Add it again?',
    );
    return '$_temp0';
  }

  @override
  String programsSlotRepeated(int count, String slots) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Also in slots $slots',
      one: 'Also in slot $slots',
    );
    return '$_temp0';
  }

  @override
  String get programsSlotRepeatedElsewhere => 'Also elsewhere in this program';

  @override
  String get programsAddAgain => 'Add again';

  @override
  String get programsAddToProgramSearchHint => 'Search programs';

  @override
  String get programsAddToProgramSearchClear => 'Clear search';

  @override
  String get programsAddToProgramNoMatches => 'No programs match your search.';

  @override
  String programsAddToProgramPerformedGroup(int count) {
    return 'Performed ($count)';
  }

  @override
  String programsAddedToProgramSnack(String danceTitle, String programTitle) {
    return 'Added \"$danceTitle\" to $programTitle.';
  }

  @override
  String get programsNewProgram => 'New program';

  @override
  String programsCreatedProgramSnack(String programTitle, String danceTitle) {
    return 'Created \"$programTitle\" with \"$danceTitle\".';
  }

  @override
  String get dancePerformTooltip => 'Perform this dance';

  @override
  String get performDialectScope => 'This performance only';

  @override
  String performDialectSwitchTooltip(String dialect, String form) {
    return 'Switch dialect: $dialect. $form. This performance only.';
  }

  @override
  String get commonSwitchDialectTooltip => 'Switch dialect';

  @override
  String get programsStatusDraft => 'Draft';

  @override
  String get programsStatusFinalized => 'Finalized';

  @override
  String get programsStatusPerformed => 'Performed';

  @override
  String get programsNoLongerExists => 'This program no longer exists.';

  @override
  String get programsUntitledDanceFallback => 'dance';

  @override
  String programsAddedDanceSnack(String title) {
    return 'Added \"$title\".';
  }

  @override
  String programsAddedDanceAnnounce(String title) {
    return 'Added $title to program.';
  }

  @override
  String get programsAddedNoteAnnounce => 'Added note to program.';

  @override
  String get programsAddedBreakAnnounce => 'Added break to program.';

  @override
  String get programsMarkedAllPerformed => 'Marked all dances performed.';

  @override
  String get programsMarkedAllPerformedExceptAlternates =>
      'Marked all dances performed except alternates. Mark an alternate yourself if you called it.';

  @override
  String get programsMarkedAllPerformedSetStatus =>
      'Marked all dances performed and set the status to Performed.';

  @override
  String get programsMarkedAllPerformedExceptAlternatesSetStatus =>
      'Marked all dances performed except alternates, and set the status to Performed. Mark an alternate yourself if you called it.';

  @override
  String programsSavedSnack(String title) {
    return '\"$title\" saved.';
  }

  @override
  String get programsSaveError =>
      'Couldn\'t save the program. Your changes are still here. Try again.';

  @override
  String get programsUndoPerformedError =>
      'Couldn\'t undo that. The performed marks are still saved.';

  @override
  String get programsUndoRefreshError =>
      'Undo was saved, but the editor couldn\'t refresh. Reopen the program to see it.';

  @override
  String programsDuplicatedSnack(String title) {
    return 'Duplicated as \"$title\".';
  }

  @override
  String programsDeletedSnack(String title) {
    return '\"$title\" deleted.';
  }

  @override
  String get programsArchive => 'Archive';

  @override
  String get programsUnarchive => 'Unarchive';

  @override
  String programsArchivedSnack(String title) {
    return '\"$title\" archived.';
  }

  @override
  String programsUnarchivedSnack(String title) {
    return '\"$title\" unarchived.';
  }

  @override
  String get programsArchivedLabel => 'Archived';

  @override
  String get programsShowArchived => 'Show archived';

  @override
  String get programsHideArchived => 'Hide archived';

  @override
  String get programsAllArchivedTitle => 'No programs to show';

  @override
  String get programsAllArchivedBody => 'All your programs are archived.';

  @override
  String get programsDiscardTitle => 'Discard changes?';

  @override
  String get programsDiscardBody => 'You have unsaved changes to this program.';

  @override
  String get programsKeepEditing => 'Keep editing';

  @override
  String get programsDiscard => 'Discard';

  @override
  String get programsDraftTitle => 'Unsaved draft';

  @override
  String get programsDraftBody =>
      'You have an unsaved draft for this program. Would you like to restore it?';

  @override
  String programsDraftAnotherNewProgramBody(String title) {
    return 'You have an unsaved draft of another new program, \"$title\". Would you like to restore it instead of starting a new one?';
  }

  @override
  String get programsDraftAnotherNewProgramUntitledBody =>
      'You have an unsaved draft of another new program, not yet titled. Would you like to restore it instead of starting a new one?';

  @override
  String get programsDraftRestore => 'Restore';

  @override
  String get programsDraftDiscard => 'Discard';

  @override
  String get programsBuildProgram => 'Build program';

  @override
  String get programsBuildTab => 'Build';

  @override
  String get programsMatrixTab => 'Matrix';

  @override
  String get programsPerformTooltip => 'Perform this program';

  @override
  String get programsMarkAllPerformedTooltip => 'Mark all performed';

  @override
  String get commonSave => 'Save';

  @override
  String get programsLoading => 'Loading program';

  @override
  String get programsLoadError =>
      'Couldn\'t load the program. Nothing was changed. Try again.';

  @override
  String get programsUndoRecoveryFailed =>
      'Couldn\'t reload the program after that undo. Go back and reopen it to see its current state.';

  @override
  String get programsDeletedDanceFallback => '(deleted dance)';

  @override
  String get programsRestoreDeletedDance => 'Restore from Recently deleted';

  @override
  String programsRestoreDeletedDanceError(String title) {
    return 'Couldn\'t restore \"$title\". It\'s still in Recently deleted.';
  }

  @override
  String get programsBlankedDanceTitle => 'Deleted dance';

  @override
  String get programsSlotsLabel => 'Slots';

  @override
  String get programsSlotsHelper =>
      'Each slot is one place in your set list: a dance, a note or a break.';

  @override
  String get programsAddDanceButton => 'Add dance';

  @override
  String get programsAddNoteBreakButton => 'Add note';

  @override
  String get programsInsertBreakButton => 'Insert break';

  @override
  String get programsBreakSlotLabel => 'Break';

  @override
  String get programsAddADanceSheetTitle => 'Add a dance';

  @override
  String get commonClose => 'Close';

  @override
  String get viewDetails => 'View details';

  @override
  String get programsNoDateSet => 'No date set';

  @override
  String get programsTitleLabel => 'Title';

  @override
  String get programsTitleHint => 'e.g. Friday Night Contra';

  @override
  String get programsTitleRequired => 'A title is required.';

  @override
  String get programsEventDateLabel => 'Event date';

  @override
  String get programsSetDate => 'Set date';

  @override
  String get programsChangeDate => 'Change';

  @override
  String get programsClearEventDate => 'Clear event date';

  @override
  String get programsStartTimeLabel => 'Start time';

  @override
  String get programsEndTimeLabel => 'End time';

  @override
  String get programsLessonTimeLabel => 'Beginner lesson';

  @override
  String get programsArrivalTimeLabel => 'Arrive by';

  @override
  String get programsNoTimeSet => 'Not set';

  @override
  String get programsSetTime => 'Set';

  @override
  String get programsChangeTime => 'Change';

  @override
  String programsSetTimeFor(String field) {
    return 'Set $field';
  }

  @override
  String programsChangeTimeFor(String field) {
    return 'Change $field';
  }

  @override
  String programsClearTime(String field) {
    return 'Clear $field';
  }

  @override
  String get programsTimeNextDay => 'Ends the next day';

  @override
  String programsVenueUsualTimeHint(String time) {
    return 'Venue\'s usual time: $time';
  }

  @override
  String programsSummaryLessonTime(String time) {
    return 'Lesson $time';
  }

  @override
  String programsSummaryDanceTime(String times) {
    return 'Dance $times';
  }

  @override
  String programsSummaryArriveBy(String time) {
    return 'Arrive by $time';
  }

  @override
  String get programsVenueLabel => 'Venue';

  @override
  String get programsVenueHint => 'e.g. Grange Hall';

  @override
  String programsVenueLinkedHint(String venueName) {
    return 'Also linked to saved venue: $venueName. Turn on reusable venues in Settings to view or change it.';
  }

  @override
  String get programsVenueLinkedHintNoName =>
      'Also linked to a saved venue. Turn on reusable venues in Settings to view or change it.';

  @override
  String get programsVenueLinkedHintFallbackName => 'a saved venue';

  @override
  String programsVenueLegacyTextHint(String venueText) {
    return 'Previously entered venue: \"$venueText\". Link a saved venue below to use reusable details — your typed venue is kept.';
  }

  @override
  String get programsBandLabel => 'Band';

  @override
  String get programsBandHint => 'e.g. The Fiddleheads';

  @override
  String get programsCallerLabel => 'Caller';

  @override
  String get programsCallerHint => 'Host caller for the event';

  @override
  String get programsDancerLevelLabel => 'Dancer level';

  @override
  String get programsDancerLevelHint => 'e.g. All welcome, Experienced';

  @override
  String get programsNotesLabel => 'Notes';

  @override
  String get programsPayLabel => 'Pay';

  @override
  String get programsPayHint => 'e.g. 250.00';

  @override
  String get programsPayCurrencyLabel => 'Currency';

  @override
  String get programsPayInvalid =>
      'Enter an amount like 250 or 250.50 in this currency.';

  @override
  String get programsAutoSavePausedNoTitle =>
      'Auto-save is paused: give the program a title.';

  @override
  String get programsAutoSavePausedPay =>
      'Auto-save is paused: fix the pay amount.';

  @override
  String get programsAutoSavePausedInvalid =>
      'Auto-save is paused: these changes can\'t be saved yet.';

  @override
  String get programsStatusFieldLabel => 'Status';

  @override
  String get programsStatusHelper =>
      'Saving a change to Performed marks every unmarked dance performed, except alternates. Changing the status back keeps the marks.';

  @override
  String get programsStatusHelperMarkAllSetsStatus =>
      'Saving a change to Performed marks every unmarked dance performed, except alternates, and Mark all performed sets this status. Changing the status back keeps the marks.';

  @override
  String get programsHideAlternatesTitle => 'Hide alternates in set list';

  @override
  String get programsHideAlternatesSubtitle =>
      'Omits ALT slots from the PDF and exported set list, and from the summary unless marked performed. The builder still shows every slot.';

  @override
  String get programsDialectFieldLabel => 'Perform dialect';

  @override
  String get programsDialectUseApp => 'Use app dialect';

  @override
  String programsDialectUnavailable(String name) {
    return '$name (unavailable)';
  }

  @override
  String get programsDialectHelper =>
      'Used only in this program\'s Perform mode. The editor, summary and exports keep the app dialect.';

  @override
  String programsWarningCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count warnings',
      one: '1 warning',
    );
    return '$_temp0';
  }

  @override
  String get programsAddNoteBreakDialogTitle => 'Add note';

  @override
  String get programsFreeTextLabel => 'Text';

  @override
  String get programsFreeTextHint => 'e.g. Waltz, announcement';

  @override
  String get commonAdd => 'Add';

  @override
  String get programsTitle => 'Programs';

  @override
  String get programsSearchTooltip => 'Search programs';

  @override
  String get programsSearchHint => 'Search programs…';

  @override
  String get programsSortTitle => 'Title';

  @override
  String get programsSortRecentlyUpdated => 'Recently updated';

  @override
  String get programsSortEventDate => 'Event date';

  @override
  String programsSortByTooltip(String label) {
    return 'Sort by ($label)';
  }

  @override
  String get programsListLoadError =>
      'Couldn\'t load your programs. Nothing was changed. Try again.';

  @override
  String get programsListEmptyBody =>
      'Build set lists for your events here. Create your first program to get started.';

  @override
  String programsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programs',
      one: '1 program',
    );
    return '$_temp0';
  }

  @override
  String get programsSummaryTitle => 'Program';

  @override
  String get programsEditProgram => 'Edit program';

  @override
  String get programsSummaryUnavailable =>
      'This program is no longer available.';

  @override
  String get programsPerformDisabledTooltip =>
      'Add at least one slot to perform this program';

  @override
  String programsSummaryBand(String band) {
    return 'Band: $band';
  }

  @override
  String programsSummaryCaller(String caller) {
    return 'Caller: $caller';
  }

  @override
  String programsSummaryLevel(String level) {
    return 'Level: $level';
  }

  @override
  String programsSummaryPay(String amount) {
    return 'Pay: $amount';
  }

  @override
  String programsSetListHeader(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dances',
      one: '1 dance',
    );
    return 'Set list ($_temp0)';
  }

  @override
  String programsSetListHeaderWithNotes(int dances, int notes) {
    String _temp0 = intl.Intl.pluralLogic(
      dances,
      locale: localeName,
      other: '$dances dances',
      one: '1 dance',
    );
    String _temp1 = intl.Intl.pluralLogic(
      notes,
      locale: localeName,
      other: '$notes notes',
      one: '1 note',
    );
    return 'Set list ($_temp0 · $_temp1)';
  }

  @override
  String get programsSummaryEmptySetList =>
      'No slots yet — open the builder to add dances.';

  @override
  String programsSummaryGuest(String caller) {
    return 'Guest: $caller';
  }

  @override
  String programsPlannedMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get programsAltBadge => 'Alt';

  @override
  String get programsDanceUnavailable => 'Dance unavailable';

  @override
  String get programsSummaryNoCues => 'No figures, notes or walkthrough';

  @override
  String programsSummaryNote(String note) {
    return 'Note: $note';
  }

  @override
  String programsSummaryAlternateSemantic(String title) {
    return 'Alternate: $title';
  }

  @override
  String get programsPerformed => 'Performed';

  @override
  String programsDanceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dances',
      one: '1 dance',
    );
    return '$_temp0';
  }

  @override
  String programsDanceAndNoteCount(int dances, int notes) {
    String _temp0 = intl.Intl.pluralLogic(
      dances,
      locale: localeName,
      other: '$dances dances',
      one: '1 dance',
    );
    String _temp1 = intl.Intl.pluralLogic(
      notes,
      locale: localeName,
      other: '$notes notes',
      one: '1 note',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String programsMarkAllBothMarkedCue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count positions now have both the planned dance and its alternate marked.',
      one:
          '1 position now has both the planned dance and its alternate marked.',
    );
    return '$_temp0';
  }

  @override
  String get programsMarkAllBothMarkedReview => 'Review';

  @override
  String programsMarkAllBothMarkedRevealed(String dance) {
    return '$dance and its alternate are both marked performed.';
  }

  @override
  String get programsSlotNoteFallback => 'Note';

  @override
  String get programsSlotEditorEmptyTitle => 'No slots yet';

  @override
  String get programsSlotEditorEmptyBody =>
      'Add a dance or a note to get started.';

  @override
  String get programsSlotMovedUp => 'Slot moved up.';

  @override
  String get programsSlotMovedDown => 'Slot moved down.';

  @override
  String get programsMarkedPrimary => 'Marked as primary.';

  @override
  String get programsMarkedAlternate => 'Marked as alternate.';

  @override
  String get programsMarkedPerformed => 'Marked performed.';

  @override
  String programsSummaryPerformedToggleOn(String title) {
    return '$title: performed';
  }

  @override
  String programsSummaryPerformedToggleOff(String title) {
    return '$title: not performed';
  }

  @override
  String programsSummaryMarkPerformedTooltip(String title) {
    return 'Mark $title performed';
  }

  @override
  String programsSummaryClearPerformedTooltip(String title) {
    return 'Clear performed mark on $title';
  }

  @override
  String programsSummaryMarkedPerformedSnack(String title) {
    return 'Marked $title performed.';
  }

  @override
  String programsSummaryClearedPerformedSnack(String title) {
    return 'Cleared the performed mark on $title.';
  }

  @override
  String get programsSummaryPerformedToggleError =>
      'Couldn\'t update the performed mark. Try again.';

  @override
  String get programsSummaryUndoPerformedToggleError =>
      'Couldn\'t undo that change to the performed mark. Try again.';

  @override
  String get programsPerformedCleared => 'Performed mark cleared.';

  @override
  String programsRemovedSlot(String name) {
    return 'Removed $name.';
  }

  @override
  String programsAlternatePromoted(String name) {
    return '$name takes its place.';
  }

  @override
  String programsAltMoveOutTitle(String name) {
    return 'Where should $name go?';
  }

  @override
  String programsAltMoveOutBody(String name, String target) {
    return '$name is an alternate, and it was moved away from its primary. Make it a primary here, or an alternate of $target?';
  }

  @override
  String programsAltMoveOutBodyPrimaryOnly(String name) {
    return '$name is an alternate, and it was moved away from its primary. Make it a primary here?';
  }

  @override
  String get programsAltMoveOutMakePrimary => 'Make primary';

  @override
  String programsAltMoveOutMakeAlternate(String target) {
    return 'Make alternate of $target';
  }

  @override
  String programsAltMovedOutPrimary(String name) {
    return '$name is now a primary.';
  }

  @override
  String programsAltMovedOutAlternate(String name, String target) {
    return '$name is now an alternate of $target.';
  }

  @override
  String get programsAltOrdinal => 'ALT';

  @override
  String programsDragToReorder(String title) {
    return 'Drag to reorder $title';
  }

  @override
  String programsMoveSlotUp(String title) {
    return 'Move $title up';
  }

  @override
  String programsMoveSlotDown(String title) {
    return 'Move $title down';
  }

  @override
  String programsCutSlot(String title) {
    return 'Cut $title';
  }

  @override
  String programsMoreActionsForSlot(String title) {
    return 'More actions for $title';
  }

  @override
  String get programsAddDanceBeforeMenu => 'Add a dance before';

  @override
  String get programsAddDanceAfterMenu => 'Add a dance after';

  @override
  String programsAddBeforeSheetTitle(String title) {
    return 'Add before $title';
  }

  @override
  String programsAddAfterSheetTitle(String title) {
    return 'Add after $title';
  }

  @override
  String programsAddingBeforeBanner(String title) {
    return 'Adding before $title';
  }

  @override
  String programsAddingAfterBanner(String title) {
    return 'Adding after $title';
  }

  @override
  String programsAddedDanceBeforeAnnounce(String title, String target) {
    return 'Added $title before $target.';
  }

  @override
  String programsAddedDanceAfterAnnounce(String title, String target) {
    return 'Added $title after $target.';
  }

  @override
  String get programsInsertionCancelledAnnounce =>
      'Canceled. New dances go at the end.';

  @override
  String get programsEditSlotMenu => 'Edit slot';

  @override
  String get programsMakePrimaryMenu => 'Make primary';

  @override
  String get programsSwapWithPrimaryMenu => 'Swap with primary';

  @override
  String get programsMarkAlternateMenu => 'Mark as alternate';

  @override
  String get programsClearPerformedMenu => 'Clear performed';

  @override
  String get programsMarkPerformedMenu => 'Mark performed';

  @override
  String get programsCreateDanceFromNoteMenu => 'Create a dance from this';

  @override
  String programsCreatedDanceFromNoteAnnounce(String title) {
    return 'Created $title and linked this slot to it.';
  }

  @override
  String get programsSlotTextRequiredError => 'Enter some text for this slot.';

  @override
  String get programsWholeNumberError => 'Enter a whole number ≥ 0.';

  @override
  String get programsEditDanceSlotTitle => 'Edit dance slot';

  @override
  String get programsCurrentDanceLabel => 'Dance';

  @override
  String get programsReplaceDanceButton => 'Replace…';

  @override
  String get programsReplaceDanceSheetTitle => 'Replace dance';

  @override
  String programsReplacedDanceAnnounce(String title) {
    return 'Replaced with $title.';
  }

  @override
  String get programsEditNoteTitle => 'Edit note';

  @override
  String get programsCallerNoteLabel => 'Caller note (optional)';

  @override
  String get programsCallerNoteHint => 'e.g. teach the hey first';

  @override
  String get programsGuestCallerLabel => 'Guest caller (optional)';

  @override
  String get programsPlannedTimingHeader => 'Planned timing';

  @override
  String get programsWalkthroughMinutesLabel =>
      'Walkthrough minutes (optional)';

  @override
  String get programsDanceMinutesLabel => 'Dance minutes (optional)';

  @override
  String get programsAlternateDanceTitle => 'Alternate dance';

  @override
  String get programsAlternateDanceSubtitle =>
      'Make an alternate to the row above';

  @override
  String get commonDone => 'Done';

  @override
  String programsMatrixSemanticLabel(int danceCount, int moveCount) {
    String _temp0 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount dances',
      one: '1 dance',
    );
    String _temp1 = intl.Intl.pluralLogic(
      moveCount,
      locale: localeName,
      other: '$moveCount moves',
      one: '1 move',
    );
    return 'Programming matrix: $_temp0 by $_temp1';
  }

  @override
  String programsMatrixOmittedCaption(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count free-text slots',
      one: '1 free-text slot',
    );
    return '$_temp0 (breaks, notes) omitted — the matrix shows dances only.';
  }

  @override
  String programsMatrixMoveHeaderSemantic(String label) {
    return 'Move: $label';
  }

  @override
  String programsMatrixHideColumnSemantic(String label) {
    return 'Hide $label column';
  }

  @override
  String get programsMatrixShowAllColumnsSemantic => 'Show all columns';

  @override
  String programsMatrixHiddenColumns(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count columns hidden in this view only.',
      one: '$count column hidden in this view only.',
    );
    return '$_temp0';
  }

  @override
  String get programsMatrixChangeColumns => 'Change columns for all programs';

  @override
  String get programsMatrixHideAlternatesSemantic => 'Hide alternate rows';

  @override
  String get programsMatrixShowAlternatesSemantic => 'Show alternate rows';

  @override
  String get programsMatrixShowPhrasesSemantic => 'Show phrase labels';

  @override
  String get programsMatrixHidePhrasesSemantic => 'Show presence glyphs';

  @override
  String programsMatrixSectionShort(String sectionKey, String sectionNumber) {
    String _temp0 = intl.Intl.selectLogic(sectionKey, {
      's1': '1st',
      's2': '2nd',
      's3': '3rd',
      's4': '4th',
      's5': '5th',
      's6': '6th',
      's7': '7th',
      's8': '8th',
      's9': '9th',
      'other': '$sectionNumber',
    });
    return '$_temp0';
  }

  @override
  String programsMatrixSectionRowHeaderSemantic(
    String title,
    String alt,
    String section,
  ) {
    String _temp0 = intl.Intl.selectLogic(section, {
      'none': 'Alternate dance: $title',
      'other': 'Alternate dance: $title, section $section',
    });
    String _temp1 = intl.Intl.selectLogic(section, {
      'none': 'Dance: $title',
      'other': 'Dance: $title, section $section',
    });
    String _temp2 = intl.Intl.selectLogic(alt, {
      'yes': '$_temp0',
      'other': '$_temp1',
    });
    return '$_temp2';
  }

  @override
  String programsMatrixSectionChipQualifiedTitle(
    String title,
    String alt,
    String section,
  ) {
    String _temp0 = intl.Intl.selectLogic(section, {
      'none': '$title (alternate dance)',
      'other': '$title (alternate dance, section $section)',
    });
    String _temp1 = intl.Intl.selectLogic(section, {
      'none': '$title',
      'other': '$title (section $section)',
    });
    String _temp2 = intl.Intl.selectLogic(alt, {
      'yes': '$_temp0',
      'other': '$_temp1',
    });
    return '$_temp2';
  }

  @override
  String get programsMatrixFormationColumnHeader => 'Formation';

  @override
  String programsMatrixFormationSemantic(String dance, String label) {
    return '$dance, formation: $label';
  }

  @override
  String programsMatrixCellSemantic(
    String dance,
    String move,
    String present,
    String phrases,
    String collision,
    String debut,
    String first,
  ) {
    String _temp0 = intl.Intl.selectLogic(collision, {
      'phrase': ', repeats in the same phrase as an adjacent dance',
      'beats': ', shares beats with an adjacent dance',
      'other': '',
    });
    String _temp1 = intl.Intl.selectLogic(debut, {
      'yes': ', introduced here',
      'other': '',
    });
    String _temp2 = intl.Intl.selectLogic(first, {
      'yes': ', dance\'s first figure',
      'other': '',
    });
    String _temp3 = intl.Intl.selectLogic(present, {
      'no': 'not present',
      'other': 'present$_temp0$_temp1$_temp2',
    });
    String _temp4 = intl.Intl.selectLogic(phrases, {
      'none': '',
      'other': ', phrase(s): $phrases',
    });
    return '$dance, $move: $_temp3$_temp4';
  }

  @override
  String programsMatrixMoveUsedInSemantic(String label, int count, int total) {
    return 'Move: $label, used in $count of $total dances';
  }

  @override
  String programsMatrixNOfTotal(int count, int total) {
    return '$count of $total';
  }

  @override
  String get programsMatrixNoComparableMoves =>
      'None of these dances have structured figures yet, so there are no moves to compare.';

  @override
  String get programsMatrixRepeatedMovesHeader => 'Repeated moves';

  @override
  String get programsMatrixRepeatedMovesSubtitle =>
      'Moves shared across two or more dances, most-repeated first.';

  @override
  String get programsMatrixNoRepeatsNote =>
      'No moves repeat across these dances — every move below is used by a single dance.';

  @override
  String get programsMatrixUsedOnceHeader => 'Used once';

  @override
  String get programsMatrixLegendIntroduced => 'Introduced here';

  @override
  String get programsMatrixLegendFirstFigure => 'Dance\'s first figure';

  @override
  String get programsMatrixLegendNoFigures => 'No structured figures';

  @override
  String programsMatrixRowNoFigures(String row) {
    return '$row, no structured figures';
  }

  @override
  String programsMatrixCellNoFiguresSemantic(String dance, String move) {
    return '$dance, $move: no structured figures';
  }

  @override
  String get programsMatrixLegendPresent => 'Present';

  @override
  String get programsMatrixLegendCollision => 'Same phrase as adjacent dance';

  @override
  String get programsMatrixLegendCollisionBeats =>
      'Shares beats with an adjacent dance';

  @override
  String get programsMatrixEmptyTitle => 'No structured figures yet';

  @override
  String get programsMatrixEmptyBody =>
      'The matrix fills in automatically as the program\'s dances gain structured figures.';

  @override
  String get performTitle => 'Perform';

  @override
  String get performExitTooltip => 'Exit Perform mode';

  @override
  String get performExitTitle => 'Exit Perform?';

  @override
  String get performExitBody =>
      'Leave Perform mode? Your place and the running clock are kept, so you can resume where you left off.';

  @override
  String get performDanceExitBody =>
      'Leave Perform mode? Performing a single dance doesn\'t keep your place, so the next time starts fresh.';

  @override
  String get performExitCancel => 'Keep performing';

  @override
  String get performExitConfirm => 'Exit';

  @override
  String get performTapTempo => 'Tap tempo';

  @override
  String performBpmReadout(int bpm) {
    return '$bpm BPM';
  }

  @override
  String get performTapToSetTempo => 'Tap to set tempo';

  @override
  String performBpmSemantic(int bpm) {
    return '$bpm beats per minute';
  }

  @override
  String get performNoTempoSemantic =>
      'No tempo set yet. Tap the target to set a tempo.';

  @override
  String get performRecordBeatHint => 'record a beat';

  @override
  String get performTapRefineHint =>
      'Keep tapping to refine · Reset to start over';

  @override
  String get performTapTwiceHint => 'Tap at least twice in time with the beat';

  @override
  String get performResetTempo => 'Reset';

  @override
  String get performUntitledSlot => 'Untitled slot';

  @override
  String performMarkedPerformedAnnounce(String label) {
    return 'Marked $label performed';
  }

  @override
  String get performClearedPerformedAnnounce => 'Cleared performed mark';

  @override
  String performMovedToPosition(String label, int position) {
    return 'Moved $label to position $position';
  }

  @override
  String get performDanceFallback => 'dance';

  @override
  String performInsertedAnnounce(String title) {
    return 'Inserted $title';
  }

  @override
  String get performAddedNoteAnnounce => 'Added note';

  @override
  String get performInsertADance => 'Insert a dance';

  @override
  String get performAdjustProgram => 'Adjust program';

  @override
  String get performAdjustKeepsCaption =>
      'Closing keeps these changes · undo together';

  @override
  String get performCurrentSlotSection => 'Current slot';

  @override
  String get performPerformedTapToClear => 'Performed — tap to clear';

  @override
  String get performReorderSection => 'Reorder remaining slots';

  @override
  String get performNoLaterSlots => 'No later slots to reorder.';

  @override
  String get performInsertDanceFromSearch => 'Insert dance from search';

  @override
  String get performAdHocNoteLabel => 'Ad-hoc note / break';

  @override
  String get performAdHocNoteHint => 'e.g. Waltz, announcements';

  @override
  String get performAddNote => 'Add note';

  @override
  String performAlternatesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count alternates',
      one: '1 alternate',
    );
    return '$_temp0';
  }

  @override
  String performJumpOpensAlternate(
    int alternate,
    int alternates,
    String label,
  ) {
    return 'Opens alternate $alternate of $alternates: $label';
  }

  @override
  String performMoveLabelUp(String label) {
    return 'Move \"$label\" up';
  }

  @override
  String performMoveLabelDown(String label) {
    return 'Move \"$label\" down';
  }

  @override
  String performSlotPosition(int current, int total) {
    return 'Slot $current of $total';
  }

  @override
  String performSlotPositionAlternate(
    int current,
    int total,
    int alternate,
    int alternates,
  ) {
    return 'Slot $current of $total · alternate $alternate of $alternates';
  }

  @override
  String performResumeDanceChanged(int slot) {
    return 'The dance in slot $slot changed since you left, so its timer restarted. The program clock is kept.';
  }

  @override
  String performResumeSlotChanged(int slot) {
    return 'Slot $slot changed since you left, so its timer restarted. The program clock is kept.';
  }

  @override
  String performResumeSlotRemoved(int slot) {
    return 'The card you were showing is no longer in the program, so this is slot $slot, with its timer restarted. The program clock is kept.';
  }

  @override
  String get performProgramClockLabel => 'Program';

  @override
  String get performSlotClockLabel => 'Slot';

  @override
  String performShowingSlot(String label) {
    return 'Showing $label';
  }

  @override
  String get performAdjustmentUndone => 'Adjustment undone';

  @override
  String get performUndoNoLongerAvailable =>
      'Can\'t undo: the program has changed since.';

  @override
  String get performProgramChangedElsewhere =>
      'This program had changed elsewhere since Perform mode opened. Perform mode now shows the latest version, with your change.';

  @override
  String get performProgramAdjustedSnack => 'Program adjusted.';

  @override
  String get performProgramAdjustedAnnounce => 'Program adjusted';

  @override
  String get performNoSlots => 'This program has no slots.';

  @override
  String get performJumpToSlot => 'Jump to slot';

  @override
  String get performShowAlternate => 'Show alternate';

  @override
  String get performPreviousSlot => 'Previous slot';

  @override
  String get performNextSlot => 'Next slot';

  @override
  String get performResumeTimers => 'Resume timers';

  @override
  String get performPauseTimers => 'Pause timers';

  @override
  String performTimingSemantic(
    String programTime,
    String slotTime,
    String hasPlanned,
    int planned,
    int walkthrough,
    int dance,
    String walkthroughComplete,
    String over,
    String paused,
    String manual,
    String actual,
    String direction,
    String delta,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      planned,
      locale: localeName,
      other: '$planned minutes',
      one: '1 minute',
    );
    String _temp1 = intl.Intl.selectLogic(hasPlanned, {
      'yes': ', planned $_temp0: $walkthrough walkthrough and $dance dance',
      'other': '',
    });
    String _temp2 = intl.Intl.selectLogic(direction, {
      'over': ', $delta over plan',
      'under': ', $delta under plan',
      'other': ', on plan',
    });
    String _temp3 = intl.Intl.selectLogic(manual, {
      'yes': ', walkthrough ended at $actual$_temp2',
      'other': '',
    });
    String _temp4 = intl.Intl.selectLogic(walkthroughComplete, {
      'yes': ', walkthrough complete',
      'other': '',
    });
    String _temp5 = intl.Intl.selectLogic(over, {
      'yes': ', over planned',
      'other': '',
    });
    String _temp6 = intl.Intl.selectLogic(paused, {
      'yes': ', paused',
      'other': '',
    });
    return 'Program time $programTime, slot time $slotTime$_temp1$_temp3$_temp4$_temp5$_temp6';
  }

  @override
  String performIndividualTimingSemantic(String elapsedTime, String paused) {
    String _temp0 = intl.Intl.selectLogic(paused, {
      'yes': ', paused',
      'other': '',
    });
    return 'Elapsed time $elapsedTime$_temp0';
  }

  @override
  String performPlannedSplit(int planned, int walkthrough, int dance) {
    return 'planned $planned min ($walkthrough + $dance)';
  }

  @override
  String get performDanceStartUnused => 'Walkthrough done — start the dance';

  @override
  String get performDanceStartUsed => 'Dance started — tap to undo';

  @override
  String get performDanceStartCaption => 'Timing only';

  @override
  String performWalkthroughActual(
    String actual,
    String direction,
    String delta,
  ) {
    String _temp0 = intl.Intl.selectLogic(direction, {
      'over': ' (+$delta)',
      'under': ' (−$delta)',
      'other': ' (on plan)',
    });
    return 'walkthrough $actual$_temp0';
  }

  @override
  String get performWalkthroughCompleteSuffix => ' walkthrough complete';

  @override
  String get performOverSuffix => ' over';

  @override
  String get performSlotCallerNote => 'Caller note';

  @override
  String get performCallingNotes => 'Calling notes';

  @override
  String get performWalkthrough => 'Walkthrough';

  @override
  String get performShowWalkthrough => 'Show walkthrough';

  @override
  String get performFullScreen => 'Full screen';

  @override
  String get performWalkthroughEmpty => 'No walkthrough for this dance.';

  @override
  String get performNoFigures => 'No figures yet.';

  @override
  String get performNoFiguresWalkthrough =>
      'No figures yet. This dance has a walkthrough.';

  @override
  String get performDecreaseTextSize => 'Decrease text size';

  @override
  String get performIncreaseTextSize => 'Increase text size';

  @override
  String get performShowCanonicalTerms => 'Show canonical terms';

  @override
  String get performMoreActions => 'More actions';

  @override
  String get performAutoSizeMenuLabel => 'Auto-size text to screen';

  @override
  String get performAutoSizeOnTooltip =>
      'Auto-size on — tap for manual text size';

  @override
  String get performAutoSizeOffTooltip =>
      'Auto-size off — tap to fit text to screen';

  @override
  String get performStageThemeOnTooltip =>
      'Stage theme on — tap to use app theme';

  @override
  String get performStageThemeOffTooltip =>
      'Stage theme off — tap for dark stage';

  @override
  String get performProgression => 'Progression';

  @override
  String performFigureSemantic(
    String main,
    String importGap,
    String importGapText,
    String progression,
    String timing,
    String hasNote,
    String note,
  ) {
    String _temp0 = intl.Intl.selectLogic(importGap, {
      'yes': ', $importGapText',
      'other': '',
    });
    String _temp1 = intl.Intl.selectLogic(progression, {
      'yes': ', progression',
      'other': '',
    });
    String _temp2 = intl.Intl.selectLogic(hasNote, {
      'yes': ', note: $note',
      'other': '',
    });
    return '$main$_temp0$_temp1, $timing$_temp2';
  }

  @override
  String get programsSelectTitle => 'Program summary';

  @override
  String get programsSelectBody =>
      'When you open a program from the list, its summary appears here.';

  @override
  String get commonEdit => 'Edit';

  @override
  String get commonChange => 'Change';

  @override
  String get commonTryAgain => 'Try again';

  @override
  String get exportTooltip => 'Export';

  @override
  String get exportShareDanceText => 'Share dance (text)';

  @override
  String get exportShareDanceBundle => 'Share dance file';

  @override
  String get exportSaveDanceBundle => 'Save dance file…';

  @override
  String get exportShowCode => 'Show code';

  @override
  String get exportShowCodeError =>
      'Couldn\'t show the code. Your dance is unchanged. Try again.';

  @override
  String get danceCodeScreenTitle => 'Dance code';

  @override
  String danceCodeSemanticLabel(String title) {
    return 'QR code for $title';
  }

  @override
  String get danceCodeTooLong =>
      'This dance is too long to share as a code. Share it as a file instead.';

  @override
  String get exportCopyDance => 'Copy dance';

  @override
  String get exportShareDanceJson => 'Export dance as JSON';

  @override
  String get exportPrintPdf => 'Export / print PDF';

  @override
  String get exportDanceCopied => 'Dance copied to clipboard.';

  @override
  String get exportShareDanceError =>
      'Couldn\'t share this dance. Your dance is unchanged. Try again.';

  @override
  String get exportDanceError =>
      'Couldn\'t export this dance. Your dance is unchanged. Try again.';

  @override
  String get exportShareSetListText => 'Share set list (text)';

  @override
  String get exportShareProgramBundle => 'Share program and dances';

  @override
  String get exportSaveProgramBundle => 'Save program file…';

  @override
  String get exportCopySetList => 'Copy set list';

  @override
  String get exportSetListCopied => 'Set list copied to clipboard.';

  @override
  String get exportShareProgramJson => 'Export as JSON file';

  @override
  String get exportJsonDialogTitle => 'Export JSON';

  @override
  String get exportJsonDialogMessage => 'Choose how to deliver this JSON file.';

  @override
  String get exportJsonSave => 'Save';

  @override
  String get exportJsonCopy => 'Copy raw JSON';

  @override
  String get exportJsonShare => 'Share';

  @override
  String get exportSaveEllipsis => 'Save…';

  @override
  String get exportJsonCancel => 'Cancel';

  @override
  String get exportJsonCopied => 'JSON copied to clipboard.';

  @override
  String exportJsonSaved(String fileName) {
    return '\"$fileName\" saved.';
  }

  @override
  String get exportJsonSavedGeneric => 'JSON file saved.';

  @override
  String exportJsonSavedTo(String fileName, String destination) {
    return '\"$fileName\" saved to $destination.';
  }

  @override
  String get exportJsonSaveError => 'Couldn\'t save this JSON file. Try again.';

  @override
  String get exportJsonCopyError => 'Couldn\'t copy this JSON. Try again.';

  @override
  String get exportJsonShareError =>
      'Couldn\'t share this JSON file. Try again.';

  @override
  String get exportShareSetListError =>
      'Couldn\'t share this set list. Try again.';

  @override
  String get exportShareProgramError =>
      'Couldn\'t share this program. Your program is unchanged. Try again.';

  @override
  String get exportSetListError => 'Couldn\'t export this set list. Try again.';

  @override
  String get exportIncludeFiguresTitle => 'Include figures?';

  @override
  String get exportIncludeFiguresSetListOnly => 'Set list only';

  @override
  String get exportIncludeFiguresSetListAndFigures => 'Set list and figures';

  @override
  String get exportIncludeFiguresAlternate => 'Alternate';

  @override
  String get exportMatrixPdfTooltip => 'Export or print matrix as PDF';

  @override
  String get exportMatrixPdfFilename => 'Programming matrix';

  @override
  String get exportLabelFormation => 'Formation';

  @override
  String get exportLabelLevel => 'Level';

  @override
  String get exportLabelMixer => 'Mixer';

  @override
  String get exportLabelStatus => 'Status';

  @override
  String get exportLabelPhrase => 'Phrase';

  @override
  String get exportLabelFigures => 'Figures';

  @override
  String get exportLabelCallingNotes => 'Calling notes';

  @override
  String get exportLabelWalkthrough => 'Walkthrough';

  @override
  String get exportLabelTunes => 'Tunes';

  @override
  String get exportLabelHook => 'Hook';

  @override
  String get exportLabelSources => 'Sources';

  @override
  String exportSlotAuthorSuffix(String names) {
    return 'by $names';
  }

  @override
  String exportBeatsLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count beats',
      one: '1 beat',
    );
    return '$_temp0';
  }

  @override
  String get exportLevelMixedOnly => 'Mixed';

  @override
  String exportLevelWithMixed(String level) {
    return '$level (mixed)';
  }

  @override
  String get exportLabelBand => 'Band';

  @override
  String get exportLabelCaller => 'Caller';

  @override
  String get exportLabelNotes => 'Notes';

  @override
  String get exportLabelAlt => 'ALT';

  @override
  String get exportLabelGuest => 'guest';

  @override
  String get exportUnknownDanceLabel => 'Untitled dance';

  @override
  String exportMinutesLabel(int count) {
    return '$count min';
  }

  @override
  String exportPageOfPages(int page, int pages) {
    return 'Page $page of $pages';
  }

  @override
  String exportContinuedTitle(String title) {
    return '$title (continued)';
  }

  @override
  String exportContinuedPhrase(String phrase) {
    return '$phrase (continued)';
  }

  @override
  String get exportLabelLesson => 'Lesson';

  @override
  String exportTimeRange(String start, String end) {
    return '$start–$end';
  }

  @override
  String exportEndsAt(String end) {
    return 'until $end';
  }

  @override
  String exportNextDay(String times) {
    return '$times (next day)';
  }

  @override
  String get exportLabelVenue => 'Venue';

  @override
  String get exportLabelTime => 'Time';

  @override
  String get exportLabelSchedule => 'Schedule';

  @override
  String get exportLabelPrice => 'Price';

  @override
  String get exportLabelSponsor => 'Sponsor';

  @override
  String get exportMatrixDefaultTitle => 'Programming matrix';

  @override
  String get exportMatrixDanceColumn => 'Dance';

  @override
  String get exportMatrixFormationColumn => 'Formation';

  @override
  String get exportMatrixEmptyState =>
      'No structured figures yet — the matrix fills in automatically as the program\'s dances gain structured figures.';

  @override
  String get exportMatrixLegendDebut => 'Introduced here';

  @override
  String get exportMatrixLegendFirst => 'Dance\'s first figure';

  @override
  String get exportMatrixLegendPresent => 'Present';

  @override
  String get exportMatrixLegendCollision => 'Same phrase as adjacent dance';

  @override
  String get exportMatrixLegendCollisionBeats =>
      'Shares beats with an adjacent dance';

  @override
  String exportMatrixOmittedCaption(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count free-text slots (breaks, notes) omitted — the matrix shows dances only.',
      one:
          '1 free-text slot (breaks, notes) omitted — the matrix shows dances only.',
    );
    return '$_temp0';
  }

  @override
  String get exportMatrixShortenedInTable => 'Shortened in the table';

  @override
  String get exportVenueContactTitle =>
      'Include venue contact details in this export?';

  @override
  String get exportVenueContactBody =>
      'These are personal contact details for the venue. They\'re left out of this export unless you choose to include them.';

  @override
  String get exportVenueContact1Name => 'Contact 1 name';

  @override
  String get exportVenueContact1Phone => 'Contact 1 phone';

  @override
  String get exportVenueContact1Email => 'Contact 1 email';

  @override
  String get exportVenueContact2Name => 'Contact 2 name';

  @override
  String get exportVenueContact2Phone => 'Contact 2 phone';

  @override
  String get exportVenueContact2Email => 'Contact 2 email';

  @override
  String get onlineSearchToggleTitle => 'Online search';

  @override
  String get onlineSearchToggleSubtitle =>
      'Search online and import dances directly (requires internet). Local filters do not apply.';

  @override
  String onlineSearchFieldLabel(String source) {
    return 'Search $source';
  }

  @override
  String get collectionOnlineSearchFieldHint =>
      'Search online dances by title, author, or figure…';

  @override
  String onlineResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count online results',
      one: '1 online result',
    );
    return '$_temp0';
  }

  @override
  String onlineResultCountCapped(int count) {
    return 'Showing $count online results. There may be more: scroll down to load them.';
  }

  @override
  String onlineResultCountOfTotal(int count, int total) {
    return 'Showing $count of $total online results. Scroll down to load more.';
  }

  @override
  String onlineResultCountOfTotalStopped(int count, int total) {
    return 'Showing $count of $total online results.';
  }

  @override
  String onlineResultCountMaybeMore(int count) {
    return 'Showing $count online results. There may be more.';
  }

  @override
  String get onlineAdvancedPartlyApplied =>
      'Some Advanced conditions don\'t exist on ContraDB and were left out.';

  @override
  String onlineSearchHintByPhrase(String source) {
    return 'Type a title or author, or add by-phrase figures to search $source.';
  }

  @override
  String onlineSearchHintTitle(String source) {
    return 'Type a title or author to search $source.';
  }

  @override
  String collectionOnlineSearchHintByPhrase(String source) {
    return 'Type a title, author, or figure, or add by-phrase figures to search $source.';
  }

  @override
  String collectionOnlineSearchHintTitle(String source) {
    return 'Type a title, author, or figure to search $source.';
  }

  @override
  String onlineNoResults(String source) {
    return 'No dances on $source match your search.';
  }

  @override
  String onlineLoadError(String source) {
    return 'Couldn\'t load that dance from $source. Try again.';
  }

  @override
  String get onlineImportError => 'Couldn\'t import that dance. Try again.';

  @override
  String onlineSearchFailed(String source) {
    return 'Couldn\'t search $source. Try again.';
  }

  @override
  String onlineImportCreated(String title) {
    return 'Imported \"$title\".';
  }

  @override
  String onlineImportUpdated(String title) {
    return 'Updated \"$title\" with the online version.';
  }

  @override
  String onlineImportUndoKeptChanged(String title) {
    return '\"$title\" has changed since you imported it, so Undo left it as it is.';
  }

  @override
  String onlineImportAlreadyInCollection(String title) {
    return '\"$title\" is already in your collection.';
  }

  @override
  String onlineImportVariationDialogBody(String existingTitle) {
    return 'This dance\'s title and author match \"$existingTitle\", but its figures are different. How do you want to import it?';
  }

  @override
  String get onlineImportVariationDialogActionVariation =>
      'Import as a variation';

  @override
  String get onlineImportVariationDialogActionLink =>
      'Same dance (update existing)';

  @override
  String onlineImportVariationDialogLinkWarning(String existingTitle) {
    return 'Your version of \"$existingTitle\" will be replaced by the online record — including its title, figures, notes, and tags. It keeps your rating, custom fields, its place in your programs, and its calling history.';
  }

  @override
  String get onlineImportCrossSourceDuplicateDialogTitle =>
      'You already have this dance';

  @override
  String onlineImportChosenDanceDetails(String details) {
    return 'The one you chose: $details';
  }

  @override
  String onlineImportCrossSourceDuplicateDialogBody(String existingTitle) {
    return 'Your collection already has \"$existingTitle\". Both versions have the same sequence of moves.';
  }

  @override
  String get onlineImportCrossSourceDuplicateDialogActionDuplicate =>
      'Import a second copy';

  @override
  String get onlineImportPossibleMatchDialogTitle =>
      'Is this a dance you already have?';

  @override
  String onlineImportPossibleMatchDialogBody(String incomingTitle) {
    return '\"$incomingTitle\" may be a dance you already have under another title. Choose the dance to replace with this version, or import this one as a new dance.';
  }

  @override
  String get onlineImportPossibleMatchDialogLinkWarning =>
      'The dance you choose will be replaced by the online record — including its title, figures, notes, and tags. It keeps your rating, custom fields, its place in your programs, and its calling history.';

  @override
  String get importFigurelessCannotReplace =>
      'This record has no figures, so it can\'t replace one of your dances. It can still be imported as a new dance.';

  @override
  String get onlineImportPossibleMatchDialogActionNew =>
      'Import as a new dance';

  @override
  String get onlineImportConfidentMatchDialogTitle =>
      'Which of your dances is this?';

  @override
  String onlineImportConfidentMatchDialogBody(String incomingTitle) {
    return 'More than one dance in your collection has the title and author of \"$incomingTitle\". Choose the one to compare it with, or import it as a new dance.';
  }

  @override
  String onlineImportConfidentMatchNoneOffered(String incomingTitle) {
    return 'More than one dance in your collection has the title and author of \"$incomingTitle\", and they look exactly alike, so none of them can be chosen here. You can import this one as a new dance.';
  }

  @override
  String get onlineImportConfidentMatchWithheld =>
      'Some of them look exactly alike, so they aren\'t offered here. You can still import this one as a new dance.';

  @override
  String get onlineAttributionCallersBox => 'From The Caller\'s Box (online)';

  @override
  String get onlineAttributionContraDb => 'From ContraDB (online)';

  @override
  String get importDances => 'Import dances';

  @override
  String get importAction => 'Import';

  @override
  String get importProgramTooltip => 'Import program';

  @override
  String get importFromTitleList => 'From title list';

  @override
  String get importProgramFromTitleList => 'Import from title list';

  @override
  String get importFromContraDb => 'From ContraDB';

  @override
  String get importProgramFromContraDb => 'Import from ContraDB';

  @override
  String get importProgramTitleLabel => 'Program title';

  @override
  String get importProgramCreateError =>
      'Couldn\'t save the imported program. Try again.';

  @override
  String importProgramCommitted(
    String title,
    int slots,
    int linked,
    int notes,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      slots,
      locale: localeName,
      other: '$slots slots',
      one: '1 slot',
    );
    String _temp1 = intl.Intl.pluralLogic(
      notes,
      locale: localeName,
      other: '$notes notes',
      one: '1 note',
    );
    return 'Imported \"$title\" — $_temp0 ($linked linked, $_temp1).';
  }

  @override
  String get importContraDbTitle => 'Import from ContraDB';

  @override
  String get importContraDbPasteUrl => 'Paste URL';

  @override
  String get importContraDbSearchByName => 'Search by name';

  @override
  String get importContraDbUrlLabel => 'ContraDB program URL';

  @override
  String get importContraDbUrlHint => 'e.g. https://contradb.com/programs/33';

  @override
  String get importContraDbFetching => 'Fetching…';

  @override
  String get importContraDbFetch => 'Fetch program';

  @override
  String get importContraDbSearchLabel => 'Search ContraDB programs';

  @override
  String get importContraDbSearchHint => 'Type part of a program name';

  @override
  String get importContraDbListError =>
      'Couldn\'t load the ContraDB program list. Nothing was imported. Try again.';

  @override
  String get importContraDbSearchPrompt =>
      'Type part of a program name to search ContraDB.';

  @override
  String get importContraDbNoMatches => 'No matching programs.';

  @override
  String get importContraDbMarkerImported => 'Imported';

  @override
  String importContraDbMarkerImportedTooltip(String date) {
    return 'Imported on $date';
  }

  @override
  String get importContraDbMarkerImportedTooltipNoDate =>
      'Already imported from ContraDB';

  @override
  String get importContraDbMarkerPossible => 'Possibly imported';

  @override
  String get importContraDbMarkerPossibleTooltip =>
      'A program with this title already exists';

  @override
  String importContraDbFetchError(String error) {
    return 'Couldn\'t fetch that program.\n$error';
  }

  @override
  String get importContraDbFetchGenericError =>
      'Couldn\'t fetch that program. Try again.';

  @override
  String get importContraDbPastePrompt =>
      'Paste a ContraDB program URL above and tap \"Fetch program\".';

  @override
  String get importContraDbEmptyProgram =>
      'No dances or notes found on that program page.';

  @override
  String get importContraDbResolveError =>
      'Couldn\'t import the ContraDB program. Try again.';

  @override
  String importContraDbProgramProgress(int done, int total) {
    return 'Importing dance $done of $total…';
  }

  @override
  String get importContraDbProgramConnectionFailed =>
      'Couldn\'t reach the online archives, so nothing was imported. Try again once you\'re online.';

  @override
  String get importContraDbProgramCancelled =>
      'Import canceled — nothing was added.';

  @override
  String importContraDbActivityCount(int activities, int dances, int notes) {
    String _temp0 = intl.Intl.pluralLogic(
      activities,
      locale: localeName,
      other: '$activities activities',
      one: '1 activity',
    );
    String _temp1 = intl.Intl.pluralLogic(
      dances,
      locale: localeName,
      other: '$dances dances',
      one: '1 dance',
    );
    String _temp2 = intl.Intl.pluralLogic(
      notes,
      locale: localeName,
      other: '$notes notes',
      one: '1 note',
    );
    return '$_temp0 ($_temp1, $_temp2)';
  }

  @override
  String get importContraDbDanceFallback => 'ContraDB dance';

  @override
  String get importEventDateNone => 'No date set';

  @override
  String get importEventDateLabel => 'Event date';

  @override
  String get importEventDateSet => 'Set date';

  @override
  String get importEventDateClear => 'Clear event date';

  @override
  String get importEventDateDetected =>
      'Date detected from title — check it before importing.';

  @override
  String get importTitleListTitle => 'Import from title list';

  @override
  String get importCollectionLoadError =>
      'Couldn\'t load your collection. Nothing was changed. Try again.';

  @override
  String get importTitleListDancesLabel => 'Dance titles (one per line)';

  @override
  String get importTitleListDancesHint =>
      'Paste one dance title per line.\nUnrecognized lines are kept as notes.';

  @override
  String get importTitleListEmptyHint =>
      'Paste a list of dance titles above to preview the program.';

  @override
  String get importResolving => 'Searching…';

  @override
  String get importResolveOnline => 'Resolve unmatched online';

  @override
  String get importPlaintextImportedOnline => 'Imported online';

  @override
  String get importPlaintextLinked => 'Linked to dance';

  @override
  String get importPlaintextAmbiguous => 'Multiple matches — added as note';

  @override
  String get importPlaintextUnmatched => 'No match — added as note';

  @override
  String get importPlaintextSearchError =>
      'Couldn\'t search online. Try again.';

  @override
  String importPlaintextSlotCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count slots',
      one: '1 slot',
    );
    return '$_temp0';
  }

  @override
  String importPlaintextResolvedNone(int remaining) {
    String _temp0 = intl.Intl.pluralLogic(
      remaining,
      locale: localeName,
      other: '$remaining titles kept as notes',
      one: '$remaining title kept as a note',
    );
    return 'No confident online matches found — $_temp0.';
  }

  @override
  String importPlaintextResolvedLinked(int linked, int remaining) {
    String _temp0 = intl.Intl.pluralLogic(
      linked,
      locale: localeName,
      other: '$linked titles',
      one: '$linked title',
    );
    String _temp1 = intl.Intl.pluralLogic(
      remaining,
      locale: localeName,
      other: '; $remaining still notes.',
      one: '; $remaining still a note.',
      zero: '.',
    );
    return 'Linked $_temp0 online$_temp1';
  }

  @override
  String importPlaintextResolveConnectionFailed(int linked) {
    String _temp0 = intl.Intl.pluralLogic(
      linked,
      locale: localeName,
      other: ' — $linked titles linked online.',
      one: ' — $linked title linked online.',
      zero: '.',
    );
    return 'Stopped looking up titles after a connection failure$_temp0 Try the rest again once you\'re online.';
  }

  @override
  String importPlaintextResolveCancelled(int linked) {
    String _temp0 = intl.Intl.pluralLogic(
      linked,
      locale: localeName,
      other: ' — $linked titles linked online.',
      one: ' — $linked title linked online.',
      zero: '.',
    );
    return 'Stopped looking up titles$_temp0';
  }

  @override
  String get importReviewClose => 'Close import';

  @override
  String get importReviewDiscardTitle => 'Discard this import?';

  @override
  String get importReviewDiscardBody =>
      'If you leave now, the list you are reviewing and the choices you made on it are discarded.';

  @override
  String importReviewDiscardBodyImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The $count dances you already imported stay in your collection.',
      one: 'The 1 dance you already imported stays in your collection.',
    );
    return 'If you leave now, the list you are reviewing and the choices you made on it are discarded. $_temp0';
  }

  @override
  String importReviewAlreadyImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count already imported · leaving won\'t remove them',
      one: '1 already imported · leaving won\'t remove it',
    );
    return '$_temp0';
  }

  @override
  String importReviewSelectedOnly(int count) {
    return 'Review selected ($count)';
  }

  @override
  String importReviewShowingSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Showing $count selected dances',
      one: 'Showing 1 selected dance',
    );
    return '$_temp0';
  }

  @override
  String get importReviewShowAll => 'Show all';

  @override
  String get importReviewKeepReviewing => 'Keep reviewing';

  @override
  String get importReviewSourceLabel => 'Source';

  @override
  String importReviewFromSource(String source) {
    return 'Import from $source.';
  }

  @override
  String importReviewDancesFromSource(String source) {
    return 'Import dances from $source.';
  }

  @override
  String get importSourceLabelGenericJson => 'a Caller\'s Compendium JSON file';

  @override
  String get fileDialogTypeBackupJson => 'Backup (JSON)';

  @override
  String get fileDialogTypeCompendiumShare => 'Compendium share';

  @override
  String get fileDialogTypeCompanionUsr => 'Caller\'s Companion .USR';

  @override
  String get fileDialogTypeDanceOrganiser => 'Dance Organiser database';

  @override
  String get fileDialogTypeDiagnosticsLog => 'Diagnostics log';

  @override
  String get fileDialogTypeMacosUpdate => 'Caller\'s Compendium update';

  @override
  String get fileDialogTypeImages => 'Images';

  @override
  String get importSourceLabelCallersBox => 'The Caller\'s Box';

  @override
  String get importSourceLabelContraDb => 'ContraDB';

  @override
  String get importSourceLabelCallersCompanionUsr =>
      'a Caller\'s Companion .USR file';

  @override
  String get importSourceLabelDanceOrganiser => 'a Dance Organiser database';

  @override
  String get importSourceLabelTitleList => 'a list of titles';

  @override
  String get importReviewTitleListSubtitle =>
      'Paste one dance title per line. Every title is listed for review — the ones you already have are shown but never re-imported, and nothing is added to your collection until you confirm.';

  @override
  String get importReviewPasteTitles => 'Dance titles, one per line';

  @override
  String importReviewTitleListCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count titles',
      one: '1 title',
      zero: 'No titles yet',
    );
    return '$_temp0';
  }

  @override
  String importReviewTitleListDuplicates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count repeated titles ignored',
      one: '1 repeated title ignored',
    );
    return '$_temp0';
  }

  @override
  String importTitleListTooManyTitles(int count, int max) {
    return 'That\'s $count titles. Import up to $max at a time.';
  }

  @override
  String get importTitleListTextTooLong =>
      'That paste is too long to read as a list of titles. Try pasting a shorter list.';

  @override
  String importReviewTitleListProgress(int done, int total) {
    return 'Searching $done of $total…';
  }

  @override
  String importReviewCommitProgress(int done, int total) {
    return '$done / $total';
  }

  @override
  String get importReviewCommitFinishing => 'Finishing the import…';

  @override
  String importReviewTitleListPasted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pasted titles',
      one: '1 pasted title',
    );
    return '$_temp0';
  }

  @override
  String importReviewProgramAmbiguousLine(String title) {
    return '\"$title\" — pick one, or leave as a note';
  }

  @override
  String importReviewAmbiguousGroup(String title) {
    return '\"$title\" — pick one, or leave it skipped';
  }

  @override
  String importReviewMetadataAuthor(String author) {
    return 'By $author';
  }

  @override
  String importReviewMetadataFormation(String formation) {
    return '$formation';
  }

  @override
  String importReviewMetadataSource(String source) {
    return 'From $source';
  }

  @override
  String importReviewTitleListToImport(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count to import',
      one: '1 to import',
    );
    return '$_temp0';
  }

  @override
  String importReviewTitleListAmbiguous(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count need a choice',
      one: '1 needs a choice',
    );
    return '$_temp0';
  }

  @override
  String importReviewTitleListOwned(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count already in your collection',
      one: '1 already in your collection',
    );
    return '$_temp0';
  }

  @override
  String importReviewTitleListNotFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count not found',
      one: '1 not found',
    );
    return '$_temp0';
  }

  @override
  String importReviewTitleListOwnedBy(String authors) {
    return 'You already have this, by $authors.';
  }

  @override
  String get importReviewTitleListOwnedUnknownAuthor =>
      'You already have this dance.';

  @override
  String importReviewTitleListOwnedMany(int count) {
    return 'You have $count dances with this title.';
  }

  @override
  String get importTitleListReasonNoResults =>
      'The Caller\'s Box has no dance by this name.';

  @override
  String get importTitleListReasonNoExactMatch =>
      'Only near matches — nothing titled exactly this.';

  @override
  String get importTitleListReasonMultipleExactMatches =>
      'Several dances share this exact title, so it isn\'t clear which you meant.';

  @override
  String get importTitleListReasonFetchError =>
      'Couldn\'t reach The Caller\'s Box for this title.';

  @override
  String get importTitleListReasonConnectionFailed =>
      'Couldn\'t reach The Caller\'s Box — check your connection.';

  @override
  String get importTitleListConnectionBanner =>
      'Stopped looking up titles after a connection failure. The titles already in your collection are listed; try the rest once you\'re online.';

  @override
  String get importTitleListReasonLineTooLong =>
      'Too long to be a dance title, so it wasn\'t searched.';

  @override
  String get importReviewTitleListNothingToImport =>
      'Nothing here to import — every title is either already in your collection or couldn\'t be found.';

  @override
  String importReviewSummaryAlreadyOwned(int count) {
    return 'Already in your collection: $count';
  }

  @override
  String importReviewSummaryNotFound(int count) {
    return 'Not found: $count';
  }

  @override
  String importErrorFileTooLarge(int megabytes) {
    return 'That file is larger than the $megabytes MB limit. Choose a smaller file and try again.';
  }

  @override
  String get archiveIntakeRejectedTooLarge =>
      'That file is too large to import.';

  @override
  String get archiveIntakeRejectedUnreadable =>
      'Couldn\'t read the shared file. Try again, or ask the sender to share it again.';

  @override
  String get archiveIntakeRejectedEmpty => 'That file is empty.';

  @override
  String get danceLinkRefusedNewerVersion =>
      'This dance code was made by a newer version of Caller\'s Compendium. Update the app to open it.';

  @override
  String get danceLinkRefusedDamaged =>
      'This dance code is damaged or incomplete, so it can\'t be opened.';

  @override
  String get danceLinkRefusedNotADance =>
      'This code isn\'t a Caller\'s Compendium dance code.';

  @override
  String get danceLinkRefusedNoContent =>
      'This dance code doesn\'t contain any dances or programs.';

  @override
  String get importScanDanceCode => 'Scan a dance code';

  @override
  String get importScanNoCode =>
      'No dance code was found in the picture. Make sure the whole code is in it and sharp.';

  @override
  String get importScanUnreadable => 'The picture couldn\'t be read.';

  @override
  String get importDanceCodePicture => 'Dance code from a picture…';

  @override
  String get importPhotoText => 'From a photo of text…';

  @override
  String get importPhotoTextTitle => 'Import from a photo of text';

  @override
  String get importPhotoTextHelp =>
      'Read a written or printed dance from a picture, then correct the text here. Put the title on the first line, then details such as \"Formation: Improper\", then one figure per line, each starting with a phrase or a count, such as \"A1 (8) neighbor swing\". Another picture\'s text is added at the end. Leave a blank line only before the title of another dance. Nothing is added until you review and confirm.';

  @override
  String get importPhotoTextFieldLabel => 'Text of the dance';

  @override
  String get importPhotoTextChosen => 'Text from a photo';

  @override
  String importScanTooLarge(int limit) {
    return 'This picture is larger than $limit MB, so it wasn\'t read. Choose a smaller one.';
  }

  @override
  String get importScanNoCamera =>
      'This device has no camera app to take the photo. Choose \"Dance code from a picture…\" instead.';

  @override
  String get importScanCameraOff =>
      'Camera access is off for Caller\'s Compendium. To scan a code, turn it on in the Settings app.';

  @override
  String get archiveIntakeRejectedNotArchive =>
      'That file isn\'t a Caller\'s Compendium share file.';

  @override
  String get archiveIntakeRejectedNoContent =>
      'That file didn\'t contain any dances or programs.';

  @override
  String get archiveIntakeRejectedBackup =>
      'That file is a backup, not a share file. To bring it into this device, go to Settings ▸ General and choose Restore from a backup.';

  @override
  String get importErrorInsecureScheme =>
      'Imports must use a secure https:// URL.';

  @override
  String get importErrorBlockedHost =>
      'That URL points to a network location the app can\'t import from. Check the URL and try again.';

  @override
  String get importErrorInvalidUrl =>
      'That doesn\'t look like a valid http(s) URL.';

  @override
  String get importErrorUnsupportedSharedLink =>
      'That link isn\'t supported for import.';

  @override
  String get importErrorTooManyRedirects =>
      'That URL redirected too many times. Open it in a browser to find its final address, then use that instead.';

  @override
  String get importErrorResponseTooLarge =>
      'That response was too large to import.';

  @override
  String get importErrorEmptyUrl => 'Enter a URL to import from.';

  @override
  String importErrorTimeout(int seconds) {
    return 'The request timed out after ${seconds}s. Check the URL and your connection, then try again.';
  }

  @override
  String get importErrorUnreachable =>
      'Couldn\'t reach that URL. Check the URL and your connection, then try again.';

  @override
  String importErrorHttpStatus(int status) {
    return 'The server sent an unexpected response (code $status). Check the URL and try again.';
  }

  @override
  String get importErrorHttpNotFound =>
      'Nothing was found at that address. Check the URL, then try again.';

  @override
  String get importErrorHttpBusy =>
      'That server is busy or having trouble. Try again in a minute.';

  @override
  String get importErrorEmptyResponse =>
      'The URL returned an empty response. Check that the link points to the data you want to import, then try again.';

  @override
  String get importErrorCallersBoxEmptyInput =>
      'Enter a Caller\'s Box dance URL or id to import from.';

  @override
  String get importErrorCallersBoxInvalidUrl =>
      'That doesn\'t look like a Caller\'s Box dance URL or a numeric id.';

  @override
  String get importErrorCallersBoxMissingId =>
      'That Caller\'s Box URL is missing a dance id (…dance.php?id=N).';

  @override
  String get importErrorCallersBoxUnsupportedHost =>
      'That link isn\'t a supported Caller\'s Box link. Paste a link from ibiblio.org or www.ibiblio.org under /contradance/thecallersbox/, or enter the dance\'s numeric id.';

  @override
  String get importErrorCallersBoxEmptySearch =>
      'Enter a title or by-phrase figures to search The Caller\'s Box.';

  @override
  String importErrorSearchTimeout(int seconds) {
    return 'The search timed out after ${seconds}s. Check your connection, then try again.';
  }

  @override
  String get importErrorCallersBoxUnreachable =>
      'Couldn\'t reach The Caller\'s Box. Check your connection, then try again.';

  @override
  String importErrorCallersBoxTimeout(int seconds) {
    return 'The Caller\'s Box didn\'t respond within ${seconds}s. Check your connection, then try again.';
  }

  @override
  String importErrorCallersBoxHttpStatus(int status) {
    return 'The Caller\'s Box sent an unexpected response (code $status). Try again in a minute.';
  }

  @override
  String get importErrorCallersBoxHttpNotFound =>
      'The Caller\'s Box has no dance with that id. Check the number or link, then try again.';

  @override
  String get importErrorCallersBoxHttpBusy =>
      'The Caller\'s Box is busy right now. Try again in a minute.';

  @override
  String get importErrorCallersBoxEmptyPage =>
      'The Caller\'s Box returned an empty page. Try again in a minute.';

  @override
  String get importErrorCallersBoxNoDance =>
      'The Caller\'s Box returned no importable dance. Check the id or link, then try again.';

  @override
  String get importErrorCallersBoxImportFailed =>
      'The Caller\'s Box dance couldn\'t be imported.';

  @override
  String get importErrorContraDbEmptyTitle =>
      'Enter a title or author to search ContraDB.';

  @override
  String get importErrorContraDbUnsupportedFigure =>
      'ContraDB Figure searches use a complete move name, such as \"box circulate\".';

  @override
  String get importErrorContraDbUnsupportedAdvanced =>
      'ContraDB can only run Advanced searches made of \"All of\", \"Any of\", and \"None of\" groups of \"Has figure\" and \"Sequence (then)\" conditions. Remove tags, figure sections, moves ContraDB has no exact match for, and other conditions to search ContraDB.';

  @override
  String get importErrorContraDbEmptyDanceInput =>
      'Enter a ContraDB dance URL or id to import from.';

  @override
  String get importErrorContraDbInvalidDanceUrl =>
      'That doesn\'t look like a ContraDB dance URL or a numeric id.';

  @override
  String get importErrorContraDbMissingDanceId =>
      'That ContraDB URL is missing a dance id (…/dances/N).';

  @override
  String get importErrorContraDbEmptyProgramInput =>
      'Enter a ContraDB program URL or id to import from.';

  @override
  String get importErrorContraDbInvalidProgramUrl =>
      'That doesn\'t look like a ContraDB program URL or a numeric id.';

  @override
  String get importErrorContraDbMissingProgramId =>
      'That ContraDB URL is missing a program id (…/programs/N).';

  @override
  String get importErrorContraDbInvalidProgramLink =>
      'That doesn\'t look like a ContraDB program link.';

  @override
  String get importErrorContraDbUnsupportedHost =>
      'That link isn\'t from a supported ContraDB host. Paste a link from contradb.com or www.contradb.com, or enter the dance\'s or program\'s numeric id.';

  @override
  String get importErrorContraDbUnreachable =>
      'Couldn\'t reach ContraDB. Check your connection, then try again.';

  @override
  String importErrorContraDbTimeout(int seconds) {
    return 'ContraDB didn\'t respond within ${seconds}s. Check your connection, then try again.';
  }

  @override
  String importErrorContraDbHttpStatus(int status) {
    return 'ContraDB sent an unexpected response (code $status). Try again in a minute.';
  }

  @override
  String get importErrorContraDbHttpNotFound =>
      'ContraDB has no dance with that id. Check the number or link, then try again.';

  @override
  String get importErrorContraDbHttpBusy =>
      'ContraDB is busy right now. Try again in a minute.';

  @override
  String get importErrorContraDbEmptyResponse =>
      'ContraDB returned an empty response. Try again in a minute.';

  @override
  String get importErrorContraDbNoDance =>
      'ContraDB returned no importable dance. Check the id or link, then try again.';

  @override
  String get importErrorContraDbImportFailed =>
      'The ContraDB dance couldn\'t be imported.';

  @override
  String get importIssueGeneric => 'This item was imported with a note.';

  @override
  String get importIssueProgramEmptySlot =>
      'Skipped an empty slot in a program.';

  @override
  String get importIssueProgramDeletedDance =>
      'A program referenced a dance deleted in Caller\'s Companion; left that slot out.';

  @override
  String get importIssueProgramUnresolvedDance =>
      'A program referenced a dance that wasn\'t imported; kept the slot as a text placeholder.';

  @override
  String get importIssueProgramUnresolvedVenue =>
      'A program referenced a venue that wasn\'t imported; kept the program without a venue link.';

  @override
  String get importIssueArchiveReadError =>
      'An entry in the shared file couldn\'t be read and was skipped.';

  @override
  String get importIssueArchiveReadWarning =>
      'The shared file reported a warning while decoding.';

  @override
  String get importIssueArchiveNewerSchema =>
      'This was made by a newer version of Caller\'s Compendium. Update the app before importing, or some details may be left out.';

  @override
  String importIssueArchiveEntriesUnreadable(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries couldn\'t be read and won\'t be imported.',
      one: '1 entry couldn\'t be read and won\'t be imported.',
    );
    return '$_temp0';
  }

  @override
  String importIssueArchiveCustomFieldKeyConflict(String label, String key) {
    return 'Your custom field \"$label\" has a different type or other choices in this file, so the file\'s values for it go into the field with the key \"$key\" instead, which is added if you don\'t have it yet. Your field is unchanged.';
  }

  @override
  String get importIssueArchiveCustomFieldKeyConflictGeneric =>
      'A custom field in this file couldn\'t use its key, which is already taken, so its values go into a field with a numbered key instead.';

  @override
  String get importIssueUsrFileTruncated =>
      'This file looks incomplete — only part of it could be read. Copy it again from the original and re-import.';

  @override
  String get importIssueUsrFiguresFromDanceRows =>
      'The figures couldn\'t be read from this file, so dances may arrive without figures. Check the original file, or re-export it from Caller\'s Companion.';

  @override
  String get importIssueUsrPhraseGroupsOrphaned =>
      'Some figures couldn\'t be matched to a dance and were left out. Check that your dances arrived complete, or copy the file again from the original.';

  @override
  String get importIssueUsrLinesDropped =>
      'Some very long figure lines were left out. The rest of each dance was imported.';

  @override
  String get importIssueUsrSetsSkipped =>
      'Programs couldn\'t be fully read from this file, so some may be missing or arrive without their dances. Check them after importing.';

  @override
  String get importIssueUsrRelatedRowsSkipped =>
      'Some related-dance links in this file were invalid and were skipped.';

  @override
  String get importIssueUsrTermsSkipped =>
      'Some of this file\'s glossary terms were too long to keep, or couldn\'t be read, and were left out.';

  @override
  String get importIssueDirectionUnmapped =>
      'A Becket direction wasn\'t recognized; defaulted to clockwise.';

  @override
  String get importIssueBecketAssumedClockwise =>
      'A Becket formation didn\'t say which way it turns; read as clockwise (CW).';

  @override
  String get importIssueCsvValueKeptInNotes =>
      'A value didn\'t fit its field; it was kept in the calling notes.';

  @override
  String importIssueCsvValueKeptInNotesColumn(int column) {
    return 'The value in column $column didn\'t fit its field; it was kept in the calling notes.';
  }

  @override
  String get importIssueFormationUnclassified =>
      'A formation couldn\'t be recognized; kept as a detail on \"other\".';

  @override
  String get importIssuePhraseStructureUnreadable =>
      'A phrase structure couldn\'t be read; a default structure was used.';

  @override
  String get importIssueProgressionUnmapped =>
      'A progression wasn\'t recognized; recorded as \"other\".';

  @override
  String get importIssueMetadataOnlyStub =>
      'Only the dance\'s details were available (no figures), so it was imported without figures.';

  @override
  String importIssueDateAssumedMdy(String field) {
    return 'An ambiguous $field date was read as month/day (US ordering); check it if the source used day-first ordering.';
  }

  @override
  String importIssueDateReducedPrecision(int year, String field) {
    return 'Only the year $year could be read from the $field date; no month or day was present.';
  }

  @override
  String get importIssueMissingTitle =>
      'The dance had no title; a placeholder title was used. Edit it before committing.';

  @override
  String get importIssueProgramUnparsedDate =>
      'An event date couldn\'t be read; left unset.';

  @override
  String get importIssueRatingOutOfRange =>
      'A rating was outside the 1–5 scale; left unrated.';

  @override
  String get importIssueUnmappedFormation =>
      'A formation wasn\'t recognized; preserved as free-text detail.';

  @override
  String get importIssueUnmappedLevel =>
      'A level wasn\'t recognized; left unspecified.';

  @override
  String importIssueNewLevel(String level) {
    return 'The level \"$level\" is added to your difficulty levels.';
  }

  @override
  String get importIssueUnmappedProgression =>
      'A progression wasn\'t recognized; defaulted to single.';

  @override
  String get importIssueBarsMeterUnstated =>
      'This dance counts in bars but states no meter, so each bar was counted as 2 beats. Check its counts.';

  @override
  String get importIssueBarsMeterMixed =>
      'This dance counts in bars but names meters of different bar lengths, so each bar was counted as 2 beats. Check its counts.';

  @override
  String get importIssueUnmappedType =>
      'A dance type wasn\'t recognized; imported as a contra and preserved in the notes.';

  @override
  String get importIssueDanceOrganiserFormUndecided =>
      'Its style doesn\'t say whether it\'s a contra, English or square dance. It will be imported as a contra, with its style and format in the notes; change the type when you edit it.';

  @override
  String get importIssueDanceOrganiserInstructionsIncomplete =>
      'Its instructions couldn\'t be read in full; what was read is kept.';

  @override
  String get importIssueDanceOrganiserProgrammeIncomplete =>
      'Some events\' programs were too long to read in full; what was read is kept.';

  @override
  String get importIssueDanceOrganiserEventsSkipped =>
      'The file has more events than can be imported at once; the rest were left out.';

  @override
  String get importIssueDanceOrganiserEventsUnreadable =>
      'The events in this file couldn\'t be read, so only its dances can be imported.';

  @override
  String importIssueUnparsedDate(String field) {
    return 'The $field date couldn\'t be read; left unset.';
  }

  @override
  String get importIssueCcUserFieldKeyAdjusted =>
      'A Caller\'s Companion field\'s key was adjusted to keep it valid and unique; its name is kept.';

  @override
  String get importIssueCcUserFieldLabelMissing =>
      'A Caller\'s Companion field had no name, so it was given a generic one.';

  @override
  String get importIssueUnparsedRating =>
      'A rating couldn\'t be read; left unrated.';

  @override
  String get importIssueFiguresUnreadable =>
      'The figures couldn\'t be read; no figures were imported.';

  @override
  String get importIssueBeatsUnreadable =>
      'A beat count couldn\'t be read; used 0.';

  @override
  String get importIssueNoFiguresTable =>
      'The page had no figures, so the dance was imported without figures.';

  @override
  String get importIssueMoveFallback =>
      'A figure couldn\'t be matched to a known move; imported as an unrecognized figure.';

  @override
  String importIssueMoveFallbackAt(int position) {
    return 'Figure $position couldn\'t be matched to a known move; imported as an unrecognized figure.';
  }

  @override
  String get importIssueParamUnmapped =>
      'One of a figure\'s settings couldn\'t be matched, so its default value was used.';

  @override
  String importIssueParamValueUnmapped(String param) {
    return 'The $param setting couldn\'t be converted, so its default value was used.';
  }

  @override
  String importIssueParamCountUnmapped(int provided, int mapped) {
    return 'A figure had $provided settings but only $mapped could be matched; the extras were ignored.';
  }

  @override
  String get importIssueRelatedDanceUnresolved =>
      'A related-dance link pointed at a dance that wasn\'t imported; the link was skipped.';

  @override
  String get importIssueDuplicateExternalIdInBatch =>
      'The source listed this dance twice in one import; the repeated copy was left out.';

  @override
  String get importDateFieldComposed => 'composed';

  @override
  String get importDateFieldRevised => 'revised';

  @override
  String get importRecordErrorDiscover => 'This record couldn\'t be found.';

  @override
  String get importRecordErrorEmptyFile =>
      'That file or text is empty. Choose a file that has content, or paste the text again.';

  @override
  String get importRecordErrorNotJson =>
      'This isn\'t valid JSON. Choose the .json file the source exported, or paste its JSON again.';

  @override
  String get importRecordErrorNotCompendiumArchive =>
      'This isn\'t a share file. Choose a .json or .ccshare file exported from this app.';

  @override
  String get importRecordErrorNotCallersBoxDance =>
      'This isn\'t a Caller\'s Box dance. Check that you copied a dance from The Caller\'s Box, then try again.';

  @override
  String get importRecordErrorNotContraDbDance =>
      'This isn\'t a ContraDB dance. Check that you copied a dance page from ContraDB, then try again.';

  @override
  String get importRecordErrorNotUsrDatabase =>
      'This isn\'t a Caller\'s Companion data file (.USR). In Caller\'s Companion, find the .USR file in its data folder.';

  @override
  String get importRecordErrorNotAccessDatabase =>
      'This isn\'t a Dance Organiser database. Choose DanceOrg.mdb from the Dance Organiser folder.';

  @override
  String get importRecordErrorEncryptedDatabase =>
      'This database is encrypted, and Caller\'s Compendium can\'t read an encrypted database.';

  @override
  String get importRecordErrorNotDanceOrganiserDatabase =>
      'This database has no Dance Organiser dances. Choose DanceOrg.mdb from the Dance Organiser folder.';

  @override
  String get importRecordErrorFileTooLarge =>
      'That file is too large to import. Choose a smaller file, or split it into parts.';

  @override
  String get importRecordErrorNoDanceAtId =>
      'No dance was found there. Check the Caller\'s Box dance id or link, then try again.';

  @override
  String get importRecordErrorFetch => 'This record couldn\'t be fetched.';

  @override
  String get importRecordErrorParse => 'This record couldn\'t be read.';

  @override
  String get importRecordErrorDedupe => 'This record couldn\'t be processed.';

  @override
  String get importRecordErrorCommit => 'This record couldn\'t be saved.';

  @override
  String get importReviewUsrSubtitle =>
      'Choose the Caller\'s Companion .USR file to migrate its dances and program history. Nothing is added to your library until you review and confirm.';

  @override
  String get importReviewChooseUsr => 'Choose .USR file…';

  @override
  String get importDanceOrganiserHint =>
      'Choose your Dance Organiser database, DanceOrg.mdb, to bring its dances and events across. It holds Colin Hume\'s repertoire as well as yours. No dances are selected initially. Choose the dances to import in the review. Events are selected if present; untick them if you imported them before. Nothing is added to your library until you confirm.';

  @override
  String get importDanceOrganiserPickFile => 'Choose DanceOrg.mdb…';

  @override
  String get importDanceOrganiserFiltersTitle => 'Choose dances';

  @override
  String get importDanceOrganiserFiltersHint =>
      'Nothing is selected yet. Set any of these and select the dances that match, or choose dances one by one below.';

  @override
  String get importDanceOrganiserFilterHasInstructions =>
      'Only dances with instructions';

  @override
  String get importDanceOrganiserFilterMinCalled => 'Called at least';

  @override
  String get importDanceOrganiserFilterMinCalledHelp =>
      'Times called, as Dance Organiser counts them';

  @override
  String get importDanceOrganiserFilterFormat => 'Format';

  @override
  String get importDanceOrganiserFilterStyle => 'Style';

  @override
  String get importDanceOrganiserFilterAny => 'Any';

  @override
  String get importDanceOrganiserSelectMatching => 'Select matching dances';

  @override
  String get importDanceOrganiserSelectNone => 'Select none';

  @override
  String importDanceOrganiserSelectedCount(int selected, int total) {
    return '$selected of $total selected';
  }

  @override
  String get importDanceOrganiserEventsTitle => 'Events';

  @override
  String importDanceOrganiserEventsImport(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Bring its $count events across as programs',
      one: 'Bring its 1 event across as a program',
    );
    return '$_temp0';
  }

  @override
  String importDanceOrganiserEventsSummary(int performed, int drafts) {
    return 'Already held, marked performed: $performed. Still to come, as drafts: $drafts.';
  }

  @override
  String importDanceOrganiserVenuesNew(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new venues: $names',
      one: 'New venue: $names',
    );
    return '$_temp0';
  }

  @override
  String importDanceOrganiserVenuesMatched(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count venues you already have: $names',
      one: 'Venue you already have: $names',
    );
    return '$_temp0';
  }

  @override
  String get importDanceOrganiserVenuesAsText =>
      'Venue records are off, so each program keeps its venue as text, and venue contacts are not brought across.';

  @override
  String get importDanceOrganiserEventsNotes =>
      'Notes on these events, and any time or fee text that can\'t be read as one, become program notes, which sync to your devices and can appear in set lists and files you share.';

  @override
  String get importDanceOrganiserEventTimeLabel => 'Time';

  @override
  String get importDanceOrganiserEventFeeLabel => 'Fee';

  @override
  String get importDanceOrganiserEventUntitled => 'Dance Organiser event';

  @override
  String importReviewChosenFileKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'share': 'Caller\'s Compendium share file',
      'json': 'JSON file',
      'usr': 'Caller\'s Companion file',
      'mdb': 'Dance Organiser database',
      'csv': 'Spreadsheet (CSV)',
      'text': 'Text or Markdown file',
      'other': 'File',
    });
    return '$_temp0';
  }

  @override
  String importReviewChosenFileSizeKb(int size) {
    final intl.NumberFormat sizeNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String sizeString = sizeNumberFormat.format(size);

    return '$sizeString KB';
  }

  @override
  String importReviewChosenFileSizeMb(double size) {
    final intl.NumberFormat sizeNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String sizeString = sizeNumberFormat.format(size);

    return '$sizeString MB';
  }

  @override
  String importReviewChosenFileDetails(String kind, String size) {
    return '$kind · $size';
  }

  @override
  String importReviewChosenFileDances(int dances) {
    String _temp0 = intl.Intl.pluralLogic(
      dances,
      locale: localeName,
      other: '$dances dances',
      one: '1 dance',
    );
    return '$_temp0';
  }

  @override
  String importReviewChosenFileDancesAndPrograms(int dances, int programs) {
    String _temp0 = intl.Intl.pluralLogic(
      dances,
      locale: localeName,
      other: '$dances dances',
      one: '1 dance',
    );
    String _temp1 = intl.Intl.pluralLogic(
      programs,
      locale: localeName,
      other: '$programs programs',
      one: '1 program',
    );
    return '$_temp0, $_temp1';
  }

  @override
  String get importReviewChosenFileClear => 'Clear';

  @override
  String get importReviewGenericSubtitle =>
      'Choose a file, paste its contents, or fetch it from a URL. Nothing is added to your collection until you review and confirm.';

  @override
  String get importReviewChooseFile => 'Choose file…';

  @override
  String get importReviewUrlLabel => 'Dance URL or id';

  @override
  String get importReviewUrlLabelGeneric => 'Import from URL';

  @override
  String get importReviewUrlHint =>
      'https://www.ibiblio.org/contradance/thecallersbox/dance.php?id=1  · or · 1';

  @override
  String get importReviewUrlHintGeneric => 'https://…';

  @override
  String get importReviewFetch => 'Fetch';

  @override
  String get importReviewPasteJson => 'Or paste JSON';

  @override
  String get importReviewReviewButton => 'Review import';

  @override
  String importReviewWillImport(int importable, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      importable,
      locale: localeName,
      other: '$importable dances',
      one: '1 dance',
    );
    return 'Will import: $_temp0 (of $total)';
  }

  @override
  String importReviewWillImportPrograms(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programs',
      one: '1 program',
    );
    return 'Programs to import: $_temp0';
  }

  @override
  String get importReviewCouldNotRead => 'Couldn\'t read the import';

  @override
  String get importReviewPlanFailedBody =>
      'Couldn\'t read this import. Nothing was added. Try again; if it keeps happening, the file may be damaged.';

  @override
  String get importReviewNoDancesTitle => 'No dances found';

  @override
  String get importReviewNoDancesBody =>
      'The file did not contain any dances to import.';

  @override
  String get importReviewTryAnother => 'Try another file';

  @override
  String get importReviewImported => 'Imported';

  @override
  String get importReviewImportAndEdit => 'Import and edit';

  @override
  String importReviewStructured(int structured, int total) {
    return '$structured/$total structured';
  }

  @override
  String get importReviewCustom => 'Unrecognized';

  @override
  String get importReviewNoFigures => 'No figures';

  @override
  String get importReviewOptionNewDance => 'New dance';

  @override
  String get importReviewBulkSetAllLabel => 'Set all matched dances to:';

  @override
  String get importReviewBulkReimport => 'Re-import';

  @override
  String get importReviewBulkSkip => 'Skip';

  @override
  String get importReviewBulkSkipAmbiguous => 'Skip all possible matches';

  @override
  String get importReviewOptionSkip => 'Skip';

  @override
  String importReviewOptionReimport(String title) {
    return 'Re-import onto \"$title\"';
  }

  @override
  String get importReviewReimportTitleAndCredit =>
      'Also update title and credit';

  @override
  String importReviewReimportTitleAndCreditHint(String title) {
    return 'Takes this file\'s title and author credit for \"$title\". Your rating, tags, notes and links stay as they are.';
  }

  @override
  String importReviewLeaveOutPassage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'these $count figures',
      one: 'this figure',
    );
    return 'Leave $_temp0 out of the count';
  }

  @override
  String importReviewLeaveOutPassageHint(String heading, String label) {
    return '\"$heading\" uses $label again. Tick this if it is danced in place of figures above it, such as another ending. If it is more of the dance, leave it.';
  }

  @override
  String importReviewPassagesNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count dances have figures that may not add to their count. They do unless you tick the box on each dance.',
      one:
          '1 dance has figures that may not add to its count. They do unless you tick the box on that dance.',
    );
    return '$_temp0';
  }

  @override
  String get importReviewOptionDuplicate => 'Import as a new (duplicate) dance';

  @override
  String get importReviewPossibleMatch =>
      'Possible match — choose how to import:';

  @override
  String get importReviewPossibleTitleMatch =>
      'Possibly a dance you already have, under another title — choose how to import:';

  @override
  String get importReviewUncheckedTitle => 'Couldn\'t check for duplicates';

  @override
  String importReviewCandidateFigures(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figures',
      one: '1 figure',
    );
    return '$_temp0';
  }

  @override
  String get importReviewCompareChoose =>
      'Choose one of your dances below to compare it with this one.';

  @override
  String get importReviewCandidatesIndistinguishable =>
      'Some dances in your collection look exactly alike, so none of them is offered here to replace or link to. You can still import this one as a new dance, or skip it.';

  @override
  String importReviewOptionPossibleTitle(String title) {
    return 'Same dance under another title — replace \"$title\" with this version';
  }

  @override
  String importReviewOptionLink(String title, int percent) {
    return 'Same dance — replace \"$title\" with this version ($percent% match)';
  }

  @override
  String importReviewOverwriteWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count existing dances will be overwritten',
      one: '1 existing dance will be overwritten',
    );
    return '$_temp0';
  }

  @override
  String importReviewReimportWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Re-import replaces the figures, formation and progression of $count existing dances, and can change their dance form. Their ratings, tags and notes stay.',
      one:
          'Re-import replaces the figures, formation and progression of 1 existing dance, and can change its dance form. Its rating, tags and notes stay.',
    );
    return '$_temp0';
  }

  @override
  String importReviewReimportTitleWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count of them also take the file\'s title and credit.',
      one: '1 of them also takes the file\'s title and credit.',
    );
    return '$_temp0';
  }

  @override
  String importReviewReimportRemovesWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count of them become another dance form and lose their Barnes reference, Starts improper mark, tempo or beats a bar, as their rows say.',
      one:
          '1 of them becomes another dance form and loses its Barnes reference, Starts improper mark, tempo or beats a bar, as its row says.',
    );
    return '$_temp0';
  }

  @override
  String importReviewWarningPrefix(String message) {
    return 'Warning: $message';
  }

  @override
  String get importReviewComplete => 'Import complete';

  @override
  String sharedImportSoftCapWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'This import contains $count items — more than expected for a normal share.',
      one:
          'This import contains 1 item — more than expected for a normal share.',
    );
    return '$_temp0';
  }

  @override
  String sharedImportFileContents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return 'In this file · $_temp0';
  }

  @override
  String sharedImportChoreographerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count authors',
      one: '1 author',
    );
    return '$_temp0';
  }

  @override
  String sharedImportDeletedTagCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count deleted tags',
      one: '1 deleted tag',
    );
    return '$_temp0';
  }

  @override
  String importReviewSkippedDances(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dances skipped',
      one: '1 dance skipped',
    );
    return '$_temp0';
  }

  @override
  String get sharedImportSaving => 'Saving the shared collection…';

  @override
  String sharedImportProgramsOnly(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'This share contains $count programs and no dances.',
      one: 'This share contains 1 program and no dances.',
    );
    return '$_temp0';
  }

  @override
  String importReviewSummaryCreated(int count) {
    return 'Created: $count';
  }

  @override
  String importReviewSummaryReimported(int count) {
    return 'Re-imported: $count';
  }

  @override
  String importReviewSummaryLinked(int count) {
    return 'Linked: $count';
  }

  @override
  String importReviewSummaryDuplicated(int count) {
    return 'Duplicated: $count';
  }

  @override
  String importReviewSummaryVariation(int count) {
    return 'Imported as a variation: $count';
  }

  @override
  String importReviewSummarySkipped(int count) {
    return 'Skipped: $count';
  }

  @override
  String importReviewSummaryUnreadable(int count) {
    return 'Couldn\'t read: $count';
  }

  @override
  String importReviewSummaryPrograms(int count) {
    return 'Programs: $count';
  }

  @override
  String importReviewSummaryFigures(int count) {
    return 'Figures added to or updated in your Glossary: $count';
  }

  @override
  String importReviewProgramsUpdated(int count) {
    return '$count updated (re-imported)';
  }

  @override
  String importReviewProgramNotes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count program notes:',
      one: '$count program note:',
    );
    return '$_temp0';
  }

  @override
  String importReviewNotes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes:',
      one: '1 note:',
    );
    return '$_temp0';
  }

  @override
  String importReviewRecordsFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count records failed to import:',
      one: '$count record failed to import:',
    );
    return '$_temp0';
  }

  @override
  String importReviewDancesUnreadableProgramsRemain(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count dances couldn\'t be read; the programs can still be imported:',
      one:
          '$count dance couldn\'t be read; the programs can still be imported:',
    );
    return '$_temp0';
  }

  @override
  String importReviewUsrProgramsOnly(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'This file contains $count programs and no dances to import.',
      one: 'This file contains 1 program and no dances to import.',
    );
    return '$_temp0';
  }

  @override
  String importReviewBatchErrors(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count records couldn\'t be read (the rest can still be imported):',
      one: '$count record couldn\'t be read (the rest can still be imported):',
    );
    return '$_temp0';
  }

  @override
  String get importReviewUntitledProgram => 'Untitled program';

  @override
  String get importReviewUndoWithPrograms =>
      'Undo (removes the imported dances and programs)';

  @override
  String get importReviewUndone => 'Import undone.';

  @override
  String get importReviewEditError =>
      'Couldn\'t import that dance to edit. Try again.';

  @override
  String get importUsrEnglishTitle => 'Are these English country dances?';

  @override
  String get importUsrEnglishBody =>
      'Caller\'s Companion often lists English country dances as Contra. If this file holds English dances, they\'re read with English figures, formations and bar counts, and a dance typed Square becomes an English dance in a square set.';

  @override
  String get importUsrEnglishNo => 'No, read their types';

  @override
  String get importUsrEnglishYes => 'Yes, English dances';

  @override
  String get importReviewEditOverwriteTitle =>
      'Replace the existing dance now?';

  @override
  String importReviewEditOverwriteBody(String title) {
    return 'Importing to edit replaces \"$title\" in your collection immediately. The batch Undo will not restore it.';
  }

  @override
  String get importReviewEditOverwriteConfirm => 'Replace';

  @override
  String get importReviewEditReimportTitle =>
      'Re-import onto the existing dance now?';

  @override
  String importReviewEditReimportBody(String title) {
    return 'Importing to edit replaces the figures, formation and progression of \"$title\" in your collection immediately, and can change its dance form. The batch Undo will not restore them.';
  }

  @override
  String importReviewEditReimportTitleAndCreditBody(String title) {
    return 'Importing to edit replaces the figures, formation, progression, title and credit of \"$title\" in your collection immediately, and can change its dance form. The batch Undo will not restore them.';
  }

  @override
  String get importReviewImportError =>
      'Couldn\'t complete the import. Try again.';

  @override
  String get importFileNotText =>
      'Couldn\'t read that file: it isn\'t a share file, or text the app can read. If another app saved it as text, save it again as UTF-8 and try again.';

  @override
  String get importFileUnreadable =>
      'Couldn\'t open that file. Another app may be using it, or it may be on a drive that isn\'t connected.';

  @override
  String importReviewVariationTitle(String title) {
    return 'Variation of \"$title\"?';
  }

  @override
  String importReviewVariationBody(String title) {
    return 'This dance\'s title and author match \"$title\", but its figures are different. Review how they differ, then choose how to import it.';
  }

  @override
  String importReviewOptionVariation(String title) {
    return 'Import as a variation of \"$title\"';
  }

  @override
  String importReviewOptionSameDance(String title) {
    return 'Same dance — replace \"$title\" with this version';
  }

  @override
  String importReviewOptionLinkBack(String title) {
    return 'Also link back to \"$title\" as a related dance';
  }

  @override
  String get importReviewVariationAdded => 'Added';

  @override
  String get importReviewVariationRemoved => 'Removed';

  @override
  String get importReviewVariationShowNote => 'Show note';

  @override
  String get importReviewVariationHideNote => 'Hide note';

  @override
  String importReviewVariationNote(String note) {
    return 'Note: $note';
  }

  @override
  String importReviewVariationMoreDifferences(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more differences not shown',
      one: '1 more difference not shown',
    );
    return '$_temp0';
  }

  @override
  String get danceEditorDetailsSection => 'Details';

  @override
  String get danceEditorTitleRequiredLabel => 'Title';

  @override
  String get danceEditorTitleRequired => 'Title is required';

  @override
  String get danceEditorAuthorsLabel => 'Authors';

  @override
  String get danceEditorFormLabel => 'Type';

  @override
  String get danceEditorFormationLabel => 'Formation';

  @override
  String get danceEditorFormationDetailLabel => 'Formation detail (optional)';

  @override
  String get danceEditorPhraseStructureLabel => 'Phrase structure';

  @override
  String get danceEditorPhraseStructureHint =>
      'Blank = standard A1 A2 B1 B2; else e.g. 6*8*2';

  @override
  String get danceEditorPhrasesNameThem => 'Name the phrases';

  @override
  String get danceEditorPhrasesTitle => 'Phrases';

  @override
  String get danceEditorPhrasesHelp =>
      'Name each part of the tune A, B or C, give its bars and the beats in each bar, and say whether it plays once or twice. A phrase played twice is labeled A1 and A2.';

  @override
  String get danceEditorPhrasesAdd => 'Add phrase';

  @override
  String danceEditorPhrasesInvalid(int maxBars, int maxBeats) {
    return 'Give each phrase from 1 to $maxBars bars and from 1 to $maxBeats beats to the bar. Until then the dance keeps its last valid phrases, and Save saves those.';
  }

  @override
  String danceEditorPhraseBarsLabel(String name) {
    return 'Bars in $name';
  }

  @override
  String danceEditorPhraseBarsRange(int max) {
    return '1 to $max';
  }

  @override
  String danceEditorPhraseBeatsPerBarLabel(String name) {
    return 'Beats per bar in $name';
  }

  @override
  String danceEditorPhraseBeatsPerBarRange(int max) {
    return '1 to $max';
  }

  @override
  String get danceEditorPhraseNameLabel => 'Phrase name';

  @override
  String danceEditorPhrasePlaysLabel(String name) {
    return 'How often $name plays';
  }

  @override
  String get danceEditorPhrasePlaysOnce => 'Once';

  @override
  String get danceEditorPhrasePlaysTwice => 'Twice';

  @override
  String danceEditorPhraseRemove(String name) {
    return 'Remove phrase $name';
  }

  @override
  String get danceEditorPhraseRowsHelp =>
      'Each row is a run of equal phrases: how many there are, the bars in each, and the beats in a bar. The phrase structure below changes with the rows.';

  @override
  String get danceEditorPhraseRowsPhrasesLabel => 'Phrases';

  @override
  String get danceEditorPhraseRowsBarsLabel => 'Bars per phrase';

  @override
  String get danceEditorPhraseRowsBeatsLabel => 'Beats per bar';

  @override
  String danceEditorPhraseRowsRange(int max) {
    return '1 to $max';
  }

  @override
  String get danceEditorPhraseRowsAdd => 'Add row';

  @override
  String danceEditorPhraseRowsRemove(int number) {
    return 'Remove row $number';
  }

  @override
  String danceEditorPhraseRowsRow(int number) {
    return 'Row $number';
  }

  @override
  String danceEditorPhraseRowsInvalid(int max) {
    return 'Give each field a whole number from 1 to $max, in a structure that is not too long. Until then the last valid phrase structure is kept.';
  }

  @override
  String danceEditorPhraseRowsSummary(String labels, int beats) {
    String _temp0 = intl.Intl.pluralLogic(
      beats,
      locale: localeName,
      other: '$beats beats',
      one: '1 beat',
    );
    return '$labels · $_temp0';
  }

  @override
  String get danceEditorPhraseRowsDisabledNote =>
      'These rows show the last valid phrase structure. Fix the phrase structure below to edit them again.';

  @override
  String get danceEditorFiguresSection => 'Figures';

  @override
  String get danceEditorFiguresHelp =>
      'Type a move and choose it from the suggestions, or type a whole line (e.g. \"neighbor balance & swing\") and press Enter. A line typed into an existing figure\'s move replaces that figure. Any text the app can\'t read becomes an unrecognized figure.';

  @override
  String get danceEditorNotesSection => 'Notes';

  @override
  String get danceEditorCallingNotesLabel => 'Calling notes';

  @override
  String get danceEditorHookLabel => 'Hook';

  @override
  String get danceEditorHookHint => 'One-line \"why call this\"';

  @override
  String get danceEditorHookHelper =>
      'Why you would call this dance, in one line. It can appear on calling cards and in what you share.';

  @override
  String get danceEditorWalkthroughLabel => 'Walkthrough';

  @override
  String get danceEditorWalkthroughHelper =>
      'Step-by-step description of the dance and its transitions';

  @override
  String get danceEditorAddWalkthroughStep => 'Add walkthrough step';

  @override
  String get danceEditorWalkthroughStepLabel => 'Walkthrough step (optional)';

  @override
  String danceEditorWalkthroughStepHelper(String managerPath) {
    return 'Enter a step and leave this field to save a reusable default for matching figures, even without saving this dance. Manage defaults in $managerPath.';
  }

  @override
  String danceEditorWalkthroughStepDefaultHelper(String managerPath) {
    return 'Matching figures use your reusable default. If you change it, leaving this field asks whether to update the default or keep the change just for this dance. Manage defaults in $managerPath.';
  }

  @override
  String danceEditorWalkthroughStepOverrideHelper(String managerPath) {
    return 'This wording differs from your reusable default. Leaving this field asks whether to update the default or keep the change just for this dance. Dismissing keeps it local. Manage defaults in $managerPath.';
  }

  @override
  String get danceEditorWalkthroughStepLocalHelper =>
      'This step stays with this dance; leaving this field does not save a reusable default.';

  @override
  String get danceEditorAddWordingOverride =>
      'Customize wording for this dance';

  @override
  String get danceEditorGroupTitleLabel => 'Group title (optional)';

  @override
  String get danceEditorGroupTitleHelper =>
      'A name for the whole group, such as Flutterwheel. It is shown before the group\'s figures, followed by a dash.';

  @override
  String get danceEditorWordingOverrideLabel => 'Figure wording for this dance';

  @override
  String get danceEditorWordingOverrideHelper =>
      'Replaces the rendered line for this figure in this dance. The canonical figure stays searchable.';

  @override
  String get danceEditorResetWordingOverride => 'Use default wording';

  @override
  String danceEditorWordingOverridePreview(Object text) {
    return 'Preview: $text';
  }

  @override
  String get danceEditorSnippetDivergenceTitle => 'Update your saved snippet?';

  @override
  String get danceEditorSnippetDivergenceBody =>
      'This differs from the walkthrough snippet you saved for this figure. Use the new text everywhere, or just in this dance?';

  @override
  String get danceEditorSnippetUseEverywhere => 'Use everywhere';

  @override
  String get danceEditorSnippetJustThisDance => 'Just this dance';

  @override
  String get danceEditorFillWalkthroughFromSnippets => 'Fill from snippets';

  @override
  String get danceEditorFillWalkthroughReplaceTitle => 'Replace walkthrough?';

  @override
  String get danceEditorFillWalkthroughReplaceBody =>
      'This replaces the current walkthrough with text assembled from your figure snippets.';

  @override
  String get danceEditorFillWalkthroughReplaceConfirm => 'Replace';

  @override
  String get danceEditorFillWalkthroughEmpty =>
      'None of these figures have a saved walkthrough snippet yet.';

  @override
  String get settingsWalkthroughSnippetsTitle => 'Walkthrough snippets';

  @override
  String get settingsWalkthroughSnippetsSubtitle =>
      'Your saved per-figure step descriptions';

  @override
  String get settingsWalkthroughSnippetsHeader => 'Saved walkthrough snippets';

  @override
  String get settingsWalkthroughSnippetsDescription =>
      'These per-figure step descriptions pre-fill walkthroughs when you edit a dance. Editing one here updates the default used everywhere.';

  @override
  String get settingsWalkthroughSnippetsEmptyTitle => 'No saved snippets yet';

  @override
  String get settingsWalkthroughSnippetsEmptyBody =>
      'Add walkthrough step descriptions while editing a dance\'s figures.';

  @override
  String settingsWalkthroughSnippetsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count snippets',
      one: '1 snippet',
    );
    return '$_temp0';
  }

  @override
  String get settingsWalkthroughSnippetEditTitle => 'Edit snippet';

  @override
  String get danceEditorSetupTitle => 'Credits, formation and music';

  @override
  String get danceEditorMoreDetailsTitle => 'More details';

  @override
  String get danceEditorStatusLabel => 'Status';

  @override
  String get danceEditorMixedLevelSubtitle => 'Spans the difficulty scale';

  @override
  String get danceEditorMixerSubtitle =>
      'Dancers change partners each time through';

  @override
  String danceDetailSquareField(String field, String value) {
    return '$field: $value';
  }

  @override
  String get danceEditorSquareKindLabel => 'Kind of square';

  @override
  String get squareKindMain => 'Main part';

  @override
  String get squareKindBreak => 'Break';

  @override
  String get squareKindPatter => 'Patter';

  @override
  String get danceEditorRepeatOrderLabel => 'Repeat order';

  @override
  String get squareRepeatOrderUnstated => 'Not stated';

  @override
  String get squareRepeatOrderHeadsHeadsSidesSides =>
      'Heads twice, then sides twice';

  @override
  String get squareRepeatOrderHeadsSidesHeadsSides =>
      'Heads and sides alternating';

  @override
  String get squareRepeatOrderAllFour => 'Four times, everyone active';

  @override
  String get squareRepeatOrderOther => 'Other';

  @override
  String get danceEditorRepeatOrderOtherLabel => 'Repeat order, in your words';

  @override
  String get danceEditorNewPartnerLabel => 'New partner';

  @override
  String get squareNewPartnerUnstated => 'Not stated';

  @override
  String get squareNewPartnerNone => 'Partners stay the same';

  @override
  String get squareNewPartnerCorner => 'Corner';

  @override
  String squareNewPartnerRightHand(String role) {
    return 'Right-hand $role';
  }

  @override
  String get squareNewPartnerOpposite => 'Opposite';

  @override
  String get squareNewPartnerOther => 'Other';

  @override
  String get danceEditorNewPartnerOtherLabel => 'New partner, in your words';

  @override
  String get danceEditorSingingLabel => 'Singing call';

  @override
  String get danceEditorSingingSubtitle => 'The song goes under Tunes';

  @override
  String get danceEditorFreeFormLabel => 'Free form';

  @override
  String get danceEditorFreeFormSubtitle =>
      'Follows no phrasing: no phrase labels or phrase checks';

  @override
  String get danceEditorImproperLabel => 'Starts improper';

  @override
  String get danceEditorImproperSubtitle =>
      'Leave off for a dance that starts proper.';

  @override
  String get danceEditorSetTitle => 'More about the set';

  @override
  String get danceEditorSetNotStated => 'Not stated';

  @override
  String get danceEditorSetSize => 'Set size';

  @override
  String get danceEditorSetSizeMany => 'As many as will';

  @override
  String get danceEditorSetUnit => 'Danced in';

  @override
  String get danceEditorSetUnitCouples => 'Couples';

  @override
  String get danceEditorSetUnitTrios => 'Trios';

  @override
  String get danceEditorSetUnitPeople => 'Single dancers';

  @override
  String get danceEditorMinorSet => 'Couples in a minor set';

  @override
  String get danceEditorMinorSetNone => 'No minor sets';

  @override
  String get danceEditorBecket => 'Becket';

  @override
  String get danceEditorBecketNone => 'Not Becket';

  @override
  String get danceEditorBecketClockwise => 'Clockwise';

  @override
  String get danceEditorBecketCounterclockwise => 'Counterclockwise';

  @override
  String get danceEditorBecketDirectionNotStated => 'Direction not stated';

  @override
  String get danceEditorImproperCouples => 'Couples that start improper';

  @override
  String get danceEditorImproperCouplesNotStated =>
      'The dance starts improper, but not which couples.';

  @override
  String danceEditorCouplesBeyondSet(int count, String couples) {
    return 'Not in a set of $count: $couples.';
  }

  @override
  String get danceEditorFinishingOrder => 'Finishing order';

  @override
  String get danceEditorFinishingOrderHelper =>
      'The couple numbers from the top of the set after one time through.';

  @override
  String get danceEditorFinishingOrderInvalid =>
      'Use each couple\'s number once, starting from 1, such as 3142.';

  @override
  String get danceEditorComposedLabel => 'Composed';

  @override
  String get danceEditorComposedHelper =>
      'When the dance was composed (year, or add month/day)';

  @override
  String get danceEditorInterpretedByLabel => 'Interpreted by';

  @override
  String get danceEditorInterpretedOnLabel => 'Interpreted in';

  @override
  String get danceEditorInterpretedOnHelper =>
      'When the dance was interpreted (year, or add month/day)';

  @override
  String get danceEditorRevisedLabel => 'Revised';

  @override
  String get danceEditorRevisedHelper =>
      'When the dance was last revised by its author';

  @override
  String get danceEditorTagsLabel => 'Tags';

  @override
  String get danceEditorTunesLabel => 'Tunes';

  @override
  String get danceEditorLinksLabel => 'Links';

  @override
  String get danceEditorPublishedSourcesLabel => 'Published sources';

  @override
  String get danceEditorRelatedDancesLabel => 'Related dances';

  @override
  String get danceEditorCustomFieldsLabel => 'Custom fields';

  @override
  String get danceEditorRatingLabel => 'Rating';

  @override
  String get danceEditorRatingUnrated => 'unrated';

  @override
  String danceEditorRatingValue(int rating, int max) {
    return '$rating of $max stars';
  }

  @override
  String danceEditorSetRatingTooltip(int rating, int max) {
    return 'Set rating to $rating of $max stars';
  }

  @override
  String get danceEditorClearRating => 'Clear rating';

  @override
  String get danceEditorLevelLabel => 'Level';

  @override
  String get danceEditorLevelUnspecified => 'Unspecified';

  @override
  String get danceEditorYearLabel => 'Year';

  @override
  String get danceEditorYearHint => 'e.g. 1989';

  @override
  String get danceEditorYearRangeError => '1–9999';

  @override
  String get danceEditorMonthLabel => 'Month';

  @override
  String get danceEditorDayLabel => 'Day';

  @override
  String get danceEditorMonthJan => 'Jan';

  @override
  String get danceEditorMonthFeb => 'Feb';

  @override
  String get danceEditorMonthMar => 'Mar';

  @override
  String get danceEditorMonthApr => 'Apr';

  @override
  String get danceEditorMonthMay => 'May';

  @override
  String get danceEditorMonthJun => 'Jun';

  @override
  String get danceEditorMonthJul => 'Jul';

  @override
  String get danceEditorMonthAug => 'Aug';

  @override
  String get danceEditorMonthSep => 'Sep';

  @override
  String get danceEditorMonthOct => 'Oct';

  @override
  String get danceEditorMonthNov => 'Nov';

  @override
  String get danceEditorMonthDec => 'Dec';

  @override
  String get monthFullJanuary => 'January';

  @override
  String get monthFullFebruary => 'February';

  @override
  String get monthFullMarch => 'March';

  @override
  String get monthFullApril => 'April';

  @override
  String get monthFullMay => 'May';

  @override
  String get monthFullJune => 'June';

  @override
  String get monthFullJuly => 'July';

  @override
  String get monthFullAugust => 'August';

  @override
  String get monthFullSeptember => 'September';

  @override
  String get monthFullOctober => 'October';

  @override
  String get monthFullNovember => 'November';

  @override
  String get monthFullDecember => 'December';

  @override
  String get danceEditorAddTuneHint => 'Add a suggested tune…';

  @override
  String get danceEditorAddTuneTooltip => 'Add tune';

  @override
  String get danceEditorWarningsTitle => 'Warnings';

  @override
  String validationPhraseBeatMismatch(int actual, int expected) {
    return 'The figures total $actual beats; the phrase structure expects $expected.';
  }

  @override
  String validationSequenceExceedsPhrase(int position, int actual, int limit) {
    return 'A sequence in figure $position is $actual beats, longer than its phrase ($limit beats).';
  }

  @override
  String validationSequenceSpanMismatch(
    int position,
    int actual,
    int expected,
  ) {
    return 'The steps of the sequence in figure $position take $actual beats; the sequence takes $expected.';
  }

  @override
  String validationPhraseCountMismatch(String actual, String expected) {
    return 'The figures total $actual; the phrase structure expects $expected.';
  }

  @override
  String validationSequenceExceedsPhraseCount(
    int position,
    String actual,
    String limit,
  ) {
    return 'A sequence in figure $position is $actual, longer than its phrase ($limit).';
  }

  @override
  String validationSequenceSpanNoRoomCount(
    int position,
    String actual,
    String expected,
  ) {
    return 'The timed steps of the sequence in figure $position take $actual, leaving none of its $expected for the rest.';
  }

  @override
  String validationSequenceSpanMismatchCount(
    int position,
    String actual,
    String expected,
  ) {
    return 'The steps of the sequence in figure $position take $actual; the sequence takes $expected.';
  }

  @override
  String validationSequenceSpanNoRoom(int position, int actual, int expected) {
    return 'The timed steps of the sequence in figure $position take $actual beats, leaving none of its $expected for the rest.';
  }

  @override
  String validationOtherFormFiguresShadowed(
    int count,
    String danceForm,
    String figureForm,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figures are',
      one: '1 figure is',
    );
    return 'This dance is $danceForm, but $_temp0 from $figureForm, and $danceForm has a figure of its own for each. They are kept as they are.';
  }

  @override
  String validationFigureCrossesPhrase(int position, String label) {
    return 'Figure $position runs past the end of $label. In a square dance, the calls of each phrase should fill it exactly.';
  }

  @override
  String validationIncompleteFigure(int position) {
    return 'Figure $position is not complete, so Save leaves it out.';
  }

  @override
  String get validationPhraseInvalid => 'That phrase structure isn\'t valid.';

  @override
  String get validationPhraseNamedEnglishOnly =>
      'Phrase names (A:, B:, C:) are for English dances only.';

  @override
  String validationOrphanedAlt(int position) {
    return 'The alternate at position $position has no preceding primary slot.';
  }

  @override
  String validationOrphanedAltNamed(int position, String text) {
    return 'The alternate at position $position (\"$text\") has no preceding primary slot.';
  }

  @override
  String validationEmptySubstitution(String term) {
    return 'The substitution for \"$term\" is empty.';
  }

  @override
  String validationDialectCollision(
    String source,
    String existing,
    String substitution,
  ) {
    return '\"$source\" and \"$existing\" both map to \"$substitution\" — reversal would be ambiguous.';
  }

  @override
  String get validationGeneric => 'This item has a validation issue.';

  @override
  String danceEditorDiscouragedTermSemantic(String term) {
    return 'Discouraged term: $term';
  }

  @override
  String danceEditorDiscouragedTermText(String term) {
    return 'Discouraged: $term';
  }

  @override
  String get danceEditorLinkKindSource => 'Source';

  @override
  String get danceEditorLinkKindVideo => 'Video';

  @override
  String get danceEditorLinkKindOther => 'Other';

  @override
  String get danceEditorUrlLabel => 'URL';

  @override
  String get danceEditorLabelOptional => 'Label (optional)';

  @override
  String get danceEditorRemoveLinkTooltip => 'Remove link';

  @override
  String get danceEditorAddLink => 'Add link';

  @override
  String get danceEditorMissingDance => '(missing dance)';

  @override
  String get danceEditorNoteOptionalLabel => 'Note (optional)';

  @override
  String get danceEditorRemoveRelatedDanceTooltip => 'Remove related dance';

  @override
  String get danceEditorAddRelatedDance => 'Add related dance';

  @override
  String get danceEditorRelatedDanceLabel => 'Related dance';

  @override
  String get danceEditorRelatedDanceUnresolved =>
      'Pick a dance from the list, or remove this row';

  @override
  String get danceEditorRelatedDanceUnresolvedBanner =>
      'Related dances: a row has no dance picked. Pick one from the list, or remove the row.';

  @override
  String danceEditorCustomNumberInvalidNamed(String field) {
    return '$field: enter a number';
  }

  @override
  String get danceEditorTypeToSearchHint => 'Type to search…';

  @override
  String get danceEditorTransitiveGroup => 'Include in related-dance group';

  @override
  String get danceEditorTransitiveGroupHint =>
      'All dances in this group will be linked together.';

  @override
  String danceEditorEditItemTooltip(String item) {
    return 'Edit $item';
  }

  @override
  String get danceEditorTypeToAddOrCreateHint => 'Type to add or create…';

  @override
  String get danceEditorChooseHint => 'Choose…';

  @override
  String danceEditorCreateQuotedName(String name) {
    return 'Create \"$name\"';
  }

  @override
  String get danceEditorUnknownSource => '(unknown source)';

  @override
  String get danceEditorPageOptionalLabel => 'Page (optional)';

  @override
  String get danceEditorNumberOptionalLabel => 'Number (optional)';

  @override
  String get danceEditorCiteSourceHint =>
      'Cite a source: type to add or create…';

  @override
  String get danceEditorSaveError =>
      'Couldn\'t save the dance. Your changes are still here. Try again.';

  @override
  String danceEditorChoreographerDuplicate(String name) {
    return 'An author named \"$name\" already exists. The name wasn\'t changed.';
  }

  @override
  String danceEditorChoreographerCreateDuplicate(String name) {
    return 'An author named \"$name\" already exists. The new author wasn\'t created — pick the existing one instead.';
  }

  @override
  String get danceEditorFallbackDanceTitle => 'Dance';

  @override
  String get danceEditorUnsavedDraftTitle => 'Unsaved draft';

  @override
  String get danceEditorUnsavedDraftMessage =>
      'You have an unsaved draft for this dance. Would you like to restore it?';

  @override
  String danceEditorUnsavedNewDanceDraftMessage(String title) {
    return 'You have an unsaved draft of another new dance, \"$title\". Would you like to restore it instead of starting a new one?';
  }

  @override
  String get danceEditorUnsavedNewDanceDraftUntitledMessage =>
      'You have an unsaved draft of another new dance, not yet titled. Would you like to restore it instead of starting a new one?';

  @override
  String danceEditorUnsavedDraftSavedAt(String when) {
    return 'Draft saved $when.';
  }

  @override
  String get danceEditorUnsavedDraftChangedSince =>
      'This dance has been changed since the draft was saved. Restoring the draft replaces those changes.';

  @override
  String get danceEditorDiscard => 'Discard';

  @override
  String get danceEditorDraftRollAwayMessage =>
      'This draft was saved before roll aways recorded their meaning reliably. Choose the intended movement for each figure before restoring. Cancel keeps the draft for later.';

  @override
  String danceEditorDraftRollAwayFigure(String path) {
    return 'Roll away at figure $path';
  }

  @override
  String get danceEditorRestore => 'Restore';

  @override
  String get danceEditorDiscardChangesTitle => 'Discard changes?';

  @override
  String get danceEditorDiscardChangesMessage =>
      'You have unsaved changes to this dance.';

  @override
  String get danceEditorKeepEditing => 'Keep editing';

  @override
  String get danceEditorNewDanceTitle => 'New dance';

  @override
  String get danceEditorEditDanceTitle => 'Edit dance';

  @override
  String get danceEditorRedoLabel => 'Redo';

  @override
  String get editorDraftNotSaved =>
      'Draft not saved — your latest changes are not being kept yet';

  @override
  String danceEditorUndoShortcutTooltip(String platform) {
    String _temp0 = intl.Intl.selectLogic(platform, {
      'apple': 'Undo (⌘Z)',
      'other': 'Undo (Ctrl+Z)',
    });
    return '$_temp0';
  }

  @override
  String danceEditorRedoShortcutTooltip(String platform) {
    String _temp0 = intl.Intl.selectLogic(platform, {
      'apple': 'Redo (⇧⌘Z)',
      'other': 'Redo (Ctrl+Shift+Z)',
    });
    return '$_temp0';
  }

  @override
  String get danceEditorDeleteDanceTooltip => 'Delete dance';

  @override
  String get danceEditorLoadError =>
      'Couldn\'t load the dance. Nothing was changed. Try again.';

  @override
  String get danceEditorChoreographerDetailsTitle => 'Author details';

  @override
  String get danceEditorChoreographerDetailsIntro =>
      'These details are shared across every dance credited to this author. Email, location, and the deceased mark are private: not included in anything you share or in Device Sync. Your own backup includes them.';

  @override
  String get danceEditorNameRequiredLabel => 'Name';

  @override
  String get danceEditorNameRequired => 'Name is required';

  @override
  String get danceEditorWebsiteLabel => 'Website';

  @override
  String get danceEditorEmailPrivateLabel => 'Email (private)';

  @override
  String get danceEditorLocationPrivateLabel => 'Location (private)';

  @override
  String get danceEditorNotesLabel => 'Notes';

  @override
  String get danceEditorDeceasedLabel => 'Deceased';

  @override
  String get danceEditorSourceDetailsTitle => 'Source details';

  @override
  String get danceEditorSourceDetailsIntro =>
      'These details are shared across every dance that cites this source. Editing them here updates the source everywhere it is referenced.';

  @override
  String get danceEditorSourceAuthorEditorLabel => 'Author / editor';

  @override
  String get danceEditorEnterWholeNumber => 'Enter a whole number';

  @override
  String get danceEditorEnterPositiveYear => 'Enter a positive year';

  @override
  String danceEditorAddedFigureChooseMove(int count) {
    return 'Added figure $count. Choose a move.';
  }

  @override
  String danceEditorFigurePastedAnnouncement(int position) {
    return 'Figure pasted at position $position.';
  }

  @override
  String danceEditorFigureMovedAnnouncement(int position, int total) {
    return 'Moved to position $position of $total.';
  }

  @override
  String danceEditorEditingFigureAnnouncement(int position, String name) {
    return 'Editing figure $position, $name.';
  }

  @override
  String danceEditorCollapsedFigureAnnouncement(int position) {
    return 'Collapsed figure $position.';
  }

  @override
  String danceEditorFreeTextFinishedAnnouncement(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Added $count figures.',
      one: 'Added 1 figure.',
    );
    return '$_temp0';
  }

  @override
  String danceEditorFreeTextRowReplacedAnnouncement(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Figure replaced with $count figures.',
      one: 'Figure replaced.',
    );
    return '$_temp0';
  }

  @override
  String danceEditorDeletedFigureAnnouncement(int position) {
    return 'Deleted figure $position. Undo available.';
  }

  @override
  String danceEditorDuplicatedFigureAnnouncement(int position) {
    return 'Duplicated figure $position.';
  }

  @override
  String get danceEditorAddFirstFigure => 'Add first figure';

  @override
  String danceEditorCutBanner(String figure) {
    return '\"$figure\" is cut — tap Paste to place it.';
  }

  @override
  String get danceEditorPasteBeforeFirstFigure => 'Paste before first figure';

  @override
  String danceEditorPasteAfterFigure(String figure) {
    return 'Paste after $figure';
  }

  @override
  String get danceEditorAddFigure => 'Add figure';

  @override
  String get danceEditorAddMeanwhile => 'Add meanwhile';

  @override
  String get danceEditorAddModifier => 'Add modifier';

  @override
  String get danceEditorAddSequence => 'Add sequence';

  @override
  String get danceEditorAddFiguresFromText => 'Add figures from text…';

  @override
  String get figureTextSheetTitle => 'Add figures from text';

  @override
  String get figureTextSheetHelp =>
      'Type or paste one figure per line, such as \"(8) neighbor balance & swing\". Lines the app can\'t recognize are kept as you typed them. Nothing is saved until you save the dance.';

  @override
  String get figureTextSheetHelpDropsLabels =>
      'Type or paste one figure per line, such as \"A1 (8) neighbor balance & swing\". A phrase label such as A1 at the start of a line is left out. Lines the app can\'t recognize are kept as you typed them. Nothing is saved until you save the dance.';

  @override
  String get figureTextSheetFieldLabel => 'Figures, one per line';

  @override
  String figureTextSheetSummary(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString figures to add',
      one: '1 figure to add',
      zero: 'No figures to add yet',
    );
    return '$_temp0';
  }

  @override
  String figureTextSheetLinesSummary(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString headings, comments and diagrams to add',
      one: '1 heading, comment or diagram to add',
    );
    return '$_temp0';
  }

  @override
  String figureTextSheetUnrecognizedSummary(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$countString lines aren\'t recognized. They will be added as unrecognized figures with their text, for you to fix.',
      one:
          '1 line isn\'t recognized. It will be added as an unrecognized figure with its text, for you to fix.',
    );
    return '$_temp0';
  }

  @override
  String figureTextSheetLineFigures(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString figures',
      one: '1 figure',
      zero: 'No figure',
    );
    return '$_temp0';
  }

  @override
  String get figureTextSheetLineUnrecognized =>
      'Not recognized: added as an unrecognized figure';

  @override
  String get figureTextSheetLineJoinsAbove => 'Added to the figure above';

  @override
  String figureTextSheetTooLong(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'This is more than $maxString characters, more than can be read at once. Nothing will be added. Add it in parts.';
  }

  @override
  String figureTextSheetTooManyLines(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'This is more than $maxString lines, more than can be read at once. Nothing will be added. Add it in parts.';
  }

  @override
  String figureTextSheetLineTooLong(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'A line is longer than $maxString characters, more than can be read as one figure line. Nothing will be added. Break it into lines.';
  }

  @override
  String get figureTextSheetAdd => 'Add figures';

  @override
  String get figureTextSheetFromImage => 'From an image…';

  @override
  String get figureTextSheetTakePhoto => 'Take a photo';

  @override
  String get figureTextSheetCameraOff =>
      'Camera access is off for Caller\'s Compendium. To take a photo, turn it on in the Settings app.';

  @override
  String get figureTextSheetReadingImage => 'Reading the picture…';

  @override
  String get figureTextSheetImageUnavailable =>
      'This device can\'t read text from pictures in the app\'s language or in English.';

  @override
  String get figureTextSheetImageEnglishOnly =>
      'This device reads pictures in English, not in the app\'s language.';

  @override
  String figureTextSheetImageTooLarge(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'This picture is larger than $limitString MB, so it wasn\'t read. Choose a smaller one.';
  }

  @override
  String get figureTextSheetImageTooManyPixels =>
      'This picture has too many pixels to read. Choose a smaller one, or crop it.';

  @override
  String get figureTextSheetImageUnreadable =>
      'This file isn\'t a picture this device can open.';

  @override
  String get figureTextSheetImageNoText => 'No text was found in this picture.';

  @override
  String get figureTextSheetImageFailed =>
      'The picture\'s text couldn\'t be read.';

  @override
  String get danceEditorPasteAtEndOfFigureList => 'Paste at end of figure list';

  @override
  String get danceEditorPasteHere => 'Paste here';

  @override
  String get danceEditorEmptyFigureName => 'Empty figure';

  @override
  String get danceEditorCustomFigureName => 'Unrecognized figure';

  @override
  String danceFigureDiagram(String words) {
    return 'diagram: $words';
  }

  @override
  String danceLineNamed(String kind, String words) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Heading: $words',
      'comment': 'Comment: $words',
      'other': 'Diagram: $words',
    });
    return '$_temp0';
  }

  @override
  String danceLineKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Heading',
      'comment': 'Comment',
      'other': 'Diagram',
    });
    return '$_temp0';
  }

  @override
  String get danceEditorAddHeading => 'Add heading';

  @override
  String get danceEditorAddComment => 'Add comment';

  @override
  String get danceEditorAddDiagram => 'Add diagram';

  @override
  String get danceEditorMakeHeading => 'Make this a heading';

  @override
  String get danceEditorMakeComment => 'Make this a comment';

  @override
  String get danceEditorLeaveOutFigure => 'Leave this figure out of the count';

  @override
  String get danceEditorCountFigure => 'Count this figure again';

  @override
  String get danceEditorLeaveOutPassage =>
      'Leave the figures below out of the count';

  @override
  String get danceEditorCountPassage => 'Count the figures below again';

  @override
  String danceEditorLeftOutAnnouncement(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Left $count figures out of the count.',
      one: 'Left 1 figure out of the count.',
    );
    return '$_temp0';
  }

  @override
  String danceEditorCountedAnnouncement(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Counted $count figures again.',
      one: 'Counted 1 figure again.',
    );
    return '$_temp0';
  }

  @override
  String get danceEditorNotCounted => 'not counted';

  @override
  String get danceEditorNotCountedSemantic => 'Not counted.';

  @override
  String get danceEditorPhraseLabelField => 'Phrase label';

  @override
  String get danceEditorPhraseLabelHelper =>
      'Only for a label the app doesn\'t work out by itself, such as A3 or Tag. Leave it empty otherwise.';

  @override
  String danceEditorMadeLineAnnouncement(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'comment': 'Made this a comment.',
      'other': 'Made this a heading.',
    });
    return '$_temp0';
  }

  @override
  String danceEditorEmptyLine(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': '(empty heading)',
      'comment': '(empty comment)',
      'other': '(empty diagram)',
    });
    return '$_temp0';
  }

  @override
  String danceEditorLineHelper(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading':
          'Names a part of the dance, such as \"Part 2\". It takes no time.',
      'other': 'A remark on a line of its own. It takes no time.',
    });
    return '$_temp0';
  }

  @override
  String get danceEditorDiagramCaptionLabel => 'Caption (optional)';

  @override
  String get danceEditorDiagramPictureLabel => 'Picture';

  @override
  String get danceEditorDiagramPictureHelper =>
      'Every character is equally wide, so you can line dancers up with spaces.';

  @override
  String danceEditorLineSummarySemantic(
    String kind,
    String words,
    String hasNote,
    String note,
    int position,
    int total,
  ) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Heading: $words',
      'comment': 'Comment: $words',
      'other': 'Diagram: $words',
    });
    String _temp1 = intl.Intl.selectLogic(hasNote, {
      'yes': ', note: $note',
      'other': '',
    });
    return '$_temp0$_temp1. Row $position of $total.';
  }

  @override
  String danceEditorAddedLineAnnouncement(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Added a heading.',
      'comment': 'Added a comment.',
      'other': 'Added a diagram.',
    });
    return '$_temp0';
  }

  @override
  String danceEditorTextLinesAddedAnnouncement(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Added $countString headings, comments and diagrams.',
      one: 'Added 1 heading, comment or diagram.',
    );
    return '$_temp0';
  }

  @override
  String danceEditorEditingLineAnnouncement(
    String kind,
    String hasName,
    String name,
  ) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Editing heading',
      'comment': 'Editing comment',
      'other': 'Editing diagram',
    });
    String _temp1 = intl.Intl.selectLogic(hasName, {
      'yes': ', $name',
      'other': '',
    });
    return '$_temp0$_temp1.';
  }

  @override
  String danceEditorCollapsedLineAnnouncement(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Collapsed heading.',
      'comment': 'Collapsed comment.',
      'other': 'Collapsed diagram.',
    });
    return '$_temp0';
  }

  @override
  String danceEditorDeletedLineAnnouncement(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Deleted heading. Undo available.',
      'comment': 'Deleted comment. Undo available.',
      'other': 'Deleted diagram. Undo available.',
    });
    return '$_temp0';
  }

  @override
  String danceEditorDuplicatedLineAnnouncement(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Duplicated heading.',
      'comment': 'Duplicated comment.',
      'other': 'Duplicated diagram.',
    });
    return '$_temp0';
  }

  @override
  String get danceEditorEmptyFigureSummary => '(empty — choose a move)';

  @override
  String get danceEditorEmptyFigureSemantic => 'empty figure, choose a move';

  @override
  String danceEditorCompoundSummary(String name, String values) {
    return '$name: $values';
  }

  @override
  String danceEditorCompoundSemantic(String summary, String unavailable) {
    String _temp0 = intl.Intl.selectLogic(unavailable, {
      'yes': ', can\'t be expanded',
      'other': '',
    });
    return '$summary, your figure$_temp0';
  }

  @override
  String danceEditorCompoundExpandsTo(int count, String timing) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figures',
      one: '1 figure',
    );
    return 'Becomes $_temp0 ($timing) when the dance is saved.';
  }

  @override
  String get danceEditorCompoundUnavailable =>
      'Your figure can\'t be expanded: it has been deleted or changed, or doesn\'t accept these values. Saving keeps only its name, beats, note and progression mark.';

  @override
  String get danceEditorIncompleteFigure =>
      'Not complete, so Save leaves it out.';

  @override
  String danceEditorFigureSummarySemantic(
    String main,
    String importGap,
    String importGapText,
    String progression,
    String hasMove,
    String timing,
    String hasNote,
    String note,
    int position,
    int total,
  ) {
    String _temp0 = intl.Intl.selectLogic(importGap, {
      'yes': ', $importGapText',
      'other': '',
    });
    String _temp1 = intl.Intl.selectLogic(progression, {
      'yes': ', progression',
      'other': '',
    });
    String _temp2 = intl.Intl.selectLogic(hasMove, {
      'yes': ', $timing',
      'other': '',
    });
    String _temp3 = intl.Intl.selectLogic(hasNote, {
      'yes': ', note: $note',
      'other': '',
    });
    return '$main$_temp0$_temp1$_temp2$_temp3. Figure $position of $total.';
  }

  @override
  String get danceEditorActivateToEditHint => 'Activate to edit';

  @override
  String danceEditorDragToReorderFigure(String figure) {
    return 'Drag to reorder $figure';
  }

  @override
  String danceEditorFigureActionsTooltip(String figure) {
    return 'Actions for $figure';
  }

  @override
  String get danceEditorMoveUp => 'Move up';

  @override
  String get danceEditorMoveDown => 'Move down';

  @override
  String commonMoveItemUp(String name) {
    return 'Move $name up';
  }

  @override
  String commonMoveItemDown(String name) {
    return 'Move $name down';
  }

  @override
  String commonMovedItemPosition(String name, int position, int count) {
    return '$name moved to position $position of $count';
  }

  @override
  String get danceEditorFigureCutState => 'Cut';

  @override
  String get danceEditorCut => 'Cut';

  @override
  String get danceEditorClearProgression => 'Clear progression';

  @override
  String get danceEditorMarkProgression => 'Mark progression';

  @override
  String get danceEditorGroupWithNext => 'Group with next as meanwhile';

  @override
  String get danceEditorGroupWithNextAsModifier =>
      'Group with next as modifier';

  @override
  String get danceEditorGroupWithNextAsSequence =>
      'Group with next as sequence';

  @override
  String get danceEditorConvertToMeanwhile => 'Convert to meanwhile';

  @override
  String get danceEditorConvertToModifier => 'Convert to modifier';

  @override
  String get danceEditorConvertToSequence => 'Convert to sequence';

  @override
  String get danceEditorUngroupMeanwhile => 'Ungroup meanwhile';

  @override
  String get danceEditorUngroupModifier => 'Ungroup modifier';

  @override
  String get danceEditorUngroupSequence => 'Ungroup sequence';

  @override
  String get danceEditorSequenceOptionLabel => 'sequence';

  @override
  String danceEditorSequenceGroupLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sequence ($count figures)',
    );
    return '$_temp0';
  }

  @override
  String danceEditorSequenceGroupSemantic(int count, String timing) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figures',
      one: '1 figure',
    );
    return 'Sequence group, $_temp0 in order, $timing in total.';
  }

  @override
  String danceEditorSequenceTotalBeats(int beats) {
    String _temp0 = intl.Intl.pluralLogic(
      beats,
      locale: localeName,
      other: '$beats beats in total',
      one: '1 beat in total',
    );
    return '$_temp0';
  }

  @override
  String danceEditorSequenceOverPhrase(int beats, int limit) {
    return 'This sequence is $beats beats, longer than its phrase ($limit beats).';
  }

  @override
  String danceEditorSequencePhraseFull(int limit) {
    return 'These figures fill their phrase ($limit beats).';
  }

  @override
  String danceEditorSequenceStepsCapReached(int max) {
    return 'Maximum of $max figures in a sequence.';
  }

  @override
  String danceEditorSequenceStepLabel(int number) {
    return 'Figure $number';
  }

  @override
  String danceEditorSequenceStepSemantic(int number, int total) {
    return 'Figure $number of $total in sequence.';
  }

  @override
  String get danceEditorAddSequenceStep => 'Add next figure';

  @override
  String get danceEditorRemoveSequenceStep => 'Remove this figure';

  @override
  String danceEditorModifierGroupLabel(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Modifier ($count figures)',
    );
    return '$_temp0';
  }

  @override
  String danceEditorModifierGroupSemantic(String timing, num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figures',
      one: '1 figure',
    );
    return 'Modifier group, $_temp0, $timing.';
  }

  @override
  String get danceEditorAddModifierChild => 'Add modifier';

  @override
  String get danceEditorModifierCoreLabel => 'Core';

  @override
  String get danceEditorModifierChildLabel => 'Modifier';

  @override
  String get danceEditorModifierCoreSemantic =>
      'Core figure in modifier group.';

  @override
  String danceEditorModifierChildSemantic(int number, int total) {
    return 'Modifier figure $number of $total.';
  }

  @override
  String get danceEditorRemoveModifierCore => 'Remove core figure';

  @override
  String get danceEditorRemoveModifierChild => 'Remove modifier figure';

  @override
  String danceEditorMeanwhileGroupLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Meanwhile ($count sides)',
    );
    return '$_temp0';
  }

  @override
  String danceEditorMeanwhileGroupSemantic(int count, String timing) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count concurrent figures',
      one: '1 concurrent figure',
    );
    return 'Meanwhile group, $_temp0, sharing $timing.';
  }

  @override
  String danceEditorMeanwhileSideLabel(int number) {
    return 'Side $number';
  }

  @override
  String danceEditorMeanwhileSideSemantic(int number, int total) {
    return 'Side $number of $total.';
  }

  @override
  String get danceEditorAddMeanwhileSide => 'Add side';

  @override
  String get danceEditorRemoveMeanwhileSide => 'Remove this side';

  @override
  String danceEditorMeanwhileSidesCapReached(int max) {
    return 'Maximum of $max concurrent figures.';
  }

  @override
  String danceEditorModifierChildrenCapReached(int max) {
    return 'Maximum of $max ordered modifier figures.';
  }

  @override
  String danceEditorUnrecognizedMoveReadOnly(String move) {
    return 'Unrecognized move \"$move\": this version of the app doesn\'t know it. It is shown read-only so its data is preserved, and it will edit normally again if the move becomes known. You can still reorder or delete it.';
  }

  @override
  String get danceEditorFewerOptions => 'Fewer options';

  @override
  String danceEditorMoreOptions(int count) {
    return 'More options ($count)';
  }

  @override
  String get danceEditorAddNote => 'Add note';

  @override
  String get danceEditorBoldTooltip => 'Bold (*text*)';

  @override
  String get danceEditorUnderlineTooltip => 'Underline (_text_)';

  @override
  String get danceEditorCustomFigureTextLabel => 'Unrecognized figure text';

  @override
  String get danceEditorLingoStylingHelper =>
      'Move names get a dotted underline, role terms an underline, and discouraged terms a strikethrough';

  @override
  String danceCountTimesThrough(String structure, String count, int times) {
    final intl.NumberFormat timesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String timesString = timesNumberFormat.format(times);

    String _temp0 = intl.Intl.pluralLogic(
      times,
      locale: localeName,
      other: '$timesString times',
      two: 'twice',
      one: 'once',
    );
    String _temp1 = intl.Intl.selectLogic(structure, {
      'tune': 'the tune',
      'other': 'the phrase structure',
    });
    return '$count, $_temp0 through $_temp1';
  }

  @override
  String danceCountOverTimesThrough(
    String structure,
    String count,
    String extra,
    int times,
  ) {
    final intl.NumberFormat timesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String timesString = timesNumberFormat.format(times);

    String _temp0 = intl.Intl.pluralLogic(
      times,
      locale: localeName,
      other: '$timesString times',
      two: 'twice',
      one: 'once',
    );
    String _temp1 = intl.Intl.selectLogic(structure, {
      'tune': 'the tune',
      'other': 'the phrase structure',
    });
    return '$count, $extra more than $_temp0 through $_temp1';
  }

  @override
  String danceCountUnderOnce(String structure, String count, String missing) {
    String _temp0 = intl.Intl.selectLogic(structure, {
      'tune': 'the tune',
      'other': 'the phrase structure',
    });
    return '$count, $missing less than once through $_temp0';
  }

  @override
  String danceCountLeftOut(String total, String count) {
    return '$total; $count not counted';
  }

  @override
  String danceEditorBeatTotalFreeForm(int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'Total: $total beats',
      one: 'Total: 1 beat',
    );
    return '$_temp0';
  }

  @override
  String danceEditorBeatTotal(int total, int expected) {
    return 'Total: $total / $expected beats';
  }

  @override
  String danceEditorOverByBeats(int beats) {
    return 'Over by $beats beats';
  }

  @override
  String danceEditorUnderByBeats(int beats) {
    return 'Under by $beats beats';
  }

  @override
  String danceEditorBarTotal(
    String total,
    String expected,
    int expectedHalfBars,
    int expectedWholeBars,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      expectedHalfBars,
      locale: localeName,
      other: 'bars',
      two: 'bar',
      one: 'bar',
    );
    return 'Total: $total / $expected $_temp0';
  }

  @override
  String danceEditorOverByBars(String count) {
    return 'Over by $count';
  }

  @override
  String danceEditorUnderByBars(String count) {
    return 'Under by $count';
  }

  @override
  String get danceEditorLessTooltip => 'Less';

  @override
  String get danceEditorParamNotStated => 'not stated';

  @override
  String get figureParamFacingStarBackingUp => 'backing up';

  @override
  String get figureParamHeyShoulderToStart => 'shoulder to start';

  @override
  String get figureParamHeyFirstPass => 'first pass';

  @override
  String get figureParamHeySecondPass => 'second pass';

  @override
  String get figureParamHeyUntilMeeting => 'until meeting';

  @override
  String get figureParamHeyEndsFacing => 'ends facing';

  @override
  String figureParamHeyRicochetFirstTime(String dancers) {
    return '$dancers ricochet, 1st time';
  }

  @override
  String figureParamHeyRicochetSecondTime(String dancers) {
    return '$dancers ricochet, 2nd time';
  }

  @override
  String get figureParamHeyRicochetFirstPairFirstTime =>
      'first pair ricochets, 1st time';

  @override
  String get figureParamHeyRicochetFirstPairSecondTime =>
      'first pair ricochets, 2nd time';

  @override
  String get figureParamHeyRicochetSecondPairFirstTime =>
      'second pair ricochets, 1st time';

  @override
  String get figureParamHeyRicochetSecondPairSecondTime =>
      'second pair ricochets, 2nd time';

  @override
  String get figureParamHeyStarts => 'starts';

  @override
  String get figureParamHeyDolphin => 'dolphin';

  @override
  String get figureParamHeyPassedFirst => 'passed first';

  @override
  String get figureParamSetAndRight => 'and right';

  @override
  String get figureParamSetAndLeft => 'and left';

  @override
  String get figureParamSetBothSides => 'both sides';

  @override
  String get figureParamFormationText => 'formation or dancers';

  @override
  String get danceEditorParamChooseValue => 'choose a value';

  @override
  String get danceEditorParamClearTooltip => 'Clear (not stated)';

  @override
  String danceEditorIntParamRangeError(int min, int max) {
    return 'Enter a whole number from $min to $max';
  }

  @override
  String get danceEditorMoreTooltip => 'More';

  @override
  String danceEditorTurnCount(num count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted turns',
      one: '$formatted turn',
    );
    return '$_temp0';
  }

  @override
  String danceEditorFractionAmountValue(String amount) {
    return '$amount×';
  }

  @override
  String get figureParamFractionOther => 'other amount';

  @override
  String get figureParamFractionOtherPick => 'other amount…';

  @override
  String get commonBack => 'Back';

  @override
  String get commonRemove => 'Remove';

  @override
  String updateBannerDownloading(String appName, String version) {
    return 'Downloading $appName $version…';
  }

  @override
  String updateBannerDownloadingPct(String appName, String version, int pct) {
    return 'Downloading $appName $version… $pct%';
  }

  @override
  String updateBannerVerifying(String appName, String version) {
    return 'Verifying $appName $version…';
  }

  @override
  String get updateBannerPreparingInstaller => 'Preparing the installer…';

  @override
  String updateBannerCompletedRevealed(String appName, String version) {
    return '$appName $version downloaded and verified — we revealed the installer in your file manager. Run it to finish updating.';
  }

  @override
  String updateBannerCompletedManual(String appName, String version) {
    return '$appName $version downloaded — follow the installer to finish updating.';
  }

  @override
  String updateBannerMacosReady(String appName, String version) {
    return '$appName $version is ready to install.';
  }

  @override
  String get updateBannerDownloadFailed =>
      'Couldn\'t download the update. Try again.';

  @override
  String get updateDownloadFailureDestination =>
      'Couldn\'t choose a place to download the update. Try again, or use \"View release\".';

  @override
  String get updateDownloadFailureDestinationOccupied =>
      'Something is already at that location. Choose another name or folder, or use \"View release\".';

  @override
  String get updateDownloadFailureIncomplete =>
      'Couldn\'t finish the download, and the incomplete file was deleted. Try again, or use \"View release\".';

  @override
  String get updateDownloadFailureRefusedHost =>
      'The update download was refused because it pointed at an unexpected location. Use \"View release\" to download it manually.';

  @override
  String get updateDownloadFailureUnreachable =>
      'Couldn\'t download the update. Check your connection and try again, or use \"View release\".';

  @override
  String get updateDownloadFailureServerError =>
      'The update server couldn\'t provide the file. Try again later, or use \"View release\".';

  @override
  String get updateDownloadFailureDiskFull =>
      'There isn\'t enough free disk space to save the update. Free up some space and try again, or use \"View release\".';

  @override
  String get updateDownloadFailureUnwritable =>
      'Couldn\'t save the update because the download location isn\'t writable. Check its permissions and try again, or use \"View release\".';

  @override
  String get updateDownloadFailureChecksumMismatch =>
      'The downloaded update failed its security check and was deleted. Try again, or use \"View release\" to download it manually.';

  @override
  String get updateDownloadFailureHandoffFailed =>
      'The update was downloaded and verified, but couldn\'t be opened automatically. Use \"View release\" to finish installing.';

  @override
  String get updateDownloadFailureInstallFailed =>
      'Couldn\'t install the update. Try again, or use \"View release\" to download it manually.';

  @override
  String get startupIntegrityCheckIncomplete =>
      'Couldn\'t finish checking your data this time, so it couldn\'t be verified. If problems continue, consider restoring from a backup. Technical details were saved to Settings ▸ Diagnostics.';

  @override
  String get startupIntegrityCheckFailed =>
      'Your data failed its safety check and may be damaged. Consider restoring from a backup.';

  @override
  String get appClosingMessage => 'Closing…';

  @override
  String updateBannerAvailable(String appName, String version) {
    return 'A newer version of $appName ($version) is available.';
  }

  @override
  String updateBannerPortable(String appName, String version) {
    return 'A newer version of $appName ($version) is available. This is a portable copy, so download the new zip or tar.gz from the release.';
  }

  @override
  String retirementNoticeUpcoming(String appName, String version, String date) {
    return 'Support for this version of $appName ($version) ends on $date. Update to a later version before then.';
  }

  @override
  String retirementNoticePast(String appName, String version, String date) {
    return 'Support for this version of $appName ($version) ended on $date. Update to a later version now.';
  }

  @override
  String get retirementBannerGetUpdate => 'Get update';

  @override
  String get retirementBannerLater => 'Dismiss';

  @override
  String installLocationBannerMessage(String appName) {
    return '$appName may not be installed. It is running from the downloaded disk image or archive, or from a temporary read-only location that macOS set up for it. Quit it, drag or copy it into your Applications folder in Finder, then open it from there. If it is already in your Applications folder, you can dismiss this notice.';
  }

  @override
  String get installLocationBannerDismiss => 'Dismiss';

  @override
  String get settingsUpdatesRetirementTitle => 'End of support';

  @override
  String get updateBannerViewRelease => 'View release';

  @override
  String get updateBannerDismiss => 'Dismiss';

  @override
  String get updateBannerDownloadInstall => 'Download & install';

  @override
  String get updateBannerUpdateRestart => 'Update and restart';

  @override
  String get updateMacosReadyTitle => 'Ready to update?';

  @override
  String get updateMacosReadyBody =>
      'The update has been verified. Update now will open the disk image and close Caller\'s Compendium so you can replace it in Applications.';

  @override
  String get updateMacosNotNow => 'Not now';

  @override
  String get updateMacosUpdateNow => 'Update now';

  @override
  String get commandPaletteBarrierLabel => 'Global search';

  @override
  String get commandPaletteSearchHint => 'Search dances and programs…';

  @override
  String get commandPaletteProgramSubtitle => 'Program';

  @override
  String get commandPaletteEmptyInitial => 'Nothing to search yet.';

  @override
  String get commandPaletteNoMatches => 'No matches for that search.';

  @override
  String commandPaletteDanceFigureCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figures',
      one: '1 figure',
      zero: 'No figures',
    );
    return '$_temp0';
  }

  @override
  String get commandPaletteGroupDances => 'Dances';

  @override
  String get commandPaletteGroupPrograms => 'Programs';

  @override
  String commandPaletteHighlightedResult(String name, int index, int count) {
    return '$name, $index of $count';
  }

  @override
  String commandPaletteResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count results',
      one: '1 result',
    );
    return '$_temp0';
  }

  @override
  String commandPaletteResultCountCapped(int shown, int total) {
    return 'Showing $shown of $total results';
  }

  @override
  String get collectionPickerSearchLabel => 'Find a dance';

  @override
  String collectionPickerFilters(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Filters ($count active)',
      zero: 'Filters',
    );
    return '$_temp0';
  }

  @override
  String collectionPickerByPhrase(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'By phrase ($count active)',
      zero: 'By phrase',
    );
    return '$_temp0';
  }

  @override
  String get collectionPickerAdvanced => 'Advanced';

  @override
  String collectionPickerAddSemantic(String title) {
    return 'Add $title to program';
  }

  @override
  String collectionPickerAddTooltip(String title) {
    return 'Add $title';
  }

  @override
  String collectionPickerAddedTooltip(String title) {
    return 'Added $title';
  }

  @override
  String collectionPickerReplaceSemantic(String title) {
    return 'Replace with $title';
  }

  @override
  String collectionPickerReplaceTooltip(String title) {
    return 'Replace with $title';
  }

  @override
  String collectionPickerInProgramSemantic(String title) {
    return '$title is already in the program';
  }

  @override
  String collectionPickerInProgramCountSemantic(String title, int count) {
    return '$title is in the program $count times';
  }

  @override
  String get userGuideTitle => 'User guide';

  @override
  String userGuideMissing(String label) {
    return 'The \"$label\" guide isn\'t available yet.';
  }

  @override
  String get userGuideLoadError => 'Couldn\'t load the user guide. Try again.';

  @override
  String get userGuideOpenOnline => 'Open the guide online';

  @override
  String get userGuideEnglishOnly => 'The guide is in English.';

  @override
  String get userGuideFind => 'Find in this guide';

  @override
  String get userGuideFindClose => 'Close Find';

  @override
  String get userGuideFindHintThisGuide => 'Find in this guide';

  @override
  String get userGuideFindHintAllGuides => 'Find a heading';

  @override
  String get userGuideFindClear => 'Clear search';

  @override
  String get userGuideFindThisGuide => 'This guide';

  @override
  String get userGuideFindAllGuides => 'All guides';

  @override
  String userGuideFindMatches(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count matches',
      one: '1 match',
    );
    return '$_temp0';
  }

  @override
  String userGuideFindSections(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sections',
      one: '1 section',
    );
    return '$_temp0';
  }

  @override
  String userGuideFindMatchCount(String matches, String sections) {
    return '$matches in $sections';
  }

  @override
  String get userGuideFindNoMatches => 'No matches in this guide';

  @override
  String userGuideFindHeadingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count headings match',
      one: '1 heading matches',
    );
    return '$_temp0';
  }

  @override
  String get userGuideFindNoHeadings => 'No headings match';

  @override
  String get userGuideFindSearchText => 'Search the text of this guide';

  @override
  String userGuideFindOpened(String heading, String guide) {
    return '$heading, $guide';
  }

  @override
  String get shorthandMappingsTitle => 'Figure shorthands';

  @override
  String get shorthandMappingsIntro =>
      'Shorthands let you type a short token during free-text entry and have it expand to one or more figures you have set up here.';

  @override
  String get shorthandMappingsNew => 'New shorthand';

  @override
  String get shorthandMappingsEmptyTitle => 'No shorthands yet';

  @override
  String get shorthandMappingsEmptyBody => 'Choose New shorthand to add one.';

  @override
  String shorthandMappingsLimitReached(int max) {
    return 'You have reached the limit of $max figure shorthands. Delete one to add another.';
  }

  @override
  String get shorthandMappingsActionsTooltip => 'Shorthand actions';

  @override
  String get shorthandsCompoundTitle => 'Shorthands for your own figures';

  @override
  String get shorthandsUserFigureSyncLabel => 'Shorthands for new figures';

  @override
  String get syncSavedSearchLabel => 'Saved search';

  @override
  String get syncWordingLessonLabel => 'Learned figure';

  @override
  String get wordingLessonLine => 'Figure text';

  @override
  String get wordingLessonOnlyThisLine => 'Match this exact line only';

  @override
  String get explainLineTitle => 'Create a rule';

  @override
  String get explainLineEditTitle => 'Edit rule';

  @override
  String get explainLineHelp =>
      'Define the figure or figures that this line describes.';

  @override
  String get explainLineGuessHelp =>
      'A suggested match is filled in. Make any corrections, then save.';

  @override
  String explainLineLeftOpen(String options) {
    return 'Not stated in the line: $options. Check these before saving.';
  }

  @override
  String get explainLineNoteOption => 'note';

  @override
  String get explainLineErrorNoFigures => 'Add at least one figure.';

  @override
  String get explainLineErrorIncomplete =>
      'At least one figure is missing required details. Complete each figure, then save.';

  @override
  String get explainLineErrorSide =>
      'This line is one side of a meanwhile. Choose one figure, or several without a group.';

  @override
  String get explainLineOnlyThisLineHelp =>
      'Lines with similar wording won\'t be matched to this figure.';

  @override
  String get explainLineLearnsLine =>
      'Once you save, the app reads this line as shown above.';

  @override
  String explainLineLearnsPattern(String words) {
    return 'Once you save, the app reads this line as shown above, and others like it. These words can change: $words.';
  }

  @override
  String explainLineWord(String words) {
    return '\"$words\"';
  }

  @override
  String get unreadLineNotice => 'This line wasn\'t recognized.';

  @override
  String get unreadLineGuessNotice => 'This line has a possible match.';

  @override
  String unreadSideNotice(String line) {
    return '\"$line\" wasn\'t recognized.';
  }

  @override
  String unreadSideGuessNotice(String line) {
    return '\"$line\" has a possible match.';
  }

  @override
  String get unreadLineChoose => 'Create a rule';

  @override
  String get unreadLineCheckGuess => 'Review match';

  @override
  String get unreadLineSkip => 'Keep as text';

  @override
  String explainLineRemembered(String line) {
    return 'Saved. \"$line\" will be recognized from now on.';
  }

  @override
  String get explainLineNotRemembered =>
      'The figure was added, but this line couldn\'t be saved for future use.';

  @override
  String explainLineLimitReached(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'The figure was added, but this line couldn\'t be saved: you\'ve reached the limit of $countString learned figures. To make room, delete some under Learned figures in Settings.';
  }

  @override
  String explainLineRuleLimitReached(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'The rule couldn\'t be saved: you\'ve reached the limit of $countString learned figures. To make room, delete some under Learned figures in Settings.';
  }

  @override
  String explainLineTotalLimitReached(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'The figure was added, but this line couldn\'t be saved: you\'ve reached the limit of $countString lines. To make room, delete some under Learned figures in Settings.';
  }

  @override
  String explainLineRuleTotalLimitReached(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'The rule couldn\'t be saved: you\'ve reached the limit of $countString lines. To make room, delete some under Learned figures in Settings.';
  }

  @override
  String get explainLineKeepRemarks =>
      'Always keep words in brackets as a note';

  @override
  String get explainLineKeepRemarksHelp =>
      'The app won\'t ask about them again at the end of a line, even if they change the figure, as \"(no balance)\" does. You can turn this off under Learned figures in Settings.';

  @override
  String get keepRemarksTitle => 'Keep words in brackets as a note';

  @override
  String get keepRemarksHelp =>
      'When a line ends in words in brackets, as in \"hey for four (to a new neighbor)\", the app reads the rest and keeps those words as the figure\'s note without asking, even if they change the figure, as \"(no balance)\" does.';

  @override
  String get explainLineOwnFigures =>
      'Your own figures aren\'t available here. To type one by name, add a shorthand for it in Settings.';

  @override
  String explainLineCountDiffers(int count, int beats) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count beats',
      one: '1 beat',
    );
    return 'The line says $_temp0, but the figures total $beats.';
  }

  @override
  String unreadLinesAlsoRead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count other lines were also recognized.',
      one: '1 other line was also recognized.',
    );
    return '$_temp0';
  }

  @override
  String get importLinesReadAgainFailed =>
      'Your choices were saved, but the imported dances couldn\'t be updated.';

  @override
  String unreadLinesAskTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lines weren\'t recognized',
      one: '1 line wasn\'t recognized',
    );
    return '$_temp0';
  }

  @override
  String unreadLinesAskBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Choose figures for them now, or keep them as text.',
      one: 'Choose a figure for it now, or keep it as text.',
    );
    return '$_temp0';
  }

  @override
  String get unreadLinesAskNotNow => 'Not now';

  @override
  String get unreadLinesAskReview => 'Review lines';

  @override
  String get unreadLinesTitle => 'Unrecognized figures';

  @override
  String get unreadLinesIntro =>
      'Select a line to choose its figure. The most frequent lines are listed first. Lines you don\'t match are kept as text.';

  @override
  String unreadLinesTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Appears $count times',
      one: 'Appears 1 time',
    );
    return '$_temp0';
  }

  @override
  String get explainLineCorrectHelp =>
      'This is how the line was read. Make any corrections, then save.';

  @override
  String get lineReadingTitle => 'Why this figure was chosen';

  @override
  String lineReadingBuiltIn(String line) {
    return '\"$line\" matches the app\'s built-in rules. None of your learned figures were used.';
  }

  @override
  String lineReadingExact(String line) {
    return '\"$line\" matched a rule you saved previously.';
  }

  @override
  String lineReadingPattern(String line, String lessons) {
    return '\"$line\" fit a rule you saved previously for $lessons.';
  }

  @override
  String lineReadingWords(String line, String lessons) {
    return '\"$line\" matched the app\'s built-in rules, using words you explained in $lessons.';
  }

  @override
  String lineReadingParts(String line, String lessons) {
    return '\"$line\" contains several figures, each read separately. Learned figures used: $lessons.';
  }

  @override
  String get lineReadingChanged => 'You have changed the figure since then.';

  @override
  String get lineReadingReadAs => 'Result';

  @override
  String lineReadingOption(String option, String value) {
    return '$option: $value';
  }

  @override
  String get lineReadingName => 'figure name';

  @override
  String get lineReadingNote => 'added to the figure\'s note';

  @override
  String get lineReadingUnused => 'no match found';

  @override
  String get lineReadingCorrect => 'Correct…';

  @override
  String get explainLineLessonHelp =>
      'This is the saved rule for this figure. Make any changes, then save.';

  @override
  String get explainedLinesTitle => 'Learned figures';

  @override
  String get explainedLinesSettingsEmpty =>
      'Figures you\'ve taught the app to understand';

  @override
  String explainedLinesSettingsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count learned figures',
      one: '1 learned figure',
    );
    return '$_temp0';
  }

  @override
  String get explainedLinesIntro =>
      'These lines, and lines similar to them, are recognized as the figures you chose.';

  @override
  String get explainedLinesEmptyTitle => 'No learned figures';

  @override
  String get explainedLinesEmptyBody =>
      'When you enter a figure that the app doesn\'t recognize, you can teach the app to understand it in the future. The rule then appears here.';

  @override
  String get explainedLinesActionsTooltip => 'More options';

  @override
  String explainedLinesUnreadable(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'This version of the app can\'t read $count defined figures or rules. A newer version may be able to.',
      one:
          'This version of the app can\'t read 1 defined figure or rule. A newer version may be able to.',
    );
    return '$_temp0';
  }

  @override
  String get explainedLinesWordsTitle => 'Learned abbreviations';

  @override
  String get explainedLinesWordsHelp =>
      'These abbreviations were identified automatically from the rules above. To correct one, edit the rule it comes from.';

  @override
  String explainedLinesWordsFrom(String lessons) {
    return 'Source: $lessons';
  }

  @override
  String explainedLinesWord(String word, String meaning) {
    return '\"$word\": $meaning';
  }

  @override
  String explainedLinesWordsFromMore(String lessons, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Source: $lessons and $count more lines',
      one: 'Source: $lessons and 1 more line',
    );
    return '$_temp0';
  }

  @override
  String get explainedLinesNotChanged =>
      'Couldn\'t save your changes. Try again.';

  @override
  String explainedLinesAdded(String words) {
    return '+ $words';
  }

  @override
  String explainedLinesDeleteReadAs(String figures) {
    return 'The app will then read that line as: $figures.';
  }

  @override
  String explainedLinesDeleteRules(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'The rules for $lines will match different lines than they do now.',
      one: 'The rule for $lines will match different lines than it does now.',
    );
    return '$_temp0';
  }

  @override
  String explainedLinesDeleteWord(String word, String meaning) {
    return '\"$word\" will no longer stand for \"$meaning\".';
  }

  @override
  String explainedLinesDeleteLineReadAs(String line, String figures) {
    return 'The app will then read $line as: $figures.';
  }

  @override
  String explainedLinesNearlyFull(int count, int max) {
    return 'You have $count of up to $max learned figures.';
  }

  @override
  String explainedLinesNearlyFullOfLines(int count, int max) {
    return 'Your learned figures have $count of up to $max lines.';
  }

  @override
  String explainedLinesUnused(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count haven\'t been used recently.',
      one: '1 hasn\'t been used recently.',
    );
    return '$_temp0';
  }

  @override
  String explainedLinesUnusedLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lines haven\'t been used recently.',
      one: '1 line hasn\'t been used recently.',
    );
    return '$_temp0';
  }

  @override
  String get explainedLinesReviewUnused => 'Review unused';

  @override
  String get unusedLinesTitle => 'Unused learned figures';

  @override
  String get unusedLinesIntro =>
      'No line has used these since you taught them, or for over a year. The longest unused are first. Select the ones to delete.';

  @override
  String get unusedLinesNone =>
      'All your learned figures have been used recently.';

  @override
  String unusedLinesNeverUsed(String date) {
    return 'Taught $date, not used since';
  }

  @override
  String unusedLinesLastUsed(String date) {
    return 'Last used $date';
  }

  @override
  String get unusedLinesFigureInUse => 'Another line for this figure is in use';

  @override
  String get unusedLinesSelectAll => 'Select all';

  @override
  String get unusedLinesSelectNone => 'Clear selection';

  @override
  String unusedLinesDelete(int count) {
    return 'Delete ($count)';
  }

  @override
  String unusedLinesDeleteBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count learned figures will be deleted. You can undo this.',
      one: '1 learned figure will be deleted. You can undo this.',
    );
    return '$_temp0';
  }

  @override
  String unusedLinesDeleteLinesBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lines will be deleted. You can undo this.',
      one: '1 line will be deleted. You can undo this.',
    );
    return '$_temp0';
  }

  @override
  String unusedLinesDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count learned figures deleted.',
      one: '1 learned figure deleted.',
    );
    return '$_temp0';
  }

  @override
  String unusedLinesDeletedLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lines deleted.',
      one: '1 line deleted.',
    );
    return '$_temp0';
  }

  @override
  String get unusedLinesFailed =>
      'Couldn\'t delete the learned figures. Try again.';

  @override
  String get shorthandsCompoundIntro =>
      'Typing one of these as a whole line while you edit a dance adds one of your own figures, with the values chosen here.';

  @override
  String get shorthandsCompoundNew => 'New shorthand for one of your figures';

  @override
  String get shorthandsCompoundEmpty =>
      'No shorthands for your own figures yet.';

  @override
  String get shorthandsCompoundUnavailable =>
      'Can\'t be used: its figure has been deleted or changed, or doesn\'t accept these values. Typing it is read as an ordinary line.';

  @override
  String get shorthandsCompoundShadowed =>
      'Not used: a figure shorthand has the same text.';

  @override
  String get shorthandsUserFigureShadowedByCompound =>
      'Not used: a shorthand for a combination has the same text.';

  @override
  String get compoundShorthandEditorFigureLabel => 'Your figure';

  @override
  String get compoundShorthandEditorNoFigure => 'Choose one of your figures.';

  @override
  String get compoundShorthandEditorNoCompounds =>
      'You have no custom figures yet. Add one in the Glossary first.';

  @override
  String get compoundShorthandEditorInvalidValues =>
      'These values don\'t fit this figure. Choose others.';

  @override
  String get shorthandEditorTitleNew => 'New shorthand';

  @override
  String get shorthandEditorTitleEdit => 'Edit shorthand';

  @override
  String get shorthandEditorTokenLabel => 'Shorthand';

  @override
  String get shorthandEditorTokenHelper =>
      'Type this exact line during free-text entry to insert the figures below. Matched case-insensitively.';

  @override
  String shorthandEditorTokenShadowsFigure(String token) {
    return 'Typing \"$token\" already adds a figure on its own. If you save this shorthand, typing it will insert what you set here instead. You can still save it.';
  }

  @override
  String get shorthandEditorExpandsTo => 'Expands to';

  @override
  String get shorthandEditorExpandsToHelp =>
      'The figure(s) this shorthand inserts, in order. Built exactly like a normal figure, so parameters and validation are the same.';

  @override
  String get shorthandEditorErrorEmpty => 'Enter a shorthand token.';

  @override
  String shorthandEditorErrorTooLong(int max) {
    return 'Shorthand is too long (max $max characters).';
  }

  @override
  String shorthandEditorErrorDuplicate(String token) {
    return 'Another shorthand already uses \"$token\" (shorthands are matched case-insensitively).';
  }

  @override
  String shorthandEditorErrorDuplicateHidden(String token) {
    return '\"$token\" is already a shorthand for one of your own figures. Those are listed here while Custom Figures is on.';
  }

  @override
  String get shorthandEditorErrorNoFigures =>
      'Add at least one figure for this shorthand to expand to.';

  @override
  String get importShorthandSeedTitle => 'Seed figure shorthands';

  @override
  String get importShorthandSeedIntro =>
      'Your Caller\'s Companion file\'s call buttons can become figure shorthands. Pick the ones you want; each expands to the figures shown. Nothing is added until you confirm, and your existing shorthands are never overwritten.';

  @override
  String get importShorthandSeedAvailableHeader => 'From your call buttons';

  @override
  String get importShorthandSeedUsePrimary => 'Primary';

  @override
  String get importShorthandSeedUseAlt => 'Alternate';

  @override
  String get importShorthandSeedConflictHeader => 'Already defined — skipped';

  @override
  String importShorthandSeedConflictNote(String token) {
    return 'A shorthand named \"$token\" already exists, so this button was left as-is.';
  }

  @override
  String get importShorthandSeedSkip => 'Skip';

  @override
  String importShorthandSeedConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Seed $count shorthands',
      one: 'Seed 1 shorthand',
      zero: 'Seed shorthands',
    );
    return '$_temp0';
  }

  @override
  String get importUserFiguresTitle => 'Figures in this file';

  @override
  String get importUserFiguresIntro =>
      'The dances you imported use figures the sender made. Choose what to add to your Glossary. A dance whose figure you don\'t add shows the line it was shared with.';

  @override
  String get importUserFiguresNewHeader => 'New to you';

  @override
  String get importUserFiguresDiffersHeader => 'Different from yours';

  @override
  String get importUserFiguresCopyHeader => 'Added as a copy';

  @override
  String get importUserFiguresCopyNote =>
      'This device has used its id before, so it is added under a new one. The dances you imported use the copy.';

  @override
  String get importUserFiguresSameHeader => 'Already in your Glossary';

  @override
  String get importUserFiguresNameTaken =>
      'Its name is already taken here, so your Glossary will mark it Rename needed.';

  @override
  String get importUserFiguresKeepMine => 'Keep mine';

  @override
  String get importUserFiguresUseTheirs => 'Use theirs';

  @override
  String get importUserFiguresSkip => 'Skip';

  @override
  String importUserFiguresConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Apply $count changes',
      one: 'Apply 1 change',
      zero: 'Done',
    );
    return '$_temp0';
  }

  @override
  String importUserFiguresFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Couldn\'t save $count figures to your Glossary.',
      one: 'Couldn\'t save 1 figure to your Glossary.',
    );
    return '$_temp0';
  }

  @override
  String importShorthandSeedComplete(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Seeded $count shorthands',
      one: 'Seeded 1 shorthand',
    );
    return '$_temp0';
  }

  @override
  String importShorthandSeedUnreadableNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count call buttons were left out because their text does not read as figures.',
      one:
          '1 call button was left out because its text does not read as figures.',
    );
    return '$_temp0';
  }

  @override
  String importShorthandSeedRoomHint(int free, int max) {
    String _temp0 = intl.Intl.pluralLogic(
      free,
      locale: localeName,
      other:
          'There is room for $free more shorthands (limit $max). Only the first $free you leave selected will be added.',
      one:
          'There is room for 1 more shorthand (limit $max). Only the first one you leave selected will be added.',
      zero:
          'Your shorthand list is full ($max), so none of these can be added.',
    );
    return '$_temp0';
  }

  @override
  String importShorthandSeedLimitSkipped(int skipped, int max) {
    String _temp0 = intl.Intl.pluralLogic(
      skipped,
      locale: localeName,
      other:
          '$skipped shorthands were not added because the list is full (limit $max). Delete one to add another.',
      one:
          '1 shorthand was not added because the list is full (limit $max). Delete one to add another.',
    );
    return '$_temp0';
  }

  @override
  String get themeEditorTitle => 'Edit theme';

  @override
  String get themeEditorNameLabel => 'Theme name';

  @override
  String get themeEditorContrastAllPass =>
      'All checked pairs pass WCAG AA contrast.';

  @override
  String themeEditorContrastFailing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count contrast pairs below WCAG AA. You can still save, but some text may be hard to read.',
      one:
          '1 contrast pair below WCAG AA. You can still save, but some text may be hard to read.',
    );
    return '$_temp0';
  }

  @override
  String themeEditorRatioPass(String ratio) {
    return '$ratio:1 AA';
  }

  @override
  String themeEditorRatioFail(String ratio) {
    return '$ratio:1 fail';
  }

  @override
  String get themeEditorPreviewHeading => 'Aa preview';

  @override
  String get themeEditorBodySample => 'Body text sample';

  @override
  String get themeEditorSwatchPrimary => 'Primary';

  @override
  String get themeEditorSwatchSecondary => 'Secondary';

  @override
  String get themeEditorSwatchTertiary => 'Tertiary';

  @override
  String get themeEditorSwatchError => 'Error';

  @override
  String get reparseConfirmTitle => 'Upgrade unrecognized figures?';

  @override
  String reparseConfirmBody(int figureCount, int danceCount) {
    String _temp0 = intl.Intl.pluralLogic(
      figureCount,
      locale: localeName,
      other: '$figureCount figures',
      one: '1 figure',
    );
    String _temp1 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount dances',
      one: '1 dance',
    );
    return 'This will re-check $_temp0 in $_temp1. Your tags, ratings, notes, and everything else on each dance are kept exactly as they are. This only replaces figures that now recognize a known move.';
  }

  @override
  String get reparseConfirmUpgrade => 'Upgrade';

  @override
  String get reparseFailed => 'Couldn\'t upgrade the figures. Try again.';

  @override
  String get reparseNothingUpgradedSnack => 'Nothing to upgrade.';

  @override
  String reparseUpgradedSnack(int danceCount) {
    String _temp0 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount dances',
      one: '1 dance',
    );
    return 'Upgraded unrecognized figures in $_temp0.';
  }

  @override
  String get reparseScreenTitle => 'Re-check unrecognized figures';

  @override
  String reparseIntro(int figureCount, int danceCount) {
    String _temp0 = intl.Intl.pluralLogic(
      figureCount,
      locale: localeName,
      other: '$figureCount figures',
      one: '1 figure',
    );
    String _temp1 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount dances',
      one: '1 dance',
    );
    return '$_temp0 in $_temp1 can now be recognized. Review below, then confirm — nothing changes until you do, and all your tags, ratings, and notes are preserved.';
  }

  @override
  String reparsePreviewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figures',
      one: '1 figure',
    );
    return '$_temp0 to upgrade';
  }

  @override
  String reparseUpgradeButton(int danceCount) {
    String _temp0 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount dances',
      one: '1 dance',
    );
    return 'Upgrade $_temp0';
  }

  @override
  String get reparseHeadingsTitle => 'Lines that read as headings';

  @override
  String get reparseHeadingsBody =>
      'Each checked line becomes a heading in its dance. It then takes no time, and re-checking leaves it alone. Uncheck any line that is something to dance. A line with a count starts unchecked, because a heading has none.';

  @override
  String get reparseMakeChanges => 'Make changes';

  @override
  String get reparseConfirmChangesTitle => 'Make these changes?';

  @override
  String reparseConfirmHeadings(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString lines become headings.',
      one: '1 line becomes a heading.',
    );
    return '$_temp0';
  }

  @override
  String get reparseHeadingsCheckAll => 'Check all';

  @override
  String get reparseHeadingsUncheckAll => 'Uncheck all';

  @override
  String reparseConfirmUpgrades(int figureCount, int danceCount) {
    String _temp0 = intl.Intl.pluralLogic(
      figureCount,
      locale: localeName,
      other: '$figureCount figures',
      one: '1 figure',
    );
    String _temp1 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount dances',
      one: '1 dance',
    );
    return '$_temp0 in $_temp1 will be upgraded.';
  }

  @override
  String get reparseConfirmRest =>
      'Everything else in your dances stays as it is.';

  @override
  String get reparseNothingChangedSnack => 'Nothing was changed.';

  @override
  String reparseHeadingsSnack(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Made $countString lines headings.',
      one: 'Made 1 line a heading.',
    );
    return '$_temp0';
  }

  @override
  String get reparseChangesFailed => 'Couldn\'t make the changes. Try again.';

  @override
  String get reparseEmptyTitle => 'Nothing to upgrade';

  @override
  String get reparseEmptyBody =>
      'None of your unrecognized figures from imports can be recognized as a known move right now. Check back after an app update, or after you add a rule for a similar line.';

  @override
  String get reparseErrorTitle => 'Couldn\'t check your figures';

  @override
  String get reparseErrorBody =>
      'Couldn\'t scan your collection. Nothing was changed. Try again.';

  @override
  String customFieldsDeleteInUse(String label, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dances',
      one: '1 dance',
    );
    return 'Can\'t delete \"$label\": still used by $_temp0. Remove the value from all dances first.';
  }

  @override
  String customFieldsDeleteFailed(String label) {
    return 'Couldn\'t delete \"$label\". Try again.';
  }

  @override
  String customFieldsKeyDuplicate(String key) {
    return 'A field with the key \"$key\" already exists. The key wasn\'t changed.';
  }

  @override
  String customFieldsKeyDuplicateNew(String key) {
    return 'A field with the key \"$key\" already exists. The new field wasn\'t created.';
  }

  @override
  String get customFieldsTitle => 'Custom fields';

  @override
  String get customFieldsNewField => 'New field';

  @override
  String get customFieldsLoadError =>
      'Couldn\'t load custom fields. Nothing was changed. Try again.';

  @override
  String get customFieldsEmptyTitle => 'No custom fields yet';

  @override
  String get customFieldsEmptyBody => 'Choose New field to add one.';

  @override
  String get customFieldsFlagInList => 'In list';

  @override
  String get customFieldsSearchable => 'Searchable';

  @override
  String get customFieldsTypeText => 'Text';

  @override
  String get customFieldsTypeNumber => 'Number';

  @override
  String get customFieldsTypeBoolean => 'Yes/No';

  @override
  String get customFieldsTypeChoice => 'Choice';

  @override
  String get customFieldsValidatorMinChoice => 'Add at least one choice';

  @override
  String customFieldsRemoveValueError(String value) {
    return 'Can\'t remove \"$value\": it\'s set on at least one dance.';
  }

  @override
  String get customFieldsEditorNewTitle => 'New custom field';

  @override
  String get customFieldsEditorEditTitle => 'Edit custom field';

  @override
  String get customFieldsLabelLabel => 'Label';

  @override
  String get customFieldsLabelRequired => 'Label is required';

  @override
  String get customFieldsKeyLabel => 'Key';

  @override
  String get customFieldsKeyHelper =>
      'A short ID for this field. Letters, digits and underscores only; must start with a letter or underscore. Can\'t be changed once the field is used on dances.';

  @override
  String get customFieldsKeyLocked =>
      'Key is locked — field is in use on dances';

  @override
  String get customFieldsKeyRequired => 'Key is required';

  @override
  String get customFieldsKeyInvalid =>
      'Key must start with a letter or underscore and contain only letters, digits, and underscores';

  @override
  String get customFieldsSaveFailed =>
      'Couldn\'t save the field. Check its key and choices, then try again.';

  @override
  String get customFieldsTypeFieldLabel => 'Type';

  @override
  String get customFieldsTypeLocked =>
      'Type is locked — field has values on dances';

  @override
  String get customFieldsShowInList => 'Show in list';

  @override
  String get customFieldsShowInListSubtitle =>
      'Display this field value in the dance list tile';

  @override
  String get customFieldsSearchableSubtitle =>
      'Offer this field in the Filters panel, and let the search bar find its values';

  @override
  String get customFieldsSearchableSubtitleYesNo =>
      'Offer this field in the Filters panel';

  @override
  String get customFieldsChoicesLabel => 'Choices';

  @override
  String get customFieldsChoiceInUseTooltip => 'In use — cannot remove';

  @override
  String get customFieldsNewChoiceHint => 'New choice…';

  @override
  String get customFieldsAddChoiceTooltip => 'Add choice';

  @override
  String get customFieldsChoiceDuplicate => 'That option already exists.';

  @override
  String get customFieldsChoiceEmpty => 'Enter an option.';

  @override
  String customFieldsAddOptionTooltip(String label) {
    return 'Add an option to $label';
  }

  @override
  String customFieldsAddOptionTitle(String label) {
    return 'Add an option to $label';
  }

  @override
  String get customFieldsShareable => 'Include in sharing';

  @override
  String get customFieldsShareableSubtitle =>
      'This field\'s values travel with your collection when you share it; backups always include them';

  @override
  String get customFieldsSharingNoticeTitle =>
      'Custom fields travel with your collection';

  @override
  String get customFieldsSharingNoticeBody =>
      'The contents of any custom field you create are included in your backups. When you share your collection, turn off \"Include in sharing\" in that field\'s settings to keep a field private.';

  @override
  String get customFieldsSharingNoticeOk => 'Got it';

  @override
  String dialectEditorTitle(String name) {
    return 'Edit $name';
  }

  @override
  String get dialectEditorSectionRoleTerms => 'Role terms';

  @override
  String get dialectEditorSectionMoveSubs => 'Move substitutions';

  @override
  String get dialectEditorSectionDancerSubs => 'Dancer substitutions';

  @override
  String get dialectEditorSectionDiscouraged => 'Discouraged terms';

  @override
  String get dialectEditorSectionPreview => 'Preview';

  @override
  String get dialectEditorRole1 => 'Role 1';

  @override
  String get dialectEditorRole2 => 'Role 2';

  @override
  String get dialectEditorRolesHelp =>
      'Leave a role blank to use the canonical term. Plural is derived when omitted.';

  @override
  String get dialectEditorSingular => 'Singular';

  @override
  String get dialectEditorPlural => 'Plural';

  @override
  String get dialectEditorMoveSubHint => 'substitution (use %S for handedness)';

  @override
  String get dialectEditorAddMove => 'Add a move…';

  @override
  String get dialectEditorDancerSubHint => 'substitution';

  @override
  String get dialectEditorAddDancerTerm => 'Add a dancer term…';

  @override
  String get dialectEditorDiscouragedHelp =>
      'Terms the entry editor flags (struck through) — never blocked.';

  @override
  String get dialectEditorDiscouragedEmpty => 'No discouraged terms.';

  @override
  String get dialectEditorAddTermLabel => 'Add a term';

  @override
  String get dialectEditorAddTermTooltip => 'Add term';

  @override
  String get dialectEditorRestoreDefaults => 'Restore defaults';

  @override
  String get dialectEditorDiscouragedResetTitle =>
      'Restore default discouraged terms?';

  @override
  String get dialectEditorDiscouragedResetBody =>
      'This replaces your current discouraged terms with the defaults.';

  @override
  String get dialectEditorExitTitle => 'Save changes?';

  @override
  String get dialectEditorExitBody =>
      'You have unsaved changes to this dialect.';

  @override
  String get dialectEditorSaveAndExit => 'Save and exit';

  @override
  String get dialectEditorExitWithoutSaving => 'Exit without saving';

  @override
  String get dialectEditorPreviewHelp =>
      'Sample figures rendered with this dialect. Updates as you edit.';

  @override
  String get recentlyDeletedTitle => 'Recently deleted';

  @override
  String get recentlyDeletedLoadError =>
      'Couldn\'t load your recently deleted items. Nothing has been removed. Try again.';

  @override
  String get recentlyDeletedDeleteTitle => 'Delete permanently?';

  @override
  String recentlyDeletedDeleteBody(String title) {
    return '\"$title\" will be deleted now.';
  }

  @override
  String get recentlyDeletedDeleteConfirm => 'Delete permanently';

  @override
  String recentlyDeletedDeletedSnack(String title) {
    return '\"$title\" permanently deleted.';
  }

  @override
  String recentlyDeletedDeletedSyncedSnack(String title) {
    return '\"$title\" permanently deleted. A small deletion record is kept so your other devices delete it too.';
  }

  @override
  String get recentlyDeletedRestore => 'Restore';

  @override
  String get recentlyDeletedPurgeKept => 'Kept until you delete it';

  @override
  String recentlyDeletedPurgeCountdown(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'Auto-deleted in $_temp0';
  }

  @override
  String get recentlyDeletedPurgeScheduled => 'Scheduled for deletion';

  @override
  String get recentlyDeletedLoadingDances => 'Loading recently deleted dances';

  @override
  String get recentlyDeletedLoadingPrograms =>
      'Loading recently deleted programs';

  @override
  String get recentlyDeletedEmptyDancesKept =>
      'No recently deleted dances. Deleted dances are kept here until you remove them.';

  @override
  String recentlyDeletedKeptDays(int days) {
    return 'Kept for $days days';
  }

  @override
  String recentlyDeletedKeptDaysAllDevices(int days) {
    return 'Kept for $days days on all your devices';
  }

  @override
  String get recentlyDeletedKeptUntilRemoved => 'Kept until you remove them';

  @override
  String get recentlyDeletedChangeRetention => 'Change how long';

  @override
  String get recentlyDeletedEmptyTitle => 'Nothing deleted';

  @override
  String recentlyDeletedEmptyDancesRetention(int days) {
    return 'No recently deleted dances. Deleted dances appear here for $days days before being removed.';
  }

  @override
  String get recentlyDeletedEmptyProgramsKept =>
      'No recently deleted programs. Deleted programs are kept here until you remove them.';

  @override
  String recentlyDeletedEmptyProgramsRetention(int days) {
    return 'No recently deleted programs. Deleted programs appear here for $days days before being removed.';
  }

  @override
  String recentlyDeletedRestoredDance(String title) {
    return '\"$title\" restored to your collection.';
  }

  @override
  String recentlyDeletedRestoredProgram(String title) {
    return '\"$title\" restored.';
  }

  @override
  String get venueNew => 'New venue';

  @override
  String get venueLoadError =>
      'Couldn\'t load venues. Nothing was changed. Try again.';

  @override
  String get venueManagerTitle => 'Venues';

  @override
  String get venueManagerSearchHint => 'Search venues…';

  @override
  String get venueManagerClearSearchTooltip => 'Clear search';

  @override
  String get venueManagerEmptyBody =>
      'Add one here, or from a program when reusable venues are turned on.';

  @override
  String get venueManagerEmptyTitle => 'No venues yet';

  @override
  String get venueManagerNoMatches => 'No venues match your search.';

  @override
  String get venueLinkOfferTitle => 'Link earlier programs?';

  @override
  String get venueLinkOfferBody =>
      'Some programs have a venue typed in as text that matches a venue record. Linking them makes calling history count them as one venue. The typed text is kept.';

  @override
  String venueLinkOfferRow(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programs',
      one: '1 program',
    );
    return '\"$name\": $_temp0';
  }

  @override
  String get venueLinkOfferConfirm => 'Link';

  @override
  String get venueLinkOfferDecline => 'Not now';

  @override
  String venueLinkOfferDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Linked $count programs.',
      one: 'Linked 1 program.',
    );
    return '$_temp0';
  }

  @override
  String venueManagerDeleteBlocked(String name) {
    return 'Can\'t delete \"$name\" while it\'s still linked to a program. Change or remove its venue on those programs first.';
  }

  @override
  String venueManagerDeleteTooltip(String name) {
    return 'Delete $name';
  }

  @override
  String get venueEditTitle => 'Edit venue';

  @override
  String get venueEditorSaveError =>
      'Couldn\'t save the venue. Your changes are still here. Try again.';

  @override
  String get venueEditorSharedNote =>
      'A venue is shared across every program held here, so edits to its address, contacts, or schedule show up on all of them.';

  @override
  String get venueEditorPartialSyncHint =>
      'This venue\'s address and contact fields below stay on this device — Device Sync does not carry them to your other devices, so they may be blank there. The Notes field does sync, so avoid putting contact details there if you\'d rather keep them private to this device.';

  @override
  String get venueEditorNameLabel => 'Name';

  @override
  String get venueEditorNameRequired => 'Name is required';

  @override
  String get venueEditorWebsiteLabel => 'Website';

  @override
  String get venueEditorSponsorLabel => 'Sponsor / hosting organization';

  @override
  String get venueEditorAddressSection => 'Address';

  @override
  String get venueEditorAddress1Label => 'Address line 1';

  @override
  String get venueEditorAddress2Label => 'Address line 2';

  @override
  String get venueEditorCityLabel => 'City';

  @override
  String get venueEditorStateLabel => 'State / province';

  @override
  String get venueEditorCountryLabel => 'Country';

  @override
  String get venueEditorPostalLabel => 'Postal / ZIP code';

  @override
  String get venueEditorPlus4Label => 'ZIP+4';

  @override
  String get venueEditorScheduleSection => 'Schedule';

  @override
  String get venueEditorEventNameLabel => 'Event name';

  @override
  String get venueEditorTimeLabel => 'Time';

  @override
  String get venueEditorScheduleLabel => 'Schedule (e.g. \"2nd Saturdays\")';

  @override
  String get venueEditorPriceLabel => 'Price';

  @override
  String get venueEditorContactsSection => 'Contacts';

  @override
  String get venueEditorContact1NameLabel => 'Contact 1 name';

  @override
  String get venueEditorContact1PhoneLabel => 'Contact 1 phone';

  @override
  String get venueEditorContact1EmailLabel => 'Contact 1 email';

  @override
  String get venueEditorContact2NameLabel => 'Contact 2 name';

  @override
  String get venueEditorContact2PhoneLabel => 'Contact 2 phone';

  @override
  String get venueEditorContact2EmailLabel => 'Contact 2 email';

  @override
  String get venueEditorNotesSection => 'Notes';

  @override
  String get venuePickerLoading => 'Loading venues…';

  @override
  String get venuePickerUnlinkTooltip => 'Unlink venue';

  @override
  String get venuePickerUnresolvedTitle => 'Linked venue not found';

  @override
  String get venuePickerUnresolvedSubtitle => 'It may have been deleted.';

  @override
  String get venuePickerClearLinkTooltip => 'Clear link';

  @override
  String get venuePickerSearchHint => 'Search or add a venue…';

  @override
  String get venuePickerChangeHint => 'Change venue…';

  @override
  String venuePickerCreateOption(String name) {
    return 'Add new venue \"$name\"';
  }

  @override
  String get danceReimport => 'Re-import choreography';

  @override
  String get danceReimportJson => 'Caller\'s Compendium JSON';

  @override
  String get danceReimportLinkOrId => 'Link or ID';

  @override
  String get danceReimportNoResults =>
      'No matching dances were found. Try a link or ID, choose another source, or try again later.';

  @override
  String get danceReimportFiguresUnavailable =>
      'That source didn\'t provide this dance\'s figures, so it can\'t refresh your choreography. Your dance wasn\'t changed.';

  @override
  String get danceReimportChooseResult => 'Choose the dance to re-import';

  @override
  String get danceReimportProgramArchive =>
      'This file contains a program and cannot be used to re-import one dance.';

  @override
  String get danceReimportInvalidJson =>
      'Choose a valid file containing exactly one dance.';

  @override
  String get danceReimportSourceFailed =>
      'Couldn\'t load a dance from that source. Your dance wasn\'t changed. Try again.';

  @override
  String get danceReimportApplyFailed =>
      'Couldn\'t update the dance from that source. Your dance wasn\'t changed. Try again.';

  @override
  String get danceReimported => 'Choreography updated.';

  @override
  String get danceReimportTargetMissing =>
      'This dance was deleted before it could be updated.';

  @override
  String get danceReimportTargetChanged =>
      'This dance changed before it could be updated. Review it and try again.';

  @override
  String danceReimportFormChangeNotice(String dropped, String form) {
    String _temp0 = intl.Intl.selectLogic(dropped, {
      'both':
          'Importing changes this dance\'s form to $form, so its Barnes reference and its Starts improper mark will be removed.',
      'barnes':
          'Importing changes this dance\'s form to $form, so its Barnes reference will be removed.',
      'improper':
          'Importing changes this dance\'s form to $form, so its Starts improper mark will be removed.',
      'other': 'Importing changes this dance\'s form to $form.',
    });
    return '$_temp0';
  }

  @override
  String get danceReimportFormChangeTempoNotice => 'Its tempo will be removed.';

  @override
  String get danceReimportFormChangeBeatsPerBarNotice =>
      'The beats a bar it is counted in will be removed.';

  @override
  String get publishedCollectionsTitle => 'Published collections';

  @override
  String get importSourceLabelPublishedCollection => 'a published collection';

  @override
  String get publishedCollectionsDescription =>
      'Import signed, immutable dance collections from Compendium Analect.';

  @override
  String get publishedCollectionsLoading => 'Loading published collections…';

  @override
  String get publishedCollectionsUnavailable =>
      'Published collections are temporarily unavailable.';

  @override
  String get publishedCollectionsUnverified =>
      'Couldn\'t verify the published collections, so nothing was loaded. If this keeps happening, update the app.';

  @override
  String get publishedCollectionsOffline =>
      'Couldn\'t reach the published collections. Check your connection and try again.';

  @override
  String get publishedCollectionsNeedsNewerApp =>
      'These published collections need a newer app version. Update the app to see them.';

  @override
  String get publishedCollectionImport => 'Import collection';

  @override
  String get publishedCollectionUnsupported =>
      'This collection needs a newer app version.';

  @override
  String get publishedCollectionNoCoveredFields => 'none';

  @override
  String publishedCollectionSummary(int count, String version) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dances',
      one: '$count dance',
    );
    return '$_temp0 · version $version';
  }

  @override
  String publishedCollectionRightsLine(String label, String value) {
    return '$label: $value';
  }

  @override
  String get publishedCollectionLicenseLabel => 'License';

  @override
  String get licenseNone => 'No license';

  @override
  String get publishedCollectionGrantorLabel => 'Permission from';

  @override
  String get publishedCollectionHolderLabel => 'Granted to';

  @override
  String get publishedCollectionBasisLabel => 'Basis';

  @override
  String get publishedCollectionCoversLabel => 'Covers';

  @override
  String get publishedCollectionNotImported => 'Not in your library yet';

  @override
  String publishedCollectionInLibrary(int held, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$held of $total dances in your library',
      one: '$held of $total dance in your library',
    );
    return '$_temp0';
  }

  @override
  String publishedCollectionUpdateAvailable(String version) {
    return 'Update available: you have version $version';
  }

  @override
  String publishedCollectionNewerImported(String version) {
    return 'You already have a newer version ($version), so this one can\'t be imported';
  }

  @override
  String get dialectEditorSectionMoveWordings => 'Move wording templates';

  @override
  String get dialectEditorMoveWordingsHelp =>
      'Optional display-only templates replace a move\'s normal sentence. Canonical text and search are unchanged.';

  @override
  String get dialectEditorMoveWordingsConditionalHelp =>
      'Conditional move templates are selected by the figure\'s parameters. Complete every listed slot; unfinished conditional templates are ignored.';

  @override
  String dialectEditorMoveWordingsForceHelp(String example) {
    return 'Some slots are left out when they add nothing, such as a chain\'s hand when the role already implies it. Put a ! in front of a slot, like $example, to always show it.';
  }

  @override
  String dialectEditorMoveWordingsConditionalLabel(String move) {
    return '$move (conditional)';
  }

  @override
  String get dialectEditorMoveWordingBranchInOnly => 'In only';

  @override
  String get dialectEditorMoveWordingBranchOutOnly => 'Out only';

  @override
  String get dialectEditorMoveWordingBranchInAndOut => 'In and out';

  @override
  String get dialectEditorMoveWordingBranchNeither => 'Neither';

  @override
  String get dialectEditorMoveWordingBranchOrdinary => 'Ordinary';

  @override
  String get dialectEditorMoveWordingBranchSingleFile => 'Single file';

  @override
  String get dialectEditorAddMoveWording => 'Add a move wording template…';

  @override
  String get dialectEditorMoveWordingLabel => 'Display template';

  @override
  String dialectEditorMoveWordingSlots(String slots) {
    return 'Available slots: $slots';
  }

  @override
  String get dialectEditorMoveWordingInvalid =>
      'This template is invalid, so the normal wording will be used.';

  @override
  String dialectEditorMoveWordingSaveError(String figures) {
    return 'Fix invalid move wording templates before saving: $figures';
  }

  @override
  String dialectEditorMoveWordingUnknownSlots(String slots) {
    return 'Unknown slots are empty: $slots';
  }

  @override
  String dialectEditorMoveWordingMissingSlots(String slots) {
    return 'This template omits available slots: $slots';
  }

  @override
  String get dialectEditorUserFigureGone =>
      'One of your figures, not on this device';

  @override
  String get dialectEditorUserFigureNameHint =>
      'What this dialect calls your figure';

  @override
  String get dialectEditorUserFigureNameSide =>
      'Your figure has no side for %S to fill, so it keeps its own name.';

  @override
  String dialectEditorUserFigureWordingUnknownSlots(String slots) {
    return 'Your figure has no $slots, so it reads with its own wording until you remove them.';
  }

  @override
  String dialectEditorMoveWordingOptionalSlots(String slots) {
    return 'This template omits optional slots: $slots';
  }

  @override
  String dialectEditorMoveWordingPreview(String preview) {
    return 'Preview: $preview';
  }

  @override
  String get gerundWordingHelp =>
      '\"After another figure\" is how a figure reads when it says how another one is danced, such as \"ones lead up, neighbor turning single\".';

  @override
  String gerundWordingLine(String line) {
    return 'After another figure: $line';
  }

  @override
  String get gerundWordingOpen => 'Word it yourself';

  @override
  String get gerundWordingLabel => 'After another figure';

  @override
  String get gerundWordingRemove => 'Use the app\'s wording';

  @override
  String gerundWordingOf(String move) {
    return '$move, after another figure';
  }

  @override
  String get dialectEditorMoveWordingsReset => 'Reset move wording templates';

  @override
  String get dialectEditorMoveWordingsResetTitle =>
      'Reset move wording templates?';

  @override
  String get dialectEditorMoveWordingsResetBody =>
      'This removes all of your custom move wording templates.';

  @override
  String get dialectEditorMoveWordingConfirmTitle =>
      'Save incomplete wording templates?';

  @override
  String dialectEditorMoveWordingConfirmBody(String figures) {
    return 'These templates omit available slots and may hide figure details:\n$figures\n\nSave anyway?';
  }

  @override
  String get settingsExperimentalShowCustomFiguresTitle => 'Custom Figures';

  @override
  String get settingsExperimentalShowCustomFiguresSubtitle =>
      'Lets you add and edit your own figures, and offers them when you edit a dance. It doesn\'t need the Glossary. Turning this off hides them; it doesn\'t delete them.';

  @override
  String get settingsExperimentalCustomFiguresManageTitle => 'Custom Figures';

  @override
  String get settingsExperimentalCustomFiguresManageSubtitle =>
      'Add, edit and delete your own figures.';

  @override
  String get customFiguresTitle => 'Custom Figures';

  @override
  String get customFiguresEmpty =>
      'You haven\'t made any custom figures yet. Choose + to add one.';

  @override
  String get customFiguresEmptyTitle => 'No custom figures yet';

  @override
  String get glossaryAddCustomFigure => 'Add your figure';

  @override
  String get customFiguresNewFigure => 'Add your figure';

  @override
  String get glossaryCustomMarker => 'Custom';

  @override
  String get glossaryCustomNeedsRepair => 'Needs repair';

  @override
  String get glossaryCustomNeedsRepairBody =>
      'This figure can\'t be used as it is: one of its figures or parameters is no longer valid. Edit it to repair it.';

  @override
  String get glossaryCustomRenameNeeded => 'Rename needed';

  @override
  String get glossaryCustomRenameNeededBody =>
      'Another figure or shorthand already has this name. Rename this one so the two can be told apart.';

  @override
  String get glossaryCustomUnsupported => 'Newer version';

  @override
  String get glossaryCustomUnsupportedBody =>
      'This entry was made with a newer version of the app. Update the app here to edit or use it.';

  @override
  String glossaryCustomExpandsTo(int beats) {
    return 'Expands to ($beats beats)';
  }

  @override
  String get glossaryCustomGone => 'This figure has been deleted.';

  @override
  String glossaryCustomDeleteTitle(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String get glossaryCustomDeleteBody =>
      'It\'s removed from your Glossary. Dances you\'ve already saved with it keep their figures.';

  @override
  String get glossaryNotes => 'Your notes';

  @override
  String get glossaryNotesEmpty => 'No notes yet.';

  @override
  String get glossaryNotesAdd => 'Add notes';

  @override
  String get glossaryNotesEdit => 'Edit notes';

  @override
  String get glossaryNotesEditTitle => 'Your notes';

  @override
  String get glossaryNotesHint => 'How you call it, what to watch for…';

  @override
  String get glossaryNotesTooLong =>
      'Your notes are too long to save. Shorten them and try again.';

  @override
  String get glossaryOverBudget =>
      'Your Glossary has reached its size limit, so this couldn\'t be saved. Make room by deleting or shortening other figures or notes, then try again.';

  @override
  String get compoundEditorTitleNew => 'Add your figure';

  @override
  String get compoundEditorTitleEdit => 'Edit figure';

  @override
  String get compoundEditorName => 'Name';

  @override
  String get compoundEditorDefinition => 'Definition';

  @override
  String get compoundEditorDefinitionHelper =>
      'One sentence, shown in the Glossary list.';

  @override
  String get compoundEditorDescription => 'More details';

  @override
  String get compoundEditorKeywords => 'Other names';

  @override
  String get compoundEditorKeywordsHelper =>
      'Optional. Separate them with commas.';

  @override
  String get compoundEditorNotes => 'Notes';

  @override
  String get compoundEditorOptional => 'Optional.';

  @override
  String get compoundEditorFieldRequired => 'Required';

  @override
  String get compoundEditorRequired =>
      'Give the figure a name and a definition.';

  @override
  String get compoundEditorParams => 'Parameters';

  @override
  String get compoundEditorParamsHelp =>
      'What you choose each time you use the figure, such as who and which hand.';

  @override
  String get compoundEditorParamName => 'Parameter name';

  @override
  String get compoundEditorParamKind => 'Kind';

  @override
  String get compoundEditorAddParam => 'Add parameter';

  @override
  String get compoundEditorRemoveParam => 'Remove parameter';

  @override
  String get compoundEditorParamNames =>
      'Give each parameter a different name.';

  @override
  String get compoundEditorFigures => 'Figures';

  @override
  String get compoundEditorFiguresHelp =>
      'The figures it becomes when you save a dance, in order.';

  @override
  String get compoundEditorBindings => 'Filled in by parameters';

  @override
  String get compoundEditorBindingsHelp =>
      'For each figure, choose which settings come from a parameter. The others stay as you set them.';

  @override
  String compoundEditorFigureN(int number, String figure) {
    return 'Figure $number: $figure';
  }

  @override
  String get compoundBindingFixed => 'As set in the figure';

  @override
  String compoundBindingOpposite(String param) {
    return 'Opposite of $param';
  }

  @override
  String compoundBindingUnavailable(String option, String reason) {
    return '$option (unavailable: $reason)';
  }

  @override
  String get compoundBindingNoName => 'it has no name yet';

  @override
  String compoundBindingWrongKind(String paramKind, String slotKind) {
    return 'its kind is $paramKind; this setting\'s is $slotKind';
  }

  @override
  String get compoundBindingNoOpposite => 'this kind has no opposite';

  @override
  String get compoundBindingNoSharedValues =>
      'no value fits every setting it fills';

  @override
  String compoundEditorNameTaken(String name) {
    return '\"$name\" is already the name of a figure or shorthand. Choose another name.';
  }

  @override
  String compoundEditorNameTakenHidden(String name) {
    return '\"$name\" is already the name of one of your own figures. Those are listed in the Glossary while Custom Figures is on. Choose another name.';
  }

  @override
  String compoundEditorNameTakenHiddenTerm(String name) {
    return '\"$name\" is already the name of one of your own terms. Those are listed in the Glossary while Show glossary is on. Choose another name.';
  }

  @override
  String get compoundEditorNoFigures => 'Add at least one figure.';

  @override
  String compoundEditorEmptyDomain(String param) {
    return 'No value of $param fits every setting it fills.';
  }

  @override
  String get compoundEditorTooLarge =>
      'This figure has more figures or parameters than it can hold.';

  @override
  String get compoundEditorBindingInvalid =>
      'A figure\'s setting is filled by a parameter that no longer fits it. Check Filled in by parameters.';

  @override
  String get compoundEditorInvalidFigures =>
      'One of the figures isn\'t complete or valid yet.';

  @override
  String compoundEditorOtherFormFigures(
    int count,
    String figureForm,
    String entryForm,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figures are',
      one: '1 figure is',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'them',
      one: 'it',
    );
    return '$_temp0 from $figureForm, not $entryForm. Change the dance type back, or remove $_temp1.';
  }

  @override
  String get compoundEditorTooLong => 'One of the fields is too long.';

  @override
  String get compoundEditorUnusedTitle => 'Some parameters aren\'t used';

  @override
  String compoundEditorUnusedBody(String params) {
    return '$params doesn\'t fill any figure\'s settings, so choosing it will change nothing.';
  }

  @override
  String get compoundEditorUnusedBack => 'Back to editor';

  @override
  String get compoundEditorUnusedSave => 'Save anyway';

  @override
  String get glossaryEntryKindHeading => 'What it is';

  @override
  String get glossaryEntryKindHelp =>
      'A combination becomes built-in figures when a dance is saved. A new figure stays one figure, with your own wording. A term is a word you define, with no figure; you can give it one later.';

  @override
  String get glossaryEntryKindHelpFiguresOnly =>
      'A combination becomes built-in figures when a dance is saved. A new figure stays one figure, with your own wording.';

  @override
  String get glossaryEntryKindCombination => 'Combination';

  @override
  String get glossaryEntryKindNewFigure => 'New figure';

  @override
  String get glossaryEntryKindTerm => 'Term';

  @override
  String get glossaryAddTerm => 'Add a term';

  @override
  String get glossaryTermTitleNew => 'New term';

  @override
  String get glossaryTermMakeFigure => 'Make it a figure';

  @override
  String get glossaryTermMakeFigureTitle => 'Make it a figure';

  @override
  String get glossaryEntryFormLabel => 'Dance form';

  @override
  String get glossaryEntryFormHelper => 'The kind of dance it\'s for.';

  @override
  String get userFigureEditorParamNames =>
      'Start each parameter\'s name with a letter, use only letters, digits and _, and give each a different name. A name can\'t be move, beats, text, a role, another parameter\'s opposite, such as otherHand, or a word conditions are built from: if, then, else, not, and, or, is.';

  @override
  String userFigureEditorChoiceLabel(int number) {
    return 'Choice $number';
  }

  @override
  String get userFigureEditorAddChoice => 'Add choice';

  @override
  String get userFigureEditorRemoveChoice => 'Remove choice';

  @override
  String get userFigureEditorDefault => 'Default';

  @override
  String get userFigureEditorNoDefault => 'No default';

  @override
  String get userFigureEditorFlagOff => 'Off';

  @override
  String get userFigureEditorFlagLabel => 'Wording when on';

  @override
  String get userFigureEditorFlagLabelHelper =>
      'Shown in the wording when this is on, such as \"with a flourish\".';

  @override
  String get userFigureEditorWording => 'Wording';

  @override
  String userFigureEditorWordingHelp(String example) {
    return 'How the figure reads in a dance. Put a parameter in braces, like $example; a part in square brackets is left out when its parameters are empty.';
  }

  @override
  String userFigureEditorWordingSlots(String slots) {
    return 'You can use: $slots';
  }

  @override
  String get userFigureEditorDefaultBeats => 'Default beats';

  @override
  String get userFigureEditorDefaultBeatsHelper =>
      'A dance can change them each time it uses the figure.';

  @override
  String userFigureEditorPreview(String text) {
    return 'Reads as: $text';
  }

  @override
  String get userFigureEditorPreviewUnavailable =>
      'Finish the wording to see how it reads.';

  @override
  String get userFigureEditorBadWording =>
      'The wording isn\'t complete: check its braces and square brackets.';

  @override
  String userFigureEditorUnknownSlot(String slot) {
    return 'The wording uses $slot, which isn\'t one of this figure\'s parameters.';
  }

  @override
  String userFigureEditorBadChoices(String param) {
    return 'Give $param at least one choice, each with a different name.';
  }

  @override
  String get userFigureEditorBadBeats => 'Default beats must be from 0 to 64.';

  @override
  String userFigureEditorUnusedBody(String params) {
    return 'Not in the wording, so choosing them changes nothing: $params.';
  }

  @override
  String get glossaryCustomWording => 'Wording';

  @override
  String get glossaryCustomExample => 'Example';

  @override
  String glossaryCustomDeleteTrash(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count dances in Recently deleted use it, and keep the lines they last stored.',
      one:
          '1 dance in Recently deleted uses it, and keeps the line it last stored.',
    );
    return '$_temp0';
  }

  @override
  String get glossaryCustomDeleteDefaults =>
      'Your default figures in Settings use it, and keep its current wording as plain text.';

  @override
  String glossaryCustomDeleteShorthands(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Your $count shorthands for it stay, and typing them will be read as ordinary lines.',
      one:
          'Your shorthand for it stays, and typing it will be read as an ordinary line.',
    );
    return '$_temp0';
  }

  @override
  String glossaryCustomDeleteUses(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count dances use it. It\'s removed from your Glossary, and those dances keep their current wording as plain text.',
      one:
          '1 dance uses it. It\'s removed from your Glossary, and that dance keeps its current wording as plain text.',
      zero:
          'No dance in your collection uses it. It\'s removed from your Glossary.',
    );
    return '$_temp0';
  }

  @override
  String get danceEditorUserFigureUnavailable =>
      'Your figure isn\'t available, so this row keeps the wording it has.';

  @override
  String get compoundEditorDiscardBody =>
      'You have unsaved changes to this figure.';

  @override
  String compoundParamWithKind(String param, String kind) {
    return '$param ($kind)';
  }

  @override
  String get compoundParamKindDancers => 'dancers';

  @override
  String get compoundParamKindDancerList => 'list of dancers';

  @override
  String get compoundParamKindDancerPair => 'pair of dancers';

  @override
  String get compoundParamKindHand => 'hand';

  @override
  String get compoundParamKindShoulder => 'shoulder';

  @override
  String get compoundParamKindSpin => 'turning direction';

  @override
  String get compoundParamKindDirection => 'direction';

  @override
  String get compoundParamKindFraction => 'fraction';

  @override
  String get compoundParamKindRotation => 'amount of turn';

  @override
  String get compoundParamKindPlaces => 'places';

  @override
  String get compoundParamKindNumber => 'number';

  @override
  String get compoundParamKindBeats => 'beats';

  @override
  String get compoundParamKindFlag => 'on or off';

  @override
  String get compoundParamKindChoice => 'option';

  @override
  String get compoundParamKindText => 'text';

  @override
  String wordingConditionsHelp(String example) {
    return 'To word it differently in some cases, use square brackets with if, then and else, like $example';
  }

  @override
  String wordingConditionsNames(String names) {
    return 'A condition can test: $names';
  }

  @override
  String wordingIssueUnclosedGroup(String context) {
    return 'A \"[\" isn\'t closed: \"$context\". Add \"]\" where that part ends.';
  }

  @override
  String wordingIssueStrayCloseBracket(String context) {
    return 'There\'s a \"]\" with no \"[\" before it, near \"$context\". Remove it, or add \"[\" where that part starts.';
  }

  @override
  String wordingIssueUnclosedSlot(
    String brace,
    String closeBrace,
    String context,
    String example,
  ) {
    return 'The \"$brace\" in \"$context\" isn\'t closed. Add \"$closeBrace\" after the name, like $example.';
  }

  @override
  String wordingIssueStrayCloseBrace(
    String brace,
    String closeBrace,
    String context,
  ) {
    return 'There\'s a \"$closeBrace\" with no \"$brace\" before it, near \"$context\". Remove it, or add \"$brace\" before the name.';
  }

  @override
  String wordingIssueBadSlot(String found, String fix) {
    return '\"$found\" isn\'t a slot: put just one name in braces, like $fix.';
  }

  @override
  String wordingIssueConditionInBraces(String found, String fix) {
    return 'Braces hold one name, not a condition: \"$found\". To show wording only in some cases, use square brackets: $fix';
  }

  @override
  String wordingIssueTooLongStored(String max) {
    return 'This wording is too long to save: as saved, it\'s over $max characters (a condition can take a little more room saved than typed). Shorten it, or use fewer conditions.';
  }

  @override
  String wordingIssueMissingCondition(String word, String example) {
    return 'After \"$word\", write what to test, for example \"$example\".';
  }

  @override
  String wordingIssueMissingThen(String condition) {
    return 'After the condition \"$condition\", write \"then\" and the wording to show in that case.';
  }

  @override
  String wordingIssueColonForThen(String condition) {
    return 'Write \"then\" instead of \":\" after \"$condition\".';
  }

  @override
  String wordingIssueUnknownName(String found, String names) {
    return '\"$found\" isn\'t something this wording can test. You can test: $names.';
  }

  @override
  String wordingIssueUnknownNameSuggest(
    String found,
    String suggestion,
    String names,
  ) {
    return '\"$found\" isn\'t something this wording can test. Did you mean \"$suggestion\"? You can test: $names.';
  }

  @override
  String wordingIssueUnknownNameAfterIf(String found, String names) {
    return 'Square brackets that start with \"if\" hold a condition, and \"$found\" isn\'t something this wording can test. You can test: $names.';
  }

  @override
  String wordingIssueUnknownNameAfterIfSuggest(
    String found,
    String suggestion,
    String names,
  ) {
    return 'Square brackets that start with \"if\" hold a condition, and \"$found\" isn\'t something this wording can test. Did you mean \"$suggestion\"? You can test: $names.';
  }

  @override
  String wordingIssueNameInBraces(String name, String found) {
    return 'In a condition, write the name without braces: \"$name\", not \"$found\".';
  }

  @override
  String wordingIssueIsntForIsNot(String found, String fix) {
    return 'Write \"is not\" instead of \"$found\": \"$fix\".';
  }

  @override
  String wordingIssueSymbolForWord(String word, String found, String fix) {
    return 'Write \"$word\" instead of \"$found\": \"$fix\".';
  }

  @override
  String wordingIssueQuotedValue(String fix) {
    return 'Leave out the quotation marks: \"$fix\".';
  }

  @override
  String wordingIssueUnknownValue(String found, String name, String values) {
    return '\"$found\" isn\'t one of the values $name can have. $name can be: $values.';
  }

  @override
  String wordingIssueUnknownValueSuggest(
    String found,
    String name,
    String suggestion,
    String values,
  ) {
    return '\"$found\" isn\'t one of the values $name can have. Did you mean \"$suggestion\"? $name can be: $values.';
  }

  @override
  String wordingIssueExpectedValue(
    String before,
    String name,
    String example,
    String values,
  ) {
    return 'After \"$before\", write a value $name can have, like \"$example\". $name can be: $values.';
  }

  @override
  String wordingIssueListNeedsParens(String fix) {
    return 'Put the values after \"is in\" in parentheses: \"$fix\".';
  }

  @override
  String wordingIssueOneOfForIsIn(String word, String found, String fix) {
    return 'Write \"$word\" instead of \"$found\": \"$fix\".';
  }

  @override
  String wordingIssueEmptyList(String example) {
    return 'The parentheses after \"is in\" are empty. List at least one value, like \"$example\".';
  }

  @override
  String wordingIssueUnclosedParen(String context, String before) {
    return 'A \"(\" isn\'t closed: \"$context\". Add \")\" after \"$before\".';
  }

  @override
  String wordingIssueStrayCloseParen(String context) {
    return 'There\'s a \")\" with no \"(\" before it, near \"$context\". Remove it, or add the \"(\" where it starts.';
  }

  @override
  String get wordingIssueEmptyParens =>
      'There\'s nothing between \"(\" and \")\". Put a condition inside, or remove them.';

  @override
  String wordingIssueExpectedConnective(String before, String found) {
    return 'After \"$before\", write \"and\", \"or\" or \"then\": \"$found\" can\'t go there.';
  }

  @override
  String wordingIssueExpectedConnectiveInParens(String before, String found) {
    return 'After \"$before\", write \"and\", \"or\" or \")\": \"$found\" can\'t go there.';
  }

  @override
  String wordingIssueExpectedConnectiveList(String before, String fix) {
    return 'After \"$before\", write \"and\", \"or\" or \"then\". To test for more than one value, list them: \"$fix\".';
  }

  @override
  String wordingIssueExpectedListSeparator(String before, String found) {
    return 'In the list \"$before\", put a comma before \"$found\", or end the list with \")\".';
  }

  @override
  String wordingIssueMixedAndOr(String found, String fixA, String fixB) {
    return '\"$found\" mixes \"and\" and \"or\", so it isn\'t clear which goes first. Add parentheses: \"$fixA\" or \"$fixB\".';
  }

  @override
  String wordingIssueFlagCompare(String name) {
    return '$name is either on or off, so it isn\'t compared with a value. Write \"if $name\" for on, or \"if not $name\" for off.';
  }

  @override
  String wordingIssuePresenceOnly(String name) {
    return '$name can only be tested for whether it\'s filled in. Write \"$name is empty\", \"$name is not empty\", or just \"$name\".';
  }

  @override
  String wordingIssueNotANumber(String name, String op) {
    return '$name isn\'t a number, so it can\'t be \"$op\" something. Use \"$name is …\" or \"$name is in (…)\".';
  }

  @override
  String wordingIssueExpectedNumber(String op, String example, String found) {
    return 'After \"$op\", write a number, like $example: \"$found\" isn\'t one.';
  }

  @override
  String wordingIssueNumberOutOfRange(
    String name,
    String min,
    String max,
    String found,
  ) {
    return '$name goes from $min to $max, so $found is out of range.';
  }

  @override
  String wordingIssueNumberNotWhole(String name, String found) {
    return '$name counts in whole numbers, so $found can\'t be one of its values.';
  }

  @override
  String wordingIssueNumberNotQuarter(String name, String found) {
    return '$name goes in quarter turns, like 0.25, 0.5, ¾ or 1½, so $found can\'t be one of its values.';
  }

  @override
  String wordingIssueNegatedComparison(String fix, String found) {
    return 'Write \"$fix\" instead of \"$found\".';
  }

  @override
  String wordingIssueAmbiguous(String found, String readingA, String readingB) {
    return '\"$found\" can be read two ways: \"$readingA\" or \"$readingB\". Write the one you mean.';
  }

  @override
  String get wordingIssueSecondElse =>
      'This part already has an \"else\", so a second can\'t follow it. If \"else\" is part of the wording here, put those words in their own square brackets, like \"[everyone else]\".';

  @override
  String wordingIssueElseAfterWord(String phrase) {
    return '\"else\" here starts the wording for every other case. If you meant the words \"$phrase\", put them in their own square brackets: \"[$phrase]\".';
  }

  @override
  String wordingIssueOtherwiseWord(String found) {
    return '\"$found\" shows as wording here. To give wording for every other case, write \"else\".';
  }

  @override
  String wordingIssueEmptyMeansNoValue(String name, String fix) {
    return '\"$name is empty\" tests whether $name has no value, not for its choice \"empty\". To test for that choice, write \"$fix\".';
  }

  @override
  String wordingIssueValueAfterConnective(
    String found,
    String word,
    String fixA,
    String fixB,
  ) {
    return '\"$found\" after \"$word\" is a value, not something to test. Say what you\'re testing again, \"$fixA\", or list the values: \"$fixB\".';
  }

  @override
  String get wordingIssueNothingToTest =>
      'This wording can\'t test anything here: the figure it belongs to isn\'t on this device, or this version of the app doesn\'t know it, so its conditions can\'t be checked. Change it on a device that has the figure, or remove the condition.';

  @override
  String wordingIssueTooLongTyped(String max) {
    return 'This wording is too long to read: it\'s over $max characters as typed. Shorten it.';
  }

  @override
  String wordingIssueTooDeep(String max) {
    return 'This wording puts too many square brackets or parentheses inside each other: at most $max can be nested. Take some out.';
  }

  @override
  String wordingIssueTooManyNots(String max) {
    return 'This condition puts too many \"not\"s inside each other: at most $max. Take some out: two \"not\"s in a row cancel out.';
  }

  @override
  String get settingsCallingCardsHeader => 'Calling cards';

  @override
  String get settingsCallingCardsEnableTitle => 'Print calling cards';

  @override
  String get settingsCallingCardsEnableSubtitle =>
      'Adds Print calling card to a dance\'s Export menu, and Print calling cards to a program\'s: one small card per dance, laid out the way you choose below.';

  @override
  String get settingsCallingCardsSizeTitle => 'Card size';

  @override
  String settingsCallingCardsSizeIndexCard(String size) {
    return 'Index card, $size';
  }

  @override
  String settingsCallingCardsSizeIsoA(String name, String size) {
    return '$name ($size)';
  }

  @override
  String settingsCallingCardsSizeInches(String width, String height) {
    return '$width × $height in';
  }

  @override
  String settingsCallingCardsSizeMillimetres(String width, String height) {
    return '$width × $height mm';
  }

  @override
  String get settingsCallingCardsSizeCustom => 'Custom size';

  @override
  String get settingsCallingCardsWidthLabel => 'Width';

  @override
  String get settingsCallingCardsHeightLabel => 'Height';

  @override
  String get settingsCallingCardsUnitLabel => 'Unit';

  @override
  String get settingsCallingCardsUnitInches => 'Inches';

  @override
  String get settingsCallingCardsUnitMillimetres => 'Millimeters';

  @override
  String get settingsCallingCardsSizeInvalid =>
      'Each side must be from 1 to 14 inches (26 to 355 mm).';

  @override
  String get settingsCallingCardsLandscapeTitle => 'Landscape';

  @override
  String get settingsCallingCardsLandscapeSubtitle =>
      'Print with the long side across the top.';

  @override
  String get settingsCallingCardsLayoutTitle => 'Card layout';

  @override
  String get settingsCallingCardsLayoutSubtitle =>
      'Choose what goes on each card, and where.';

  @override
  String get callingCardEditorTitle => 'Calling card layout';

  @override
  String get callingCardEditorFieldLabel => 'Layout';

  @override
  String get callingCardEditorAutosaveHint => 'Changes are saved as you type.';

  @override
  String get callingCardEditorReset => 'Reset to default';

  @override
  String get callingCardEditorResetConfirmTitle => 'Reset the layout?';

  @override
  String get callingCardEditorResetConfirmBody =>
      'Your layout is replaced with the default one.';

  @override
  String get callingCardEditorReplaced => 'Layout replaced.';

  @override
  String get callingCardEditorPreviewTitle => 'Preview';

  @override
  String callingCardEditorPreviewCaption(String size) {
    return 'A sample dance on a $size card.';
  }

  @override
  String get callingCardEditorPreviewError =>
      'Couldn\'t draw the preview. Try again.';

  @override
  String callingCardEditorPreviewShrunk(int percent) {
    return 'The text shrinks to $percent% to fit this card.';
  }

  @override
  String get callingCardEditorPreviewOverflow =>
      'This card doesn\'t fit even at half size, so its bottom is cut off. Take a block out, or add lines= to a long one.';

  @override
  String get callingCardEditorIssuesTitle => 'Lines that couldn\'t be read';

  @override
  String callingCardIssueUnknownBlock(int line, String name) {
    return 'Line $line: \"$name\" isn\'t a block. The blocks are listed under How to write a layout.';
  }

  @override
  String callingCardIssueUnknownOption(int line, String name) {
    return 'Line $line: this block has no \"$name\" option.';
  }

  @override
  String callingCardIssueBadValue(int line, String option, String value) {
    return 'Line $line: \"$value\" doesn\'t work for $option.';
  }

  @override
  String callingCardIssueUnclosedQuote(int line) {
    return 'Line $line: a quotation mark is never closed, so the whole line is skipped.';
  }

  @override
  String callingCardIssueMissingText(int line) {
    return 'Line $line: text needs words in quotes, like text \"Called by me\".';
  }

  @override
  String callingCardIssueCardNotAlone(int line) {
    return 'Line $line: card sets up the whole card, so it needs a line of its own.';
  }

  @override
  String callingCardIssueEmptyBlock(int line) {
    return 'Line $line: there\'s nothing on one side of a |.';
  }

  @override
  String get callingCardHelpTitle => 'How to write a layout';

  @override
  String get callingCardHelpIntro =>
      'Each line is one row of the card, from top to bottom. Start the line with a block\'s name, then add any options. Put | between blocks to place them side by side. A line starting with # is a note to yourself and isn\'t printed.';

  @override
  String get callingCardHelpFields =>
      'A block prints only what the dance has, and only fields turned on under Settings ▸ Collection ▸ Shared dance fields. A row with nothing to print takes no space. When a card is too full, everything on it shrinks evenly to fit, down to half size.';

  @override
  String get callingCardHelpTapToInsert =>
      'Tap a name to add it to your layout.';

  @override
  String get callingCardHelpBlocksTitle => 'Blocks';

  @override
  String get callingCardHelpOptionsTitle => 'Options';

  @override
  String get callingCardHelpExamplesTitle => 'Examples';

  @override
  String get callingCardHelpExampleUse => 'Use this layout';

  @override
  String get callingCardHelpBlockTitle => 'The dance\'s title.';

  @override
  String get callingCardHelpBlockAuthors =>
      'Who wrote the dance and when, then who interpreted it and when.';

  @override
  String get callingCardHelpBlockFormation =>
      'The formation, such as Improper or Becket.';

  @override
  String get callingCardHelpBlockLevel => 'The dance\'s level.';

  @override
  String get callingCardHelpBlockMeta =>
      'Formation, level, mixer, status and phrase on one line, each with its label.';

  @override
  String get callingCardHelpBlockMusic =>
      'The tune\'s meter and key, and its Barnes reference, on one line.';

  @override
  String get callingCardHelpBlockFigures =>
      'The figures, grouped by phrase (A1, A2, B1, B2), with their counts: beats, or bars for an English dance.';

  @override
  String get callingCardHelpBlockNotes => 'Your calling notes.';

  @override
  String get callingCardHelpBlockWalkthrough => 'The walkthrough.';

  @override
  String get callingCardHelpBlockHook => 'The dance\'s hook.';

  @override
  String get callingCardHelpBlockTunes => 'Suggested tunes.';

  @override
  String get callingCardHelpBlockSources => 'Published sources.';

  @override
  String get callingCardHelpBlockProgram =>
      'The program\'s title, when you print a program.';

  @override
  String get callingCardHelpBlockNumber =>
      'The dance\'s place in the program (1, 2, 3, or Alternate), when you print a program.';

  @override
  String get callingCardHelpBlockText => 'Words of your own, in quotes.';

  @override
  String get callingCardHelpBlockRule => 'A line across the card.';

  @override
  String get callingCardHelpBlockSpace => 'A gap, in points (72 to an inch).';

  @override
  String get callingCardHelpBlockCard =>
      'Settings for the whole card: margin is the space around the edge, in points.';

  @override
  String get callingCardHelpOptionSize => 'Text size, in points.';

  @override
  String get callingCardHelpOptionStyle => 'Bold or slanted text.';

  @override
  String get callingCardHelpOptionAlign => 'Where the text sits in its space.';

  @override
  String get callingCardHelpOptionColor => 'Text or line color, as a hex code.';

  @override
  String get callingCardHelpOptionLines =>
      'Print at most this many lines of a long block.';

  @override
  String get callingCardHelpOptionLabel =>
      'Words in front of the text. label=\"\" prints none.';

  @override
  String get callingCardHelpOptionWidth =>
      'In a row, a block with width=2 takes twice the room of one with width=1.';

  @override
  String get callingCardHelpOptionFigures =>
      'For figures: leave out the counts, the figures\' own notes, the phrase names, or the lines between phrases.';

  @override
  String get callingCardHelpOptionThickness =>
      'How thick a rule is, in points.';

  @override
  String get callingCardExampleClassic => 'Classic';

  @override
  String get callingCardExampleBigPrint => 'Big print';

  @override
  String get callingCardExampleProgram => 'Program night';

  @override
  String get callingCardExampleTeaching => 'Teaching card';

  @override
  String get callingCardSampleTitle => 'Sample contra';

  @override
  String get callingCardSampleAuthor => 'A. Caller';

  @override
  String get callingCardSampleNotes => 'Slide left along the line to progress.';

  @override
  String get callingCardSampleFigureNote => 'Hold on for the whole turn.';

  @override
  String get callingCardSampleProgram => 'Friday night dance';

  @override
  String get exportPrintCallingCard => 'Print calling card';

  @override
  String get exportPrintCallingCards => 'Print calling cards';

  @override
  String exportCallingCardsCutOff(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards didn\'t fit and are cut off at the bottom.',
      one: '1 card didn\'t fit and is cut off at the bottom.',
    );
    return '$_temp0';
  }

  @override
  String get callingCardHelpOptionHighlight =>
      'For figures: the moves in bold dark red, the dancers in bold, and amounts such as ½ or 3 places in blue-gray.';

  @override
  String get settingsCallingCardsSheetsTitle => 'Several cards to a page';

  @override
  String get settingsCallingCardsSheetsSubtitle =>
      'Print on ordinary paper, as many cards to a page as fit, with marks to cut along. The paper is the one you choose when you print. A single dance prints this way; for a program or selected dances you choose each time, starting from this.';

  @override
  String get exportCallingCardsBiggerThanPaper =>
      'These cards are bigger than the paper, so each was printed smaller, one to a page.';

  @override
  String get callingCardsPrintPromptTitle => 'Print calling cards';

  @override
  String get callingCardsPrintPromptSheets => 'Several cards to a page';

  @override
  String get callingCardsPrintPromptSheetsDetail =>
      'On ordinary paper, with marks to cut along';

  @override
  String get callingCardsPrintPromptOnePerPage => 'One card per page';

  @override
  String get callingCardsPrintPromptOnePerPageDetail =>
      'Each page is the card\'s own size, for card stock';

  @override
  String get callingCardsPrintPromptConfirm => 'Print';

  @override
  String get collectionPrintCallingCards => 'Print calling cards';

  @override
  String get callingCardsPrintJobName => 'Calling cards';

  @override
  String get collectionPrintCallingCardsNoneLeft =>
      'None of these dances is in your collection any more, so there\'s nothing to print.';

  @override
  String get collectionPrintCallingCardsError =>
      'Couldn\'t print these calling cards. Your dances are unchanged. Try again.';

  @override
  String get settingsProgramTemplatesTitle => 'Program templates';

  @override
  String settingsProgramTemplatesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count templates',
      one: '1 template',
      zero: 'No templates yet',
    );
    return '$_temp0';
  }

  @override
  String get settingsProgramTemplateDefaultTitle => 'Default template';

  @override
  String get settingsProgramTemplateDefaultSubtitle =>
      'What a new program starts from when you aren\'t asked to choose.';

  @override
  String get settingsProgramTemplatesMigratedName => 'Starting program';

  @override
  String get programTemplateBlankProgram => 'Blank program';

  @override
  String get programTemplateDefaultBadge => 'Default';

  @override
  String get programTemplateChooserTitle => 'Start from a template';

  @override
  String get programTemplateNew => 'New template';

  @override
  String get programTemplatesEmptyTitle => 'No templates yet';

  @override
  String get programTemplatesEmptyBody =>
      'A template is a starting list of dances, notes and breaks for one kind of evening. With two or more, New program asks which to start from.';

  @override
  String get programTemplateNameLabel => 'Template name';

  @override
  String get programTemplateRename => 'Rename';

  @override
  String get programTemplateRenameTitle => 'Rename template';

  @override
  String programTemplateCopyName(String name) {
    return '$name (copy)';
  }

  @override
  String get programTemplateUntitled => 'Untitled template';

  @override
  String programTemplateSlotCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count slots',
      one: '1 slot',
      zero: 'Empty',
    );
    return '$_temp0';
  }

  @override
  String programTemplateDefaultWithSlots(String slots) {
    return 'Default · $slots';
  }

  @override
  String programTemplateActionsTooltip(String name) {
    return 'Actions for $name';
  }

  @override
  String get programTemplateEditorTitle => 'Edit template';

  @override
  String get programTemplateSlotsHeader => 'Slots';

  @override
  String get programTemplateSlotsSubtitle =>
      'Dances, notes and breaks a program made from this template starts with.';

  @override
  String get programTemplatesLoadError =>
      'Couldn\'t load your program templates.';

  @override
  String get programTemplateSaveError =>
      'Couldn\'t save that change to your templates. Try again.';

  @override
  String get settingsSuggestionsHeader => 'Suggestions';

  @override
  String get settingsSuggestionsEnabledTitle => 'Suggest the next dance';

  @override
  String get settingsSuggestionsEnabledSubtitle =>
      'Adds Suggested to the Sort menu of the program builder\'s dance lists. It orders the dances for where the new one will go and says why.';

  @override
  String get settingsSuggestionsInPerformSwapTitle =>
      'Use in Perform\'s Swap this dance';

  @override
  String get settingsSuggestionsInPerformSwapSubtitle =>
      'When you swap a dance in Perform, lists the dances below Your alternates in the order that best fits that place in the program, and says why. Nothing is left out.';

  @override
  String get settingsSuggestionsEditorTitle => 'What suggestions look for';

  @override
  String get settingsSuggestionsEditorSubtitle =>
      'Choose how much each thing counts when dances are suggested.';

  @override
  String get suggestionFactorMatrixVarietyTitle => 'Variety on the matrix';

  @override
  String get suggestionFactorMatrixVarietyHelp =>
      'Favor dances with moves the program hasn\'t used yet. Avoid moves on the same beats as the dance before.';

  @override
  String get suggestionFactorFormationBalanceTitle => 'Formation balance';

  @override
  String get suggestionFactorFormationBalanceHelp =>
      'Keep a contra evening near the usual mix: about two thirds improper, a third Becket, and any other formation once or twice at most.';

  @override
  String get suggestionFactorDifficultyCurveTitle => 'Difficulty curve';

  @override
  String get suggestionFactorDifficultyCurveHelp =>
      'Fit the difficulty of the evening to a shape.';

  @override
  String get suggestionFactorVenueRecencyTitle => 'Recent calls at this venue';

  @override
  String get suggestionFactorVenueRecencyHelp =>
      'Avoid dances called recently at the program\'s venue. A program with no venue skips this.';

  @override
  String get suggestionWeightOff => 'Off';

  @override
  String get suggestionWeightALittle => 'A little';

  @override
  String get suggestionWeightALot => 'A lot';

  @override
  String suggestionWeightSemantic(String factor) {
    return 'How much $factor counts';
  }

  @override
  String get suggestionCurveShapeLabel => 'Shape';

  @override
  String get suggestionCurveBuildThenEase => 'Build up, then ease off';

  @override
  String get suggestionCurveEven => 'Even';

  @override
  String get suggestionsResetDefaults => 'Reset to defaults';

  @override
  String get suggestionsResetDone =>
      'Suggestions look for the default things again.';

  @override
  String get suggestionsNewerVersion =>
      'These choices were saved by a newer version of the app, so they can\'t be changed here. Update the app to change them.';

  @override
  String get collectionSortSuggested => 'Suggested';

  @override
  String suggestionReasonNewMoves(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new moves for tonight',
      one: 'A new move for tonight',
    );
    return '$_temp0';
  }

  @override
  String suggestionReasonBeatOverlapPrevious(String move) {
    return 'Same $move beats as the previous dance';
  }

  @override
  String suggestionReasonBeatOverlapNext(String move) {
    return 'Same $move beats as the next dance';
  }

  @override
  String suggestionReasonSameFormationPrevious(String formation) {
    return '$formation, like the previous dance';
  }

  @override
  String suggestionReasonSameFormationNext(String formation) {
    return '$formation, like the next dance';
  }

  @override
  String suggestionReasonFormationCommon(int count, String formation) {
    return 'Already $count $formation dances tonight';
  }

  @override
  String suggestionReasonFirstFormation(String formation) {
    return '$formation: the first tonight';
  }

  @override
  String suggestionReasonFormationBelowShare(String formation) {
    return 'Fewer $formation dances tonight than usual';
  }

  @override
  String suggestionReasonUncommonFormations(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Already $count dances tonight in less common formations',
      one: 'Already one dance tonight in a less common formation',
    );
    return '$_temp0';
  }

  @override
  String suggestionReasonFormationRun(int count, String formation) {
    return 'Would make $count $formation dances in a row';
  }

  @override
  String get suggestionReasonFitsCurve => 'Fits the difficulty curve here';

  @override
  String get suggestionReasonHarderThanCurve =>
      'Harder than the difficulty curve wants here';

  @override
  String get suggestionReasonEasierThanCurve =>
      'Easier than the difficulty curve wants here';

  @override
  String suggestionReasonCalledHereRecently(String venue, String date) {
    return 'Called at $venue on $date';
  }

  @override
  String suggestionReasonNotCalledHereSince(String venue, String date) {
    return 'Not called at $venue since $date';
  }

  @override
  String suggestionReasonNeverCalledHere(String venue) {
    return 'Never called at $venue';
  }

  @override
  String get suggestionReasonVenueSkipped =>
      'Recent calls at this venue: skipped, because the program has no venue';

  @override
  String get suggestionReasonNoFactor =>
      'Nothing it looks for moved this dance';

  @override
  String get suggestionReasonEnglishNotCovered =>
      'Suggestions don\'t cover English dances yet';

  @override
  String suggestionReasonPhraseOverlapPrevious(String move) {
    return '$move in the same phrase as the previous dance';
  }

  @override
  String suggestionReasonPhraseOverlapNext(String move) {
    return '$move in the same phrase as the next dance';
  }

  @override
  String suggestionReasonBeatOverlapAfterDance(String move, String dance) {
    return 'Same $move beats as $dance, after it';
  }

  @override
  String suggestionReasonBeatOverlapBeforeDance(String move, String dance) {
    return 'Same $move beats as $dance, before it';
  }

  @override
  String suggestionReasonPhraseOverlapAfterDance(String move, String dance) {
    return '$move in the same phrase as $dance, after it';
  }

  @override
  String suggestionReasonPhraseOverlapBeforeDance(String move, String dance) {
    return '$move in the same phrase as $dance, before it';
  }

  @override
  String suggestionReasonSameFormationAfterDance(
    String formation,
    String dance,
  ) {
    return '$formation, like $dance, after it';
  }

  @override
  String suggestionReasonSameFormationBeforeDance(
    String formation,
    String dance,
  ) {
    return '$formation, like $dance, before it';
  }

  @override
  String get suggestionReasonAlreadyInProgram => 'Already in this program';

  @override
  String get suggestionRankingFailed =>
      'Couldn\'t rank these dances, so they\'re in their usual order.';

  @override
  String suggestionWhyTooltip(String title) {
    return 'Why $title is suggested here';
  }

  @override
  String suggestionWhyTitle(String title) {
    return 'Why $title';
  }

  @override
  String suggestionWhyRaises(String reason) {
    return 'Raises it: $reason';
  }

  @override
  String suggestionWhyLowers(String reason) {
    return 'Lowers it: $reason';
  }

  @override
  String suggestionWouldBreak(int count, String rules) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Would break $count rules: $rules',
      one: 'Would break: $rules',
    );
    return '$_temp0';
  }

  @override
  String suggestionWouldBreakSemantic(int count, String rules) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Would break $count event rules: $rules',
      one: 'Would break the event rule: $rules',
    );
    return '$_temp0';
  }

  @override
  String get figureParamSearchDancersHint => 'Search dancers';

  @override
  String get exportAddToCalendar => 'Add to calendar (.ics)';

  @override
  String get programsExportCalendar => 'Export calendar (.ics)';

  @override
  String get exportCalendarPickTitle => 'Export calendar';

  @override
  String get exportCalendarPickBody =>
      'Choose the programs to put in the calendar file.';

  @override
  String get exportCalendarShowPast => 'Show past programs';

  @override
  String get exportCalendarNoUpcoming =>
      'No upcoming programs to list. Archived programs aren\'t listed here. Turn on Show past programs to choose an earlier one.';

  @override
  String get exportCalendarNoDated =>
      'No program has an event date yet. Give a program a date to add it to a calendar.';

  @override
  String get exportCalendarPickConfirm => 'Export';

  @override
  String get exportCalendarAddressTitle => 'Include the venue\'s address?';

  @override
  String get exportCalendarAddressBody =>
      'The calendar file names the venue. Its street address is left out unless you include it. Calendars are often synced or shared with others.';

  @override
  String get exportCalendarAddressInclude => 'Include the venue\'s address';

  @override
  String get exportCalendarDialogTitle => 'Export calendar file';

  @override
  String get exportCalendarDialogMessage =>
      'Choose how to deliver this calendar file.';

  @override
  String get exportCalendarSavedGeneric => 'Calendar file saved.';

  @override
  String get exportCalendarSaveError =>
      'Couldn\'t save this calendar file. Try again.';

  @override
  String get exportCalendarShareError =>
      'Couldn\'t share this calendar file. Try again.';

  @override
  String get importErrorNotACalendar =>
      'That address didn\'t return a calendar. For a Google Calendar, use its address in iCal format (Settings and sharing ▸ Integrate calendar), not the ordinary link.';

  @override
  String get importFromCalendar => 'From calendar';

  @override
  String get importProgramFromCalendar => 'Import from calendar';

  @override
  String get calendarImportTitle => 'Import from calendar';

  @override
  String get calendarImportImport => 'Import';

  @override
  String get calendarAddressLabel => 'Calendar address';

  @override
  String get calendarAddressHelper =>
      'The calendar\'s iCal address, starting https:// or webcal://. A private calendar\'s secret address works too; keep it to yourself.';

  @override
  String get calendarImportFetch => 'Fetch events';

  @override
  String get calendarImportFailed =>
      'Couldn\'t import from the calendar. Try again.';

  @override
  String get calendarImportUntitled => 'Untitled event';

  @override
  String calendarImportCommitted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count draft programs added from your calendar.',
      one: '1 draft program added from your calendar.',
    );
    return '$_temp0';
  }

  @override
  String get calendarImportNothingFound => 'No events in the date range.';

  @override
  String calendarImportSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new events.',
      one: '1 new event.',
      zero: 'No new events.',
    );
    return '$_temp0';
  }

  @override
  String get calendarImportNewHeader => 'New in your calendar';

  @override
  String get calendarImportDeletedHeader => 'You deleted these programs';

  @override
  String get calendarImportDeletedNote =>
      'You deleted the program made from this event. Tick it to import it again.';

  @override
  String get calendarImportAlreadyHeader => 'Already imported';

  @override
  String get calendarImportFromThisAppHeader => 'From this app';

  @override
  String get calendarImportUnreadableHeader =>
      'Repeating events the app can\'t read';

  @override
  String get calendarImportUnreadableBody =>
      'These repeat in a way the app doesn\'t understand, so they are not imported.';

  @override
  String calendarImportSkippedNoUid(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count events have no identifier and were skipped.',
      one: '1 event has no identifier and was skipped.',
    );
    return '$_temp0';
  }

  @override
  String calendarImportTruncated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'The calendar has more than $count upcoming or repeating events. Only the first $count were read.',
    );
    return '$_temp0';
  }

  @override
  String get calendarImportDeviceTimeZoneNote =>
      'Times your calendar keeps in UTC are shown in this device\'s time zone. If you import while in another time zone, those events keep that zone\'s times.';

  @override
  String get calendarSettingsHeader => 'Calendar';

  @override
  String get calendarSettingsSaveError =>
      'Couldn\'t save that setting. Try again.';

  @override
  String get calendarAddressSet => 'Set. Tap to change it.';

  @override
  String get calendarAddressNotSet => 'Not set';

  @override
  String get calendarWindowTitle => 'Which events';

  @override
  String get calendarWindowSubtitle =>
      'Events from today up to this far ahead. Repeating events are read only 30 days ahead.';

  @override
  String calendarWindowOption(int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: '$months months',
      one: '1 month',
    );
    return '$_temp0';
  }

  @override
  String get calendarTitleFilterTitle => 'Only events whose title contains';

  @override
  String get calendarTitleFilterHelper =>
      'For a calendar that also holds other events. Leave empty for every event.';

  @override
  String get calendarTitleFilterNone => 'Every event';

  @override
  String calendarTitleFilterValue(String filter) {
    return '\"$filter\"';
  }

  @override
  String get calendarPullNowTitle => 'Pull now';

  @override
  String get calendarPullNowSubtitle =>
      'Read the calendar and choose events to add as draft programs.';

  @override
  String get collectionExportCsv => 'Export as CSV';

  @override
  String get settingsExportDancesCsvTitle => 'Export dances as a spreadsheet';

  @override
  String get settingsExportDancesCsvSubtitle =>
      'Every dance in your collection, as a CSV file for Excel, Numbers or Google Sheets. It follows the sharing rules, plus your star ratings. It is not a backup and can\'t be restored.';

  @override
  String get settingsExportDancesCsvAction => 'Export';

  @override
  String get exportCsvDialogTitle => 'Export a spreadsheet (CSV)';

  @override
  String get exportCsvDialogMessage =>
      'Choose how to deliver this spreadsheet file. It opens in Excel, Numbers, LibreOffice or Google Sheets.';

  @override
  String get exportCsvSavedGeneric => 'Spreadsheet saved.';

  @override
  String get exportCsvSaveError =>
      'Couldn\'t save this spreadsheet. Try again.';

  @override
  String get exportCsvShareError =>
      'Couldn\'t share this spreadsheet. Try again.';

  @override
  String get exportCsvError => 'Couldn\'t make this spreadsheet. Try again.';

  @override
  String get exportCsvInProgress => 'Preparing the spreadsheet…';

  @override
  String get csvDancesFileStem => 'dances';

  @override
  String get csvColumnTitle => 'Title';

  @override
  String get csvColumnAuthors => 'Authors';

  @override
  String get csvColumnInterpreters => 'Interpreted by';

  @override
  String get csvColumnForm => 'Type';

  @override
  String get csvColumnFormation => 'Formation';

  @override
  String get csvColumnProgression => 'Progression';

  @override
  String get csvColumnLevel => 'Level';

  @override
  String get csvColumnMixedLevel => 'Mixed level';

  @override
  String get csvColumnMixer => 'Mixer';

  @override
  String get csvColumnStatus => 'Status';

  @override
  String get csvColumnRating => 'Rating';

  @override
  String get csvColumnTags => 'Tags';

  @override
  String get csvColumnTunes => 'Tunes';

  @override
  String get csvColumnMeter => 'Meter';

  @override
  String get csvColumnKey => 'Key';

  @override
  String get csvColumnSources => 'Published sources';

  @override
  String get csvColumnHook => 'Hook';

  @override
  String get csvColumnCallingNotes => 'Calling notes';

  @override
  String get csvColumnWalkthrough => 'Walkthrough';

  @override
  String get csvColumnFigures => 'Figures';

  @override
  String get csvColumnComposed => 'Composed';

  @override
  String get csvColumnInterpreted => 'Interpreted in';

  @override
  String get csvColumnBarnes => 'Barnes reference';

  @override
  String get csvColumnTempo => 'Tempo';

  @override
  String get csvColumnBeatsPerBar => 'Beats per bar';

  @override
  String get programsExportCsv => 'Export programs as CSV';

  @override
  String get csvProgramsFileStem => 'programs';

  @override
  String get csvColumnEventDate => 'Event date';

  @override
  String get csvColumnVenue => 'Venue';

  @override
  String get csvColumnCaller => 'Caller';

  @override
  String get csvColumnBand => 'Band';

  @override
  String get csvColumnDancerLevel => 'Dancer level';

  @override
  String get csvColumnPayAmount => 'Pay';

  @override
  String get csvColumnPayCurrency => 'Currency';

  @override
  String get csvColumnNotes => 'Notes';

  @override
  String get csvColumnDanceCount => 'Number of dances';

  @override
  String get csvColumnDances => 'Dances';

  @override
  String get exportCsvPayHiddenNotice =>
      'Pay is hidden in Settings, so it is left out. Turn on Show pay in Settings ▸ Program to include it.';

  @override
  String exportProgramsCsvSummaryPrograms(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The file has $count programs, in the list\'s order.',
      one: 'The file has 1 program.',
      zero: 'The file has no programs.',
    );
    return '$_temp0';
  }

  @override
  String exportProgramsCsvSummaryArchived(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count of them are archived.',
      one: '1 of them is archived.',
      zero: 'None of them is archived.',
    );
    return '$_temp0';
  }

  @override
  String get exportProgramsCsvSummaryNotes =>
      'It includes each program\'s notes.';

  @override
  String get exportProgramsCsvIncludePay => 'Include pay in this file';

  @override
  String exportProgramsCsvPayRecorded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programs have pay recorded.',
      one: '1 program has pay recorded.',
      zero: 'No program in this file has pay recorded.',
    );
    return '$_temp0';
  }

  @override
  String get performSwapThisDance => 'Swap this dance';

  @override
  String performSwapDanceNamed(String title) {
    return 'Swap $title';
  }

  @override
  String performSwappedAnnounce(String title) {
    return 'Swapped in $title';
  }

  @override
  String get performSwapKeepHeader => 'Keep';

  @override
  String performSwapKeepFormation(String formation) {
    return 'Same formation: $formation';
  }

  @override
  String performSwapKeepLevel(String level) {
    return 'Same level or easier: $level';
  }

  @override
  String performSwapKeepType(String type) {
    return 'Same type: $type';
  }

  @override
  String get performSwapKeepNotInProgram => 'Not already in tonight\'s program';

  @override
  String get performSwapKeepTypeShort => 'Same type';

  @override
  String get performSwapKeepLevelShort => 'Same level or easier';

  @override
  String get performSwapKeepFormationShort => 'Same formation';

  @override
  String get performSwapKeepNoRepeats => 'No repeats';

  @override
  String get performSwapKeepNoRepeatsSemantic =>
      'No repeats: not already in tonight\'s program';

  @override
  String get performSwapFiguresHeader => 'Figures to keep';

  @override
  String performSwapFigureInPhrase(String figure, String phrase) {
    return '$figure in $phrase';
  }

  @override
  String performSwapKeepFigureSemantic(String figure) {
    return 'Keep $figure';
  }

  @override
  String performSwapSamePhrase(String phrase) {
    return 'In the same phrase ($phrase)';
  }

  @override
  String performSwapSamePhraseSemantic(String figure, String phrase) {
    return 'Keep $figure in the same phrase, $phrase';
  }

  @override
  String performSwapWithBefore(String figure) {
    return 'With what comes before it ($figure)';
  }

  @override
  String performSwapWithBeforeSemantic(String figure, String before) {
    return 'Keep $figure right after $before';
  }

  @override
  String get performSwapMoreFilters => 'More filters';

  @override
  String get performSwapKeepInPanels =>
      'The other Keep choices are now in Filters and Advanced.';

  @override
  String get performSwapEnglishNote =>
      'For English dances, same formation and the figure refinements are not offered yet.';

  @override
  String get performSwapAlternatesHeading => 'Your alternates';

  @override
  String get performSwapResultsHeading => 'Matching dances';

  @override
  String get performSwapRefused =>
      'This program changed on another device, so one of your changes wasn\'t saved. Check the program and make it again if you still want it.';

  @override
  String get settingsPerformSwapTitle => 'Swap a dance';

  @override
  String get settingsPerformSwapSubtitle =>
      'Choose which Keep choices are on when you swap a dance in Perform.';

  @override
  String get settingsPerformSwapTypeSubtitle =>
      'Offered only in a program that mixes types, such as contras and English dances.';

  @override
  String get settingsPerformSwapNewerVersion =>
      'These choices were saved by a newer version of the app. This version uses its starting choices, with every one on, and won\'t overwrite yours. Update the app to change them.';

  @override
  String get settingsPerformSwapReadError =>
      'Your Swap a dance choices couldn\'t be read, so they can\'t be changed now. Close this screen and try again.';

  @override
  String get collectionRepertoireMenuItem => 'Repertoire';

  @override
  String get repertoireTitle => 'Repertoire';

  @override
  String get repertoireLoadError => 'Couldn\'t work out your repertoire';

  @override
  String get repertoirePeriodLabel => 'Period';

  @override
  String get repertoirePeriodAllTime => 'All time';

  @override
  String repertoirePeriodMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Last $count months',
      one: 'Last month',
    );
    return '$_temp0';
  }

  @override
  String get repertoirePeriodSinceDate => 'Since a date…';

  @override
  String repertoirePeriodSince(String date) {
    return 'Since $date';
  }

  @override
  String get repertoireTypeLabel => 'Dance type';

  @override
  String get repertoireTypeAll => 'All types';

  @override
  String repertoireSummary(int calls, int called, int total) {
    return 'Calls in this period: $calls. Dances called: $called of $total.';
  }

  @override
  String get repertoireMostCalledHeader => 'Most called';

  @override
  String get repertoireLeastCalledHeader =>
      'Least called (of those you have called)';

  @override
  String get repertoireLeastCalledAllShown =>
      'Every dance you called in this period is already listed under Most called.';

  @override
  String get repertoireNoCalls => 'No counted calls in this period.';

  @override
  String repertoireDanceCalls(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'called $count times',
      one: 'called once',
    );
    return '$_temp0';
  }

  @override
  String repertoireDanceSemantics(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'called $count times',
      one: 'called once',
    );
    return '$title: $_temp0';
  }

  @override
  String get repertoireNeverCalledHeader => 'Never called';

  @override
  String get repertoireNeverCalledLabel => 'Never called';

  @override
  String repertoireOfDances(int count, int total) {
    return '$count of $total dances';
  }

  @override
  String repertoireNeverCalledSemantics(int count, int total) {
    return 'Never called: $count of $total dances';
  }

  @override
  String repertoireNeverCalledDanceSemantics(String title) {
    return '$title: never called';
  }

  @override
  String get repertoireNotCalledInPeriodLabel => 'Not called in this period';

  @override
  String repertoireNotCalledInPeriodSemantics(int count, int total) {
    return 'Not called in this period: $count of $total dances';
  }

  @override
  String get repertoireFigureHeader => 'Figure frequency';

  @override
  String get repertoireNoFigures => 'None of these dances has figures entered.';

  @override
  String repertoireFigureValue(int dances, int total, int percent, int calls) {
    String _temp0 = intl.Intl.pluralLogic(
      calls,
      locale: localeName,
      other: '$calls calls',
      one: '1 call',
    );
    return 'in $dances of $total dances ($percent%) · $_temp0';
  }

  @override
  String repertoireFigureSemantics(
    String move,
    int dances,
    int total,
    int percent,
    int calls,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      calls,
      locale: localeName,
      other: '$calls calls',
      one: '1 call',
    );
    return '$move: in $dances of $total dances, $percent percent; $_temp0 in this period';
  }

  @override
  String repertoireShowAll(int count) {
    return 'Show all $count';
  }

  @override
  String get repertoireShowFewer => 'Show fewer';

  @override
  String get repertoireAuthorsHeader => 'Authors you call';

  @override
  String repertoireAuthorsSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count authors called in this period.',
      one: '1 author called in this period.',
      zero: 'No author called in this period.',
    );
    return '$_temp0';
  }

  @override
  String repertoireShareValue(int calls, int percent) {
    String _temp0 = intl.Intl.pluralLogic(
      calls,
      locale: localeName,
      other: '$calls calls',
      one: '1 call',
    );
    return '$_temp0 ($percent%)';
  }

  @override
  String repertoireShareSemantics(String label, int calls, int percent) {
    String _temp0 = intl.Intl.pluralLogic(
      calls,
      locale: localeName,
      other: '$calls calls',
      one: '1 call',
    );
    return '$label: $_temp0, $percent percent of calls in this period';
  }

  @override
  String get repertoireFormationHeader => 'Formation mix';

  @override
  String get repertoireVenuesHeader => 'Repeats per venue';

  @override
  String get repertoireNoRepeats =>
      'No dance was called more than once at one venue in this period.';

  @override
  String get repertoireVenueUnnamed => 'Unnamed venue';

  @override
  String repertoireVenueRepeats(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dances repeated',
      one: '1 dance repeated',
    );
    return '$_temp0';
  }

  @override
  String repertoireVenueSemantics(String venue, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dances called more than once',
      one: '1 dance called more than once',
    );
    return '$venue: $_temp0';
  }

  @override
  String get settingsExperimentalRepertoireHeader => 'Repertoire';

  @override
  String get settingsExperimentalShowRepertoireTitle => 'Repertoire';

  @override
  String get settingsExperimentalShowRepertoireSubtitle =>
      'Adds Repertoire to Collection\'s More actions menu: your most and least called dances, what you\'ve never called, figure frequency, authors, formations and repeats per venue.';

  @override
  String get importSourceLabelCsv => 'your own spreadsheet (CSV)';

  @override
  String get importCsvPickFile => 'Choose a CSV file…';

  @override
  String get importSourceLabelTextDocument => 'your own text or Markdown file';

  @override
  String get importTextHint =>
      'Choose a .txt or .md file. Start each dance with a heading (## Title), or with its title after a blank line. Put details on \"Label: value\" lines (Formation: Improper) and one figure per line (A1 (8) Neighbor swing).';

  @override
  String get importTextPickFile => 'Choose a text or Markdown file…';

  @override
  String get importTextMapTitle => 'Map labels';

  @override
  String get importTextMapIntro =>
      'Choose what each label in the text holds. A label no field takes is kept in the calling notes with its name; choose Ignore to leave it out. Nothing is added until you review and confirm.';

  @override
  String get importTextDanceStartLabel => 'Each dance starts at';

  @override
  String importTextDanceStartHeading(String marks) {
    return 'A $marks heading';
  }

  @override
  String get importTextDanceStartBlankLine => 'A title after a blank line';

  @override
  String get importTextTargetLabelledNotes => 'Calling notes, with the label';

  @override
  String get importTextNotUtf8 =>
      'This file isn\'t saved as UTF-8 text, so accented letters would come in wrong. Save it again as UTF-8 text and choose that file.';

  @override
  String importTextTooManyDances(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'This file has more than $limitString dances. Split it into smaller files.';
  }

  @override
  String importTextLineTooLong(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'A line in this file is longer than $limitString characters.';
  }

  @override
  String importTextDanceTooLong(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'A dance in this file has more than $limitString characters of figures, notes or one detail.';
  }

  @override
  String importTextTooManyLabels(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'This file uses more than $limitString different labels.';
  }

  @override
  String get importCsvSaveAsHint =>
      'In your spreadsheet, choose File ▸ Save As (or Download) and pick \"CSV UTF-8\", then choose that file here.';

  @override
  String get importCsvMapTitle => 'Map columns';

  @override
  String get importCsvMapIntro =>
      'Choose what each column holds. Columns set to Ignore are left out. Nothing is added until you review and confirm.';

  @override
  String get importCsvSeparatorLabel => 'Separator';

  @override
  String get importCsvSeparatorComma => 'Comma (,)';

  @override
  String get importCsvSeparatorSemicolon => 'Semicolon (;)';

  @override
  String get importCsvSeparatorTab => 'Tab';

  @override
  String get importCsvFirstRowHeader => 'The first row names the columns';

  @override
  String importCsvColumnFallback(int number) {
    return 'Column $number';
  }

  @override
  String get importCsvTargetIgnore => 'Ignore';

  @override
  String importCsvTargetPhrase(String phrase) {
    return 'Figures, $phrase';
  }

  @override
  String importCsvTargetNewField(String type) {
    return 'New custom field ($type)';
  }

  @override
  String importCsvTargetExistingField(String name) {
    return 'Custom field: $name';
  }

  @override
  String get importCsvNeedsTitle =>
      'Choose the column that holds each dance\'s title.';

  @override
  String get importCsvDefaultFormLabel => 'Type of dances that don\'t say';

  @override
  String get importCsvDefaultFormHint => 'Choose a type';

  @override
  String get importCsvNeedsDefaultForm =>
      'Choose the type of dances that don\'t say.';

  @override
  String get importCsvContinue => 'Continue';

  @override
  String get importCsvPreviewHeading => 'First rows';

  @override
  String get importCsvNotUtf8 =>
      'This file isn\'t saved as UTF-8 text, so accented letters would come in wrong. In your spreadsheet, save it again as \"CSV UTF-8\" and choose that file.';

  @override
  String get importCsvTooLarge =>
      'This file is too large to import. Split it into smaller files.';

  @override
  String importCsvTooManyRows(int limit) {
    return 'This file has more than $limit rows. Split it into smaller files.';
  }

  @override
  String importCsvTooManyColumns(int limit) {
    return 'A row in this file has more than $limit columns.';
  }

  @override
  String importCsvCellTooLong(int limit) {
    return 'A cell in this file is longer than $limit characters.';
  }

  @override
  String get importCsvUnterminatedQuote =>
      'This file has a quoted cell that never ends, so it can\'t be read.';

  @override
  String importCsvLargeBatch(int count) {
    return 'This file has $count rows. Reviewing them may take a while.';
  }

  @override
  String get importCsvNoRows =>
      'This file has no rows of dances, only the column names.';

  @override
  String calendarImportUpdated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programs updated from your calendar.',
      one: '1 program updated from your calendar.',
    );
    return '$_temp0';
  }

  @override
  String get calendarImportReviewed =>
      'Calendar checked. Nothing was added or changed.';

  @override
  String calendarChangeDate(String before, String after) {
    return 'Date: $before → $after';
  }

  @override
  String calendarChangeTitle(String before, String after) {
    return 'Title: $before → $after';
  }

  @override
  String calendarChangeTime(String before, String after) {
    return 'Time: $before → $after';
  }

  @override
  String calendarChangeVenue(String before, String after) {
    return 'Venue: $before → $after';
  }

  @override
  String get calendarImportUpdatedHeader => 'Updated in your calendar';

  @override
  String get calendarImportChangedHeader => 'Changed in your calendar';

  @override
  String get calendarImportChangedBody =>
      'You\'ve worked on these programs, so nothing changes unless you tick it.';

  @override
  String get calendarImportFlaggedHeader =>
      'Canceled or gone from your calendar';

  @override
  String get calendarImportFlaggedBody =>
      'These programs are kept as they are and labeled. Archive or delete them yourself if you no longer need them.';

  @override
  String get calendarFlagCancelled => 'Canceled in your calendar';

  @override
  String get calendarFlagMissing => 'No longer in your calendar';

  @override
  String get calendarFlagOther => 'Flagged by your calendar';

  @override
  String get calendarFlagFieldLabel => 'Calendar flag';

  @override
  String get calendarClearFlag => 'Clear calendar flag';

  @override
  String get calendarClearFlagError =>
      'Couldn\'t clear the calendar flag. Try again.';

  @override
  String get calendarOnStartupTitle => 'Import calendar when the app starts';

  @override
  String get calendarOnStartupSubtitle =>
      'Off by default. When on, the app reads your calendar once each time it starts, and says nothing if it can\'t.';

  @override
  String get calendarStartupModeTitle => 'At startup';

  @override
  String get calendarStartupModeReport => 'Report new events';

  @override
  String get calendarStartupModeAdd => 'Add them as drafts';

  @override
  String get calendarStartupModeReportSubtitle =>
      'Tells you about new events; nothing is added until you review them.';

  @override
  String get calendarStartupModeAddSubtitle =>
      'Adds new events as draft programs, with Undo. Changed or canceled events are only reported.';

  @override
  String calendarLastResultFailed(String when) {
    return 'Couldn\'t reach the calendar at startup ($when)';
  }

  @override
  String calendarLastResultAdded(String when, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count drafts added',
      one: '1 draft added',
    );
    return 'Checked at startup $when: $_temp0';
  }

  @override
  String calendarLastResultNew(String when, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new events',
      one: '1 new event',
      zero: 'no new events',
    );
    return 'Checked at startup $when: $_temp0';
  }

  @override
  String calendarStartupFailureNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'The calendar couldn\'t be reached the last $count times the app started.',
    );
    return '$_temp0';
  }

  @override
  String get calendarStartupFailureHint =>
      'Check the calendar address, or your connection.';

  @override
  String calendarStartupNewEvents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new events in your calendar.',
      one: '1 new event in your calendar.',
    );
    return '$_temp0';
  }

  @override
  String calendarStartupChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes need you.',
      one: '1 change needs you.',
    );
    return '$_temp0';
  }

  @override
  String get calendarStartupShow => 'Show';

  @override
  String get calendarStartupReview => 'Review';

  @override
  String calendarLastResultError(String when) {
    return 'Couldn\'t import from the calendar at startup ($when)';
  }

  @override
  String get savedSearchSaveThis => 'Save this search…';

  @override
  String savedSearchUpdate(String name) {
    return 'Update \"$name\"';
  }

  @override
  String savedSearchRename(String name) {
    return 'Rename \"$name\"…';
  }

  @override
  String savedSearchDelete(String name) {
    return 'Delete \"$name\"';
  }

  @override
  String get savedSearchNeedsAttention => 'Needs attention';

  @override
  String get savedSearchUnreadableItem =>
      'A saved search that can\'t be opened';

  @override
  String get savedSearchUnreadableTitle => 'Can\'t open this saved search';

  @override
  String get savedSearchUnreadableBody =>
      'It was saved by a newer version of the app, or it is damaged, so it is not used. You can delete it, and undo that.';

  @override
  String get savedSearchSaveDialogTitle => 'Save this search';

  @override
  String get savedSearchRenameDialogTitle => 'Rename saved search';

  @override
  String get savedSearchNameLabel => 'Name';

  @override
  String savedSearchWindowNotCalled(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Not called in the last $count months',
      one: 'Not called in the last month',
    );
    return '$_temp0';
  }

  @override
  String savedSearchWindowCalled(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Called in the last $count months',
      one: 'Called in the last month',
    );
    return '$_temp0';
  }

  @override
  String savedSearchWindowInert(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Calling history window kept: the last $count months',
      one: 'Calling history window kept: the last month',
    );
    return '$_temp0';
  }

  @override
  String get savedSearchTooLargeTitle => 'Search too large';

  @override
  String get savedSearchTooLargeBody =>
      'This search has too many filters or rows to save. Remove some, then save it again.';

  @override
  String get savedSearchLimitTitle => 'Too many saved searches';

  @override
  String savedSearchLimitBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'You can keep up to $count saved searches. Delete one to save another.',
      one: 'You can keep 1 saved search. Delete it to save another.',
    );
    return '$_temp0';
  }

  @override
  String get savedSearchNameRefused => 'That name can\'t be used. Try another.';

  @override
  String get savedSearchFailed =>
      'Couldn\'t do that with your saved searches. Try again.';

  @override
  String savedSearchSavedSnack(String name) {
    return 'Saved \"$name\"';
  }

  @override
  String savedSearchUpdatedSnack(String name) {
    return 'Updated \"$name\"';
  }

  @override
  String savedSearchDeletedSnack(String name) {
    return 'Deleted \"$name\"';
  }

  @override
  String savedSearchInUseTitle(String name) {
    return 'Can\'t delete \"$name\"';
  }

  @override
  String get savedSearchInUseBody =>
      'It is still used by these. Change or remove them first, then delete it.';

  @override
  String savedSearchNoticeTitle(String name) {
    return '\"$name\" uses things that are gone:';
  }

  @override
  String get savedSearchNoticeRest =>
      'The rest of the search is shown. Remove these yourself to update it.';

  @override
  String get savedSearchNoticeFieldSkipped =>
      'A filter on a deleted custom field is left out of the results.';

  @override
  String get savedSearchNoticeClose => 'Close notice';

  @override
  String savedSearchMissingTag(String name) {
    return 'The tag $name, which was deleted';
  }

  @override
  String get savedSearchMissingTagUnnamed => 'A tag that was deleted';

  @override
  String savedSearchMissingAuthor(String name) {
    return 'The author $name, which was deleted';
  }

  @override
  String get savedSearchMissingAuthorUnnamed => 'An author that was deleted';

  @override
  String savedSearchMissingSource(String name) {
    return 'The source $name, which was deleted';
  }

  @override
  String get savedSearchMissingSourceUnnamed => 'A source that was deleted';

  @override
  String savedSearchMissingLevel(String name) {
    return 'The level $name, which was deleted';
  }

  @override
  String get savedSearchMissingLevelUnnamed => 'A level that was deleted';

  @override
  String savedSearchMissingVenue(String name) {
    return 'The venue $name, which was deleted';
  }

  @override
  String get savedSearchMissingVenueUnnamed => 'A venue that was deleted';

  @override
  String savedSearchMissingField(String name) {
    return 'The custom field $name, which was deleted';
  }

  @override
  String get savedSearchMissingFieldUnnamed =>
      'A custom field that was deleted';

  @override
  String savedSearchMissingFieldType(String name) {
    return 'The custom field $name, whose type changed';
  }

  @override
  String savedSearchMissingFieldChoice(String choice, String name) {
    return 'The choice $choice of $name, which was removed';
  }

  @override
  String get savedSearchMissingFigureDetail =>
      'A figure detail in Advanced that can\'t be shown';

  @override
  String get savedSearchMissingUserFigure =>
      'One of your figures, which was deleted';

  @override
  String get savedSearchMissingInvalid => 'Something this version can\'t read';

  @override
  String savedSearchSearchFor(String text) {
    return 'Search for \"$text\"';
  }

  @override
  String savedSearchHighlightedRow(String name, int index, int count) {
    return '$name, $index of $count';
  }

  @override
  String get savedSearchSaveAsNewSearch => 'Save as a new search…';

  @override
  String get settingsCollectionTitle => 'Collection';

  @override
  String get settingsSavedSearchesHeader => 'Saved searches';

  @override
  String get settingsSavedSearchesLoadError =>
      'Couldn\'t load your saved searches. Nothing was changed. Try again.';

  @override
  String get settingsSavedSearchesEmpty =>
      'No saved searches yet. Save one from the Collection: set up a search, then choose Save this search… in the More actions menu.';

  @override
  String settingsSavedSearchRenameTooltip(String name) {
    return 'Rename \"$name\"';
  }

  @override
  String settingsSavedSearchDeleteTooltip(String name) {
    return 'Delete \"$name\"';
  }

  @override
  String savedSearchGone(String name) {
    return '\"$name\" was deleted, here or on another device, so nothing was changed.';
  }

  @override
  String get settingsExperimentalEventRulesHeader => 'Event rules';

  @override
  String get settingsExperimentalEventRulesTitle =>
      'Check programs against your rules';

  @override
  String get settingsExperimentalEventRulesSubtitle =>
      'Add rules to a program, such as no two Becket dances in a row, and the builder warns you when the program breaks one. Warnings never stop you saving or calling.';

  @override
  String get settingsEventRulesCheckPerformSwapTitle =>
      'Check Perform\'s Swap this dance';

  @override
  String get settingsEventRulesCheckPerformSwapSubtitle =>
      'When you swap a dance in Perform, marks each dance that would break one of the program\'s rules and lists it last. Nothing is left out.';

  @override
  String get eventRulesManageTitle => 'Manage rules';

  @override
  String get eventRulesManageSubtitle =>
      'View, add, edit, reorder and delete your rules.';

  @override
  String get eventRulesEmptyTitle => 'No rules yet';

  @override
  String get eventRulesEmptyBody =>
      'A rule uses one of your saved searches to say which dances it means. Choose New rule… to add one.';

  @override
  String get eventRulesLoadError =>
      'Couldn\'t load your rules. Nothing was changed. Try again.';

  @override
  String get eventRuleDeleteFailed => 'Couldn\'t delete the rule. Try again.';

  @override
  String get eventRuleMoveFailed => 'Couldn\'t move the rule. Try again.';

  @override
  String get eventRulesNewRule => 'New rule…';

  @override
  String get eventRuleEditorNewTitle => 'New rule';

  @override
  String get eventRuleEditorEditTitle => 'Edit rule';

  @override
  String get eventRuleSearchLabel => 'Which dances';

  @override
  String get eventRuleNoSavedSearches =>
      'Save a search in the Collection first: a rule uses a saved search to say which dances it means.';

  @override
  String get eventRuleSavedSearchGone =>
      'That saved search was just deleted, so the rule wasn\'t saved. Choose another.';

  @override
  String get eventRuleSaveFailed => 'Couldn\'t save the rule. Try again.';

  @override
  String eventRuleSaveLimit(int max) {
    return 'This device holds $max rules, the most it can. Delete one to add another.';
  }

  @override
  String get eventRuleSearchesUnreadable =>
      'Your saved searches can\'t be read right now, so none can be chosen here.';

  @override
  String get eventRuleQuantifierLabel => 'How many';

  @override
  String get eventRuleQuantifierAtMost => 'At most';

  @override
  String get eventRuleQuantifierAtLeast => 'At least';

  @override
  String get eventRuleQuantifierNone => 'None';

  @override
  String get eventRuleCountLabel => 'Number of dances';

  @override
  String eventRuleCountInvalid(int max) {
    return 'Enter a whole number from 1 to $max.';
  }

  @override
  String get eventRuleCountOnlyOne => 'Enter 1, the only number allowed here.';

  @override
  String get eventRuleScopeLabel => 'Where';

  @override
  String get eventRuleScopeWholeProgram => 'The whole program';

  @override
  String get eventRuleScopeBeforeFirstBreak => 'Before the first break';

  @override
  String get eventRuleScopeAfterFirstBreak => 'After the first break';

  @override
  String get eventRuleScopeNeighbouring => 'Any two neighboring dances';

  @override
  String get eventRuleNicknameLabel => 'Nickname (optional)';

  @override
  String get eventRuleNicknameHelp =>
      'Shown above the rule\'s sentence, and found by the rule picker\'s search.';

  @override
  String eventRuleSpokenTitle(String nickname, String sentence) {
    return '$nickname ($sentence)';
  }

  @override
  String get eventRulesOrderTitle => 'Rule order';

  @override
  String get eventRulesOrderManual => 'My order';

  @override
  String get eventRulesOrderManualSubtitle =>
      'The rule picker lists your rules in the order you gave them in Manage rules.';

  @override
  String get eventRulesOrderMostUsed => 'Most used';

  @override
  String get eventRulesOrderMostUsedSubtitle =>
      'The rule picker lists first the rules your programs use most, not counting programs in Recently deleted.';

  @override
  String eventRulesDragToReorder(String rule) {
    return 'Drag to reorder $rule';
  }

  @override
  String eventRuleSentenceAtMostWhole(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'At most $count dances matching \"$search\" in the whole program',
      one: 'At most 1 dance matching \"$search\" in the whole program',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtMostBefore(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'At most $count dances matching \"$search\" before the first break',
      one: 'At most 1 dance matching \"$search\" before the first break',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtMostAfter(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'At most $count dances matching \"$search\" after the first break',
      one: 'At most 1 dance matching \"$search\" after the first break',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtMostNeighbouring(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'At most $count dances matching \"$search\" in any two neighboring dances',
      one: 'At most 1 dance matching \"$search\" in any two neighboring dances',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtLeastWhole(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'At least $count dances matching \"$search\" in the whole program',
      one: 'At least 1 dance matching \"$search\" in the whole program',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtLeastBefore(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'At least $count dances matching \"$search\" before the first break',
      one: 'At least 1 dance matching \"$search\" before the first break',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtLeastAfter(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'At least $count dances matching \"$search\" after the first break',
      one: 'At least 1 dance matching \"$search\" after the first break',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtLeastNeighbouring(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'At least $count dances matching \"$search\" in any two neighboring dances',
      one:
          'At least 1 dance matching \"$search\" in any two neighboring dances',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceNoneWhole(String search) {
    return 'No dance matching \"$search\" in the whole program';
  }

  @override
  String eventRuleSentenceNoneBefore(String search) {
    return 'No dance matching \"$search\" before the first break';
  }

  @override
  String eventRuleSentenceNoneAfter(String search) {
    return 'No dance matching \"$search\" after the first break';
  }

  @override
  String eventRuleSentenceNoneNeighbouring(String search) {
    return 'No dance matching \"$search\" in any two neighboring dances';
  }

  @override
  String get eventRuleSentenceUnreadable =>
      'A rule from a newer version of the app';

  @override
  String get eventRuleSearchUnknown => '…';

  @override
  String get eventRuleAttentionUnreadable =>
      'Made by a newer version of the app, so it is not checked.';

  @override
  String get eventRuleAttentionSearchGone =>
      'Its saved search was deleted or can\'t be read, so it is not checked.';

  @override
  String get eventRuleAttentionUnresolvable =>
      'Its saved search uses things that are gone, so it is not checked:';

  @override
  String programsRulesButton(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Rules ($count)',
      zero: 'Rules',
    );
    return '$_temp0';
  }

  @override
  String get programsRulesLabel => 'Rules';

  @override
  String get programsRulesPickerTitle => 'Rules for this program';

  @override
  String get programsRulesPickerEmpty => 'You have no rules yet.';

  @override
  String get programsRulesPickerSearchHint => 'Search rules';

  @override
  String get programsRulesPickerSearchClear => 'Clear search';

  @override
  String programsRulesPickerNoMatches(String query) {
    return 'No rule matches \"$query\".';
  }

  @override
  String programsRulesPickerNewNamed(String nickname) {
    return 'New rule \"$nickname\"…';
  }

  @override
  String programsRulesStripBroken(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rules not met',
      one: '1 rule not met',
    );
    return '$_temp0';
  }

  @override
  String programsRulesStripAttention(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rules need attention',
      one: '1 rule needs attention',
    );
    return '$_temp0';
  }

  @override
  String programsRuleBreachMatching(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count matching dances',
      one: '1 matching dance',
      zero: 'No matching dances',
    );
    return '$_temp0';
  }

  @override
  String programsRuleBreachPairs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pairs of neighboring dances',
      one: '1 pair of neighboring dances',
    );
    return '$_temp0';
  }

  @override
  String programsRuleBreachDances(String titles) {
    return 'Dances: $titles';
  }

  @override
  String programsRuleBreachIfCalled(String title) {
    return 'If you call $title';
  }

  @override
  String get programsSlotRuleMarker => 'Breaks a rule';

  @override
  String get programsSlotRuleMarkerAlternate => 'Breaks a rule if called';

  @override
  String programsSlotRuleMarkerSemantic(int count, String rules) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Breaks $count rules: $rules',
      one: 'Breaks the rule: $rules',
    );
    return '$_temp0';
  }

  @override
  String programsSlotRuleMarkerAlternateSemantic(int count, String rules) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Breaks $count rules if called: $rules',
      one: 'Breaks the rule if called: $rules',
    );
    return '$_temp0';
  }

  @override
  String get savedSearchInUseRulesOff =>
      'Event rules is off, but Manage rules can change your rules now. To check programs against them, turn on \"Check programs against your rules\" under Settings ▸ Experimental ▸ Event rules.';

  @override
  String programsRulesPickerFull(int max) {
    return 'This program uses $max rules, the most it can. Untick one to add another.';
  }

  @override
  String get programTemplateRulesLabel => 'Rules';

  @override
  String get programTemplateRulesNone => 'None';

  @override
  String programTemplateDuplicateSearchGone(String label) {
    return 'Couldn\'t duplicate: the saved search of the slot rule \"$label\" was deleted. Edit or remove that rule, then try again.';
  }

  @override
  String get programTemplateSlotRuleNotSavedSearchGone =>
      'That saved search was just deleted, so the slot rule wasn\'t saved.';

  @override
  String get programTemplateRulesHelp =>
      'Added to each new program made from this template.';

  @override
  String programTemplateRuleRemoved(String rule) {
    return 'Removed: $rule';
  }

  @override
  String get programTemplateRuleRemovedUnknown =>
      'A rule that isn\'t on this device';

  @override
  String get programTemplateRulesPickerTitle => 'Rules for this template';

  @override
  String programTemplateRulesPickerFull(int max) {
    return 'This template uses $max rules, the most it can. Untick one to add another.';
  }

  @override
  String programsRulesPickerNotHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rules not on this device',
      one: '1 rule not on this device',
    );
    return '$_temp0';
  }

  @override
  String get programsRulesPickerNotHereHelp =>
      'Added on another device and still on the way, or gone for good. Remove takes them off this program.';

  @override
  String get programTemplateRulesPickerNotHereHelp =>
      'Added on another device and still on the way, or gone for good. Remove takes them off this template.';

  @override
  String get programsRulesPickerUnreadable =>
      'Your rules can\'t be read right now.';

  @override
  String get programsRulesChangeFailed =>
      'Couldn\'t change this program\'s rules. Try again.';

  @override
  String get eventRuleCountNeighbouringHelp =>
      'Two neighboring dances hold at most 2 matching dances.';

  @override
  String settingsSyncNoticeCountEventRule(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count event rules',
      one: '1 event rule',
    );
    return '$_temp0';
  }

  @override
  String get syncReviewKindEventRule => 'Event rule';

  @override
  String get danceEditorFigureNeedsValues =>
      'Fill in every field of this figure before saving.';

  @override
  String get danceEditorSaveNeedsFigureValues =>
      'Some figures still have empty fields. Fill them in to save.';

  @override
  String get programTemplateAddSlotRule => 'Add slot rule';

  @override
  String get programTemplateSlotRuleBadge => 'Slot rule';

  @override
  String programTemplateSlotEditTooltip(int position, String name) {
    return 'Slot $position, $name: edit';
  }

  @override
  String programTemplateSlotDeleteTooltip(int position, String name) {
    return 'Slot $position, $name: delete';
  }

  @override
  String programTemplateSlotMoveUpTooltip(int position, String name) {
    return 'Slot $position, $name: move up';
  }

  @override
  String programTemplateSlotMoveDownTooltip(int position, String name) {
    return 'Slot $position, $name: move down';
  }

  @override
  String programTemplateSlotRuleSubtitle(String name) {
    return 'Filled from the saved search \"$name\"';
  }

  @override
  String get programTemplateSlotRuleSearchGone =>
      'Its saved search was deleted';

  @override
  String get programTemplateSlotRuleDialogTitle => 'Add slot rule';

  @override
  String get programTemplateSlotRuleDialogBody =>
      'Describe a kind of dance instead of naming one. A program made from this template shows it as a placeholder, which you fill from the saved search.';

  @override
  String get programTemplateSlotRuleLabel => 'Label';

  @override
  String get programTemplateSlotRuleLabelHint => 'Easy improper opener';

  @override
  String get programTemplateSlotRuleSearch => 'Saved search';

  @override
  String get programTemplateSlotRuleNoSearches =>
      'A slot rule uses a saved search. Save a search in Collection first, then choose it here.';

  @override
  String get programsPlaceholderSubtitle => 'Placeholder';

  @override
  String get programsFillPlaceholderButton => 'Fill';

  @override
  String programsFillPlaceholderSemantics(String label) {
    return 'Fill \"$label\" with a dance';
  }

  @override
  String programsFillSheetTitle(String label) {
    return 'Fill \"$label\"';
  }

  @override
  String programsFillSearchGone(String label) {
    return 'The saved search for \"$label\" was deleted, so every dance is shown.';
  }

  @override
  String programsFillSearchUnresolvable(String label, String name) {
    return '\"$label\" can\'t use its saved search \"$name\", which uses things that are gone, so every dance is shown:';
  }

  @override
  String savedSearchUsedBySlotRule(String rule, String template) {
    return 'The slot rule \"$rule\" in the template $template';
  }

  @override
  String get programTemplateSlotRuleSearchUnreadable =>
      'Its saved search can\'t be opened';

  @override
  String get programTemplateSlotRuleEditTitle => 'Edit slot rule';

  @override
  String get programTemplateSlotRuleLabelBreak =>
      '\"Break\" marks a break in the program, so a slot rule can\'t use it as its label.';

  @override
  String programsFillSearchUnreadable(String label) {
    return 'The saved search for \"$label\" can\'t be opened: it was saved by a newer version of the app, or it is damaged. Every dance is shown.';
  }

  @override
  String get settingsExperimentalSeriesHeader => 'Weekends and series';

  @override
  String get settingsExperimentalSeriesTitle =>
      'Check several programs together';

  @override
  String get settingsExperimentalSeriesSubtitle =>
      'In the Programs list, choose Select programs from More actions, select two or more, and see one matrix across them and the dances they repeat. Nothing new is saved.';

  @override
  String get programsSelectPrograms => 'Select programs';

  @override
  String programsSelectProgramLabel(String title) {
    return 'Select $title';
  }

  @override
  String get programsCombinedView => 'Combined view';

  @override
  String get programsCombinedViewNeedsTwo => 'Select at least two programs';

  @override
  String get programsCombinedRepeatsTab => 'Repeats';

  @override
  String get programsCombinedLoadError =>
      'Couldn\'t load these programs. Nothing was changed. Try again.';

  @override
  String get programsCombinedGoneTitle => 'These programs are gone';

  @override
  String get programsCombinedGoneBody =>
      'The programs you selected have been deleted. Go back to the Programs list to choose others.';

  @override
  String programsCombinedBlockLabel(String title, String date) {
    return '$title · $date';
  }

  @override
  String programsCombinedRowInProgram(String title, String program) {
    return '$title, in $program';
  }

  @override
  String get programsCombinedPdfTitle => 'Combined matrix';

  @override
  String get programsCombinedRepeatsEmptyTitle => 'No repeated dances';

  @override
  String get programsCombinedRepeatsEmptyBody =>
      'No dance appears in more than one of these programs.';

  @override
  String programsCombinedRepeatsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dances appear in more than one program',
      one: '1 dance appears in more than one program',
    );
    return '$_temp0';
  }

  @override
  String programsCombinedRepeatProgramCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'In $count programs',
      one: 'In 1 program',
    );
    return '$_temp0';
  }

  @override
  String get programsCombinedRepeatAlternateChip => 'Only an alternate in some';

  @override
  String programsCombinedRepeatUse(String program, String position) {
    return '$program: $position';
  }

  @override
  String programsCombinedPositionDance(int number) {
    return 'dance $number';
  }

  @override
  String programsCombinedPositionAlternateFor(int number) {
    return 'alternate for dance $number';
  }

  @override
  String get programsCombinedPositionAlternate => 'alternate';

  @override
  String get programsCombinedRepeatAlternateEverywhereChip =>
      'Only an alternate';

  @override
  String get danceCheckTooltip => 'Choreography check (experimental)';

  @override
  String get danceCheckRunning => 'Checking choreography…';

  @override
  String get danceCheckWorks => 'Verified';

  @override
  String get danceCheckWorksIfProgressionAssumed =>
      'Verified, progression assumed';

  @override
  String get danceCheckDoesNotProgress => 'Doesn\'t progress';

  @override
  String get danceCheckFigureDidNotFit => 'A figure didn\'t fit';

  @override
  String get danceCheckCannotCheckYet => 'Can\'t check yet';

  @override
  String get danceCheckWorksBody =>
      'Every figure can be danced from where the dancers stand, and the set progresses as the dance marks it.';

  @override
  String get danceCheckWorksIfProgressionAssumedBody =>
      'Every figure can be danced, and the set progresses if the dance progresses where the check assumed.';

  @override
  String get danceCheckAssumedNote =>
      'The dance doesn\'t mark where it progresses, so the check assumed it progresses here:';

  @override
  String get danceCheckAssumedHint =>
      'If the dance progresses somewhere else, mark that figure as the progression when you edit the dance.';

  @override
  String get danceCheckDoesNotProgressBody =>
      'Every figure can be danced, but the dancers don\'t end up where the dance\'s progression says they should.';

  @override
  String get danceCheckFigureDidNotFitBody =>
      'This figure couldn\'t be danced from where the dancers were standing:';

  @override
  String get danceCheckNoFigurePerformsProgression =>
      'No figure performs the progression the dance describes.';

  @override
  String get danceCheckFreeTextBody =>
      'A figure is written as free text, which the check can\'t read.';

  @override
  String get danceCheckFreeTextFigureBody =>
      'This figure is all or partly free text, which the check can\'t read:';

  @override
  String get danceCheckNoFiguresBody => 'This dance has no figures to check.';

  @override
  String get danceCheckNotYetFigureBody =>
      'The check doesn\'t handle this figure, or one of its options, yet:';

  @override
  String get danceCheckNotYetDanceBody =>
      'The check doesn\'t handle one of this dance\'s figures, its formation or its progression yet.';

  @override
  String danceCheckProgressionNoneBody(String progression) {
    return 'This dance\'s progression is \"$progression\", and the check only handles dances that progress.';
  }

  @override
  String get danceCheckUnreadableBody => 'The figures couldn\'t be read.';

  @override
  String get danceCheckInternalErrorBody =>
      'The check ran into a problem of its own with this dance.';

  @override
  String get danceCheckExperimentalNote =>
      'This check is experimental. It dances the figures in order and reports what it found, not a verdict on the dance: it may not yet know the usual reading of every figure.';

  @override
  String danceCheckFigureInPart(String part, String figure) {
    return '$part: $figure';
  }

  @override
  String danceCheckFigureNumbered(int number, String figure) {
    return 'Figure $number: $figure';
  }

  @override
  String get settingsExperimentalCheckChoreographyHeader => 'Dance validation';

  @override
  String get settingsExperimentalCheckChoreographyTitle => 'Check choreography';

  @override
  String get settingsExperimentalCheckChoreographySubtitle =>
      'Shows on a contra dance\'s details and in the editor whether its figures can be danced in order and progress the set. What it reports may be a gap in the check, not in the dance.';

  @override
  String get danceCheckFigureDidNotFitUnnamedBody =>
      'A figure couldn\'t be danced from where the dancers were standing.';

  @override
  String get danceCheckAssumedUnnamedNote =>
      'The dance doesn\'t mark where it progresses, so the check assumed where.';

  @override
  String get danceCheckNoProgressionBody =>
      'The dance doesn\'t mark which figure is its progression, so the check can\'t tell where the set should end up.';

  @override
  String get danceCheckNoProgressionHint =>
      'Mark the figure where the dance progresses when you edit the dance, and the check can run.';
}
