// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'Caller\'s Compendium';

  @override
  String get danceEditorAddedMeanwhileAnnouncement =>
      'Conteneur simultané ajouté.';

  @override
  String get danceEditorAddedModifierAnnouncement =>
      'Conteneur de modificateur ajouté.';

  @override
  String get danceEditorAddedSequenceAnnouncement =>
      'Conteneur de séquence ajouté.';

  @override
  String get navCollection => 'Collection';

  @override
  String get settingsDefaultsMeanwhileTitle =>
      'Valeurs par défaut des groupes simultanés';

  @override
  String get settingsDefaultsMeanwhileSubtitle =>
      'Figures de côté utilisées lors de l’ajout d’un conteneur simultané. Videz la liste pour obtenir deux côtés vides ; un côté configuré reçoit un côté vide supplémentaire. Vous pouvez modifier le conteneur après son insertion.';

  @override
  String get settingsDefaultsModifierTitle =>
      'Valeurs par défaut des modificateurs';

  @override
  String get settingsDefaultsModifierSubtitle =>
      'Figures insérées lorsque vous ajoutez un conteneur de modificateur. Effacez-les pour obtenir deux figures vides ; une figure configurée reçoit une figure vide supplémentaire.';

  @override
  String get navPrograms => 'Programmes';

  @override
  String get navSettings => 'Paramètres';

  @override
  String get navGlossary => 'Glossaire';

  @override
  String get navGuide => 'Guide';

  @override
  String get navGuideTooltip => 'Guide d’utilisation';

  @override
  String get navSearch => 'Recherche';

  @override
  String navSearchTooltip(String hint) {
    return 'Rechercher ($hint)';
  }

  @override
  String get menuFile => 'Fichier';

  @override
  String get menuNewDance => 'Nouvelle danse';

  @override
  String get menuImportDances => 'Importer des danses…';

  @override
  String get menuClose => 'Fermer';

  @override
  String get menuSettings => 'Réglages…';

  @override
  String get menuView => 'Présentation';

  @override
  String get menuWindow => 'Fenêtre';

  @override
  String get menuHelp => 'Aide';

  @override
  String get menuUserGuide => 'Guide d’utilisation';

  @override
  String get appBootstrapPreparing => 'Préparation de votre bibliothèque';

  @override
  String get appBootstrapRebuildingIndex =>
      'Reconstruction de l’index de recherche';

  @override
  String appBootstrapRebuildingIndexProgress(int percent) {
    return 'Reconstruction de l’index… $percent %';
  }

  @override
  String get appBootstrapError =>
      'Impossible de préparer votre bibliothèque. Réessayez.';

  @override
  String get appBootstrapCopyDetails => 'Copier les détails';

  @override
  String get appBootstrapCopiedDetails => 'Copié';

  @override
  String get appBootstrapLogHint =>
      'Les détails ont aussi été écrits dans le journal de diagnostic, dans le dossier de support de l’application.';

  @override
  String get appBootstrapReleasesLink => 'Ouvrir la page Releases';

  @override
  String get appBootstrapBugReportLink => 'Signaler un bug';

  @override
  String appBootstrapEmailLink(String address) {
    return 'Écrire à $address';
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

    return 'Vos données utilisent le format de stockage $fileVersionString. Cette version de l’application lit jusqu’au format $appVersionString.';
  }

  @override
  String get migrationDowngradeMessage =>
      'Ces données ont été créées avec une version plus récente de Caller\'s Compendium. Mettez à jour l’application, puis rouvrez-la.';

  @override
  String get migrationRelocationBothExist =>
      'Caller\'s Compendium ne s’est pas lancé, car des fichiers de données enregistrées ont été trouvés à la fois au nouvel emplacement et dans un dossier utilisé par une version précédente. Rien n’a été modifié ni supprimé. Conservez la copie souhaitée, déplacez l’autre ailleurs, puis rouvrez l’application. L’entrée « Où sont stockées mes données ? » de la FAQ indique les emplacements.';

  @override
  String get migrationRelocationMultipleLegacy =>
      'Caller\'s Compendium ne s’est pas lancé, car des données enregistrées ont été trouvées dans plusieurs dossiers utilisés par des versions précédentes. Rien n’a été modifié ni supprimé. Conservez la copie souhaitée, déplacez les autres ailleurs, puis rouvrez l’application. L’entrée « Où sont stockées mes données ? » de la FAQ indique les emplacements.';

  @override
  String get migrationRelocationFailed =>
      'Caller\'s Compendium ne s’est pas lancé, car il n’a pas pu terminer le déplacement de vos données enregistrées vers leur nouvel emplacement. Rien n’a été supprimé. Libérez de l’espace, fermez les autres programmes qui les utilisent peut-être, ou vérifiez les autorisations du dossier, puis rouvrez l’application pour réessayer.';

  @override
  String get migrationRelocationLegacyUnreachable =>
      'Caller\'s Compendium ne s’est pas lancé, car votre dossier Documents, où les versions précédentes conservaient vos données enregistrées, est inaccessible. Rien n’a été modifié ni créé. Si Documents se trouve sur un autre disque ou dans un dossier réseau, reconnectez-le, puis rouvrez l’application. Si vous n’avez pas de dossier Documents, créez-en un vide, puis rouvrez l’application. L’entrée « Où sont stockées mes données ? » de la FAQ en dit plus.';

  @override
  String get migrationRelocationCopiesHeading =>
      'Taille et dernière modification de chaque copie (la copie la plus grande et la plus récemment modifiée est généralement votre bibliothèque) :';

  @override
  String get migrationRelocationCopyNewLocation => 'Nouvel emplacement';

  @override
  String get migrationRelocationCopyDocuments => 'Dossier Documents';

  @override
  String get migrationRelocationCopyEarlierAppFolder =>
      'Ancien dossier de données de l’application';

  @override
  String migrationRelocationCopyDetails(
    String location,
    int kilobytes,
    String date,
  ) {
    final intl.NumberFormat kilobytesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String kilobytesString = kilobytesNumberFormat.format(kilobytes);

    return '$location : $kilobytesString Ko, modifiée le $date';
  }

  @override
  String migrationSnapshotAbortedMessage(String cause) {
    return 'Caller\'s Compendium n’a pas démarré car une sauvegarde automatique n’a pas pu être créée avant la modification de vos données enregistrées. ${cause}Libérez de l’espace (ou réparez le dossier de sauvegardes), puis rouvrez l’application — ou rouvrez-la et choisissez de continuer sans sauvegarde.';
  }

  @override
  String get migrationSnapshotCauseDiskFull =>
      'Votre appareil semble manquer d’espace de stockage.';

  @override
  String get migrationSnapshotCauseUnwritableBackupsDir =>
      'Impossible d’écrire dans le dossier des sauvegardes automatiques.';

  @override
  String get migrationSnapshotCauseDatabaseInUse =>
      'Une autre application a ouvert votre bibliothèque : une sauvegarde faite maintenant ne contiendrait pas vos dernières modifications. Fermez toute autre application qui a ouvert votre bibliothèque, puis réessayez.';

  @override
  String get migrationSnapshotInUseConsentBody =>
      'Avant de modifier vos données enregistrées, Caller\'s Compendium crée une sauvegarde automatique afin que les modifications puissent être annulées en cas de problème. Une autre application a ouvert votre bibliothèque en ce moment : une sauvegarde faite maintenant ne contiendrait pas vos dernières modifications.\n\nSi vous continuez sans sauvegarde et que les modifications sont interrompues, certaines de vos danses ou de vos programmes pourraient être perdus. Vous pouvez quitter, fermer toute autre application qui a ouvert votre bibliothèque et rouvrir Caller\'s Compendium pour réessayer.';

  @override
  String get migrationSnapshotInUseAbortedMessage =>
      'Caller\'s Compendium n’a pas démarré car une autre application a ouvert votre bibliothèque : la sauvegarde automatique faite avant la modification de vos données enregistrées ne contiendrait pas vos dernières modifications. Fermez toute autre application qui a ouvert votre bibliothèque, puis rouvrez Caller\'s Compendium — ou rouvrez-le et choisissez de continuer sans sauvegarde.';

  @override
  String get migrationSnapshotConsentTitle =>
      'Impossible de sauvegarder vos données';

  @override
  String migrationSnapshotConsentBody(String cause) {
    return 'Avant de modifier vos données enregistrées, Caller\'s Compendium crée une sauvegarde automatique afin que les modifications puissent être annulées en cas de problème. Cette sauvegarde n’a pas pu être créée cette fois.$cause\n\nSi vous continuez sans sauvegarde et que les modifications sont interrompues, certaines de vos danses ou de vos programmes pourraient être perdus. Vous pouvez quitter, libérer de l’espace (ou réparer le dossier de sauvegardes) et rouvrir l’application pour réessayer.';
  }

  @override
  String get migrationSnapshotConsentQuit => 'Quitter';

  @override
  String get migrationSnapshotConsentProceed => 'Continuer sans sauvegarde';

  @override
  String get migrationBelowFloorHeadline =>
      'Ces données proviennent d’une version trop ancienne pour être ouvertes';

  @override
  String migrationBelowFloorBody(String bridgeTag) {
    return 'Vos données sont récupérables. Installez $bridgeTag, ouvrez l’application une fois pour qu’elle mette à jour vos données, puis réinstallez cette version.\n\nSi vous préférez repartir de zéro, utilisez les options ci-dessous — vos données actuelles seront perdues.';
  }

  @override
  String migrationBelowFloorBodyAndroid(String bridgeTag) {
    return 'Vos données sont toujours sur cet appareil, mais cette version ne peut pas les mettre à jour ici. Ne désinstallez pas l’application : cela supprimerait vos données, et Android n’installera de toute façon pas $bridgeTag par-dessus cette version. Pour garder vos données, choisissez « Partager une copie de vos données » et enregistrez le fichier en dehors de l’application, par exemple sur un ordinateur ou dans un stockage en ligne. Un ordinateur équipé de $bridgeTag peut les mettre à jour, puis cette application peut les restaurer : voir « Comment les mettre à jour sur un ordinateur ».\n\nSi vous préférez repartir de zéro, utilisez les options ci-dessous — vos données actuelles seront perdues.';
  }

  @override
  String migrationBelowFloorBodyIos(String bridgeVersion) {
    return 'Vos données sont toujours sur cet appareil, mais cette version ne peut pas les mettre à jour ici. Ne supprimez pas l’application : cela supprimerait vos données. Pour garder vos données, choisissez « Partager une copie de vos données » et enregistrez le fichier en dehors de l’application, par exemple sur un ordinateur ou dans un stockage en ligne. Un ordinateur équipé de la version $bridgeVersion peut les mettre à jour, puis cette application peut les restaurer : voir « Comment les mettre à jour sur un ordinateur ».\n\nSi vous utilisez la version bêta dans TestFlight, vous n’aurez peut-être pas besoin d’un ordinateur. Dans TestFlight, ouvrez Caller\'s Compendium et cherchez la version $bridgeVersion sous « Builds précédents ». Si elle y figure, installez-la, ouvrez l’application une fois pour qu’elle mette à jour vos données, puis réinstallez le build le plus récent.\n\nSi vous préférez repartir de zéro, utilisez les options ci-dessous — vos données actuelles seront perdues.';
  }

  @override
  String get migrationBelowFloorShareCopy =>
      'Partager une copie de vos données';

  @override
  String get migrationBelowFloorShareBackup => 'Partager une copie';

  @override
  String get migrationBelowFloorBackupKeptInApp =>
      'La sauvegarde est conservée dans l’application, où vous ne pouvez pas l’ouvrir. Pour garder une copie utilisable sur un ordinateur, choisissez « Partager une copie » avant de réinitialiser.';

  @override
  String get migrationBelowFloorShareCopyFailedTitle =>
      'Impossible de créer une copie';

  @override
  String get migrationBelowFloorShareCopyFailedBody =>
      'Rien n’a été partagé et vos données n’ont pas été modifiées. Libérez de l’espace, puis réessayez.';

  @override
  String get migrationBelowFloorShareSheetFailedTitle =>
      'Impossible d’ouvrir le menu de partage';

  @override
  String get migrationBelowFloorShareSheetFailedBody =>
      'La copie a été créée, mais elle n’a pas pu être partagée. Vos données n’ont pas été modifiées. Réessayez.';

  @override
  String get migrationBelowFloorComputerGuide =>
      'Comment les mettre à jour sur un ordinateur';

  @override
  String migrationBelowFloorGetBridge(String bridgeTag) {
    return 'Obtenir $bridgeTag';
  }

  @override
  String get migrationBelowFloorStartFresh => 'Repartir de zéro';

  @override
  String get migrationBelowFloorBackUpAndReset => 'Sauvegarder + réinitialiser';

  @override
  String get migrationBelowFloorResetOnly => 'Réinitialiser uniquement';

  @override
  String get migrationBelowFloorBackupFailedTitle => 'Sauvegarde échouée';

  @override
  String get migrationBelowFloorBackupFailedBody =>
      'Impossible d’écrire la sauvegarde, vos données n’ont donc pas été réinitialisées. Libérez de l’espace, puis réessayez.';

  @override
  String get migrationBelowFloorResetConfirmTitle =>
      'Réinitialiser les données de l’application ?';

  @override
  String get migrationBelowFloorResetConfirmBody =>
      'Une sauvegarde a été enregistrée. La réinitialisation remplacera vos données actuelles par une base de données vierge.';

  @override
  String get migrationBelowFloorResetConfirmAction => 'Réinitialiser';

  @override
  String migrationBelowFloorBackupSavedAt(String backupPath) {
    return 'Sauvegarde enregistrée dans : $backupPath';
  }

  @override
  String migrationBelowFloorDiagnosticLogSavedAt(String logPath) {
    return 'Journal de diagnostic enregistré dans : $logPath';
  }

  @override
  String get migrationBelowFloorResetOnlyConfirmBody =>
      'Aucune sauvegarde ne sera effectuée. La réinitialisation supprimera définitivement toutes vos données actuelles et les remplacera par une base de données vide. Cette action est irréversible.';

  @override
  String get migrationBelowFloorWipeFailedTitle =>
      'Échec de la réinitialisation';

  @override
  String get migrationBelowFloorWipeFailedBody =>
      'Impossible de supprimer le fichier de base de données. Vos données n’ont pas été modifiées. Essayez de fermer les autres applications susceptibles d’utiliser ce fichier, puis réessayez.';

  @override
  String get confirmDeleteTitle => 'Supprimer ?';

  @override
  String confirmDeleteBody(String itemLabel) {
    return '« $itemLabel » sera supprimé. Vous pouvez annuler cette action.';
  }

  @override
  String confirmDeleteDancesBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count danses seront supprimées. Vous pouvez annuler cette action.',
      one: '$count danse sera supprimée. Vous pouvez annuler cette action.',
    );
    return '$_temp0';
  }

  @override
  String confirmDeleteDancesNotShownBody(int count, int notShown) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count danses seront supprimées, dont $notShown que votre recherche masque. Vous pouvez annuler cette action.',
      one:
          '$count danse sera supprimée. Votre recherche la masque. Vous pouvez annuler cette action.',
    );
    return '$_temp0';
  }

  @override
  String confirmDeleteProgramHistoryBody(String itemLabel, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danses perdront ce programme de leur historique d’appel.',
      one: '$count danse perdra ce programme de son historique d’appel.',
    );
    return '« $itemLabel » sera supprimé. $_temp0 Vous pouvez annuler cette action.';
  }

  @override
  String get colorEditHexInvalid =>
      'Saisissez six chiffres hexadécimaux, par exemple #804020.';

  @override
  String get colorEditHexLabel => 'Hex';

  @override
  String get colorEditChannelRed => 'Rouge';

  @override
  String get colorEditChannelGreen => 'Vert';

  @override
  String get colorEditChannelBlue => 'Bleu';

  @override
  String get settingsTitle => 'Paramètres';

  @override
  String get settingsGeneralTitle => 'Général';

  @override
  String get settingsProgramTitle => 'Programme';

  @override
  String get settingsAppearanceTitle => 'Apparence';

  @override
  String get settingsDialectTitle => 'Dialecte';

  @override
  String get settingsDefaultsTitle => 'Valeurs par défaut';

  @override
  String get settingsUpdatesTitle => 'Mises à jour';

  @override
  String get settingsDiagnosticsTitle => 'Diagnostic';

  @override
  String get settingsExperimentalTitle => 'Expérimental';

  @override
  String get settingsDeveloperOptionsHeader => 'Options pour les développeurs';

  @override
  String get settingsDeveloperResetTitle => 'Réinitialiser la base de données';

  @override
  String get settingsDeveloperResetSubtitle =>
      'Supprimer tout ce qui se trouve sur cet appareil et repartir de zéro, comme après une nouvelle installation.';

  @override
  String get settingsDeveloperResetConfirmTitle =>
      'Réinitialiser la base de données ?';

  @override
  String get settingsDeveloperResetConfirmBody =>
      'Cela supprime définitivement toute votre bibliothèque sur cet appareil (chaque danse, programme, paramètre et note) et relance l’application comme si elle venait d’être installée. Cette action est irréversible.';

  @override
  String get settingsDeveloperResetConfirmSyncNote =>
      'Cet appareil est connecté à un espace de synchronisation. Il commencera par s’en retirer lui-même, pour ne pas y rester comme appareil orphelin. Tout ce qu’il n’a pas encore synchronisé vers vos autres appareils sera perdu.';

  @override
  String get settingsDeveloperResetConfirmCheckbox =>
      'Je comprends que cette action est irréversible et j’ai déjà fait une sauvegarde si je le souhaitais.';

  @override
  String get settingsDeveloperResetConfirmAction =>
      'Réinitialiser la base de données';

  @override
  String get settingsDeveloperResetLeaveFailed =>
      'Impossible de retirer cet appareil de l’espace de synchronisation ; rien n’a été réinitialisé. Vérifiez votre connexion et réessayez.';

  @override
  String get settingsDeveloperResetFailed =>
      'Impossible de réinitialiser la base de données. Si cet appareil était connecté à un espace de synchronisation, il l’a déjà quitté.';

  @override
  String get settingsExperimentalPlaceholder =>
      'De nouvelles fonctionnalités peuvent apparaître ici pendant qu’elles sont encore en développement. Ces fonctionnalités sont expérimentales et leurs résultats peuvent être mitigés.';

  @override
  String get settingsSearchLabel => 'Rechercher dans les paramètres';

  @override
  String get settingsSearchClear => 'Effacer la recherche';

  @override
  String get settingsSearchAliasesDialects =>
      'alouettes, rouges-gorges, meneurs, suiveurs, noms des rôles, rôles, cavaliers, cavalières, messieurs, dames, préréglage, préréglages, dialecte actif, terminologie, termes, larks, robins, leads, follows, gents, ladies, role names, roles';

  @override
  String get settingsSearchAliasesTextSize =>
      'taille du texte, taille de police, texte plus grand, texte plus petit, zoom';

  @override
  String settingsSearchNoMatches(String query) {
    return 'Aucun paramètre ne correspond à « $query ».';
  }

  @override
  String get glossaryTitle => 'Glossaire';

  @override
  String get glossarySearchHint => 'Rechercher des figures';

  @override
  String get glossaryFormEcdShort => 'ECD';

  @override
  String glossaryNoMatches(String query) {
    return 'Aucune figure ne correspond à « $query ».';
  }

  @override
  String get glossarySelectPrompt =>
      'Sélectionnez une figure pour voir sa définition.';

  @override
  String get glossaryCopyAsOwnFigure =>
      'Copier dans les figures personnalisées';

  @override
  String glossaryCustomCopiedFrom(String name) {
    return 'Copiée de $name';
  }

  @override
  String get importCcTermsTitle => 'Termes de ce fichier';

  @override
  String get importCcTermsIntro =>
      'Votre fichier Caller\'s Companion contient ses propres termes. Choisissez ceux à ajouter à votre glossaire comme termes. Chaque description reprend d’abord la définition : modifiez un terme pour changer l’une, l’autre ou son nom.';

  @override
  String get importCcTermsNameTaken =>
      'Une figure, une abréviation ou un terme porte déjà ce nom. Renommez-le pour l’ajouter, ou laissez-le de côté.';

  @override
  String get importCcTermsNeedsDefinition =>
      'Il n’a pas de définition. Modifiez-le pour lui en donner une et l’ajouter.';

  @override
  String get importCcTermsIncomplete =>
      'Il lui faut un nom, une définition et une description. Modifiez-le pour les remplir et l’ajouter.';

  @override
  String get importCcTermsTooLong =>
      'Il est plus long qu’une entrée du glossaire ne peut l’être. Modifiez-le pour le raccourcir et l’ajouter.';

  @override
  String get importCcTermsEditTitle => 'Modifier le terme';

  @override
  String importCcTermsEditLabel(String name) {
    return 'Modifier $name';
  }

  @override
  String get importCcTermsSkip => 'Ignorer';

  @override
  String importCcTermsConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ajouter $count termes',
      one: 'Ajouter 1 terme',
      zero: 'Ajouter des termes',
    );
    return '$_temp0';
  }

  @override
  String importCcTermsAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count termes ajoutés à votre glossaire.',
      one: '$count terme ajouté à votre glossaire.',
    );
    return '$_temp0';
  }

  @override
  String importCcTermsFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count termes n’ont pas pu être ajoutés : ils sont trop longs, ou votre glossaire est plein.',
      one:
          '$count terme n’a pas pu être ajouté : il est trop long, ou votre glossaire est plein.',
    );
    return '$_temp0';
  }

  @override
  String glossaryTermSource(String source) {
    return 'Source : $source';
  }

  @override
  String glossaryCustomShippedNameBody(String name) {
    return 'L’application a maintenant sa propre figure nommée $name. Renommez la vôtre, ou faites passer vos danses à la figure de l’application et retirez la vôtre.';
  }

  @override
  String get glossaryCustomRenameMine => 'Renommer la mienne';

  @override
  String get glossaryCustomSwitchToShipped =>
      'Passer à la figure de l’application';

  @override
  String userFigureSwitchTitle(String name) {
    return 'Passer à $name';
  }

  @override
  String userFigureSwitchIntro(String name) {
    return 'Choisissez ce que devient chacun des paramètres de votre figure parmi ceux de $name, et ce que devient chacune de vos options parmi ses valeurs. Tous doivent être choisis avant de pouvoir passer.';
  }

  @override
  String userFigureSwitchParam(String param) {
    return 'Votre $param devient';
  }

  @override
  String userFigureSwitchChoice(String choice) {
    return 'Votre $choice devient';
  }

  @override
  String userFigureSwitchNoTarget(String name, String param) {
    return '$name n’a rien que votre $param puisse devenir. Retirez-le d’abord de votre figure, ou renommez plutôt la vôtre.';
  }

  @override
  String userFigureSwitchAllTaken(String name, String param) {
    return 'Chaque paramètre de $name que votre $param pourrait devenir est déjà choisi pour un autre des vôtres. Changez d’abord ce choix-là.';
  }

  @override
  String get userFigureSwitchAction => 'Passer';

  @override
  String userFigureSwitchConfirmTitle(String name) {
    return 'Passer à $name ?';
  }

  @override
  String userFigureSwitchConfirmUses(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count danses utilisent votre figure et utiliseront $name à la place. La vôtre est retirée de votre glossaire.',
      one:
          '1 danse utilise votre figure et utilisera $name à la place. La vôtre est retirée de votre glossaire.',
      zero:
          'Aucune danse de votre collection n’utilise votre figure. Elle est retirée de votre glossaire.',
    );
    return '$_temp0';
  }

  @override
  String get userFigureSwitchConfirmDefaults =>
      'Vos figures par défaut l’utilisent aussi et passent de la même façon.';

  @override
  String userFigureSwitchConfirmKeepsWording(String name) {
    return 'Toute utilisation d’un groupe de danseurs absent de $name conserve sa formulation.';
  }

  @override
  String userFigureSwitchConfirmShorthands(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ses $count abréviations inséreront $name.',
      one: 'Son abréviation insérera $name.',
      zero: 'Ses $count abréviations inséreront $name.',
    );
    return '$_temp0';
  }

  @override
  String get userFigureSwitchFailed =>
      'Rien n’a changé : votre figure a été modifiée ou n’existe plus. Ouvrez-la de nouveau pour passer.';

  @override
  String get glossaryNoDefinition => 'Pas encore de définition.';

  @override
  String glossaryVariantOf(String figure) {
    return 'Une variante de $figure.';
  }

  @override
  String glossaryNameWithDetail(String name, String detail) {
    return '$name ($detail)';
  }

  @override
  String get glossaryExample => 'Exemple';

  @override
  String get glossaryParameters => 'Paramètres';

  @override
  String get glossaryAlsoKnownAs => 'Également appelée';

  @override
  String get settingsGlossaryTitle => 'Glossaire et figures personnalisées';

  @override
  String get settingsExperimentalShowGlossaryTitle => 'Afficher le glossaire';

  @override
  String get settingsExperimentalShowGlossarySubtitle =>
      'Ajoute à la navigation, entre Programmes et Paramètres, un glossaire des figures intégrées.';

  @override
  String get settingsSyncHeader => 'Synchronisation des appareils';

  @override
  String get settingsSyncIntro =>
      'Gardez votre bibliothèque à jour sur vos propres appareils. La synchronisation est désactivée tant que vous ne l’activez pas, et rien n’est envoyé pendant qu’elle est désactivée.';

  @override
  String get settingsSyncExperimentalNote =>
      'La synchronisation des appareils est expérimentale : elle peut encore changer avant de devenir une fonctionnalité à part entière.';

  @override
  String get settingsSyncEnableTitle =>
      'Activer la synchronisation des appareils';

  @override
  String get settingsSyncEnableSubtitle =>
      'Désactivée par défaut. L’activer n’envoie rien tant que vous n’avez pas connecté un espace de synchronisation.';

  @override
  String get settingsSyncWifiOnlyTitle => 'Synchroniser uniquement en Wi-Fi';

  @override
  String get settingsSyncWifiOnlySubtitle =>
      'Activé par défaut. Avec les données mobiles, la synchronisation attend que vous soyez en Wi-Fi.';

  @override
  String get settingsSyncExcludeImportsTitle =>
      'Ignorer les danses importées inutilisées';

  @override
  String get settingsSyncExcludeImportsSubtitle =>
      'Désactivé par défaut. Réduit ce que cet appareil envoie si vous avez une grande collection importée ; une danse utilisée dans un programme ou liée depuis une autre danse est toujours incluse. Rien n’est supprimé de vos autres appareils, et le désactiver renvoie les danses ignorées.';

  @override
  String get settingsSyncStatusHeader => 'État';

  @override
  String get settingsSyncIdTitle => 'Votre phrase de synchronisation';

  @override
  String get settingsSyncIdMasked => 'Masquée';

  @override
  String get settingsSyncIdShow => 'Afficher la phrase de synchronisation';

  @override
  String get settingsSyncIdHide => 'Masquer la phrase de synchronisation';

  @override
  String get settingsSyncIdCopy => 'Copier la phrase de synchronisation';

  @override
  String get settingsSyncIdCopied =>
      'Phrase de synchronisation copiée. Quiconque la détient peut ouvrir votre bibliothèque partagée : ne la collez que sur un appareil qui vous appartient.';

  @override
  String get settingsSyncIdCaution =>
      'Saisissez-la sur votre autre appareil pour le connecter. C’est là que se trouve votre bibliothèque partagée : quiconque la détient peut donc ouvrir cette bibliothèque, lire tout ce que vous synchronisez, en modifier ou en supprimer n’importe quelle partie sur tous les appareils connectés, et supprimer l’espace entier du serveur. Changer de phrase suppose de faire passer tous les appareils à la nouvelle.';

  @override
  String get settingsSyncStatusNotPaired =>
      'Pas encore connecté à un espace de synchronisation.';

  @override
  String get settingsSyncStatusNeverSynced =>
      'Connecté. Pas encore synchronisé.';

  @override
  String settingsSyncStatusLastSynced(String when) {
    return 'Dernière synchronisation : $when';
  }

  @override
  String settingsSyncEndpointStatus(String url) {
    return 'Synchronisation avec $url';
  }

  @override
  String settingsSyncCustomEndpointStatus(String url) {
    return 'Synchronisation avec un serveur personnalisé : $url';
  }

  @override
  String settingsSyncMergedDuplicates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danses en double trouvées et fusionnées.',
      one: '$count danse en double trouvée et fusionnée.',
    );
    return '$_temp0';
  }

  @override
  String get settingsSyncStatusSyncing => 'Synchronisation…';

  @override
  String get settingsSyncStatusFailed =>
      'La dernière synchronisation a échoué.';

  @override
  String get settingsSyncStatusSettingsUnreadable =>
      'Les paramètres de la synchronisation des appareils n’ont pas pu être lus ; les paramètres affichés ici peuvent donc être obsolètes, et la synchronisation peut être désactivée même si vous l’avez activée. Redémarrez l’application pour réessayer.';

  @override
  String get syncRestoredCopyNotice =>
      'La synchronisation des appareils est désactivée, car cette bibliothèque a été restaurée à partir d’une sauvegarde de l’appareil. Réactivez-la dans Paramètres ▸ Synchronisation des appareils : cet appareil se synchronisera alors comme un nouvel appareil, et non comme celui dont provient la sauvegarde.';

  @override
  String get settingsSyncFailureUnreachable =>
      'Impossible de joindre le serveur de synchronisation.';

  @override
  String get settingsSyncFailureUnreachableAdvice =>
      'Vérifiez que cet appareil est en ligne. Si vous utilisez votre propre serveur, vérifiez qu’il fonctionne et que son adresse est correcte.';

  @override
  String get settingsSyncFailureTimedOut =>
      'Le serveur de synchronisation a mis trop de temps à répondre.';

  @override
  String get settingsSyncFailureTimedOutAdvice =>
      'Une connexion lente ou instable en est généralement la cause. Réessayez quand la connexion sera meilleure.';

  @override
  String get settingsSyncFailureServerError =>
      'Le serveur de synchronisation a lui-même rencontré un problème.';

  @override
  String get settingsSyncFailureServerErrorAdvice =>
      'Cet appareil et votre bibliothèque n’ont aucun problème. Patientez un moment, puis réessayez. Si cela se reproduit, prévenez la personne qui gère le serveur en lui indiquant les détails affichés ici.';

  @override
  String get settingsSyncFailureRateLimited =>
      'Le serveur de synchronisation a demandé à cet appareil de ralentir.';

  @override
  String get settingsSyncFailureRateLimitedAdvice =>
      'Il a reçu trop de requêtes en peu de temps. Attendez quelques minutes avant de réessayer.';

  @override
  String get settingsSyncFailureStoreFull =>
      'Le serveur de synchronisation ne peut pas stocker davantage pour le moment.';

  @override
  String get settingsSyncFailureStoreFullAdvice =>
      'Les modifications de cet appareil ne pourront pas être enregistrées tant qu’il n’y aura pas de place. Activer « Ignorer les danses importées inutilisées » peut réduire ce que cet appareil envoie. Si vous utilisez votre propre serveur, augmentez sa limite de stockage ou libérez de l’espace disque.';

  @override
  String get settingsSyncFailureTooLarge =>
      'Un élément que cet appareil a tenté d’envoyer dépasse la taille acceptée par le serveur de synchronisation.';

  @override
  String get settingsSyncFailureTooLargeAdvice =>
      'Si vous avez une grande collection importée, activer « Ignorer les danses importées inutilisées » peut la faire passer sous la limite. Si vous utilisez votre propre serveur, vérifiez sa limite de taille d’envoi.';

  @override
  String get settingsSyncFailureRejected =>
      'Le serveur de synchronisation a refusé ce que cet appareil a envoyé.';

  @override
  String get settingsSyncFailureRejectedAdviceDefaultServer =>
      'Cette version de l’application est plus récente que le serveur de synchronisation. Vos modifications sont enregistrées ici et seront synchronisées dès que le serveur sera mis à jour.';

  @override
  String get settingsSyncFailureRejectedAdviceCustomServer =>
      'Mettez à jour votre serveur de synchronisation pour qu’il corresponde à cette version de l’application.';

  @override
  String get settingsSyncStatusWaiting =>
      'En attente de synchronisation. Vos modifications sont enregistrées ici.';

  @override
  String get settingsSyncQuotaNearlyFull =>
      'Votre espace de synchronisation est presque plein.';

  @override
  String get settingsSyncQuotaExcludeImports =>
      'Ignorer les danses importées inutilisées';

  @override
  String settingsSyncNoticeNewerVersionItems(String items) {
    return 'Un autre appareil utilise une version plus récente de l’application. Mettez à jour l’application sur cet appareil pour recevoir $items. Si vous les modifiez ici avant la mise à jour, les modifications de l’autre appareil sur ces éléments peuvent être perdues.';
  }

  @override
  String settingsSyncNoticeCountDance(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danses',
      one: '$count danse',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountProgram(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programmes',
      one: '$count programme',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountChoreographer(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count auteurs',
      one: '$count auteur',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountTag(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tags',
      one: '$count tag',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountCustomField(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count champs personnalisés',
      one: '$count champ personnalisé',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountDifficulty(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count niveaux de difficulté',
      one: '$count niveau de difficulté',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountPublishedSource(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sources publiées',
      one: '$count source publiée',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountVenue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lieux',
      one: '$count lieu',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountSetting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count paramètres',
      one: '$count paramètre',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountGlossaryEntry(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de vos propres figures',
      one: '$count de vos propres figures',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountFigureNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'vos notes sur $count figures',
      one: 'vos notes sur $count figure',
    );
    return '$_temp0';
  }

  @override
  String get settingsSyncNoticeNewerVersionUncounted =>
      'Un autre appareil utilise une version plus récente de l’application. Mettez à jour l’application sur cet appareil pour recevoir ses modifications. Si vous modifiez ici, avant la mise à jour, un élément qu’il a modifié, ses modifications peuvent être perdues.';

  @override
  String settingsSyncNoticeKeptNewerItems(String items) {
    return 'Conservé pour une version plus récente de l’application : $items. Ces éléments restent synchronisés, avec des détails que cette version ne peut pas afficher. Mettez à jour l’application sur cet appareil pour les voir.';
  }

  @override
  String get settingsSyncCopyDetails => 'Copier les détails';

  @override
  String get settingsSyncDetailsCopied => 'Détails copiés.';

  @override
  String get settingsSyncFailureAccessDenied =>
      'Le serveur de synchronisation n’a pas accepté la phrase de synchronisation de cet appareil.';

  @override
  String get settingsSyncFailureAccessDeniedAdvice =>
      'Comparez la phrase avec celle de votre autre appareil, et vérifiez que l’adresse du serveur est correcte.';

  @override
  String get settingsSyncFailureUnexpectedResponse =>
      'Le serveur de synchronisation a envoyé une réponse que cette application n’a pas pu utiliser.';

  @override
  String get settingsSyncFailureUnexpectedResponseAdvice =>
      'Si vous utilisez votre propre serveur, vérifiez son adresse et qu’il s’agit d’une version prise en charge par cette application. Sinon, mettez à jour l’application et réessayez plus tard.';

  @override
  String get settingsSyncFailurePeerUnavailable =>
      'Impossible de lire ce qu’un de vos autres appareils a partagé en dernier.';

  @override
  String get settingsSyncFailurePeerUnavailableAdvice =>
      'Pour se connecter à un espace, il faut la liste la plus récente de chaque appareil qui l’utilise. Ouvrez l’application sur vos autres appareils et laissez-les se synchroniser, puis réessayez. Si un appareil a disparu pour de bon, retirez-le dans Autres appareils.';

  @override
  String get settingsSyncFailureInternal =>
      'La synchronisation s’est arrêtée à cause d’un problème interne à l’application.';

  @override
  String get settingsSyncFailureInternalAdvice =>
      'Ce n’est pas un problème de connexion ni de serveur. Réessayez. Si cela se reproduit, exportez le journal depuis Paramètres ▸ Diagnostic et joignez-le lorsque vous signalez le problème.';

  @override
  String settingsSyncFailureStep(String step) {
    String _temp0 = intl.Intl.selectLogic(step, {
      'lookup': 'Interrompu pendant la recherche de l’espace.',
      'download':
          'Interrompu pendant le téléchargement depuis vos autres appareils.',
      'upload': 'Interrompu pendant l’envoi des modifications de cet appareil.',
      'publish':
          'Interrompu pendant la publication des modifications de cet appareil.',
      'createStore': 'Interrompu pendant la création de l’espace.',
      'other': 'Interrompu en cours de route.',
    });
    return '$_temp0';
  }

  @override
  String settingsSyncFailureStatusCode(int code) {
    return 'Code d’état du serveur : $code.';
  }

  @override
  String settingsSyncFailureDetails(String details) {
    return 'Détails : $details';
  }

  @override
  String commonSyncFailed(String explanation) {
    return 'La synchronisation n’est pas allée au bout. $explanation';
  }

  @override
  String settingsSyncNoticeAffected(String records) {
    return 'Concerne : $records';
  }

  @override
  String get settingsSyncNoticeListSeparator => ', ';

  @override
  String get commonListSeparator => ', ';

  @override
  String get commonClauseSeparator => ' ; ';

  @override
  String commonSentencePair(String first, String second) {
    return '$first $second';
  }

  @override
  String settingsSyncNoticeRecordNamed(String kind, String name) {
    return '$kind « $name »';
  }

  @override
  String settingsSyncNoticeRecordNotHere(String kind) {
    return '$kind (pas sur cet appareil)';
  }

  @override
  String settingsSyncNoticeRecordNewerFigures(String kind, String name) {
    return '$kind « $name » (contient des figures que seule une version plus récente peut lire)';
  }

  @override
  String settingsSyncNoticeRecordNotHereNewerFigures(String kind) {
    return '$kind (pas sur cet appareil ; contient des figures que seule une version plus récente peut lire)';
  }

  @override
  String settingsSyncNoticeAffectedMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'et $count de plus',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeFromDevices(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Provenant de $count autres appareils.',
      one: 'Provenant d’un autre appareil.',
      zero: 'Provenant de $count autres appareils.',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncDevicesFailedBecause(String explanation) {
    return 'Impossible de charger la liste des appareils. $explanation';
  }

  @override
  String settingsSyncAdminFailedBecause(String message, String explanation) {
    return '$message $explanation';
  }

  @override
  String get settingsSyncStatusStaleStore =>
      'Cet espace a été remplacé par un autre appareil depuis votre dernière synchronisation. La prochaine synchronisation rejoindra le nouveau.';

  @override
  String get settingsSyncStatusStoreUnavailable =>
      'Cet espace a peut-être expiré par inactivité ou a été supprimé.';

  @override
  String get settingsSyncStatusStoreNotFound =>
      'Aucun espace ne correspond à cette phrase de synchronisation. Vérifiez-la sur votre autre appareil.';

  @override
  String get settingsSyncStatusPaused =>
      'La synchronisation est en pause car l’espace utilisé par cet appareil n’existe plus. Appuyez sur « Synchroniser maintenant » pour décider à nouveau.';

  @override
  String get settingsSyncNoticeDivergence =>
      'Certains éléments ont été modifiés sur deux appareils au même instant et restent différents. S’ils figurent dans Décisions de synchronisation, faites votre choix là ; sinon, modifiez l’un d’eux pour trancher.';

  @override
  String get syncConflictTitle => 'Choisissez la version à conserver';

  @override
  String get syncConflictIntro =>
      'Ces éléments ont été modifiés sur plusieurs appareils, et l’application ne peut pas savoir quelle modification doit l’emporter. Les deux versions sont conservées jusqu’à votre choix.';

  @override
  String get syncConflictThisDevice => 'Cet appareil';

  @override
  String get syncConflictOtherDevice => 'Un autre appareil';

  @override
  String syncConflictOtherDeviceNumbered(int number) {
    return 'Un autre appareil ($number)';
  }

  @override
  String get syncConflictKeepAllThisDevice => 'Tout conserver de cet appareil';

  @override
  String get syncConflictKeepAllOtherDevice =>
      'Tout conserver de l’autre appareil';

  @override
  String get syncConflictApply => 'Conserver la sélection';

  @override
  String get syncConflictDecideLater => 'Annuler';

  @override
  String get syncConflictShowDifferences => 'Afficher les différences';

  @override
  String syncConflictChangedAt(String when) {
    return 'Modifié le $when';
  }

  @override
  String get syncConflictOnlyHereHeader => 'Uniquement sur cet appareil';

  @override
  String get syncConflictOnlyThereHeader => 'Uniquement sur l’autre appareil';

  @override
  String get syncConflictDifferentHeader => 'Différent sur chaque appareil';

  @override
  String syncConflictSameCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count autres sont identiques sur les deux',
      one: '$count autre est identique sur les deux',
    );
    return '$_temp0';
  }

  @override
  String syncConflictSummaryOnlyHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count uniquement sur cet appareil',
      one: '$count uniquement sur cet appareil',
    );
    return '$_temp0';
  }

  @override
  String syncConflictSummaryOnlyThere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count uniquement sur l’autre appareil',
      one: '$count uniquement sur l’autre appareil',
    );
    return '$_temp0';
  }

  @override
  String syncConflictSummaryChanged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count différents',
      one: '$count différent',
    );
    return '$_temp0';
  }

  @override
  String syncConflictDiffersInFields(String fields) {
    return 'Diffère par : $fields';
  }

  @override
  String syncConflictComparedWith(String version) {
    return 'Comparé avec $version';
  }

  @override
  String get syncConflictNothingToShow =>
      'Ces versions ne diffèrent que par des détails qui ne sont pas affichés ici.';

  @override
  String get syncConflictFiguresUnreadable =>
      'Les figures ne peuvent pas être comparées ici.';

  @override
  String get syncConflictSlotsReordered =>
      'Les mêmes danses, dans un autre ordre.';

  @override
  String get syncConflictSlotsDetailsDiffer =>
      'Les mêmes danses, avec d’autres détails comme les durées ou les alternatives.';

  @override
  String get syncConflictUnknownItem => 'Absent de cet appareil';

  @override
  String syncConflictVersionLine(String device, String value) {
    return '$device : $value';
  }

  @override
  String syncConflictFieldValue(String field, String value) {
    return '$field : $value';
  }

  @override
  String get syncConflictFieldName => 'Nom';

  @override
  String get syncConflictCombineBoth => 'Combiner les deux';

  @override
  String syncConflictCombineSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Conserve les $count éléments des deux appareils',
      one: 'Conserve l’élément des deux appareils',
      zero: 'Conserve les $count éléments des deux appareils',
    );
    return '$_temp0';
  }

  @override
  String syncConflictCombineOverLimit(int count, int limit) {
    return 'Combinaison impossible : ensemble, cela ferait $count, et cette liste en contient au plus $limit.';
  }

  @override
  String get syncConflictCombineSnippetVersions =>
      'Certaines anciennes formulations de vos extraits seront perdues : ensemble, elles sont plus nombreuses que ce que l’application peut conserver.';

  @override
  String get syncConflictCombinePickEach =>
      'Les deux appareils ont modifié ceux-ci. Pour chacun, choisissez la version à conserver :';

  @override
  String get syncConflictCombineUnavailable =>
      'Ces éléments ne peuvent pas être combinés ; rien n’a été modifié.';

  @override
  String get syncConflictCombineOverLimitError =>
      'Ensemble, cela dépasserait ce que l’application peut conserver ; rien n’a été modifié.';

  @override
  String get syncConflictVersionsChanged =>
      'Certaines de ces versions ont changé, donc rien n’a été enregistré. Vérifiez vos choix et enregistrez à nouveau. Si cela échoue, synchronisez d’abord.';

  @override
  String get syncConflictNotApplied =>
      'Cet appareil n’a pas pu enregistrer l’une des versions choisies, donc rien n’a été enregistré. Elle fait peut-être référence à un élément absent de cet appareil.';

  @override
  String get syncConflictSaved => 'Vos choix sont enregistrés.';

  @override
  String get syncConflictUndo => 'Annuler';

  @override
  String get syncConflictReconsiderIntro =>
      'Choisissez à nouveau entre les versions que vous aviez. Rien ne change tant que vous n’enregistrez pas.';

  @override
  String get syncConflictUndoChanged =>
      'Une version plus récente est arrivée après votre choix ; rien n’a été modifié.';

  @override
  String get syncConflictFieldProvenance => 'Origine';

  @override
  String get syncConflictFieldColour => 'Couleur';

  @override
  String get syncConflictThemeBrightness => 'Clair ou sombre';

  @override
  String syncConflictFigureWalkthrough(String text) {
    return 'déroulé : $text';
  }

  @override
  String syncConflictFigureWording(String text) {
    return 'formulation : $text';
  }

  @override
  String syncConflictFigureDetailsDiffer(String figure) {
    return '$figure (d’autres détails diffèrent)';
  }

  @override
  String get syncConflictLinkInGroup => 'dans le groupe de danses liées';

  @override
  String get syncConflictValueNotSet => 'Non défini';

  @override
  String get syncConflictValueOn => 'Activé';

  @override
  String get syncConflictValueOff => 'Désactivé';

  @override
  String syncConflictValueItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count éléments',
      one: '1 élément',
      zero: 'Aucun',
    );
    return '$_temp0';
  }

  @override
  String syncConflictValueNamesAndMore(String names, int count) {
    return '$names et $count de plus';
  }

  @override
  String get syncConflictNone => 'Il n’y a rien à choisir pour le moment.';

  @override
  String get syncConflictClockWrong =>
      'La date et l’heure de cet appareil semblent incorrectes, votre choix n’a donc pas pu être enregistré. Corrigez la date et l’heure, puis réessayez.';

  @override
  String get syncConflictFailed =>
      'Votre choix n’a pas pu être enregistré. Réessayez.';

  @override
  String get syncSettingActiveCustomTheme => 'Thème personnalisé utilisé';

  @override
  String get syncSettingActiveDialect => 'Dialecte utilisé';

  @override
  String get syncSettingLastCollectionSort =>
      'Tri de la collection (dernier utilisé)';

  @override
  String get syncSettingLastCollectionSortDirection =>
      'Sens du tri de la collection (dernier utilisé)';

  @override
  String get syncSettingLastProgramSort =>
      'Tri des programmes (dernier utilisé)';

  @override
  String get syncSettingLastProgramSortDirection =>
      'Sens du tri des programmes (dernier utilisé)';

  @override
  String get syncSettingDefaultCollectionSortDirection =>
      'Sens du tri de la collection (par défaut)';

  @override
  String get syncSettingDefaultProgramSortDirection =>
      'Sens du tri des programmes (par défaut)';

  @override
  String get syncSettingPerformStageTheme => 'Thème de scène en mode Perform';

  @override
  String settingsSyncConflictsSubtitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count éléments ont été modifiés sur deux appareils et attendent votre choix.',
      one:
          '$count élément a été modifié sur deux appareils et attend votre choix.',
    );
    return '$_temp0';
  }

  @override
  String get settingsSyncConflictsCheckFailed =>
      'Impossible de vérifier les conflits. Réessayez.';

  @override
  String commonSyncNowConflictsTooltip(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Synchroniser maintenant ($count éléments attendent votre choix)',
      one: 'Synchroniser maintenant ($count élément attend votre choix)',
    );
    return '$_temp0';
  }

  @override
  String get settingsSyncNoticeKeptLocalCreation =>
      'Un élément créé sur cet appareil aurait été supprimé par un autre appareil qui ne l’avait jamais vu. Il a été conservé ici à la place.';

  @override
  String get settingsSyncNoticeQuarantinedLocal =>
      'Certains éléments de cet appareil portent une date à laquelle l’application ne peut pas se fier ; ils ne sont donc pas envoyés à vos autres appareils. Vérifiez la date et l’heure de cet appareil, puis modifiez l’un des éléments pour lui donner une date récente.';

  @override
  String get settingsSyncNoticeWithheldUnreadable =>
      'Certaines danses de cet appareil ont des figures ou des airs enregistrés que l’application ne peut pas lire ; elles ne sont donc pas envoyées à vos autres appareils. Rien n’a été supprimé — ouvrez-en une et saisissez à nouveau ses figures ou ses airs pour l’inclure.';

  @override
  String get settingsSyncNoticeTooLarge =>
      'Certains éléments de cet appareil sont trop volumineux pour être synchronisés ; vos autres appareils n’ont donc pas votre dernière version de ces éléments, et les modifications faites là-bas n’arrivent pas ici. Ce qui les utilise peut aussi rester en attente. Raccourcissez leurs notes ou d’autres textes longs pour les synchroniser à nouveau. Si vous avez supprimé une danse ou un programme, supprimez l’élément définitivement.';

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

    return 'Certains éléments de cet appareil contiennent un texte trop long pour être synchronisé, ou qui ressemble à une image ou à un fichier enregistré sous forme de texte. Vos autres appareils n’ont peut-être pas votre dernière version de ces éléments, et tout ce qui les utilise peut aussi attendre. Raccourcissez les noms et autres textes courts à $shortString caractères, les notes à $longString et les liens web à $linkString, et supprimez toute suite de plus de $runString lettres et chiffres sans espace. Si vous avez supprimé une danse ou un programme, supprimez-le définitivement.';
  }

  @override
  String get settingsSyncNoticeSkippedRecord =>
      'Certaines fiches provenant d’un autre appareil n’ont pas pu être utilisées et ont été ignorées. Vérifiez que vos autres appareils utilisent la même version de l’application, puis synchronisez à nouveau.';

  @override
  String get settingsSyncNoticeClock =>
      'L’horloge d’un autre appareil semble très éloignée de celle-ci. Vérifiez la date et l’heure de vos appareils : la synchronisation s’en sert pour déterminer quelle modification est la plus récente.';

  @override
  String get settingsSyncNoticeDeferredInbound =>
      'Une mise à jour venant d’un autre appareil est arrivée pendant que vous modifiiez la même fiche ; elle n’a donc pas été appliquée. La prochaine synchronisation la reprendra.';

  @override
  String settingsSyncNoticePeerNotTaking(int count, String tag) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'L’appareil $tag se synchronise mais n’accepte pas $count modifications de cet appareil. Elles sont en sécurité ici. L’autre appareil a peut-être besoin d’une mise à jour de l’application, ou la date et l’heure de cet appareil-ci sont peut-être fausses.',
      one:
          'L’appareil $tag se synchronise mais n’accepte pas $count modification de cet appareil. Elle est en sécurité ici. L’autre appareil a peut-être besoin d’une mise à jour de l’application, ou la date et l’heure de cet appareil-ci sont peut-être fausses.',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeAwaitingDevice(String tag) {
    return 'Certains nouveaux types de données sur cet appareil commenceront à se synchroniser dès que l’appareil $tag sera mis à jour vers la dernière version de l’application ou retiré de « Autres appareils ». Ces données sont en sécurité ici.';
  }

  @override
  String get settingsSyncNoticeNeedsYou => 'Action requise';

  @override
  String get settingsSyncNoticeSeeDevices => 'Voir les autres appareils';

  @override
  String get settingsSyncNotBackup =>
      'La synchronisation n’est pas une sauvegarde. Un espace inutilisé pendant 30 jours est supprimé : continuez à faire des sauvegardes de fichiers.';

  @override
  String get settingsSyncExpiryWarning =>
      'Cet espace n’a pas été synchronisé depuis un moment et sera supprimé après 30 jours sans utilisation. Ouvrez l’application sur un appareil connecté et synchronisez pour le conserver.';

  @override
  String get settingsSyncNowTitle => 'Synchroniser maintenant';

  @override
  String get settingsSyncDisconnectTitle => 'Déconnecter cet appareil';

  @override
  String get settingsSyncDisconnectSubtitle =>
      'Arrêter la synchronisation ici. Votre bibliothèque reste telle quelle, ici et sur vos autres appareils.';

  @override
  String get settingsSyncDisconnectConfirmTitle => 'Déconnecter cet appareil ?';

  @override
  String get settingsSyncDisconnectConfirmBody =>
      'Cet appareil arrêtera de se synchroniser et oubliera sa phrase de synchronisation. Votre bibliothèque sur cet appareil reste telle quelle, de même que sur vos autres appareils. La déconnexion retire cet appareil de l’espace de synchronisation si vos autres appareils ont déjà tout ce qui vient de lui. Sinon, il reste listé dans « Autres appareils » jusqu’à ce que vous l’y retiriez. Pour vous reconnecter plus tard, vous aurez besoin de la phrase : assurez-vous de l’avoir.';

  @override
  String get settingsSyncDisconnectConfirmAction => 'Déconnecter';

  @override
  String get settingsSyncDisconnectFailed =>
      'Impossible de déconnecter cet appareil. Il est toujours connecté ; réessayez.';

  @override
  String get settingsSyncDevicesTitle => 'Autres appareils';

  @override
  String get settingsSyncDevicesSubtitle =>
      'Voyez ce qui est connecté à cet espace, et retirez un appareil que vous n’utilisez plus.';

  @override
  String get settingsSyncDevicesScreenTitle => 'Autres appareils';

  @override
  String get settingsSyncDevicesCaution =>
      'Chaque appareil invente son propre identifiant aléatoire, et un nouveau à chaque connexion : les appareils sont donc présentés ici par un court tag tiré de cet identifiant, et non par un nom. Cet appareil n’est pas listé ; son propre tag figure ci-dessous pour que vous puissiez le retrouver sur vos autres appareils. Si vous ne savez pas lequel retirer, vous pouvez sans risque le laisser : un appareil retiré peut se reconnecter avec la phrase de synchronisation.';

  @override
  String settingsSyncDevicesThisDevice(String tag) {
    return 'Cet appareil : $tag';
  }

  @override
  String settingsSyncDeviceTag(String tag) {
    return 'Appareil $tag';
  }

  @override
  String get settingsSyncDeviceLastSharedToday =>
      'Dernières modifications partagées aujourd’hui';

  @override
  String settingsSyncDeviceLastSharedDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Dernières modifications partagées il y a $count jours',
      one: 'Dernières modifications partagées hier',
      zero: 'Dernières modifications partagées il y a $count jours',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncDeviceLastSharedWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Dernières modifications partagées il y a environ $count semaines',
      one: 'Dernières modifications partagées il y a environ une semaine',
      zero: 'Dernières modifications partagées il y a environ $count semaines',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncDeviceWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count modifications de cet appareil l’attendent encore.',
      one: '$count modification de cet appareil l’attend encore.',
    );
    return '$_temp0';
  }

  @override
  String get settingsSyncDevicesEmptyTitle =>
      'Aucun autre appareil pour l’instant';

  @override
  String get settingsSyncDevicesEmptyBody =>
      'Les autres appareils connectés à cet espace apparaîtront ici.';

  @override
  String get settingsSyncDevicesFailed =>
      'Impossible de charger la liste des appareils. Vérifiez votre connexion et réessayez.';

  @override
  String get settingsSyncDevicesStoreMissing =>
      'Cet espace n’est plus sur le serveur : il n’y a aucun appareil à afficher.';

  @override
  String get settingsSyncDevicesRetry => 'Réessayer';

  @override
  String get settingsSyncDeviceRemoveTooltip => 'Retirer cet appareil';

  @override
  String get settingsSyncDeviceRemoveTitle => 'Retirer cet appareil ?';

  @override
  String get settingsSyncDeviceRemoveBody =>
      'L’espace abandonne la liste de ce que cet appareil a partagé et libère la place qu’il occupait. Rien n’est supprimé sur cet appareil, et rien n’est supprimé sur le vôtre. C’est prévu pour un appareil vraiment disparu : le retirer ne le déconnecte pas, donc un appareil encore en service republiera sa liste à sa prochaine synchronisation, et n’importe quel appareil peut se reconnecter avec la phrase de synchronisation.';

  @override
  String get settingsSyncDeviceRemoveAction => 'Retirer';

  @override
  String get settingsSyncDeviceRemoveFailed =>
      'Impossible de retirer cet appareil. Il est toujours connecté ; réessayez.';

  @override
  String get settingsSyncWipeTitle =>
      'Déconnecter tous les appareils et supprimer l’espace';

  @override
  String get settingsSyncWipeSubtitle =>
      'Supprimer tout ce que contient cet espace, pour tous les appareils à la fois. Cette action est irréversible.';

  @override
  String get settingsSyncWipeConfirmTitle =>
      'Supprimer cet espace du serveur ?';

  @override
  String get settingsSyncWipeConfirmBody =>
      'Tout ce que contient l’espace est supprimé du serveur, pour tous les appareils à la fois. Cette action est irréversible. Votre bibliothèque reste sur cet appareil et sur chacun de vos autres appareils, mais tout ce qui n’avait jamais atteint un autre appareil que par la synchronisation n’arrivera pas ici. Cet appareil se déconnecte et oublie sa phrase de synchronisation ; vos autres appareils constateront que l’espace a disparu à leur prochaine synchronisation et proposeront de configurer une nouvelle phrase. Utilisez cette option si vous voulez cesser d’utiliser l’adresse de cet espace : c’est la seule façon de supprimer immédiatement ce qu’il contient. Pour continuer à synchroniser, configurez une nouvelle phrase sur chaque appareil : se reconnecter avec l’ancienne recrée un nouvel espace à la même adresse.';

  @override
  String get settingsSyncWipeConfirmAction => 'Supprimer l’espace';

  @override
  String get settingsSyncWipeFailed =>
      'Impossible de supprimer l’espace, ou impossible de confirmer sa suppression. Cet appareil est toujours connecté. Vérifiez vos autres appareils avant de réessayer.';

  @override
  String get settingsSyncWipeDetachFailed =>
      'L’espace a été supprimé du serveur, mais cet appareil n’a pas pu s’en déconnecter. L’espace a disparu et ne peut pas être récupéré. Utilisez « Déconnecter cet appareil » pour terminer.';

  @override
  String get settingsSyncWipeDetachFailedTitle =>
      'Espace supprimé, cet appareil toujours connecté';

  @override
  String get settingsSyncMeteredRouted =>
      'Vous utilisez les données mobiles et « Synchroniser uniquement en Wi-Fi » est activé. Désactivez ce paramètre ci-dessous pour synchroniser maintenant.';

  @override
  String get settingsSyncOffline =>
      'Pas de connexion pour le moment. La synchronisation aura lieu à la prochaine occasion.';

  @override
  String get settingsSyncNotPairedNow =>
      'Connectez un espace de synchronisation avant de synchroniser.';

  @override
  String get commonSyncNowTooltip => 'Synchroniser maintenant';

  @override
  String get commonSyncMeteredBlocked =>
      'Vous utilisez les données mobiles et « Synchroniser uniquement en Wi-Fi » est activé pour cet appareil.';

  @override
  String get commonSyncSettings => 'Paramètres de synchronisation';

  @override
  String get settingsSyncConnectTitle => 'Connecter';

  @override
  String get settingsSyncPairingTitle =>
      'Connecter la synchronisation des appareils';

  @override
  String get settingsSyncPairingChooseHeading =>
      'Est-ce le premier appareil, ou en ajoutez-vous un autre ?';

  @override
  String get settingsSyncPairingCreateTitle => 'Créer un nouvel espace';

  @override
  String get settingsSyncPairingCreateSubtitle =>
      'Repartir de zéro. Vous obtiendrez une phrase à lire à vos autres appareils.';

  @override
  String get settingsSyncPairingConnectTitle =>
      'Se connecter à un espace existant';

  @override
  String get settingsSyncPairingConnectSubtitle =>
      'Saisissez la phrase affichée sur l’appareil déjà configuré.';

  @override
  String get settingsSyncPairingYourPhrase => 'Votre phrase de synchronisation';

  @override
  String get settingsSyncPairingYourPhraseHelper =>
      'Quatre mots séparés par des traits d’union. Gardez la phrase générée ou saisissez la vôtre.';

  @override
  String get settingsSyncPairingRegenerate => 'Générer une autre phrase';

  @override
  String get settingsSyncPairingPersonalInfoTitle =>
      'Ne mettez pas d’informations personnelles dans la phrase';

  @override
  String get settingsSyncPairingPersonalInfoBody =>
      'Si vous saisissez votre propre phrase, n’y mettez ni noms, ni adresses, ni dates de naissance, ni quoi que ce soit d’autre vous concernant. La phrase part vers le serveur à chaque requête et elle est lue à voix haute ou saisie sur chaque appareil que vous connectez : considérez-la comme ce qui est écrit sur le dessus d’un carton, pas comme un endroit où mettre des informations privées.';

  @override
  String get settingsSyncPairingWeakPhraseTitle =>
      'Cette phrase peut être facile à deviner';

  @override
  String get settingsSyncPairingWeakPhraseBody =>
      'Quiconque la devine peut lire et modifier tout ce que vous synchronisez. Une phrase générée est bien plus difficile à deviner. Vous pouvez tout de même utiliser celle-ci.';

  @override
  String get settingsSyncPairingEnterPhrase => 'Phrase de synchronisation';

  @override
  String get settingsSyncPairingEnterPhraseHint => 'mot-mot-mot-mot';

  @override
  String get settingsSyncPairingEndpointLabel => 'Serveur';

  @override
  String get settingsSyncPairingEndpointHelper =>
      'Laissez cette adresse telle quelle, sauf si vous utilisez votre propre serveur de synchronisation.';

  @override
  String get settingsSyncPairingInvalidPhrase =>
      'Cela ne ressemble pas à une phrase de synchronisation complète.';

  @override
  String get settingsSyncPairingInvalidEndpoint =>
      'Cette adresse de serveur n’est pas valide. Utilisez une adresse https:// sans nom d’utilisateur, ni partie ? ou # (http:// simple n’est accepté que pour localhost ou 127.0.0.1).';

  @override
  String get settingsSyncPairingNotFound =>
      'Aucun espace ne correspond à cette phrase. Vérifiez-la sur l’autre appareil et réessayez.';

  @override
  String get settingsSyncPairingAlreadyInUse =>
      'Cette phrase est déjà utilisée par un autre espace. Générez-en une autre.';

  @override
  String settingsSyncPairingCustomEndpointTitle(String host) {
    return 'Serveur personnalisé : $host';
  }

  @override
  String get settingsSyncPairingCustomEndpointBody =>
      'Ce n’est pas le serveur de synchronisation par défaut. Quiconque l’exploite peut lire, modifier et supprimer tout ce que vous synchronisez ; n’utilisez donc qu’un serveur de confiance.';

  @override
  String get settingsSyncPairingSharingTitle =>
      'Le partage n’est pas une collaboration';

  @override
  String get settingsSyncPairingSharingBody =>
      'Une deuxième personne peut utiliser la même phrase sur son appareil. Si vous modifiez tous les deux la même danse ou le même programme en même temps, une modification écrase silencieusement l’autre — il n’y a ni avertissement ni moyen de les combiner.';

  @override
  String get settingsSyncPairingNewerDataTitle =>
      'Chaque appareil doit avoir une application à jour';

  @override
  String get settingsSyncPairingNewerDataBody =>
      'Cette version synchronise certains éléments que les versions antérieures de l’application ne peuvent pas lire. Mettez à jour chaque appareil avant de le connecter : un appareil sous une version antérieure risque de ne pas pouvoir se connecter. Tant que tous les appareils connectés ne sont pas à jour, ces éléments ne sont pas envoyés à vos autres appareils.';

  @override
  String get settingsSyncPairingBearerTitle =>
      'Quiconque a cette phrase peut ouvrir votre bibliothèque';

  @override
  String get settingsSyncPairingBearerBody =>
      'La phrase est l’endroit où se trouve votre bibliothèque partagée, pas un mot de passe placé devant : il n’y a rien où se connecter. Toute personne à qui vous la donnez, et toute personne qui tombe simplement dessus, peut ouvrir cette bibliothèque depuis son propre appareil : lire tout ce que vous synchronisez, en modifier ou en supprimer n’importe quelle partie partout où elle est arrivée, et supprimer toute la bibliothèque du serveur. Il n’existe pas de version d’une phrase qui en permette moins.';

  @override
  String get settingsSyncPairingCredentialTitle =>
      'Il n’existe aucune copie de cette phrase, et elle ne se reprend pas';

  @override
  String get settingsSyncPairingCredentialBody =>
      'Rien d’autre nulle part ne connaît cette phrase : si vous la perdez, la bibliothèque reste là où elle est et plus personne ne peut l’atteindre. Dire la phrase à quelqu’un ne se défait pas non plus. Faire passer vos appareils à une nouvelle phrase ne fait que commencer une deuxième bibliothèque ailleurs : la première est toujours là, et quiconque a gardé l’ancienne phrase peut encore l’ouvrir et la modifier. Seule la suppression de l’espace la retire immédiatement.';

  @override
  String get settingsSyncPairingBackupOfferTitle =>
      'Sauvegarder votre bibliothèque d’abord ?';

  @override
  String get settingsSyncPairingBackupOfferBody =>
      'C’est facultatif et uniquement pour votre propre sécurité — la connexion elle-même ne sauvegarde rien.';

  @override
  String get settingsSyncPairingBackupOfferAccept => 'Sauvegarder maintenant';

  @override
  String get settingsSyncPairingBackupOfferSkip => 'Pas maintenant';

  @override
  String get settingsSyncPairingContinue => 'Continuer';

  @override
  String get settingsSyncPairingComplete => 'Connecté';

  @override
  String get settingsSyncPairingCompleteBody =>
      'Votre bibliothèque est connectée, et la première synchronisation est terminée.';

  @override
  String get settingsSyncPairingCompleteFailed =>
      'Votre bibliothèque est connectée, mais la première synchronisation n’est pas allée au bout. Elle réessaiera d’elle-même.';

  @override
  String get settingsSyncPairingCompleteMetered =>
      'Votre bibliothèque est connectée. La première synchronisation attend le Wi-Fi, car « Synchroniser uniquement en Wi-Fi » est activé.';

  @override
  String get settingsSyncPairingCompleteOffline =>
      'Votre bibliothèque est connectée. La première synchronisation aura lieu dès que vous serez de nouveau en ligne.';

  @override
  String get settingsSyncPairingCompletePending =>
      'Votre bibliothèque est connectée. La première synchronisation n’a pas encore eu lieu ; elle se fera à la prochaine synchronisation de cet appareil.';

  @override
  String get settingsSyncReplacementTitle => 'Cet espace n’existe plus';

  @override
  String get settingsSyncReplacementBody =>
      'L’espace avec lequel cet appareil se synchronisait n’existe plus. Il a peut-être expiré par inactivité, ou il a peut-être été supprimé. Pour cesser d’utiliser l’adresse de cet espace, configurez une nouvelle phrase : cet appareil se déconnecte, puis vous créez un nouvel espace ou vous vous connectez à un espace configuré sur un autre appareil. Faites-le sur chacun de vos appareils. « Se reconnecter » crée au contraire un nouvel espace à la même adresse, avec la même phrase, et y envoie toute votre bibliothèque ; si un autre appareil l’a déjà fait, cet appareil rejoint cet espace.';

  @override
  String get settingsSyncReplacementConfirm => 'Se reconnecter';

  @override
  String get settingsSyncReplacementNewPhrase =>
      'Configurer avec une nouvelle phrase';

  @override
  String get settingsSyncReplacementCancel => 'Pas maintenant';

  @override
  String get settingsSyncReplacementFailed =>
      'La dernière tentative de reconnexion n’a pas abouti. Vous pouvez réessayer, ou choisir « Pas maintenant » et décider plus tard.';

  @override
  String get settingsAboutTitle => 'À propos';

  @override
  String get commonSystemDefault => 'Réglage du système';

  @override
  String get settingsRegionalFormatsHeader => 'Formats';

  @override
  String get settingsRegionalLanguageHeader => 'Langue';

  @override
  String get settingsDateFormatTitle => 'Format de date';

  @override
  String settingsDateFormatSubtitle(String example) {
    return 'Affichage des dates d’événements du programme. Exemple : $example';
  }

  @override
  String get settingsDateFormatYmd => 'Année-mois-jour (2026-07-15)';

  @override
  String get settingsDateFormatDmy => 'Jour/mois/année (15/07/2026)';

  @override
  String get settingsDateFormatMdy => 'Mois/jour/année (07/15/2026)';

  @override
  String get settingsDateFormatCustom => 'Personnalisé…';

  @override
  String get settingsDateFormatCustomPatternLabel =>
      'Format de date personnalisé';

  @override
  String get settingsDateFormatCustomPatternHint => 'MM.DD.YY';

  @override
  String get settingsDateFormatCustomLegend =>
      'Jetons : yyyy ou yy = année, MM = mois (MMM = nom abrégé, MMMM = nom complet), d ou dd = jour. Séparateurs : - / . , ou espace.';

  @override
  String get settingsDateFormatCustomInvalid =>
      'Format non reconnu — utilisation du format système par défaut jusqu’à correction.';

  @override
  String get settingsFirstDayOfWeekTitle => 'Premier jour de la semaine';

  @override
  String get settingsFirstDayOfWeekSubtitle =>
      'Jour de début de la semaine dans les vues de date propres à l’application, comme le bandeau « cette semaine » de la liste des programmes.';

  @override
  String get settingsFirstDayOfWeekSunday => 'Dimanche';

  @override
  String get settingsFirstDayOfWeekMonday => 'Lundi';

  @override
  String get settingsFirstDayOfWeekSaturday => 'Samedi';

  @override
  String get settingsAppLanguageTitle => 'Langue de l’application';

  @override
  String get settingsAppLanguageSubtitle =>
      'Choisissez la langue de l’interface de l’application.';

  @override
  String get settingsTranslationFeedbackTitle => 'Corriger une traduction';

  @override
  String get settingsTranslationFeedbackSubtitle =>
      'Les traductions sont générées automatiquement ; certaines formulations peuvent donc être incorrectes. Ouvre un formulaire sur GitHub.';

  @override
  String get settingsAboutHelpHeader => 'Aide';

  @override
  String get settingsAboutUserGuideTitle => 'Guide d’utilisation';

  @override
  String get settingsAboutUserGuideSubtitle =>
      'Consultez les guides intégrés : démarrage, dialectes, imports et plus encore. Fonctionne hors connexion.';

  @override
  String get settingsAboutLicenseHeader => 'Licence';

  @override
  String get settingsAboutLicenseBody =>
      'Caller\'s Compendium est un logiciel libre, publié sous la GNU Affero General Public License, version 3 (AGPL-3.0-only). Vous êtes libre de l’utiliser, de l’étudier, de le partager et de le modifier selon les termes de cette licence. Comme l’AGPL l’exige, le code source complet correspondant est proposé à toute personne utilisant l’application.';

  @override
  String get settingsAboutViewSourceTitle => 'Voir le code source sur GitHub';

  @override
  String get settingsAboutFontsHeader => 'Polices';

  @override
  String get settingsAboutFontsBody =>
      'Cette application inclut les polices suivantes, chacune sous la licence indiquée avec elle. Les textes de licence complets sont disponibles sous « Voir les licences » ci-dessous.';

  @override
  String get settingsAboutFontFrauncesSubtitle =>
      'SIL Open Font License 1.1 · © The Fraunces Project Authors — affichage et titres';

  @override
  String get settingsAboutFontAtkinsonSubtitle =>
      'SIL Open Font License 1.1 · © Braille Institute of America, Inc. — texte courant, interface et mode Perform';

  @override
  String get settingsAboutFontRobotoSubtitle =>
      'SIL Open Font License 1.1 · © The Roboto Project Authors — police de secours';

  @override
  String get settingsAboutFontDejaVuSubtitle =>
      'Licence Bitstream Vera · © Bitstream, Inc. et Tavmjong Bah — schémas';

  @override
  String get settingsAboutThemesHeader => 'Thèmes';

  @override
  String get settingsAboutThemesBody =>
      'Plusieurs thèmes de couleur optionnels s’inspirent de palettes d’éditeurs de code populaires : One Dark, Dracula, Nord, Tokyo Night, Gruvbox et Catppuccin entre autres — revisitées et ajustées en contraste pour cette application. Les noms des thèmes servent uniquement à créditer cette inspiration.';

  @override
  String get settingsAboutDanceDataHeader => 'Données de danses';

  @override
  String get settingsAboutDanceDataBody =>
      'Les données de danse s’appuient, avec gratitude, sur The Caller\'s Box (Chris Page et Michael Dyck), dont la collection est publiée sous licence Creative Commons Attribution-NonCommercial (CC BY-NC).';

  @override
  String get settingsAboutLicensesHeader => 'Licences';

  @override
  String get settingsAboutViewLicensesTitle => 'Voir les licences';

  @override
  String get settingsAboutViewLicensesSubtitle =>
      'Textes complets des licences open source, y compris les polices incluses.';

  @override
  String get settingsAboutLegalese =>
      '© Les contributeurs de Caller\'s Compendium. Publié sous AGPL-3.0-only.';

  @override
  String get settingsAboutTagline => 'La boîte du caller, au creux de la main';

  @override
  String settingsAboutVersion(String version, String codename) {
    return 'Version $version, « $codename »';
  }

  @override
  String settingsAboutVersionLine(
    String appName,
    String codename,
    String license,
  ) {
    return '$appName · « $codename » · $license';
  }

  @override
  String get settingsUpdatesHeader => 'Mises à jour';

  @override
  String get settingsUpdatesCheckNowTitle => 'Rechercher des mises à jour';

  @override
  String settingsUpdatesStatusIdle(String version) {
    return 'Vous utilisez la version $version.';
  }

  @override
  String get settingsUpdatesStatusChecking => 'Vérification…';

  @override
  String settingsUpdatesStatusNoUpdate(String version) {
    return 'Aucune mise à jour disponible. Vous utilisez la version $version.';
  }

  @override
  String settingsUpdatesStatusCouldNotCheck(String version) {
    return 'Impossible de rechercher des mises à jour pour le moment. Vous utilisez la version $version.';
  }

  @override
  String get settingsUpdatesStatusNewerFormat =>
      'Une version plus récente est disponible sur la page des versions (Releases).';

  @override
  String settingsUpdatesStatusAvailable(String version) {
    return 'La version $version est disponible. Consultez la bannière pour la voir.';
  }

  @override
  String get settingsUpdatesChannelHeader => 'Canal';

  @override
  String get settingsUpdatesBetaTitle => 'Canal bêta';

  @override
  String get settingsUpdatesBetaSubtitle =>
      'Recevoir les mises à jour bêta préliminaires. Désactivé : versions stables uniquement.';

  @override
  String get settingsUpdatesAutoHeader => 'Vérifications automatiques';

  @override
  String get settingsUpdatesAutoTitle => 'Vérifier automatiquement';

  @override
  String get settingsUpdatesAutoSubtitle =>
      'Vérifie la disponibilité d’une nouvelle version en arrière-plan au démarrage. Désactivé par défaut.';

  @override
  String get settingsUpdatesAutoStoreSubtitle =>
      'Rechercher en arrière-plan, au démarrage de l’application, une date de fin de prise en charge de cette version. Désactivé par défaut.';

  @override
  String get settingsUpdatesPrivacyNote =>
      'La vérification des mises à jour télécharge uniquement un petit fichier de version via HTTPS — aucune donnée vous concernant, concernant votre appareil ou votre utilisation n’est jamais envoyée. Rien n’est téléchargé ni installé automatiquement : vous choisissez quand télécharger une mise à jour, celle-ci est vérifiée avant d’être ouverte, et votre programme d’installation système effectue l’installation.';

  @override
  String get settingsUpdatesDownloadingTitle =>
      'Téléchargement de la mise à jour';

  @override
  String get settingsUpdatesDownloadingIndeterminate => 'Téléchargement…';

  @override
  String settingsUpdatesDownloadingPercent(int percent) {
    return 'Téléchargement… $percent %';
  }

  @override
  String get settingsUpdatesVerifyingTitle => 'Vérification du téléchargement';

  @override
  String get settingsUpdatesVerifyingSubtitle =>
      'Vérification que le téléchargement est complet et intact…';

  @override
  String get settingsUpdatesHandoffTitle =>
      'Préparation du programme d’installation';

  @override
  String get settingsUpdatesHandoffSubtitle =>
      'Transmission de la mise à jour vérifiée à votre système…';

  @override
  String get settingsUpdatesCompletedTitle => 'Mise à jour téléchargée';

  @override
  String get settingsUpdatesCompletedSubtitle =>
      'Suivez les instructions de votre programme d’installation pour terminer la mise à jour.';

  @override
  String get settingsUpdatesCompletedSubtitleRevealed =>
      'Vérifiée et affichée dans votre gestionnaire de fichiers — exécutez le programme d’installation pour terminer la mise à jour.';

  @override
  String get settingsUpdatesMacosReadyTitle => 'Mettre à jour et redémarrer';

  @override
  String get settingsUpdatesMacosReadySubtitle =>
      'Votre mise à jour est prête. Montez l’image disque et fermez l’application afin de pouvoir la remplacer dans Applications.';

  @override
  String get settingsUpdatesStoreTitle =>
      'Les mises à jour viennent de votre boutique d’applications';

  @override
  String get settingsUpdatesStoreSubtitle =>
      'Cette copie a été installée depuis une boutique d’applications, qui se charge donc de la mettre à jour. L’application ne recherche qu’une éventuelle date de fin de prise en charge, jamais de nouvelle version.';

  @override
  String get settingsUpdatesPortableTitle =>
      'Copie portable : téléchargez la nouvelle archive';

  @override
  String get settingsUpdatesPortableSubtitle =>
      'Cette copie s’exécute depuis une archive décompressée ; l’application ne peut donc pas installer la mise à jour à votre place. Téléchargez le nouveau zip ou tar.gz depuis la version publiée et décompressez-le.';

  @override
  String get settingsUpdatesDownloadTitle =>
      'Télécharger et installer la mise à jour';

  @override
  String get settingsUpdatesDownloadError =>
      'Impossible de télécharger la mise à jour. Réessayez.';

  @override
  String settingsUpdatesDownloadSubtitle(String version) {
    return 'Télécharger la version $version, la vérifier, puis ouvrir votre programme d’installation. L’application ne se remplace jamais elle-même directement.';
  }

  @override
  String get settingsDialectHeader => 'Dialectes';

  @override
  String get settingsDialectFormHelper =>
      'Chaque type de danse a ses propres dialectes. Choisissez un type pour voir et configurer ses dialectes.';

  @override
  String get settingsDialectDanceDetailsHeader =>
      'Détails de la danse et abréviations';

  @override
  String get settingsDialectCanonicalFigureTextTitle =>
      'Texte canonique des figures';

  @override
  String get settingsDialectCanonicalFigureTextSubtitle =>
      'Lorsqu’elle est activée, cette option permet aux détails de la danse d’afficher les noms canoniques des rôles et des mouvements, et le sélecteur Canonique est disponible pour les dialectes non canoniques. Désactivée par défaut.';

  @override
  String get settingsDialectCanonicalDiscouragedTermsTitle =>
      'Convertir automatiquement tous les termes déconseillés';

  @override
  String get settingsDialectCanonicalDiscouragedTermsSubtitle =>
      'Lorsqu’elle est activée, cette option utilise une formulation canonique pour les termes déconseillés pris en charge dans les détails des danses, les notes et les exports. Le texte enregistré et les champs de saisie restent inchangés. Activée par défaut.';

  @override
  String get settingsDialectNewButton => 'Nouveau dialecte';

  @override
  String get settingsDialectNewDefaultName => 'Mon dialecte';

  @override
  String get settingsDialectCreateConfirm => 'Créer';

  @override
  String get settingsDialectDuplicateFrom => 'Dupliquer depuis…';

  @override
  String get settingsDialectDuplicateFromOtherForm =>
      'Dupliquer depuis un autre type…';

  @override
  String get settingsDialectDuplicateFromOtherFormEmpty =>
      'Aucun autre type de danse n’a encore de dialecte à vous.';

  @override
  String get settingsDialectRenameTitle => 'Renommer le dialecte';

  @override
  String get settingsDialectRename => 'Renommer';

  @override
  String get settingsDialectEditTerms => 'Modifier les termes';

  @override
  String get settingsDialectDuplicateToCustomize =>
      'Dupliquer pour personnaliser';

  @override
  String settingsDialectEditConflictSnack(String name) {
    return '« $name » a été renommé ou supprimé pendant votre modification ; vos changements n’ont pas été enregistrés.';
  }

  @override
  String get settingsDialectActionsTooltip => 'Actions du dialecte';

  @override
  String get settingsDialectPresetBadge => 'Prédéfini';

  @override
  String get settingsDialectNameLabel => 'Nom';

  @override
  String get settingsAppearanceThemeHeader => 'Thème';

  @override
  String get settingsAppearanceCustomThemesHeader => 'Thèmes personnalisés';

  @override
  String get appThemeGroupSystem => 'Système';

  @override
  String get appThemeGroupDefault => 'Par défaut';

  @override
  String get appThemeGroupLight => 'Clair';

  @override
  String get appThemeGroupDark => 'Sombre';

  @override
  String get themeScreenSearchHint => 'Rechercher des thèmes…';

  @override
  String get themeScreenClearSearchTooltip => 'Effacer la recherche';

  @override
  String get themeScreenNoMatches =>
      'Aucun thème ne correspond à votre recherche.';

  @override
  String themeScreenResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count thèmes',
      one: '$count thème',
    );
    return '$_temp0';
  }

  @override
  String get themeScreenNewCustomTheme => 'Thème personnalisé';

  @override
  String get themeScreenNewCustomThemeSemantic => 'Nouveau thème personnalisé';

  @override
  String get appThemeKeywordRed => 'rouge, cramoisi, écarlate, corail';

  @override
  String get appThemeKeywordOrange => 'orange, ambre, cuivre';

  @override
  String get appThemeKeywordYellow => 'jaune, or, doré, moutarde';

  @override
  String get appThemeKeywordGreen => 'vert, sauge, olive, forêt';

  @override
  String get appThemeKeywordTeal => 'sarcelle, cyan, turquoise, aqua, menthe';

  @override
  String get appThemeKeywordBlue => 'bleu, marine, azur, ciel';

  @override
  String get appThemeKeywordPurple => 'violet, pourpre, lilas, lavande, mauve';

  @override
  String get appThemeKeywordPink => 'rose, magenta, fuchsia';

  @override
  String get appThemeKeywordBrown => 'marron, brun, beige, crème, sépia';

  @override
  String get appThemeKeywordGrey => 'gris, anthracite, ardoise, argent';

  @override
  String get appThemeKeywordWarm => 'chaud, chaleureux, terreux';

  @override
  String get appThemeKeywordCool => 'froid, frais, glacé, arctique, givré';

  @override
  String get appThemeKeywordPastel => 'pastel, doux, bonbon';

  @override
  String get appThemeKeywordVivid => 'vif, éclatant, saturé, néon, intense';

  @override
  String get appThemeKeywordMuted => 'sourd, atténué, calme, discret';

  @override
  String get appThemeKeywordRetro => 'rétro, vintage, classique';

  @override
  String get appThemeKeywordAccessible => 'accessible, lisible, contraste';

  @override
  String get appThemeKeywordAutomatic => 'automatique, auto, appareil, suivre';

  @override
  String get appThemeLabelSystem => 'Système';

  @override
  String get appThemeLabelLight => 'Clair';

  @override
  String get appThemeLabelDark => 'Sombre';

  @override
  String get appThemeLabelSoftDark => 'Sombre doux';

  @override
  String get appThemeLabelHighContrast => 'Contraste élevé';

  @override
  String get appThemeDescriptionSystem =>
      'Suit le réglage clair/sombre de l’appareil';

  @override
  String get appThemeDescriptionLight => 'Palette claire et chaleureuse';

  @override
  String get appThemeDescriptionDark => 'Palette sombre et chaleureuse';

  @override
  String get appThemeDescriptionSoftDark =>
      'Sombre chaleureux sur un fond plus doux et plus clair';

  @override
  String get appThemeDescriptionHighContrast =>
      'Contraste maximal pour les pièces sombres et la basse vision';

  @override
  String get appThemeDescriptionBlulocoLight =>
      'Fond neutre et froid, net, avec des tons de joyau éclatants';

  @override
  String get appThemeDescriptionOneDarkPro =>
      'One Dark Pro, le thème d’éditeur très apprécié';

  @override
  String get appThemeDescriptionMonokai =>
      'One Monokai — syntaxe Monokai sur fond anthracite';

  @override
  String get appThemeDescriptionNoctis =>
      'La nuit Noctis originale, d’un bleu-vert profond';

  @override
  String get appThemeDescriptionGithubLight =>
      'Le clair neutre et net de GitHub';

  @override
  String get appThemeDescriptionCatppuccinLatte =>
      'Clair pastel doux, favori de la communauté';

  @override
  String get appThemeDescriptionGruvboxLight =>
      'Crème rétro chaleureuse et tons terreux';

  @override
  String get appThemeDescriptionEverforestLight =>
      'Vert doux, reposant pour les yeux';

  @override
  String get appThemeDescriptionRosePineDawn =>
      'Rose et iris atténués sur papier chaud';

  @override
  String get appThemeDescriptionAyuLight =>
      'Clair lumineux et minimal avec des accents ambrés';

  @override
  String get appThemeDescriptionTokyoNightLight =>
      'Lumière du jour indigo nette, le jour de Tokyo Night';

  @override
  String get appThemeDescriptionNordLight =>
      'Neutres arctiques froids, tempête de neige';

  @override
  String get appThemeDescriptionKanagawaLotus =>
      'Papier sumi-e chaleureux avec des accents d’encre';

  @override
  String get appThemeDescriptionDracula =>
      'Le grand classique : violet sur anthracite';

  @override
  String get appThemeDescriptionNord => 'Bleus arctiques froids, discrets';

  @override
  String get appThemeDescriptionTokyoNight =>
      'Palette indigo néon d’une ville la nuit';

  @override
  String get appThemeDescriptionGruvboxDark =>
      'Ambre rétro chaleureux sur anthracite';

  @override
  String get appThemeDescriptionCatppuccinMocha =>
      'Sombre pastel cosy, favori de la communauté';

  @override
  String get appThemeDescriptionGithubDark => 'Le sombre neutre de GitHub';

  @override
  String get appThemeDescriptionEverforestDark =>
      'Vert forêt doux, peu fatigant';

  @override
  String get appThemeDescriptionRosePine =>
      'Rose et iris atténués dans le noir';

  @override
  String get appThemeDescriptionAyuMirage =>
      'Ardoise douce avec des accents ambrés';

  @override
  String get appThemeDescriptionCutiePro =>
      'Pastel sombre et ludique, dominante rose';

  @override
  String get appThemeDescriptionPinkAsHeck =>
      'Rose vif sans complexe sur fond baie';

  @override
  String get appThemeDescriptionVitesseLight =>
      'Sauge, bleu-vert et rose modernes et atténués';

  @override
  String get appThemeDescriptionZenburn =>
      'Le grand classique : gris chaud à faible contraste';

  @override
  String get appThemeDescriptionShadesOfPurple =>
      'Or éclatant sur indigo profond';

  @override
  String get appThemeDescriptionCatppuccinFrappe =>
      'Catppuccin pastel gris-bleu plus clair';

  @override
  String get appThemeDescriptionSynthwave84 => 'Néon lumineux sur violet rétro';

  @override
  String get appThemeDescriptionNoctisLilac =>
      'Lumière du jour lilas douce de Noctis';

  @override
  String get themeEditorGroupPrimary => 'Primaire';

  @override
  String get themeEditorGroupSecondary => 'Secondaire';

  @override
  String get themeEditorGroupTertiary => 'Tertiaire';

  @override
  String get themeEditorGroupError => 'Erreur';

  @override
  String get themeEditorGroupSurfaceText => 'Surface et texte';

  @override
  String get themeEditorGroupSurfaceContainers => 'Conteneurs de surface';

  @override
  String get themeEditorGroupOutlineEffects => 'Contour et effets';

  @override
  String get themeEditorRolePrimary => 'Primaire';

  @override
  String get themeEditorRoleOnPrimary => 'Sur primaire';

  @override
  String get themeEditorRolePrimaryContainer => 'Conteneur primaire';

  @override
  String get themeEditorRoleOnPrimaryContainer => 'Sur conteneur primaire';

  @override
  String get themeEditorRoleSecondary => 'Secondaire';

  @override
  String get themeEditorRoleOnSecondary => 'Sur secondaire';

  @override
  String get themeEditorRoleSecondaryContainer => 'Conteneur secondaire';

  @override
  String get themeEditorRoleOnSecondaryContainer => 'Sur conteneur secondaire';

  @override
  String get themeEditorRoleTertiary => 'Tertiaire';

  @override
  String get themeEditorRoleOnTertiary => 'Sur tertiaire';

  @override
  String get themeEditorRoleTertiaryContainer => 'Conteneur tertiaire';

  @override
  String get themeEditorRoleOnTertiaryContainer => 'Sur conteneur tertiaire';

  @override
  String get themeEditorRoleError => 'Erreur';

  @override
  String get themeEditorRoleOnError => 'Sur erreur';

  @override
  String get themeEditorRoleErrorContainer => 'Conteneur d’erreur';

  @override
  String get themeEditorRoleOnErrorContainer => 'Sur conteneur d’erreur';

  @override
  String get themeEditorRoleSurface => 'Surface';

  @override
  String get themeEditorRoleOnSurface => 'Sur surface';

  @override
  String get themeEditorRoleOnSurfaceVariant => 'Sur variante de surface';

  @override
  String get themeEditorRoleInverseSurface => 'Surface inversée';

  @override
  String get themeEditorRoleOnInverseSurface => 'Sur surface inversée';

  @override
  String get themeEditorRoleInversePrimary => 'Primaire inversée';

  @override
  String get themeEditorRoleSurfaceContainerLowest => 'Conteneur (le plus bas)';

  @override
  String get themeEditorRoleSurfaceContainerLow => 'Conteneur (bas)';

  @override
  String get themeEditorRoleSurfaceContainer => 'Conteneur';

  @override
  String get themeEditorRoleSurfaceContainerHigh => 'Conteneur (élevé)';

  @override
  String get themeEditorRoleSurfaceContainerHighest =>
      'Conteneur (le plus élevé)';

  @override
  String get themeEditorRoleOutline => 'Contour';

  @override
  String get themeEditorRoleOutlineVariant => 'Variante de contour';

  @override
  String get themeEditorRoleSurfaceTint => 'Teinte de surface';

  @override
  String get themeEditorRoleShadow => 'Ombre';

  @override
  String get themeEditorRoleScrim => 'Voile';

  @override
  String get themeEditorPairOnPrimary => 'Texte sur primaire';

  @override
  String get themeEditorPairOnPrimaryContainer =>
      'Texte sur conteneur primaire';

  @override
  String get themeEditorPairOnSecondary => 'Texte sur secondaire';

  @override
  String get themeEditorPairOnSecondaryContainer =>
      'Texte sur conteneur secondaire';

  @override
  String get themeEditorPairOnTertiary => 'Texte sur tertiaire';

  @override
  String get themeEditorPairOnTertiaryContainer =>
      'Texte sur conteneur tertiaire';

  @override
  String get themeEditorPairOnError => 'Texte sur erreur';

  @override
  String get themeEditorPairOnErrorContainer => 'Texte sur conteneur d’erreur';

  @override
  String get themeEditorPairOnSurface => 'Texte courant sur surface';

  @override
  String get themeEditorPairOnSurfaceVariant => 'Texte secondaire sur surface';

  @override
  String get themeEditorPairOnInverseSurface => 'Texte sur surface inversée';

  @override
  String get themeEditorPairOutline => 'Contour sur surface';

  @override
  String get settingsAppearanceNavigationHeader => 'Navigation';

  @override
  String get settingsAppearanceHorizontalNavTitle =>
      'Barre de navigation horizontale';

  @override
  String get settingsAppearanceHorizontalNavSubtitle =>
      'Placez les sections principales dans une barre en haut de la fenêtre au lieu de la colonne de gauche. Seules les fenêtres de bureau assez larges pour la barre latérale sont concernées.';

  @override
  String get settingsAppearanceTopNavSizeTitle =>
      'Taille de la barre de navigation';

  @override
  String get settingsAppearanceTopNavSizeCompact => 'Compacte';

  @override
  String get settingsAppearanceTopNavSizeMedium => 'Moyenne';

  @override
  String get settingsAppearanceTopNavSizeFull => 'Pleine taille';

  @override
  String get settingsAppearanceEasterEggsHeader => 'Easter eggs';

  @override
  String get settingsAppearanceSetListsHeader => 'Listes de danses';

  @override
  String get settingsAppearanceFormationColoursHeader =>
      'Couleurs de formation';

  @override
  String get settingsAppearanceColourDanceTitle =>
      'Les danses aux titres de couleur teintent le thème';

  @override
  String get settingsAppearanceColourDanceSubtitle =>
      'Une surprise ludique : lorsque vous ouvrez une danse dont le titre contient un nom de couleur — comme Baby Rose ou Blue Boy — sa vue est teintée de cette couleur. Désactivé par défaut, et mis de côté lorsqu’un thème à contraste élevé est actif, pour que la lisibilité prime toujours.';

  @override
  String get settingsAppearanceSetListColorTitle =>
      'Colorier les lignes de la liste de danses';

  @override
  String get settingsAppearanceSetListColorSubtitle =>
      'Teinter chaque ligne de danse selon sa famille de formation (contra, mixer, square…) — sauf si vous avez donné à cette formation sa propre couleur, qui l’emporte. Les danses marquées comme mixers reçoivent toujours la teinte mixer quelle que soit la formation. La formation est toujours affichée en texte également, donc les lignes restent lisibles sans couleur.';

  @override
  String get settingsAppearanceFormationColoursTitle =>
      'Couleurs des étiquettes de formation';

  @override
  String get settingsAppearanceFormationColoursSubtitle =>
      'Surlignez les formations individuelles dans vos propres couleurs — ex. Becket (CW) en jaune, Becket (CCW) en rose — sur les cartes de danse, le détail de la danse, l’en-tête Perform et les lignes de la liste de danses.';

  @override
  String get settingsAppearanceSelectedBadge => 'Sélectionné';

  @override
  String get settingsAppearancePreviewHeading => 'Aa Aperçu';

  @override
  String get settingsAppearancePreviewBody => 'Exemple de texte courant';

  @override
  String get settingsAppearanceNewThemeDefaultName => 'Mon thème';

  @override
  String settingsAppearanceCustomThemeSemantic(String name) {
    return 'Thème personnalisé $name';
  }

  @override
  String get settingsAppearanceThemeActionsTooltip => 'Actions du thème';

  @override
  String get settingsDefaultsProgramHeader =>
      'Paramètres par défaut du programme';

  @override
  String get settingsDefaultsCallerLabel => 'Caller par défaut';

  @override
  String get settingsDefaultsPrefilledHelper =>
      'Prérempli dans les nouveaux programmes ; modifiable par programme.';

  @override
  String get settingsDefaultsStartingProgramTitle => 'Programme de départ';

  @override
  String get settingsDefaultsStartingProgramPickerTitle => 'Ajouter une danse';

  @override
  String get settingsDefaultsStartingProgramTextLabel => 'Texte de la note';

  @override
  String get settingsDefaultsStartingProgramNoteLabel =>
      'Note du caller (facultatif)';

  @override
  String get settingsDefaultsStartingProgramUnavailableDance =>
      'Cette danse n’est plus disponible';

  @override
  String get settingsDefaultsDifficultyLevelEmpty =>
      'Un niveau de difficulté doit avoir un nom.';

  @override
  String settingsDefaultsDifficultyLevelDuplicate(String label) {
    return 'Un niveau nommé « $label » existe déjà.';
  }

  @override
  String settingsDefaultsDifficultyLevelInUse(String label, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danses utilisent $label. Modifiez-les d’abord.',
      one: '$count danse utilise $label. Modifiez-la d’abord.',
    );
    return '$_temp0';
  }

  @override
  String get settingsDefaultsDifficultyLevelActionFailed =>
      'Impossible d’enregistrer les niveaux de difficulté. Réessayez.';

  @override
  String settingsDefaultsDifficultyLevelDeleted(String label) {
    return '« $label » supprimé.';
  }

  @override
  String get settingsDefaultsBandLabel => 'Orchestre par défaut';

  @override
  String get settingsDefaultsDisplayHeader =>
      'Paramètres d’affichage par défaut';

  @override
  String get settingsDefaultsSortTitle => 'Ordre de tri de la collection';

  @override
  String get settingsDefaultsSortSubtitle =>
      'Ordre de tri de la collection à l’ouverture. Vous pouvez toujours modifier le tri pendant la navigation.';

  @override
  String get settingsDefaultsSortLastUsed => 'Dernier utilisé';

  @override
  String get settingsDefaultsProgramSortTitle => 'Ordre de tri des programmes';

  @override
  String get settingsDefaultsProgramSortSubtitle =>
      'Comment la liste des programmes est triée à l’ouverture. Vous pouvez toujours modifier le tri en parcourant la liste.';

  @override
  String get settingsDefaultsSortLastUsedSubtitle =>
      'S’ouvre avec le tri et le sens que vous avez utilisés en dernier.';

  @override
  String get settingsDefaultsSortAscending => 'Croissant';

  @override
  String get settingsDefaultsSortDescending => 'Décroissant';

  @override
  String get settingsDefaultsCanonicalTitle =>
      'Ouvrir les détails de la danse en termes canoniques';

  @override
  String get settingsDefaultsCanonicalSubtitle =>
      'Lorsque le texte canonique des figures est activé, une danse s’ouvre avec les noms de rôles et de mouvements canoniques plutôt qu’avec votre dialecte actif. Lorsqu’il est désactivé, les détails s’ouvrent dans votre dialecte actif et ce choix est conservé.';

  @override
  String get settingsDefaultsCollectionCardHeader =>
      'Champs de la carte de collection';

  @override
  String get settingsDefaultsCollectionCardSubtitle =>
      'Choisissez les détails qui apparaissent sur chaque ligne de danse. Tous les champs sont affichés par défaut.';

  @override
  String get settingsCollectionRowExampleLabel =>
      'Exemple uniquement · pas dans votre collection';

  @override
  String get settingsCollectionRowExampleSemantics =>
      'Ligne d’exemple, pas dans votre collection. Elle montre comment vos paramètres modifient une ligne de danse.';

  @override
  String get settingsCollectionRowExampleWarningsNote =>
      'Les avertissements sur les figures illisibles s’affichent toujours.';

  @override
  String get settingsCollectionRowExampleTitle => 'Reel d’exemple';

  @override
  String get settingsCollectionRowExampleAuthor => 'A. Exemple';

  @override
  String get settingsCollectionRowExampleTag => 'Essai';

  @override
  String get settingsCollectionRowExampleCustomField => 'Ton';

  @override
  String get settingsCollectionRowExampleCustomFieldValue => 'Sol';

  @override
  String get settingsDefaultsCollectionCardAuthors => 'Auteurs';

  @override
  String get settingsDefaultsCollectionCardCalledCount => 'Nombre d’appels';

  @override
  String get settingsDefaultsCollectionCardFormation => 'Formation';

  @override
  String get settingsDefaultsCollectionCardStatus => 'Statut';

  @override
  String get settingsDefaultsCollectionCardLevel => 'Niveau';

  @override
  String get settingsDefaultsCollectionCardRating => 'Note';

  @override
  String get settingsDefaultsCollectionCardTags => 'Tags';

  @override
  String get settingsDefaultsCollectionCardCustomFields =>
      'Champs personnalisés';

  @override
  String get settingsDefaultsShareFieldsHeader => 'Champs de danse partagés';

  @override
  String get settingsDefaultsShareFieldsSubtitle =>
      'Choisissez les détails qui apparaissent lorsque vous partagez, copiez ou exportez un programme ou une danse. Les airs, l’accroche et les sources sont masqués jusqu’à ce que vous les activiez ; tout le reste est affiché par défaut.';

  @override
  String get settingsDefaultsShareFieldsAuthors => 'Auteurs';

  @override
  String get settingsDefaultsShareFieldsFormation => 'Formation';

  @override
  String get settingsDefaultsShareFieldsLevel => 'Niveau';

  @override
  String get settingsDefaultsShareFieldsMixer => 'Mixer';

  @override
  String get settingsDefaultsShareFieldsStatus => 'Statut';

  @override
  String get settingsDefaultsShareFieldsPhraseStructure => 'Phrase';

  @override
  String get settingsDefaultsShareFieldsCallingNotes => 'Notes d’appel';

  @override
  String get settingsDefaultsShareFieldsWalkthrough => 'Déroulé';

  @override
  String get settingsDefaultsShareFieldsTunes => 'Airs';

  @override
  String get settingsDefaultsShareFieldsHook => 'Accroche';

  @override
  String get settingsDefaultsShareFieldsSources => 'Sources';

  @override
  String get settingsDefaultsShareFieldsMusic =>
      'Mesure, tonalité, tempo et Barnes';

  @override
  String get settingsDefaultsCollectionFiltersHeader =>
      'Filtres de la collection';

  @override
  String get settingsDefaultsCollectionFiltersSubtitle =>
      'Choisissez les filtres qui apparaissent lorsque vous filtrez la collection et lorsque vous choisissez des danses pour un programme. Tous les filtres sont affichés par défaut. Masquer un filtre efface sa sélection.';

  @override
  String get settingsDefaultsImportHeader =>
      'Paramètres par défaut de l’import';

  @override
  String get settingsDefaultsImportTagsTitle => 'Tags des danses importées';

  @override
  String get settingsDefaultsImportTagsSubtitle =>
      'Ajoutés à chaque nouvelle danse qu’un import crée, y compris les danses d’un fichier qu’on vous a partagé. Les danses créées pour les créneaux d’un programme lors de son import ne reçoivent pas de tags.';

  @override
  String get settingsDefaultsImportTagsEmpty =>
      'Vous n’avez pas encore de tags. Ajoutez-en un à une danse dans l’éditeur, puis choisissez-le ici.';

  @override
  String get settingsDefaultsAuthoringHeader =>
      'Paramètres par défaut de création de danse';

  @override
  String get settingsDefaultsFreeTextEntryTitle => 'Saisie en texte libre';

  @override
  String get settingsDefaultsAggressiveBeatsUpdateTitle =>
      'Recalculer agressivement les temps de la figure';

  @override
  String get settingsDefaultsAggressiveBeatsUpdateSubtitle =>
      'Lorsque cette option est activée, la modification du mouvement d’une figure ou d’un paramètre qui influe sur la durée recalcule immédiatement son nombre de temps — même en écrasant un nombre de temps que vous avez saisi manuellement. Lorsqu’elle est désactivée (par défaut), un nombre de temps que vous avez modifié n’est changé automatiquement que lorsque vous activez ou désactivez une option « balance », ce qui ajoute ou retire 4 temps.';

  @override
  String get settingsDefaultsFigureShorthandsTitle => 'Abréviations de figures';

  @override
  String get settingsDefaultsFigureShorthandsEmptySubtitle =>
      'Associez des jetons courts à une ou plusieurs figures à insérer lors de la saisie en texte libre.';

  @override
  String settingsDefaultsFigureShorthandsCountSubtitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count abréviations définies.',
      one: '$count abréviation définie.',
    );
    return '$_temp0';
  }

  @override
  String get settingsDefaultsFormTitle => 'Type';

  @override
  String get settingsDefaultsFormSubtitle =>
      'Le type de danse par défaut pour une nouvelle danse. Modifiable par danse.';

  @override
  String get settingsDefaultsFormLastUsed => 'Dernier utilisé';

  @override
  String get settingsDefaultsFormationTitle => 'Formation';

  @override
  String get settingsDefaultsFormationSubtitle =>
      'La formation par défaut pour une nouvelle danse. Modifiable par danse.';

  @override
  String get settingsDefaultsProgressionTitle => 'Progression';

  @override
  String get settingsDefaultsProgressionSubtitle =>
      'La progression par défaut pour une nouvelle danse. Modifiable par danse.';

  @override
  String get settingsDefaultsPhraseLabel => 'Structure de phrase par défaut';

  @override
  String get settingsDefaultsPhraseHelper =>
      'Prérempli dans les nouvelles danses. Vide = standard 4×16 (A1 A2 B1 B2) ; sinon ex. 6*8*2.';

  @override
  String get settingsDefaultsStartingFiguresTitle => 'Figures initiales';

  @override
  String get settingsDefaultsStartingFiguresSubtitle =>
      'Les figures avec lesquelles une nouvelle danse commence. Par défaut : huit stand still (8 temps chacun) ; effacez pour une nouvelle danse vierge. Modifiable par danse.';

  @override
  String get settingsDefaultsMoveDefaultsTitle =>
      'Paramètres par défaut des mouvements';

  @override
  String get settingsDefaultsUserFiguresTitle =>
      'Valeurs par défaut des figures personnalisées';

  @override
  String get settingsDefaultsUserFiguresSubtitle =>
      'Chacune de vos figures garde ses propres valeurs par défaut : les valeurs avec lesquelles elle démarre et ses temps. Choisissez-en une pour les modifier.';

  @override
  String get settingsDefaultsMoveDefaultsSubtitle =>
      'Valeurs de paramètres préférées appliquées lors de l’insertion d’un mouvement en saisissant une danse. Ces valeurs remplacent les valeurs par défaut intégrées du mouvement ; vous pouvez toujours modifier n’importe quel paramètre sur la figure par la suite. Les mouvements et paramètres non définis utilisent les valeurs par défaut intégrées.';

  @override
  String get settingsDefaultsAddMoveButton =>
      'Ajouter un paramètre par défaut de mouvement';

  @override
  String get settingsDefaultsRemoveMoveTooltip => 'Retirer';

  @override
  String get settingsDefaultsMoveGone => 'Ce mouvement n’est plus disponible.';

  @override
  String get settingsDefaultsMoveNoParams =>
      'Ce mouvement n’a aucun paramètre à configurer par défaut.';

  @override
  String get settingsFormationColoursTitle => 'Couleurs de formation';

  @override
  String get settingsFormationColoursIntro =>
      'Attribuez une couleur propre à une formation pour remplir de cette couleur les icônes de ses danses sur les lignes des listes de danses, mettre en évidence son étiquette dans le détail de la danse et l’en-tête Perform, et colorer ses lignes dans la liste de danses (les mixers gardent la couleur mixer). Quand vous sélectionnez plusieurs danses, ces icônes sont des cases à cocher : un petit point devant la formation montre alors la couleur. Seules les formations que vous personnalisez sont surlignées ; les autres affichent leur étiquette normalement. La formation est toujours affichée en texte également, donc les étiquettes restent lisibles sans couleur.';

  @override
  String get settingsFormationColoursListHeader => 'Formations';

  @override
  String get settingsFormationColoursCustom => 'Couleur personnalisée';

  @override
  String get settingsFormationColoursNotCustomised => 'Non personnalisée';

  @override
  String get settingsFormationColoursNotCustomisedSetLists =>
      'Non personnalisée · les listes de danses utilisent la couleur de la famille';

  @override
  String settingsFormationColoursResetTooltip(String label) {
    return 'Retirer la couleur de $label';
  }

  @override
  String get settingsAppearanceTagColoursHeader => 'Couleurs des tags';

  @override
  String get settingsAppearanceTagColoursTitle => 'Couleurs des tags';

  @override
  String get settingsAppearanceTagColoursSubtitle =>
      'Donnez à un tag sa propre couleur pour qu’il ressorte sur les cartes de danse et dans le détail d’une danse. Le nom du tag est toujours affiché, donc les tags restent lisibles sans couleur.';

  @override
  String get settingsTagColoursEmptyTitle => 'Aucun tag pour l’instant';

  @override
  String get settingsTagColoursEmptyBody =>
      'Ajoutez un tag à une danse et il apparaîtra ici.';

  @override
  String get settingsTagColoursSaveError =>
      'Impossible d’enregistrer cette couleur. Réessayez.';

  @override
  String get settingsTagColoursLoadError =>
      'Impossible de charger vos tags. Rien n’a été modifié. Réessayez.';

  @override
  String get tagManagerTitle => 'Tags';

  @override
  String get tagManagerSearchHint => 'Rechercher des tags';

  @override
  String get tagManagerNameLabel => 'Nom du tag';

  @override
  String get tagManagerShowDances => 'Afficher les danses';

  @override
  String get tagManagerColour => 'Couleur…';

  @override
  String get tagManagerRemoveColour => 'Retirer la couleur';

  @override
  String tagManagerDeletedSnack(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '« $name » supprimé de $count danses',
      one: '« $name » supprimé de 1 danse',
      zero: '« $name » supprimé',
    );
    return '$_temp0';
  }

  @override
  String tagManagerRenamedSnack(String from, String to) {
    return '« $from » renommé en « $to »';
  }

  @override
  String tagManagerMergedSnack(String from, String into) {
    return '« $from » fusionné dans « $into »';
  }

  @override
  String tagManagerMergedSeveralSnack(int count, String into) {
    return '$count tags regroupés dans « $into »';
  }

  @override
  String get authorManagerTitle => 'Auteurs';

  @override
  String get authorManagerSearchHint => 'Rechercher des auteurs';

  @override
  String get authorManagerNameLabel => 'Nom de l’auteur';

  @override
  String get authorManagerEmptyTitle => 'Aucun auteur pour l’instant';

  @override
  String get authorManagerEmptyBody =>
      'Les auteurs que vous créditez sur une danse apparaissent ici.';

  @override
  String get authorManagerLoadError =>
      'Impossible de charger vos auteurs. Rien n’a été modifié. Réessayez.';

  @override
  String authorManagerMergedSeveralSnack(int count, String into) {
    return '$count auteurs regroupés dans « $into »';
  }

  @override
  String get sourceManagerTitle => 'Sources';

  @override
  String get sourceManagerSearchHint => 'Rechercher des sources';

  @override
  String get sourceManagerTitleLabel => 'Titre de la source';

  @override
  String get sourceManagerEmptyTitle => 'Aucune source pour l’instant';

  @override
  String get sourceManagerEmptyBody =>
      'Les livres et sites web que vous citez sur une danse apparaissent ici.';

  @override
  String get sourceManagerLoadError =>
      'Impossible de charger vos sources. Rien n’a été modifié. Réessayez.';

  @override
  String get libraryManagerClearSearch => 'Effacer la recherche';

  @override
  String get libraryManagerNotUsed => 'Inutilisé';

  @override
  String get libraryManagerSortTooltip => 'Trier';

  @override
  String get libraryManagerSortByName => 'Nom';

  @override
  String get libraryManagerSortByDanceCount => 'Nombre de danses';

  @override
  String get libraryManagerNoMatches => 'Aucun résultat pour cette recherche.';

  @override
  String libraryManagerDanceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danses',
      one: '1 danse',
      zero: 'Inutilisé',
    );
    return '$_temp0';
  }

  @override
  String libraryManagerActionsTooltip(String name) {
    return 'Actions pour $name';
  }

  @override
  String get libraryManagerRename => 'Renommer';

  @override
  String libraryManagerRenameTitle(String name) {
    return 'Renommer « $name »';
  }

  @override
  String get libraryManagerMergeInto => 'Fusionner dans…';

  @override
  String libraryManagerMergePickerTitle(String name) {
    return 'Fusionner « $name » dans…';
  }

  @override
  String get libraryManagerMergeOfferTitle => 'Nom déjà utilisé';

  @override
  String libraryManagerMergeOfferOne(String existing, String from) {
    return '« $existing » existe déjà. Fusionner « $from » dedans ?';
  }

  @override
  String libraryManagerMergeOfferOneRenamed(
    String existing,
    String from,
    String name,
  ) {
    return '« $existing » existe déjà. Fusionner « $from » dedans et l’appeler « $name » ?';
  }

  @override
  String libraryManagerMergeOfferSeveral(String name, String from) {
    return 'Plusieurs entrées s’appellent déjà « $name ». Choisissez celle dans laquelle fusionner « $from » ; les autres y sont fusionnées aussi.';
  }

  @override
  String get libraryManagerMerge => 'Fusionner';

  @override
  String libraryManagerUndoConflict(String name) {
    return 'Impossible d’annuler : « $name » est désormais utilisé par une autre entrée.';
  }

  @override
  String get libraryManagerEditFailed =>
      'Impossible d’enregistrer cette modification. Réessayez.';

  @override
  String get libraryManagerEditDetails => 'Modifier les détails…';

  @override
  String libraryManagerRenamedSnack(String from, String to) {
    return '« $from » renommé en « $to »';
  }

  @override
  String libraryManagerMergedSnack(String from, String into) {
    return '« $from » fusionné dans « $into »';
  }

  @override
  String libraryManagerDeletedSnack(String name) {
    return '« $name » supprimé';
  }

  @override
  String libraryManagerMergeConfirmTitle(String from, String into) {
    return 'Fusionner « $from » dans « $into » ?';
  }

  @override
  String get libraryManagerMergeDropsHeading =>
      'Ces détails diffèrent. L’entrée fusionnée garde les siens, et ceux-ci sont abandonnés :';

  @override
  String libraryManagerMergeDroppedLine(String field, String value) {
    return '$field : $value';
  }

  @override
  String get settingsGeneralLibraryHeader => 'Danses';

  @override
  String get settingsGeneralSortIgnoreArticlesTitle =>
      'Ignorer les articles en tête lors du tri';

  @override
  String get settingsGeneralSortIgnoreArticlesSubtitle =>
      'Activé : la liste de danses classe les titres alphabétiquement en ignorant les articles initiaux « the », « a » ou « an » — ainsi « The Nice Combination » est classé sous N. Désactivez pour trier par le titre littéral.';

  @override
  String get settingsGeneralVenuesHeader => 'Lieux';

  @override
  String get settingsGeneralVenueEntityModeTitle =>
      'Utiliser des fiches de lieu réutilisables';

  @override
  String get settingsGeneralVenueEntityModeSubtitle =>
      'Transformez les lieux en fiches réutilisables avec adresse, contacts et calendrier, partageables entre plusieurs programmes et modifiables en un seul endroit. Désactivé : le lieu d’un programme est un simple champ texte libre. Le changement est sans perte — votre texte saisi et toute fiche liée sont conservés.';

  @override
  String get settingsGeneralManageVenuesTitle => 'Gérer les lieux';

  @override
  String get settingsGeneralManageVenuesSubtitle =>
      'Parcourez, modifiez et supprimez vos fiches de lieu réutilisables.';

  @override
  String get settingsGeneralProgramsHeader => 'Programmes';

  @override
  String get settingsSharingHeader => 'Partage';

  @override
  String get settingsSharingTitleTitle =>
      'Inclure le titre du programme lors du partage d’une liste de danses';

  @override
  String get settingsSharingCallerBandTitle =>
      'Inclure le caller et l’orchestre lors du partage d’une liste de danses';

  @override
  String get settingsSharingDateVenueTitle =>
      'Inclure la date, les horaires et le lieu lors du partage d’une liste de danses';

  @override
  String get settingsSharingSubtitle =>
      'Ces choix concernent uniquement le texte de la liste de danses copié ou partagé. Les fichiers de programme partagés omettent le cachet et le dialecte du mode Perform propre au programme.';

  @override
  String get settingsGeneralMatrixExactCollisionTitle =>
      'Signaler uniquement un chevauchement exact des temps';

  @override
  String get settingsGeneralMatrixExactCollisionSubtitle =>
      'Dans la matrice de programmation, ne signaler un mouvement répété entre deux danses consécutives que lorsque ses temps se chevauchent réellement — pas seulement lorsqu’il tombe dans la même phrase nommée (A1, A2, B1, B2…). Désactivez pour signaler toute répétition dans la même phrase, même si les temps eux-mêmes ne se chevauchent pas.';

  @override
  String get settingsProgramAutoCommitTitle =>
      'Enregistrer automatiquement les modifications des programmes';

  @override
  String get settingsProgramAutoCommitSubtitle =>
      'Lorsque cette option est activée, les modifications valides sont enregistrées au fil du travail et l’éditeur ne demande pas de les abandonner à la fermeture. Désactivez-la pour enregistrer les programmes explicitement.';

  @override
  String get settingsProgramShowPayTitle => 'Afficher le cachet';

  @override
  String get settingsProgramShowPaySubtitle =>
      'Lorsque cette option est désactivée, l’éditeur, le résumé et le tableur des programmes masquent le cachet. Un cachet déjà saisi est conservé et réapparaît lorsque vous la réactivez.';

  @override
  String get settingsProgramRepeatedDancesTitle => 'Danses répétées';

  @override
  String get settingsProgramRepeatedDancesSubtitle =>
      'Ce que fait l’éditeur de programme quand vous ajoutez une danse que le programme contient déjà.';

  @override
  String get settingsProgramRepeatedDancesAsk => 'Demander d’abord';

  @override
  String get settingsProgramRepeatedDancesMark => 'Signaler dans la liste';

  @override
  String get settingsProgramRepeatedDancesAdd => 'Ajouter sans demander';

  @override
  String get settingsMatrixColumnsHeader => 'Colonnes de la matrice';

  @override
  String get settingsMatrixColumnsSubtitle =>
      'Réorganisez, renommez ou retirez les colonnes affichées dans la matrice de programmation. Les modifications s’appliquent à tous les programmes.';

  @override
  String settingsMatrixColumnsDragToReorder(String label) {
    return 'Faire glisser pour réorganiser la colonne $label';
  }

  @override
  String get settingsMatrixColumnsRenamedBadge => 'Renommée';

  @override
  String get settingsMatrixColumnsRenameTooltip => 'Renommer la colonne';

  @override
  String get settingsMatrixColumnsRemoveTooltip => 'Retirer la colonne';

  @override
  String get settingsMatrixColumnsRestoreTooltip => 'Restaurer la colonne';

  @override
  String get settingsMatrixColumnsRenameTitle => 'Renommer la colonne';

  @override
  String get settingsMatrixColumnsRenameLabel => 'Libellé de la colonne';

  @override
  String get settingsMatrixColumnsResetRemoved =>
      'Restaurer les colonnes retirées';

  @override
  String get settingsMatrixColumnsResetTrue => 'Tout réinitialiser';

  @override
  String get settingsMatrixColumnsResetTrueTitle => 'Tout réinitialiser ?';

  @override
  String get settingsMatrixColumnsResetTrueBody =>
      'Cela efface toutes les réorganisations, renommages et retraits de colonnes — y compris les colonnes personnalisées — et rétablit les colonnes par défaut de la matrice. Cette action est irréversible.';

  @override
  String get settingsMatrixColumnsResetTrueConfirm => 'Tout réinitialiser';

  @override
  String get settingsMatrixColumnsParameterizedAdd =>
      'Ajouter une colonne paramétrée';

  @override
  String get settingsMatrixColumnsParameterizedTitle =>
      'Ajouter une colonne paramétrée';

  @override
  String get settingsMatrixColumnsParameterizedEditTitle =>
      'Modifier la colonne paramétrée';

  @override
  String get settingsMatrixColumnsParameterizedMove => 'Mouvement';

  @override
  String get settingsMatrixColumnsParameterizedConstraints =>
      'Paramètres exacts à faire correspondre';

  @override
  String get settingsMatrixColumnsParameterizedNoParams =>
      'Ce mouvement n’a aucun paramètre.';

  @override
  String get settingsMatrixColumnsParameterizedLabel => 'Nom de colonne';

  @override
  String get settingsMatrixColumnsParameterizedEdit =>
      'Modifier les détails de correspondance';

  @override
  String get settingsMatrixColumnsParameterizedDelete =>
      'Supprimer la colonne paramétrée';

  @override
  String get settingsMatrixColumnsCompoundAdd => 'Ajouter une colonne composée';

  @override
  String get settingsMatrixColumnsCompoundTitle =>
      'Ajouter une colonne composée';

  @override
  String get settingsMatrixColumnsCompoundEditTitle =>
      'Modifier la colonne composée';

  @override
  String get settingsMatrixColumnsCompoundSteps => 'Étapes';

  @override
  String get settingsMatrixColumnsCompoundMove => 'Mouvement';

  @override
  String get settingsMatrixColumnsCompoundParameters => 'Paramètres exacts';

  @override
  String get settingsMatrixColumnsCompoundAddStep => 'Ajouter une étape';

  @override
  String get settingsMatrixColumnsCompoundRemoveStep => 'Retirer l’étape';

  @override
  String get settingsMatrixColumnsCompoundMoveUp =>
      'Déplacer l’étape vers le haut';

  @override
  String get settingsMatrixColumnsCompoundMoveDown =>
      'Déplacer l’étape vers le bas';

  @override
  String get settingsMatrixColumnsCompoundLabel => 'Nom de la colonne';

  @override
  String get settingsMatrixColumnsCompoundEdit => 'Modifier la séquence';

  @override
  String get settingsMatrixColumnsCompoundDelete =>
      'Supprimer la colonne composée';

  @override
  String get settingsGeneralPerformanceHeader => 'Mode Perform';

  @override
  String get settingsGeneralAutoSizePerformTitle =>
      'Ajustement automatique des fiches Perform';

  @override
  String get settingsGeneralAutoSizePerformSubtitle =>
      'Ajuste chaque fiche à l’écran, sans jamais descendre sous votre taille de texte habituelle : une danse ou un créneau plus long défile alors. Désactivez pour régler la taille vous-même avec A- / A+.';

  @override
  String get settingsShowIndividualPerformTimerTitle =>
      'Afficher le chronomètre en exécutant une seule danse';

  @override
  String get settingsShowIndividualPerformTimerSubtitle =>
      'Afficher le temps écoulé pendant l’exécution d’une danse seule. Le chronomètre démarre lorsqu’il s’affiche et peut être mis en pause.';

  @override
  String get settingsConfirmPerformExitTitle =>
      'Confirmer avant de quitter le mode Perform';

  @override
  String get settingsConfirmPerformExitSubtitle =>
      'Demande une confirmation avant que le bouton de fermeture ou Retour ne vous fasse quitter le mode Perform. Désactivez cette option pour quitter en un geste ; le mode Perform d’un programme garde votre position dans les deux cas.';

  @override
  String get settingsShowProgramSlotCallerNotesTitle =>
      'Afficher les notes du caller en exécutant un programme';

  @override
  String get settingsShowProgramSlotCallerNotesSubtitle =>
      'Affiche au-dessus du titre de la danse les notes du caller de chaque créneau, lorsqu’elles ne sont pas vides, quand vous exécutez un programme.';

  @override
  String get settingsCallingHistoryWhatCountsHeader =>
      'Historique d’appel : ce qui compte';

  @override
  String get settingsGeneralRequirePerformedForHistoryTitle =>
      'Exiger « marquer comme joué » pour l’historique d’appel';

  @override
  String get settingsGeneralRequirePerformedForHistorySubtitle =>
      'Détermine ce qui compte comme appelé. Activé : seuls les créneaux marqués comme joués comptent partout où l’historique d’appel est lu : la liste d’historique, le compteur ×N, le filtre Appelées et le tri par dernier appel. Désactivé : un créneau compte dès que son programme contient la danse. Un créneau exclu ainsi reste exclu, quels que soient les paramètres de datation et de tri.';

  @override
  String get settingsGeneralShowPerformedTogglesTitle =>
      'Afficher les commutateurs « marquer comme joué »';

  @override
  String get settingsGeneralShowPerformedTogglesSubtitle =>
      'Activé : chaque danse de la vue d’un programme a un commutateur pour la marquer comme jouée ou non, sans ouvrir l’éditeur. Désactivé : les lignes indiquent seulement si une danse a été jouée.';

  @override
  String get settingsGeneralMarkAllSetsStatusTitle =>
      'Tout marquer comme joué change le statut';

  @override
  String get settingsGeneralMarkAllSetsStatusSubtitle =>
      'Activé : Tout marquer comme joué passe aussi le statut du programme à Joué, et Annuler rétablit les deux. Désactivé : le statut ne change pas.';

  @override
  String get settingsGeneralRequireEventDateForHistoryTitle =>
      'Exiger une date d’événement pour l’historique d’appel';

  @override
  String get settingsGeneralRequireEventDateForHistorySubtitle =>
      'Détermine ce qui compte comme appelé. Activé : un programme sans date d’événement ne compte nulle part dans l’historique d’appel tant que vous ne lui en donnez pas une. Les programmes dupliqués et reçus arrivent sans date. Désactivé : un programme compte, qu’il ait une date ou non. Un programme exclu ainsi reste exclu, quels que soient les paramètres de datation et de tri.';

  @override
  String get settingsCallingHistoryDateSortHeader =>
      'Historique d’appel : datation et tri';

  @override
  String get settingsCallingHistoryProgramControlsHeader =>
      'Historique d’appel : commandes d’un programme';

  @override
  String get settingsRecencyRequireEventDateTitle =>
      'La récence ne compte que les programmes datés';

  @override
  String get settingsRecencyRequireEventDateSubtitle =>
      'Ne modifie que les fenêtres de temps du filtre Appelées, jamais les décomptes. Activé : un programme sans date d’événement n’entre dans aucune fenêtre, même si ses danses comptent toujours comme appelées. Désactivé : un programme sans date est daté par le moment où son créneau a été marqué comme joué, sinon par sa dernière modification.';

  @override
  String get settingsRecencyRequirePerformedTitle =>
      'La récence ne compte que les créneaux marqués comme joués';

  @override
  String get settingsRecencyRequirePerformedSubtitle =>
      'Ne modifie que les fenêtres de temps du filtre Appelées, jamais les décomptes. Activé : un créneau non marqué comme joué n’entre dans aucune fenêtre, mais compte toujours comme appelé. Tant que vous ne le réglez pas vous-même, ce paramètre suit l’exigence « joué » ci-dessus.';

  @override
  String get settingsHistoryOrderIgnoreUndatedTitle =>
      'L’ordre de l’historique et Dernier appel ignorent les programmes sans date';

  @override
  String get settingsHistoryOrderIgnoreUndatedSubtitle =>
      'Ne modifie que l’ordre de l’historique d’une danse et le tri par dernier appel, jamais les décomptes. Activé : un programme sans date d’événement est listé après les programmes datés et ne donne aucune date de dernier appel. Désactivé : il est classé selon le moment où son créneau a été marqué comme joué, sinon selon sa dernière modification.';

  @override
  String get settingsHistoryOrderIgnoreUnperformedTitle =>
      'L’ordre de l’historique et Dernier appel ignorent les créneaux non marqués comme joués';

  @override
  String get settingsHistoryOrderIgnoreUnperformedSubtitle =>
      'Ne modifie que l’ordre de l’historique d’une danse et le tri par dernier appel, jamais les décomptes. Activé : un créneau non marqué comme joué est listé après les autres et ne donne aucune date de dernier appel. Désactivé : il est classé selon la date de son programme.';

  @override
  String get settingsGeneralTrackHistoryForAllCallersTitle =>
      'Suivre l’historique d’appel pour tous les callers';

  @override
  String get settingsGeneralTrackHistoryForAllCallersSubtitle =>
      'Lorsque cette option est désactivée et qu’un caller par défaut est défini, l’historique d’appel et les décomptes incluent les programmes menés par ce caller ainsi que les programmes sans caller enregistré (considérés comme les vôtres). Lorsqu’elle est activée — ou qu’aucun caller par défaut n’est défini — chaque programme contenant la danse est suivi.';

  @override
  String get settingsProgramVenueCallCountTitle =>
      'Lieux répétés dans l’historique d’appel';

  @override
  String get settingsProgramVenueCallCountSubtitle =>
      'Afficher les principaux lieux où une danse a été appelée plusieurs fois. Choisir « Ne pas afficher » pour masquer ce résumé.';

  @override
  String settingsProgramVenueCallCountOption(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lieux',
      one: '1 lieu',
      zero: 'Ne pas afficher',
    );
    return '$_temp0';
  }

  @override
  String get settingsAppearanceDancePagesHeader => 'Pages des danses';

  @override
  String get settingsAppearanceDanceSidePanelTitle =>
      'Détails de la danse à côté des figures';

  @override
  String get settingsAppearanceDanceSidePanelSubtitle =>
      'Dans une fenêtre large, la page d’une danse affiche ses figures dans une colonne et ses notes, son déroulé, ses airs, ses liens et son historique à côté, et l’éditeur de danse affiche le titre et les figures dans une colonne et les crédits, la formation, la musique et les notes à côté. Les fenêtres étroites et les téléphones restent inchangés.';

  @override
  String get settingsFigureCountFormatHeader => 'Durée des figures';

  @override
  String get settingsFigureCountFormatDescription =>
      'Comment la durée de chaque figure s’écrit devant elle, dans la vue de la danse, l’éditeur de figures et le mode Perform. Les lecteurs d’écran, les exports et les impressions donnent toujours la durée en toutes lettres.';

  @override
  String get settingsFigureCountFormatBeats => 'Temps : 8 temps';

  @override
  String get settingsFigureCountFormatNumber => 'Nombre : 8';

  @override
  String get settingsFigureCountFormatParenthesized =>
      'Entre parenthèses : (8)';

  @override
  String get settingsFigureCountFormatBars => 'Mesures : 4 mesures';

  @override
  String get settingsFigureCountFormatBarRange => 'Numéros de mesure : 5–8';

  @override
  String get settingsGeneralCapitalizeFiguresTitle =>
      'Mettre une majuscule aux figures';

  @override
  String get settingsGeneralCapitalizeFiguresSubtitle =>
      'Activé : chaque figure dans la vue de la danse, le mode Perform et l’éditeur de figures commence par une majuscule (« Neighbors allemande left »). Désactivé : les figures s’affichent telles qu’elles sont écrites ; les figures intégrées commencent par une minuscule, comme dans ContraDB. Seul l’aspect des figures à ces endroits change ; les exports, la recherche, les comparaisons de synchronisation et le texte lu par les lecteurs d’écran restent identiques.';

  @override
  String get settingsGeneralNumberedHeadingsTitle =>
      'Uniformiser les titres numérotés';

  @override
  String get settingsGeneralNumberedHeadingsSubtitle =>
      'Activé : les titres qui numérotent les parties d’une danse, comme « Second Figure » ou « II », s’affichent tous « Part 2 » dans la vue de la danse, le mode Perform et à l’impression. Les autres titres gardent leur texte, de même que tous les titres d’une danse dont les numéros ne se suivent pas (1, 2, 3). Désactivé : les titres s’affichent tels qu’ils sont écrits. La danse elle-même, les exports en texte ou en fichier et les comparaisons de synchronisation restent identiques.';

  @override
  String get settingsGeneralLibraryTagsTitle => 'Tags';

  @override
  String get settingsGeneralLibraryTagsSubtitle =>
      'Renommez, fusionnez, colorez et supprimez vos tags.';

  @override
  String get settingsGeneralLibraryAuthorsTitle => 'Auteurs';

  @override
  String get settingsGeneralLibraryAuthorsSubtitle =>
      'Renommez, fusionnez et supprimez des auteurs, et modifiez leurs détails.';

  @override
  String get settingsGeneralLibrarySourcesTitle => 'Sources';

  @override
  String get settingsGeneralLibrarySourcesSubtitle =>
      'Renommez, fusionnez et supprimez des sources, et modifiez leurs détails.';

  @override
  String get settingsGeneralAccessibilityHeader => 'Accessibilité';

  @override
  String get settingsGeneralReduceMotionTitle => 'Réduire les animations';

  @override
  String get settingsGeneralReduceMotionSubtitle =>
      'Atténue ou supprime les animations non essentielles, comme le défilement animé lors du passage entre les résultats de recherche ou les figures.';

  @override
  String get settingsGeneralVerboseFiguresTitle =>
      'Toujours afficher le texte détaillé des figures';

  @override
  String get settingsGeneralVerboseFiguresSubtitle =>
      'Affiche le texte complet des figures dans le style parlé à l’écran dans la vue de danse, pas seulement pour les lecteurs d’écran. Désactivez pour la notation concise.';

  @override
  String get settingsGeneralDecimalTurnsTitle =>
      'Afficher les tours en décimales';

  @override
  String get settingsGeneralDecimalTurnsSubtitle =>
      'Affiche les valeurs de tours et rotations en décimales (0,75) plutôt qu’en fractions (¾). Le texte pour les lecteurs d’écran n’est pas affecté.';

  @override
  String get settingsGeneralConfirmBeforeDeleteTitle =>
      'Confirmer avant de supprimer';

  @override
  String get settingsGeneralConfirmBeforeDeleteSubtitle =>
      'Demander avant de supprimer des éléments enregistrés que vous pouvez restaurer. Les niveaux de difficulté et les suppressions par balayage ignorent cette demande. Les suppressions irréversibles demandent toujours confirmation.';

  @override
  String get settingsGeneralUndoPromptTitle => 'Message Annuler';

  @override
  String get settingsGeneralUndoPromptSubtitle =>
      'Durée d’affichage du bouton Annuler après une suppression ou une modification. Il reste aussi affiché tant que vous le survolez ou que vous y accédez au clavier.';

  @override
  String settingsGeneralUndoPromptSeconds(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds secondes',
      one: '$seconds seconde',
    );
    return '$_temp0';
  }

  @override
  String get settingsGeneralUndoPromptUntilClosed =>
      'Jusqu’à ce que je le ferme';

  @override
  String get settingsGeneralDeletedItemsHeader => 'Récemment supprimées';

  @override
  String get settingsGeneralSoftDeleteRetentionTitle =>
      'Conserver les éléments récemment supprimés pendant';

  @override
  String get settingsGeneralSoftDeleteRetentionSubtitle =>
      'Les danses et programmes supprimés sont conservés pendant cette durée avant d’être définitivement supprimés au lancement de l’application. Avec la synchronisation des appareils, cela s’applique à tous vos appareils : un élément partagé est vidé partout, seule une petite trace de suppression subsiste. « Jamais » les conserve jusqu’à ce que vous les purgiez manuellement.';

  @override
  String settingsGeneralSoftDeleteRetentionDays(int days) {
    return '$days jours';
  }

  @override
  String get settingsGeneralSoftDeleteRetentionNever => 'Jamais';

  @override
  String get syncReviewSettingsTitle => 'Décisions de synchronisation';

  @override
  String get syncReviewSettingsSubtitle =>
      'Décidez comment résoudre les conflits entre vos appareils que la synchronisation ne peut pas trancher seule.';

  @override
  String get syncReviewTitle => 'Décisions de synchronisation';

  @override
  String get syncReviewLoading => 'Chargement des décisions de synchronisation';

  @override
  String get syncReviewEmpty =>
      'Aucune décision de synchronisation ne vous attend.';

  @override
  String get syncReviewIntro =>
      'Ces éléments nécessitent une décision avant qu’une modification venant d’un autre appareil puisse être appliquée.';

  @override
  String get syncReviewLoadFailed =>
      'Impossible de charger les décisions de synchronisation. Réessayez.';

  @override
  String get syncReviewResolved => 'Décision de synchronisation appliquée.';

  @override
  String get syncReviewActionFailed =>
      'Impossible d’appliquer cette décision de synchronisation. L’élément a été conservé, vous pouvez donc réessayer.';

  @override
  String get syncReviewKindChoreographer => 'Auteur';

  @override
  String get syncReviewKindTag => 'Tag';

  @override
  String get syncReviewKindCustomField => 'Champ personnalisé';

  @override
  String get syncReviewKindDifficulty => 'Niveau de difficulté';

  @override
  String get syncReviewKindDance => 'Danse';

  @override
  String get syncReviewKindProgram => 'Programme';

  @override
  String get syncReviewKindPublishedSource => 'Source publiée';

  @override
  String get syncReviewKindVenue => 'Lieu';

  @override
  String get syncReviewKindSetting => 'Paramètre';

  @override
  String get syncReviewKindGlossaryEntry => 'Votre figure';

  @override
  String get syncReviewKindFigureNote => 'Vos notes sur une figure';

  @override
  String syncConflictFigureNoteTitle(String figure) {
    return 'Vos notes sur $figure';
  }

  @override
  String syncReviewLocalRecord(String id) {
    return 'Sur cet appareil : $id';
  }

  @override
  String syncReviewPeerRecord(String identity) {
    return 'Depuis l’autre appareil : $identity';
  }

  @override
  String get syncReviewTombstoneReason =>
      'Un autre appareil a supprimé un élément correspondant créé sur cet appareil.';

  @override
  String get syncReviewDanceAmbiguityReason =>
      'Les danses actives portent le même titre, mais ont une chorégraphie différente.';

  @override
  String get syncReviewRenameCollisionReason =>
      'Un autre appareil a renommé cet élément avec un nom qu’un autre élément utilise déjà ici.';

  @override
  String get syncReviewMergeDiscardsContactsTitle => 'Fusionner ces auteurs ?';

  @override
  String get syncReviewMergeDiscardsContactsBody =>
      'Un seul enregistrement sera conservé. L’adresse e-mail, le lieu et la mention de décès de l’autre sont stockés uniquement sur cet appareil et seront perdus. Cette action est irréversible.';

  @override
  String get syncReviewCounterpartDeleted =>
      'L’autre élément a été supprimé ; ces deux-là ne peuvent donc pas être fusionnés. Utilisez « Conserver les deux » pour lui donner un nom différent.';

  @override
  String get syncReviewUnsupportedReason =>
      'Ce conflit de synchronisation est conservé pour le moment ; aucune action sûre n’est disponible ici.';

  @override
  String get syncReviewUnsupportedAction =>
      'Conservez cet élément pour l’instant ; une synchronisation ultérieure ou une mise à jour de l’application pourra peut-être le traiter.';

  @override
  String get syncReviewMergeAction => 'Fusionner';

  @override
  String get syncReviewKeepBothAction => 'Conserver les deux';

  @override
  String get syncReviewKeepBothTitle => 'Choisissez un nouveau nom local';

  @override
  String get syncReviewNewNameLabel => 'Nouveau nom local';

  @override
  String get syncReviewNameRequired => 'Saisissez un nom.';

  @override
  String get syncReviewNameNotDistinct => 'Choisissez un autre nom.';

  @override
  String get syncReviewCandidateInvalid =>
      'La modification enregistrée depuis un autre appareil n’est pas valide ; elle a donc été conservée.';

  @override
  String get syncReviewCandidateChanged =>
      'La modification enregistrée depuis un autre appareil n’est plus actuelle ; elle a donc été conservée.';

  @override
  String get syncReviewTargetMissing =>
      'L’élément local n’est plus disponible ; la décision a été conservée.';

  @override
  String get syncReviewCandidateAlreadyPresent =>
      'L’élément de l’autre appareil est déjà présent ; la décision a été conservée.';

  @override
  String get settingsGeneralImportHeader => 'Import';

  @override
  String get settingsGeneralImportDancesSubtitle =>
      'Importez des danses dans votre collection depuis The Caller\'s Box ou ContraDB, un tableur ou un fichier texte, un fichier Caller\'s Compendium, ou une bibliothèque Caller\'s Companion ou Dance Organiser. Vous vérifiez chaque danse et confirmez avant tout ajout.';

  @override
  String get settingsGeneralImportEllipsisAction => 'Importer…';

  @override
  String get settingsGeneralReparseCustomFiguresTitle =>
      'Revérifier les figures non reconnues';

  @override
  String get settingsGeneralReparseCustomFiguresSubtitle =>
      'Revérifie les danses importées dont les figures ont été conservées comme figures non reconnues uniquement parce qu’elles n’avaient pas pu être reconnues à l’import. Si l’application peut désormais les reconnaître, elles sont mises à niveau sur place — vos tags, évaluations et notes sont préservés. Vous prévisualisez et confirmez avant tout changement.';

  @override
  String get settingsGeneralReparseCustomFiguresAction => 'Revérifier…';

  @override
  String get settingsGeneralBackupRestoreHeader => 'Sauvegarde et restauration';

  @override
  String get backupExported => 'Sauvegarde exportée.';

  @override
  String get backupExportFailed =>
      'Impossible d’exporter une sauvegarde. Vos données sont inchangées. Réessayez.';

  @override
  String get backupRestoreIntegrityFailed =>
      'Cette sauvegarde a échoué à son contrôle de sécurité : elle est peut-être endommagée ou a été modifiée après son export. La restauration a été annulée et vos données sont inchangées.';

  @override
  String get backupRestoreIncompatibleVersion =>
      'Cette sauvegarde contient des éléments que cette version de l’application ne peut pas lire (elle provient peut-être d’une version plus récente), donc la restauration a été annulée. Vos données sont inchangées.';

  @override
  String get backupRestoreMissingAppSection =>
      'Cette sauvegarde n’inclut pas les paramètres, thèmes ou dialectes de l’application, elle ne peut donc pas remplacer vos données actuelles. La restauration a été annulée et vos données sont inchangées.';

  @override
  String get backupRestoreInvalidFile =>
      'Impossible de restaurer : le fichier n’est pas une sauvegarde valide. Vos données sont inchangées.';

  @override
  String backupRestoreSkippedProblems(int count) {
    return 'Sauvegarde restaurée avec $count problème(s) ignoré(s).';
  }

  @override
  String get backupRestored => 'Sauvegarde restaurée.';

  @override
  String backupRestoreRemovedEventRules(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count règles de soirée ont été supprimées, car la sauvegarde ne contient pas leurs recherches enregistrées.',
      one:
          '$count règle de soirée a été supprimée, car la sauvegarde ne contient pas sa recherche enregistrée.',
    );
    return '$_temp0';
  }

  @override
  String get backupRestoreFailed =>
      'Impossible de restaurer la sauvegarde. Réessayez.';

  @override
  String get backupRestoreSettingsFailed =>
      'Vos danses et programmes ont été restaurés, mais l’application de vos paramètres enregistrés a échoué. Votre contenu restauré est en sécurité — vous pouvez réessayer de les appliquer.';

  @override
  String get backupRestoreSettingsRetryAction => 'Réessayer';

  @override
  String get backupRestoreSettingsRetried => 'Paramètres appliqués.';

  @override
  String get backupExportTitle => 'Exporter une sauvegarde';

  @override
  String get backupExportSubtitle =>
      'Enregistrez toute votre bibliothèque dans un seul fichier JSON que vous pouvez conserver en lieu sûr ou transférer vers un autre appareil. Il contient vos danses, programmes, champs personnalisés, dialectes, thèmes et paramètres.';

  @override
  String get backupExportAction => 'Exporter';

  @override
  String get backupRestoreTitle => 'Restaurer depuis une sauvegarde';

  @override
  String get backupRestoreSubtitle =>
      'Remplace tout ce qui se trouve actuellement dans l’application par le contenu d’un fichier de sauvegarde. Cette action est irréversible.';

  @override
  String get backupRestoreAction => 'Restaurer';

  @override
  String get backupReminderTitle => 'Rappel de sauvegarde';

  @override
  String get backupLastBackupNever => 'Dernière sauvegarde : jamais';

  @override
  String backupLastBackupDate(String date) {
    return 'Dernière sauvegarde : $date';
  }

  @override
  String get backupReminderOff => 'Désactivé';

  @override
  String get backupReminderWeekly => 'Hebdomadaire';

  @override
  String get backupReminderMonthly => 'Mensuel';

  @override
  String get backupOverdueHint =>
      'Cela fait un moment que vous n’avez pas fait de sauvegarde — pensez à en exporter une maintenant.';

  @override
  String get backupReminderBannerText =>
      'Votre sauvegarde est en retard. Exportez-en une maintenant pour protéger votre bibliothèque.';

  @override
  String get backupReminderBannerExport => 'Exporter une sauvegarde';

  @override
  String get backupReminderBannerNotNow => 'Pas maintenant';

  @override
  String get backupRestoreDialogBody =>
      'La restauration remplace tout ce qui se trouve actuellement dans l’application — votre collection, programmes, dialectes, thèmes et paramètres — par le contenu de la sauvegarde. Cette action est irréversible.';

  @override
  String get backupRestoreDialogSyncNote =>
      'Cet appareil est connecté à la synchronisation des appareils. Tout ce que la synchronisation transmet et qui a été modifié après cette sauvegarde sur un appareil avec lequel vous synchronisez reviendra de cet appareil à la prochaine synchronisation, y compris les modifications faites ici et déjà synchronisées. Tout le reste prend la version de la sauvegarde.';

  @override
  String get backupChooseFileAction => 'Choisir un fichier…';

  @override
  String get backupChooseFileFailed =>
      'Impossible de lire ce fichier. Choisissez-le à nouveau, ou sélectionnez un autre fichier.';

  @override
  String get backupPasteJsonLabel => 'Ou collez le JSON de sauvegarde';

  @override
  String get backupReplaceAllDataAction => 'Remplacer toutes les données';

  @override
  String backupFileSummary(String date, int dances, int programs, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      dances,
      locale: localeName,
      other: '$dances danses',
      one: '$dances danse',
    );
    String _temp1 = intl.Intl.pluralLogic(
      programs,
      locale: localeName,
      other: '$programs programmes',
      one: '$programs programme',
    );
    return 'Sauvegarde du $date : $_temp0, $_temp1, $size';
  }

  @override
  String backupFileIntegrityFailed(String size) {
    return 'Ce fichier ne peut pas être restauré : il a échoué au contrôle de sécurité, il est donc peut-être endommagé ou a été modifié après son export ($size). Choisissez un autre fichier.';
  }

  @override
  String backupFileUnreadable(String size) {
    return 'Ce fichier ne peut pas être restauré : ce n’est pas une sauvegarde que cette application sait lire ($size). Choisissez un autre fichier.';
  }

  @override
  String get backupFileClearAction => 'Effacer';

  @override
  String backupFileTooLarge(String sizeMb, String limitMb) {
    return 'Ce fichier est trop volumineux pour être une sauvegarde de Caller\'s Compendium ($sizeMb Mo ; limite $limitMb Mo). Vos données sont inchangées.';
  }

  @override
  String backupExportTooLarge(String sizeMb, String limitMb) {
    return 'Votre bibliothèque est trop volumineuse pour être exportée en une seule sauvegarde ($sizeMb Mo ; limite $limitMb Mo), donc rien n’a été enregistré. Vos données sont inchangées.';
  }

  @override
  String backupExportDiskFull(String neededMb, String freeMb) {
    return 'L’espace libre est insuffisant pour remplacer cette sauvegarde ($neededMb Mo nécessaires ; $freeMb Mo libres) ; rien n’a été enregistré. Votre sauvegarde précédente est inchangée.';
  }

  @override
  String get backupExportInProgress => 'Préparation de votre sauvegarde…';

  @override
  String get backupRestorePreparing => 'Lecture de la sauvegarde…';

  @override
  String backupRestoreProgress(int done, int total) {
    return 'Restauration de $done sur $total…';
  }

  @override
  String get diagnosticsNoDiagnosticsToExport => 'Aucun diagnostic à exporter.';

  @override
  String get diagnosticsScrubbedExportUnavailable =>
      'Impossible de préparer un export sûr (nettoyé), donc rien n’a été enregistré. Réessayez, ou utilisez le détail complet en connaissance de cause.';

  @override
  String get diagnosticsLogExported => 'Journal de diagnostic exporté.';

  @override
  String get diagnosticsExportCancelled => 'Export annulé.';

  @override
  String get diagnosticsExportFailed =>
      'Impossible d’exporter le journal de diagnostic. Réessayez.';

  @override
  String get diagnosticsClearFailed =>
      'Impossible d’effacer le journal de diagnostic. Réessayez.';

  @override
  String get diagnosticsClearLogTitle => 'Effacer le journal de diagnostic ?';

  @override
  String get diagnosticsClearLogBody =>
      'Cela supprime définitivement le journal local des plantages de cet appareil. Cette action est irréversible.';

  @override
  String get diagnosticsClearAction => 'Effacer';

  @override
  String get diagnosticsLogCleared => 'Journal de diagnostic effacé.';

  @override
  String get diagnosticsHeader => 'Diagnostic';

  @override
  String get diagnosticsIntro =>
      'En cas de problème, l’application enregistre une note technique dans un journal local sur cet appareil pour faciliter le diagnostic. Il n’est jamais envoyé nulle part — il n’y a pas de télémétrie. Vous pouvez l’exporter pour le joindre à un rapport de bogue, ou l’effacer à tout moment.';

  @override
  String get diagnosticsRecentEntriesHeader => 'Entrées récentes';

  @override
  String get diagnosticsReadFailedTitle =>
      'Impossible de lire le journal de diagnostic';

  @override
  String get diagnosticsReadFailedSubtitle =>
      'Le journal local est peut-être inaccessible sur cet appareil. Vous pouvez toujours essayer de l’exporter ou de l’effacer.';

  @override
  String get diagnosticsEmptyTitle => 'Aucune erreur enregistrée';

  @override
  String get diagnosticsEmptySubtitle =>
      'Rien n’a été capturé sur cet appareil.';

  @override
  String get diagnosticsExportHeader => 'Export';

  @override
  String get diagnosticsFullDetailTitle =>
      'Inclure le détail complet (peut contenir votre contenu)';

  @override
  String get diagnosticsFullDetailSubtitle =>
      'Désactivé par défaut. Désactivé : l’export retire votre contenu, chemins de fichiers, adresses e-mail et numéros de téléphone.';

  @override
  String get diagnosticsExportShareLogTitle => 'Exporter / partager le journal';

  @override
  String get diagnosticsExportShareFullSubtitle =>
      'Partage le journal complet, non expurgé.';

  @override
  String get diagnosticsExportShareScrubbedSubtitle =>
      'Partage une copie nettoyée, sûre à joindre à un rapport de bogue.';

  @override
  String get diagnosticsClearLogRowTitle => 'Effacer le journal';

  @override
  String get diagnosticsClearLogRowSubtitle =>
      'Supprimer le journal local des plantages de cet appareil.';

  @override
  String get crashFallbackTitle =>
      'Impossible d’afficher cette partie de l’application';

  @override
  String get crashFallbackBody =>
      'Cette partie de l’application a rencontré une erreur inattendue. Les détails ont été enregistrés dans un journal de diagnostic local (Paramètres ▸ Diagnostic) que l’application n’envoie jamais nulle part. Revenez en arrière et réessayez.';

  @override
  String get crashFallbackCopied => 'Copié';

  @override
  String get crashFallbackCopyDetails => 'Copier les détails';

  @override
  String get commonCancel => 'Annuler';

  @override
  String get commonDiscardChangesTitle => 'Abandonner les modifications ?';

  @override
  String get commonDiscardChangesBody =>
      'Vous avez des modifications non enregistrées.';

  @override
  String get commonKeepEditing => 'Continuer la modification';

  @override
  String get commonDiscard => 'Abandonner';

  @override
  String get commonContinue => 'Continuer';

  @override
  String get commonUndo => 'Annuler';

  @override
  String get commonUndoFailed =>
      'Impossible d’annuler. Vérifiez le résultat, puis réessayez.';

  @override
  String commonUndoAlsoRestores(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Annuler annule aussi $count modifications précédentes.',
      one: 'Annuler annule aussi $count modification précédente.',
    );
    return '$_temp0';
  }

  @override
  String get commonDelete => 'Supprimer';

  @override
  String get commonDuplicate => 'Dupliquer';

  @override
  String commonDuplicateTitleSuffix(String title) {
    return '$title (copie)';
  }

  @override
  String get commonYes => 'Oui';

  @override
  String get commonNo => 'Non';

  @override
  String get commonOk => 'OK';

  @override
  String get commonApply => 'Appliquer';

  @override
  String get commonCouldntOpenLink => 'Impossible d’ouvrir le lien';

  @override
  String get commonProgression => 'Progression';

  @override
  String get commonDanceFormContra => 'Contra';

  @override
  String get commonDanceFormEcd => 'Anglaise (ECD)';

  @override
  String get commonDanceFormSquare => 'Square';

  @override
  String get commonProgressionNone => 'Sans progression';

  @override
  String get commonProgressionSingle => 'Simple';

  @override
  String get commonProgressionDouble => 'Double';

  @override
  String get commonProgressionTriple => 'Triple';

  @override
  String get commonProgressionQuadruple => 'Quadruple';

  @override
  String get commonProgressionOther => 'Autre';

  @override
  String get commonDanceStatusActive => 'Active';

  @override
  String get commonDanceStatusDeprecated => 'Désuète';

  @override
  String get commonDanceStatusBroken => 'Incorrecte';

  @override
  String get commonDanceStatusDraft => 'Brouillon';

  @override
  String get commonDanceStatusVariation => 'Variante';

  @override
  String get commonDanceLevelBeginner => 'Débutant';

  @override
  String get commonDanceLevelIntermediate => 'Intermédiaire';

  @override
  String get commonDanceLevelAdvanced => 'Avancé';

  @override
  String get commonFormationDupleImproper => 'Improper';

  @override
  String get commonFormationProgressedImproper => 'Improper déjà progressé';

  @override
  String get commonFormationReverseProgressionImproper =>
      'Improper à progression inversée';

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
  String get commonFormationOther => 'Autre';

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
  String get commonFormationCircle => 'Cercle';

  @override
  String get commonFormationSquare => 'Carré';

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
      other: '$count danseurs',
      one: '$count danseur',
    );
    return '$_temp0';
  }

  @override
  String get commonFormationTrios => 'en trios';

  @override
  String get commonFormationSingleDancers => 'danseurs seuls';

  @override
  String get commonFormationAsManyAsWill => 'autant qu’on veut';

  @override
  String commonFormationMinorSets(int count) {
    return 'minor sets de $count';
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
    return '$first et $last';
  }

  @override
  String commonFormationFinishing(String order) {
    return 'fin en $order';
  }

  @override
  String get danceEditorMeterLabel => 'Mesure';

  @override
  String get danceEditorMusicalKeyLabel => 'Tonalité';

  @override
  String get danceEditorMeterHint => 'ex. 3/2';

  @override
  String get danceEditorMusicalKeyHint => 'ex. sol mineur';

  @override
  String get danceEditorAlternateTitlesLabel => 'Autres titres';

  @override
  String get danceEditorAlternateTitlesHelper =>
      'Un par ligne. La recherche par titre trouve la danse sous chacun d’eux.';

  @override
  String get danceEditorBarnesReferenceLabel => 'Référence Barnes';

  @override
  String get danceEditorBarnesReferenceHint => 'ex. BIII p. 92, ou NiB';

  @override
  String get danceEditorTempoLabel => 'Tempo';

  @override
  String get danceEditorTempoSuffix => 'BPM';

  @override
  String danceEditorTempoOutOfRange(int min, int max) {
    return 'Saisissez un tempo de $min à $max battements par minute, ou laissez le champ vide';
  }

  @override
  String get danceEditorBeatsPerBarLabel => 'Comptée en';

  @override
  String get danceEditorBeatsPerBarSuffix => 'temps par mesure';

  @override
  String danceEditorBeatsPerBarOutOfRange(int min, int max) {
    return 'Saisissez un nombre de temps de $min à $max, ou laissez le champ vide pour compter selon la mesure';
  }

  @override
  String danceAlsoKnownAs(String titles) {
    return 'Aussi appelée $titles';
  }

  @override
  String get danceAlsoKnownAsSeparator => ' ; ';

  @override
  String get danceSectionBarnes => 'Recueils Barnes';

  @override
  String danceAuthorsWithYear(String names, String year) {
    return '$names ($year)';
  }

  @override
  String danceComposedYear(String year) {
    return 'Composée en $year';
  }

  @override
  String danceInterpretedBy(String names) {
    return 'Interprétée par $names';
  }

  @override
  String danceInterpretedByWithYear(String names, String year) {
    return 'Interprétée par $names ($year)';
  }

  @override
  String danceInterpretedYear(String year) {
    return 'Interprétée en $year';
  }

  @override
  String danceBarnesValue(String reference) {
    return 'Barnes : $reference';
  }

  @override
  String danceTempoValue(int bpm) {
    return 'Tempo : $bpm BPM';
  }

  @override
  String danceCountedInValue(int beats) {
    return 'Comptée en $beats';
  }

  @override
  String danceMeterValue(String meter) {
    return 'Mesure : $meter';
  }

  @override
  String danceMusicalKeyValue(String key) {
    return 'Tonalité : $key';
  }

  @override
  String get commonMixedLevel => 'Niveau mixte';

  @override
  String get commonMixer => 'Mixer';

  @override
  String commonShowDancesTaggedTooltip(String tagName) {
    return 'Ajouter « $tagName » aux filtres de la Collection';
  }

  @override
  String commonDeletedSnack(String title) {
    return '« $title » supprimé.';
  }

  @override
  String get commonCantBeUndone => 'Cette action est irréversible.';

  @override
  String get importGapMessage =>
      'Impossible de reconnaître cet appel — conservé tel quel comme figure non reconnue.';

  @override
  String get importGapDialogTitle => 'Figure non reconnue';

  @override
  String get importGapSemanticLabel =>
      'Figure non reconnue. Conservée telle quelle.';

  @override
  String get collectionScreenTitle => 'Collection';

  @override
  String get collectionNewDance => 'Nouvelle danse';

  @override
  String get collectionSelectDancesTooltip => 'Sélectionner des danses';

  @override
  String get collectionRowDisplayMenuItem => 'Affichage des lignes…';

  @override
  String get collectionManageCustomFieldsTooltip =>
      'Gérer les champs personnalisés';

  @override
  String get collectionRecentlyDeletedTooltip => 'Récemment supprimées';

  @override
  String collectionSortByTooltip(String sortLabel) {
    return 'Trier par ($sortLabel)';
  }

  @override
  String get collectionSortRelevance => 'Pertinence';

  @override
  String get collectionSortTitle => 'Titre';

  @override
  String get collectionSortAuthor => 'Auteur';

  @override
  String get collectionSortRecentlyAdded => 'Récemment ajouté';

  @override
  String get collectionSortLastCalled => 'Dernier appel';

  @override
  String get collectionSortAscendingTooltip =>
      'Croissant (appuyez pour décroissant)';

  @override
  String get collectionSortDescendingTooltip =>
      'Décroissant (appuyez pour croissant)';

  @override
  String get collectionGroupByCategoryTooltip => 'Grouper par catégorie';

  @override
  String collectionGroupByCategoryActiveTooltip(String tag) {
    return 'Groupé par $tag';
  }

  @override
  String get collectionGroupByNone => 'Aucun regroupement';

  @override
  String get collectionGroupByHeader => 'Catégorie';

  @override
  String get collectionGroupOther => 'Autres';

  @override
  String collectionGroupSectionSemantics(String label, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danses',
      one: '$count danse',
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
      other: '$count danses',
      one: '$count danse',
    );
    return '$label, $_temp0, sélection : $selected';
  }

  @override
  String get collectionExitSelectionTooltip => 'Quitter la sélection';

  @override
  String collectionSelectedCount(int count) {
    return 'Sélection : $count';
  }

  @override
  String collectionSelectAllTooltip(int count) {
    return 'Tout sélectionner ($count)';
  }

  @override
  String collectionDeselectAllTooltip(int count) {
    return 'Tout désélectionner ($count)';
  }

  @override
  String collectionSelectionNotShown(int selected, int hidden) {
    return 'Sélection : $selected ($hidden hors affichage)';
  }

  @override
  String get collectionDeselectNotShown => 'Désélectionner les non affichés';

  @override
  String get collectionAddTags => 'Ajouter des tags';

  @override
  String get collectionRemoveTags => 'Retirer des tags';

  @override
  String get collectionSetLevel => 'Définir le niveau';

  @override
  String get collectionSearchFieldLabel => 'Rechercher des danses';

  @override
  String get collectionSearchFieldHint => 'Titres, auteurs, figures, notes…';

  @override
  String get collectionSearchScopeLabel => 'Rechercher dans';

  @override
  String get collectionSearchScopeOmni => 'Tous les champs';

  @override
  String get collectionSearchScopeTitle => 'Titre';

  @override
  String get collectionSearchScopeAuthor => 'Auteur';

  @override
  String get collectionSearchScopeFigure => 'Figure';

  @override
  String get collectionClearSearchTooltip =>
      'Effacer le texte, les filtres, Par phrase et Avancé';

  @override
  String get collectionLoadError =>
      'Impossible de charger la collection. Rien n’a été modifié. Réessayez.';

  @override
  String collectionDuplicatedSnack(String title) {
    return 'Dupliquée sous le nom « $title ».';
  }

  @override
  String get collectionEmptyBody =>
      'Ajoutez ou importez une danse pour commencer — ou activez la recherche en ligne ci-dessus pour importer depuis une source en ligne.';

  @override
  String get collectionEmptyTitle => 'Votre collection est vide';

  @override
  String get collectionImportCardTitle => 'Ajoutez vos danses';

  @override
  String get collectionImportCardBody =>
      'Importez les danses que vous avez déjà, ou écrivez la première. « The Baby Rose » est là comme exemple pour vous repérer.';

  @override
  String get collectionBrowsePublishedCollections =>
      'Parcourir les collections publiées';

  @override
  String get collectionFiltersTitle => 'Filtres';

  @override
  String collectionFiltersActive(int count) {
    return 'Filtres (actifs : $count)';
  }

  @override
  String get collectionByPhraseTitle => 'Par phrase';

  @override
  String collectionByPhraseActive(int count) {
    return 'Par phrase (actifs : $count)';
  }

  @override
  String get collectionAdvancedTitle => 'Avancé';

  @override
  String get collectionAdvancedActive => 'Avancé (activé)';

  @override
  String searchToolActiveCount(String tool, int count) {
    return '$tool · $count';
  }

  @override
  String searchCriterionLabel(String facet, String value) {
    return '$facet : $value';
  }

  @override
  String searchCriterionRemove(String criterion) {
    return 'Retirer $criterion';
  }

  @override
  String searchCriteriaMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count de plus',
    );
    return '$_temp0';
  }

  @override
  String searchCriteriaMoreSemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de plus non affichés. Les afficher',
      one: '$count de plus non affiché. L’afficher',
    );
    return '$_temp0';
  }

  @override
  String get searchCriteriaAdvancedSemantics =>
      'La recherche avancée est activée. La modifier';

  @override
  String get searchCriteriaByPhraseSemantics =>
      'La recherche par phrase est activée. La modifier';

  @override
  String get searchCriterionTag => 'Tag';

  @override
  String get searchCriterionTune => 'Air';

  @override
  String searchCriterionTempoRange(int min, int max) {
    return '$min–$max BPM';
  }

  @override
  String searchCriterionTempoAtLeast(int min) {
    return '$min BPM ou plus rapide';
  }

  @override
  String searchCriterionTempoAtMost(int max) {
    return '$max BPM ou plus lent';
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
    return 'Retiré : $criterion';
  }

  @override
  String searchCriterionRatingSpoken(int min) {
    String _temp0 = intl.Intl.pluralLogic(
      min,
      locale: localeName,
      other: 'au moins $min étoiles',
      one: 'au moins $min étoile',
    );
    return '$_temp0';
  }

  @override
  String searchCriterionTempoRangeSpoken(int min, int max) {
    return '$min à $max BPM';
  }

  @override
  String searchCriterionNumberRangeSpoken(String lo, String hi) {
    return '$lo à $hi';
  }

  @override
  String searchCriterionLessThan(String value) {
    return 'inférieur à $value';
  }

  @override
  String searchCriterionGreaterThan(String value) {
    return 'supérieur à $value';
  }

  @override
  String searchCriterionEqualTo(String value) {
    return 'égal à $value';
  }

  @override
  String collectionDanceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danses',
      one: '$count danse',
    );
    return '$_temp0';
  }

  @override
  String get collectionSearchError =>
      'Impossible de lancer la recherche. Rien n’a été modifié. Réessayez.';

  @override
  String collectionSavedNotInResults(String title) {
    return 'Absente de ces résultats : $title. Votre recherche ou vos filtres l’excluent.';
  }

  @override
  String get collectionNoResults =>
      'Aucune danse ne correspond à votre recherche.';

  @override
  String get collectionBatchNoChanges => 'Aucune modification';

  @override
  String collectionBatchTagged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tags ajoutés à $count danses',
      one: 'Tags ajoutés à $count danse',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchUntagged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tags retirés de $count danses',
      one: 'Tags retirés de $count danse',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchLevelSet(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Niveau défini pour $count danses',
      one: 'Niveau défini pour $count danse',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchLevelCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Niveau effacé sur $count danses',
      one: 'Niveau effacé sur $count danse',
    );
    return '$_temp0';
  }

  @override
  String get collectionBatchMore => 'Plus d’actions par lot';

  @override
  String get collectionSetRating => 'Définir la note';

  @override
  String get collectionSetStatus => 'Définir le statut';

  @override
  String get collectionAddTunes => 'Ajouter des airs';

  @override
  String get collectionClearTunes => 'Effacer les airs';

  @override
  String get collectionEditCustomField => 'Modifier le champ personnalisé';

  @override
  String collectionBatchRatingSet(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Note définie pour $count danses',
      one: 'Note définie pour $count danse',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchRatingCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Note effacée sur $count danses',
      one: 'Note effacée sur $count danse',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchStatusSet(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Statut défini pour $count danses',
      one: 'Statut défini pour $count danse',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchTunesAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Airs ajoutés à $count danses',
      one: 'Airs ajoutés à $count danse',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchTunesCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Airs effacés de $count danses',
      one: 'Airs effacés de $count danse',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchCustomFieldSet(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Champ mis à jour sur $count danses',
      one: 'Champ mis à jour sur $count danse',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchCustomFieldCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Champ effacé sur $count danses',
      one: 'Champ effacé sur $count danse',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danses supprimées',
      one: '$count danse supprimée',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchDeletedAnnouncement(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count danses supprimées. Restaurez-les depuis Récemment supprimées.',
      one: '$count danse supprimée. Restaurez-la depuis Récemment supprimées.',
    );
    return '$_temp0';
  }

  @override
  String collectionSelectDanceLabel(String title) {
    return 'Sélectionner $title';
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
      other: '$count occurrences comptées',
      one: '$count occurrence comptée',
    );
    return '$_temp0';
  }

  @override
  String collectionRatingSemantic(int rating) {
    return 'Note : $rating sur 5 étoiles';
  }

  @override
  String collectionRowActionsSemantic(String title) {
    return 'Actions pour $title';
  }

  @override
  String get collectionSplitEmptyTitle => 'Sélectionner une danse';

  @override
  String get collectionSplitEmptySubtitle =>
      'Choisissez une danse dans la liste pour afficher ses détails.';

  @override
  String get collectionFacetType => 'Type';

  @override
  String get collectionFacetFormation => 'Formation';

  @override
  String get collectionFacetStatus => 'Statut';

  @override
  String get collectionFacetCallStatus => 'Historique d’appel';

  @override
  String get collectionFacetCalled => 'Appelées';

  @override
  String get collectionFacetNotCalled => 'Non appelées';

  @override
  String get collectionFacetHistoryInert =>
      'S’applique avec Appelées ou Non appelées';

  @override
  String get collectionFacetVenue => 'Lieu';

  @override
  String get collectionFacetVenueAny => 'Tous les lieux';

  @override
  String get collectionFacetVenueUnnamed => 'Lieu sans nom';

  @override
  String get collectionFacetVenueClear => 'Effacer le lieu';

  @override
  String get collectionFacetVenueSheetTitle => 'Lieu';

  @override
  String collectionFacetVenuePrograms(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programmes',
      one: '$count programme',
    );
    return '$_temp0';
  }

  @override
  String get collectionFacetVenueTyped => 'saisi';

  @override
  String get collectionFacetWithin => 'Période';

  @override
  String get collectionFacetWithinAnyTime => 'À tout moment';

  @override
  String get collectionFacetWithinNever => 'Jamais appelées';

  @override
  String collectionFacetWithinMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mois',
      one: '$count mois',
    );
    return '$_temp0';
  }

  @override
  String collectionFacetWithinMonthsSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mois, enregistrés',
      one: '$count mois, enregistré',
    );
    return '$_temp0';
  }

  @override
  String get collectionFacetWithinSince => 'Depuis une date…';

  @override
  String collectionFacetWithinSinceDate(String date) {
    return 'Depuis le $date';
  }

  @override
  String get collectionFacetLevel => 'Niveau';

  @override
  String get collectionFacetMinRating => 'Note minimale';

  @override
  String collectionFacetMinRatingChip(int min) {
    return '≥$min★';
  }

  @override
  String get collectionFacetTags => 'Tags';

  @override
  String get collectionFacetUntagged => 'Sans tag';

  @override
  String get collectionFacetTagsMatchLabel => 'Correspondance des tags';

  @override
  String get collectionFacetTagsMatchAll => 'Tous les tags';

  @override
  String get collectionFacetTagsMatchAllTooltip =>
      'Afficher les danses qui ont tous les tags choisis';

  @override
  String get collectionFacetTagsMatchAny => 'Au moins un';

  @override
  String get collectionFacetTagsMatchAnyTooltip =>
      'Afficher les danses qui ont au moins un des tags choisis';

  @override
  String get collectionFacetMeter => 'Mesure';

  @override
  String get collectionFacetMusicalKey => 'Tonalité';

  @override
  String get collectionFacetTempo => 'Tempo';

  @override
  String get collectionFacetSource => 'Source';

  @override
  String get collectionFacetAuthor => 'Auteur';

  @override
  String get collectionFacetNone =>
      'Aucun filtre disponible pour cette collection pour l’instant.';

  @override
  String get collectionFacetAllHidden =>
      'Tous les filtres sont masqués. Vous pouvez les afficher à nouveau dans Paramètres ▸ Collection.';

  @override
  String get collectionFacetMissingValue => 'Absent de votre bibliothèque';

  @override
  String get collectionFacetStaleFields =>
      'Champs personnalisés supprimés ou modifiés';

  @override
  String collectionFacetStaleFieldValue(String field, String value) {
    return '$field : $value';
  }

  @override
  String get collectionFacetClear => 'Effacer les filtres';

  @override
  String collectionFacetRemoveAuthor(String name) {
    return 'Retirer $name';
  }

  @override
  String get collectionFacetAuthorSearchHint => 'Rechercher des auteurs…';

  @override
  String get collectionFacetTunes => 'Airs';

  @override
  String get collectionFacetTunesSearchHint => 'Rechercher ou ajouter un air…';

  @override
  String collectionFacetAddTune(String name) {
    return 'Ajouter « $name »';
  }

  @override
  String collectionFacetRemoveTune(String name) {
    return 'Retirer $name';
  }

  @override
  String get collectionFacetOpContains => 'contient';

  @override
  String get collectionFacetOpEquals => 'égal à';

  @override
  String collectionFacetTextHint(String label) {
    return 'Filtrer par $label…';
  }

  @override
  String get collectionFacetTextClearTooltip => 'Effacer le filtre';

  @override
  String get collectionFacetNumOpEq => '=';

  @override
  String get collectionFacetNumOpLt => '<';

  @override
  String get collectionFacetNumOpGt => '>';

  @override
  String get collectionFacetNumOpBetween => 'entre';

  @override
  String get collectionFacetNumFrom => 'De';

  @override
  String get collectionFacetNumValue => 'Valeur';

  @override
  String get collectionFacetNumTo => 'À';

  @override
  String get collectionByPhraseOrdinalFirst => 'première phrase';

  @override
  String get collectionByPhraseOrdinalSecond => 'deuxième phrase';

  @override
  String get collectionByPhraseOrdinalThird => 'troisième phrase';

  @override
  String get collectionByPhraseOrdinalFourth => 'quatrième phrase';

  @override
  String collectionByPhraseOrdinalN(int number) {
    return 'phrase $number';
  }

  @override
  String collectionByPhraseCaption(String ordinal, String label) {
    return '$ordinal (généralement $label)';
  }

  @override
  String get collectionByPhraseContains => 'Contient';

  @override
  String get collectionByPhraseMustNotContain => 'Ne doit pas contenir';

  @override
  String collectionByPhraseFieldMatch(String caption) {
    return 'Contient, $caption';
  }

  @override
  String collectionByPhraseFieldExclude(String caption) {
    return 'Ne doit pas contenir, $caption';
  }

  @override
  String collectionByPhraseRemoveMove(String move, String field) {
    return 'Retirer $move de $field';
  }

  @override
  String get collectionQueryMatchLabel => 'Correspondance';

  @override
  String get collectionQueryGroupAll => 'Toutes';

  @override
  String get collectionQueryGroupAny => 'L’une de';

  @override
  String get collectionQueryGroupNone => 'Aucune de';

  @override
  String get collectionQueryTheseConditions => 'ces conditions';

  @override
  String get collectionQueryRemoveGroup => 'Retirer le groupe';

  @override
  String get collectionQueryEmptyGroup =>
      'Aucune condition pour l’instant — ajoutez-en une ci-dessous.';

  @override
  String get collectionQueryAddCondition => 'Ajouter une condition';

  @override
  String get collectionQueryHasFigure => 'Contient une figure';

  @override
  String get collectionQueryHasTag => 'Contient le tag';

  @override
  String collectionQueryHasTagUnavailable(String source) {
    return 'Contient le tag (indisponible sur $source)';
  }

  @override
  String get collectionQueryAnyFigure => 'Toute figure';

  @override
  String get collectionQueryTagLabel => 'Tag';

  @override
  String get collectionQueryTagHint => 'Choisir un tag';

  @override
  String get collectionQueryRemoveTag => 'Retirer le tag';

  @override
  String get collectionQuerySequenceThen => 'Séquence (puis)';

  @override
  String get collectionQueryConditionGroup => 'Groupe de conditions';

  @override
  String get collectionQueryAddButton => 'Ajouter';

  @override
  String get collectionQueryRemoveFigure => 'Retirer la figure';

  @override
  String get collectionQueryThenFirst => 'D’abord';

  @override
  String get collectionQueryThenConnector => 'puis';

  @override
  String get collectionQueryThenNext => 'Ensuite';

  @override
  String get collectionQueryRemoveSequence => 'Retirer la séquence';

  @override
  String get collectionQueryGroupFigures => 'Grouper les figures';

  @override
  String get collectionQueryFigureGroupMatch =>
      'Correspondance du groupe de figures';

  @override
  String get collectionQueryOfTheseFigures => 'ces figures';

  @override
  String get collectionQuerySingleFigure => 'Figure unique';

  @override
  String get collectionQueryAddFigure => 'Ajouter une figure';

  @override
  String get collectionQueryRemoveFigureGroup => 'Retirer le groupe de figures';

  @override
  String get collectionQueryMoveLabel => 'Mouvement';

  @override
  String get collectionQueryMoveHint => 'ex. swing';

  @override
  String get collectionQuerySectionLabel => 'Section';

  @override
  String get collectionQueryAnySection => 'Toute section';

  @override
  String collectionQueryAnyParam(String param) {
    return '$param : peu importe';
  }

  @override
  String collectionQueryParamNotOffered(String param, String value) {
    return '$param : $value (non proposé)';
  }

  @override
  String get collectionBatchLevelUnspecified => 'Non spécifié (effacer)';

  @override
  String get collectionBatchLevelConfirm => 'Définir';

  @override
  String get collectionBatchTagEmptyAdd =>
      'Aucun tag pour l’instant. Créez-en un ci-dessous.';

  @override
  String get collectionBatchTagEmptyRemove =>
      'Les danses sélectionnées n’ont pas de tags à retirer.';

  @override
  String get collectionCreateTagLabel => 'Créer un tag';

  @override
  String get collectionCreateTagButton => 'Créer le tag';

  @override
  String get collectionBatchApplyError =>
      'Impossible d’appliquer les modifications groupées. Réessayez.';

  @override
  String get collectionBatchTagAddConfirm => 'Ajouter';

  @override
  String get collectionBatchTagRemoveConfirm => 'Retirer';

  @override
  String collectionBatchRatingStars(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count étoiles',
      one: '$count étoile',
    );
    return '$_temp0';
  }

  @override
  String get collectionBatchRatingUnrated => 'Non noté (effacer)';

  @override
  String get collectionBatchRatingConfirm => 'Définir';

  @override
  String get collectionBatchStatusConfirm => 'Définir';

  @override
  String get collectionBatchTunesFieldLabel => 'Ajouter un air';

  @override
  String get collectionBatchTunesAddButton => 'Ajouter l’air à la liste';

  @override
  String get collectionBatchTunesEmpty =>
      'Saisissez un nom d’air et ajoutez-le à la liste.';

  @override
  String collectionBatchTunesRemove(String tune) {
    return 'Retirer $tune de la liste';
  }

  @override
  String get collectionBatchTunesConfirm => 'Ajouter';

  @override
  String get collectionBatchClearTunesConfirmTitle => 'Effacer les airs ?';

  @override
  String get collectionBatchClearTunesConfirmBody =>
      'Cette action retire tous les airs des danses sélectionnées. Vous pouvez l’annuler ensuite.';

  @override
  String get collectionBatchClearTunesConfirmButton => 'Effacer les airs';

  @override
  String get collectionBatchCustomFieldKeyLabel => 'Champ';

  @override
  String get collectionBatchCustomFieldClearOption => 'Effacer ce champ';

  @override
  String get collectionBatchCustomFieldEmpty =>
      'Aucun champ personnalisé défini pour l’instant.';

  @override
  String get collectionBatchCustomFieldNumberInvalid => 'Saisissez un nombre';

  @override
  String get collectionBatchCustomFieldConfirm => 'Appliquer';

  @override
  String get danceFiguresEmpty => 'Aucune figure pour l’instant.';

  @override
  String danceFigureBeats(int beats) {
    String _temp0 = intl.Intl.pluralLogic(
      beats,
      locale: localeName,
      other: '$beats temps',
      one: '$beats temps',
    );
    return '$_temp0';
  }

  @override
  String danceFigureNotCounted(String count) {
    return '$count, hors compte';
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
      one: '$phrases phrase',
    );
    return '$_temp0 de $bars';
  }

  @override
  String exportBarsOfBeats(String bars, int beats) {
    String _temp0 = intl.Intl.pluralLogic(
      beats,
      locale: localeName,
      other: '$beats temps',
      one: '$beats temps',
    );
    return '$bars à $_temp0';
  }

  @override
  String get exportNamedPhraseSeparator => ', ';

  @override
  String get exportLabelSeparator => ' : ';

  @override
  String danceFigureBars(String bars, int halfBars, int wholeBars) {
    String _temp0 = intl.Intl.pluralLogic(
      wholeBars,
      locale: localeName,
      other: '$bars mesures',
      one: '$bars mesure',
    );
    String _temp1 = intl.Intl.pluralLogic(
      halfBars,
      locale: localeName,
      other: '$_temp0',
      one: '$bars mesure',
    );
    return '$_temp1';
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
    return 'mesures $first à $last';
  }

  @override
  String danceFigureBarSemantic(int bar) {
    return 'mesure $bar';
  }

  @override
  String get danceEditorBarsLabel => 'Mesures';

  @override
  String get danceEditorStepUntimed => 'Sans durée propre';

  @override
  String danceEditorBarsRangeError(int max) {
    return 'Saisissez des mesures entières ou des demi-mesures, jusqu’à $max';
  }

  @override
  String danceEditorBarsSpanRangeError(String min, int max) {
    return 'Saisissez de $min à $max mesures';
  }

  @override
  String danceEditorHalfBarRefused(int beatsPerBar) {
    return 'Mesures entières seulement, avec $beatsPerBar temps par mesure';
  }

  @override
  String danceEditorMeterFigureBarsKept(int beatsPerBar) {
    String _temp0 = intl.Intl.pluralLogic(
      beatsPerBar,
      locale: localeName,
      other: '$beatsPerBar temps',
      one: '$beatsPerBar temps',
    );
    return 'Les temps des figures ont été modifiés pour que chacune garde ses mesures, désormais de $_temp0.';
  }

  @override
  String danceEditorMeterFigureBarsNotKept(int beatsPerBar) {
    String _temp0 = intl.Intl.pluralLogic(
      beatsPerBar,
      locale: localeName,
      other: '$beatsPerBar temps',
      one: '$beatsPerBar temps',
    );
    return 'Temps des figures inchangés : toutes les figures ne pouvaient pas garder exactement leurs mesures, elles se lisent donc en mesures de $_temp0. Vérifiez-les.';
  }

  @override
  String get danceEditorPhraseFigureBarsKept =>
      'Les temps des figures ont été modifiés pour que chacune garde ses mesures.';

  @override
  String get danceEditorPhraseFigureBarsNotKept =>
      'Temps des figures inchangés : toutes les figures ne pouvaient pas garder exactement leurs mesures, elles se lisent donc dans les mesures de chaque phrase. Vérifiez-les.';

  @override
  String get danceEditorSequenceSpanLabel => 'Mesures totales';

  @override
  String get danceEditorSequenceSpanEmptyHelp =>
      'Laissez vide pour additionner les mesures des étapes, ou indiquez les mesures de toute la séquence, comme « A, B et C aux mesures 1–4 ».';

  @override
  String get danceEditorSequenceSpanHelp =>
      'Les étapes se partagent ces mesures, et chacune peut laisser ses propres mesures vides.';

  @override
  String danceEditorSequenceSpanMismatch(String steps, String span) {
    return 'Les étapes durent $steps, mais la séquence dure $span.';
  }

  @override
  String danceEditorSequenceSpanNoRoom(String steps, String span) {
    return 'Les étapes ayant leurs propres mesures durent $steps sur les $span de la séquence, sans rien laisser aux autres.';
  }

  @override
  String get danceEditorSequenceSpanBeatsLabel => 'Temps total';

  @override
  String get danceEditorSequenceSpanBeatsEmptyHelp =>
      'Laissez vide pour additionner les temps des étapes, ou indiquez les temps de toute la séquence, comme « forward again and swing (8) ».';

  @override
  String get danceEditorSequenceSpanBeatsHelp =>
      'Les étapes se partagent ces temps, et chacune peut laisser ses propres temps vides.';

  @override
  String danceEditorSequenceSpanBeatsNoRoom(String steps, String span) {
    return 'Les étapes ayant leurs propres temps durent $steps sur les $span de la séquence, sans rien laisser aux autres.';
  }

  @override
  String danceEditorSequenceOverPhraseTimed(String length, String limit) {
    return 'Cette séquence dure $length, plus que sa phrase ($limit).';
  }

  @override
  String get danceFigureProgressionSemantic => 'progression';

  @override
  String danceFigureNote(String note) {
    return 'note : $note';
  }

  @override
  String get danceScreenTitle => 'Danse';

  @override
  String get danceNotFound => 'Danse introuvable.';

  @override
  String get danceLoadError =>
      'Impossible de charger cette danse. Rien n’a été modifié. Réessayez.';

  @override
  String get danceEditFab => 'Modifier';

  @override
  String get danceDuplicateTooltip => 'Dupliquer la danse';

  @override
  String get danceDeleteTooltip => 'Supprimer la danse';

  @override
  String get danceMoreActions => 'Plus d’actions';

  @override
  String danceDialectMenuHeading(String danceType) {
    return 'Dialecte de toutes les danses de type $danceType';
  }

  @override
  String get danceManageDialects => 'Gérer les dialectes…';

  @override
  String get programsMoreActions => 'Plus d’actions';

  @override
  String get programsFormMatchLabel => 'Correspondance des types';

  @override
  String get programsFormMatchOnly => 'Uniquement';

  @override
  String get programsFormMatchOnlyTooltip =>
      'Programmes composés uniquement des types choisis';

  @override
  String get programsFormMatchIncludes => 'Contient';

  @override
  String get programsFormMatchIncludesTooltip =>
      'Programmes qui contiennent le type choisi';

  @override
  String get danceSectionFigures => 'Figures';

  @override
  String get danceSectionCallingNotes => 'Notes d’appel';

  @override
  String get danceSectionWalkthrough => 'Déroulé';

  @override
  String get danceFiguresUnreadable => 'Ces figures ne peuvent pas être lues.';

  @override
  String get danceTunesUnreadable => 'Ces airs ne peuvent pas être lus.';

  @override
  String get danceUnreadableReassurance =>
      'Rien n’a été supprimé. Ce qui a été enregistré est conservé tel quel, et modifier autre chose dans cette danse ne le remplacera pas.';

  @override
  String get danceEditorFiguresUnreadable =>
      'Les figures enregistrées sont illisibles, elles ne sont donc pas affichées ici. Elles sont conservées telles quelles, sauf si vous ajoutez vous-même des figures.';

  @override
  String get danceEditorTunesUnreadable =>
      'Les airs enregistrés ne peuvent pas être lus et ne sont donc pas affichés ici. Ils sont conservés tels quels, sauf si vous ajoutez vos propres airs.';

  @override
  String get danceListUnreadableBadge => 'Illisible';

  @override
  String danceRowMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count de plus',
    );
    return '$_temp0';
  }

  @override
  String danceRowMoreSemantics(int count, String title, String hidden) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Afficher $count de plus pour $title : $hidden',
      one: 'Afficher $count de plus pour $title : $hidden',
    );
    return '$_temp0';
  }

  @override
  String get danceRowShowLess => 'Afficher moins';

  @override
  String danceRowShowLessSemantics(String title) {
    return 'Afficher moins de détails pour $title';
  }

  @override
  String get danceSectionTunes => 'Airs';

  @override
  String get danceSectionLinks => 'Liens';

  @override
  String danceSectionLinksFolded(int count) {
    return 'Liens ($count)';
  }

  @override
  String get danceMissingRelated => '(danse manquante)';

  @override
  String get danceSectionPublishedSources => 'Sources publiées';

  @override
  String get danceSectionCustomFields => 'Champs personnalisés';

  @override
  String get danceSectionCallingHistory => 'Historique d’appel';

  @override
  String callingHistoryEventDate(String date) {
    return 'Date de l’événement : $date';
  }

  @override
  String callingHistoryMarkedDate(String date) {
    return 'Date du marquage : $date';
  }

  @override
  String callingHistoryEditedDate(String date) {
    return 'Dernière modification du programme : $date';
  }

  @override
  String get callingHistoryAbout => 'À propos de l’historique d’appel';

  @override
  String get callingHistorySettings => 'Paramètres de l’historique d’appel';

  @override
  String get callingHistoryCountMeaning =>
      '×N compte les créneaux de programme inclus, pas les danses confirmées comme jouées. Une même danse peut compter plusieurs fois dans un programme.';

  @override
  String get callingHistoryDateMeaning =>
      'La date indique d’abord le jour de l’événement, sinon le jour du marquage, sinon la dernière modification du programme. L’absence de marque ne signifie pas que la danse n’a pas été jouée.';

  @override
  String get callingHistoryRequireMarksHelp =>
      'Pour ne compter que les créneaux marqués, activez Exiger « marquer comme joué » pour l’historique d’appel. Cela change les éléments inclus ; aucune marque n’est ajoutée ni retirée.';

  @override
  String get callingHistoryRequireMarksOnHelp =>
      'Exiger « marquer comme joué » pour l’historique d’appel est activé : seuls les créneaux marqués comptent. Cela change les éléments inclus ; aucune marque n’est ajoutée ni retirée.';

  @override
  String get callingHistoryPrimaryRule =>
      'Les créneaux principaux comptent sans marque « joué » ; les alternatives ne comptent que si elles sont marquées.';

  @override
  String get callingHistoryMarkedRule =>
      'Seuls les créneaux marqués comme joués comptent.';

  @override
  String get callingHistoryEventRequired => 'Une date d’événement est requise.';

  @override
  String get callingHistoryEventOptional =>
      'Une date d’événement n’est pas requise.';

  @override
  String get callingHistoryAllCallers =>
      'Périmètre des callers : tous les callers.';

  @override
  String callingHistoryNamedCaller(String caller) {
    return 'Périmètre des callers : $caller et les programmes sans caller indiqué.';
  }

  @override
  String get callingHistoryConfiguredCaller =>
      'Le périmètre des callers suit les paramètres de l’historique d’appel.';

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
    return '$countLabel. $policy Consultez À propos de l’historique d’appel dans la vue détaillée de la danse.';
  }

  @override
  String get danceCallingHistoryEmpty =>
      'Pas encore incluse dans un programme.';

  @override
  String danceCallingHistoryNoneCounts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Dans $count programmes, mais aucun ne compte selon vos paramètres d’historique d’appel.',
      one:
          'Dans $count programme, mais il ne compte pas selon vos paramètres d’historique d’appel.',
    );
    return '$_temp0 À propos de l’historique d’appel explique pourquoi.';
  }

  @override
  String get danceCallingHistoryError =>
      'Impossible de charger l’historique d’appel. Rien n’a été modifié. Réessayez.';

  @override
  String danceVenueCallCount(int count, String venue) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Appelée $count fois à $venue',
      one: 'Appelée $count fois à $venue',
    );
    return '$_temp0';
  }

  @override
  String get danceShowCanonicalTerms => 'Afficher les termes canoniques';

  @override
  String get danceCanonicalToggleLabel => 'Canonique';

  @override
  String get danceRoleTermsOverrideNote =>
      'Affichée avec larks et robins : l’auteur de cette danse a demandé qu’elle ne soit jamais appelée qu’avec ces termes de rôle ; les termes de rôle de votre dialecte ne sont donc pas utilisés ici.';

  @override
  String danceProvenanceVia(String source) {
    return 'via $source';
  }

  @override
  String get danceProvenanceSourceManual => 'une saisie manuelle';

  @override
  String get danceProvenanceFromManual => 'une saisie manuelle';

  @override
  String get danceProvenanceViaPublishedCollection => 'une collection publiée';

  @override
  String get danceProvenanceSourceJson => 'un import JSON';

  @override
  String get danceLinkKindVideo => 'vidéo';

  @override
  String get danceLinkKindSource => 'lien source';

  @override
  String get danceLinkKindLink => 'lien';

  @override
  String danceOpenLinkSemantic(String kind, String display) {
    return 'Ouvrir $kind : $display';
  }

  @override
  String danceOpenProgramSemantic(String title, String details) {
    return 'Ouvrir le programme : $title, $details';
  }

  @override
  String danceHalfStatsFirstHalf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Appelée $count fois en première partie',
      one: 'Appelée $count fois en première partie',
    );
    return '$_temp0';
  }

  @override
  String danceHalfStatsSecondHalf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fois en deuxième partie',
      one: '$count fois en deuxième partie',
    );
    return '$_temp0';
  }

  @override
  String danceHalfStatsOpened(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'a ouvert la première partie $count fois',
      one: 'a ouvert la première partie $count fois',
    );
    return '$_temp0';
  }

  @override
  String danceHalfStatsClosed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'a clôturé la soirée (dernière danse de la deuxième partie) $count fois',
      one:
          'a clôturé la soirée (dernière danse de la deuxième partie) $count fois',
    );
    return '$_temp0';
  }

  @override
  String danceHalfStatsSemanticLabel(String description) {
    return 'Répartition par partie : $description';
  }

  @override
  String get danceSourceUnknown => '(source inconnue)';

  @override
  String danceSourcePage(String page) {
    return 'p. $page';
  }

  @override
  String danceSourceNumber(String number) {
    return 'n° $number';
  }

  @override
  String danceOpenSourceLinkSemantic(String title) {
    return 'Ouvrir le lien source : $title';
  }

  @override
  String danceSourceSemanticPrefix(String title) {
    return 'Source : $title';
  }

  @override
  String danceOpenDanceCrossRefSemantic(String title) {
    return 'Ouvrir la danse : $title';
  }

  @override
  String get commonAddToProgram => 'Ajouter au programme';

  @override
  String get programsEmptyTitle => 'Aucun programme pour l’instant';

  @override
  String get programsAddToProgramEmptyBody =>
      'Créez un programme pour commencer à construire une liste de danses.';

  @override
  String get programsCreateWithDance =>
      'Créer un nouveau programme avec cette danse';

  @override
  String programsAddDanceToProgramSemantic(
    String danceTitle,
    String programTitle,
    String details,
  ) {
    return 'Ajouter « $danceTitle » à $programTitle, $details';
  }

  @override
  String get programsDanceInThisProgram => 'Dans ce programme';

  @override
  String programsDanceInThisProgramCount(int count) {
    return 'Dans ce programme ×$count';
  }

  @override
  String get programsAddAgainTitle => 'Déjà dans ce programme';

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
          '« $danceTitle » est déjà $count fois dans « $programTitle ». L’ajouter à nouveau ?',
      one:
          '« $danceTitle » est déjà dans « $programTitle ». L’ajouter à nouveau ?',
      zero:
          '« $danceTitle » est déjà $count fois dans « $programTitle ». L’ajouter à nouveau ?',
    );
    return '$_temp0';
  }

  @override
  String programsSlotRepeated(int count, String slots) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Aussi dans les créneaux $slots',
      one: 'Aussi dans le créneau $slots',
    );
    return '$_temp0';
  }

  @override
  String get programsSlotRepeatedElsewhere =>
      'Aussi ailleurs dans ce programme';

  @override
  String get programsAddAgain => 'Ajouter à nouveau';

  @override
  String get programsAddToProgramSearchHint => 'Rechercher un programme';

  @override
  String get programsAddToProgramSearchClear => 'Effacer la recherche';

  @override
  String get programsAddToProgramNoMatches =>
      'Aucun programme ne correspond à votre recherche.';

  @override
  String programsAddToProgramPerformedGroup(int count) {
    return 'Joué ($count)';
  }

  @override
  String programsAddedToProgramSnack(String danceTitle, String programTitle) {
    return '« $danceTitle » ajoutée à $programTitle.';
  }

  @override
  String get programsNewProgram => 'Nouveau programme';

  @override
  String programsCreatedProgramSnack(String programTitle, String danceTitle) {
    return '« $programTitle » créé avec « $danceTitle ».';
  }

  @override
  String get dancePerformTooltip => 'Exécuter cette danse';

  @override
  String get performDialectScope => 'Pour cette animation uniquement';

  @override
  String performDialectSwitchTooltip(String dialect, String form) {
    return 'Changer de dialecte : $dialect. $form. Pour cette animation uniquement.';
  }

  @override
  String get commonSwitchDialectTooltip => 'Changer de dialecte';

  @override
  String get programsStatusDraft => 'Brouillon';

  @override
  String get programsStatusFinalized => 'Finalisé';

  @override
  String get programsStatusPerformed => 'Joué';

  @override
  String get programsNoLongerExists => 'Ce programme n’existe plus.';

  @override
  String get programsUntitledDanceFallback => 'danse';

  @override
  String programsAddedDanceSnack(String title) {
    return '« $title » ajoutée.';
  }

  @override
  String programsAddedDanceAnnounce(String title) {
    return '$title ajoutée au programme.';
  }

  @override
  String get programsAddedNoteAnnounce => 'Note ajoutée au programme.';

  @override
  String get programsAddedBreakAnnounce => 'Pause ajoutée au programme.';

  @override
  String get programsMarkedAllPerformed =>
      'Toutes les danses marquées comme jouées.';

  @override
  String get programsMarkedAllPerformedExceptAlternates =>
      'Toutes les danses marquées comme jouées, sauf les alternatives. Marquez vous-même une alternative si vous l’avez appelée.';

  @override
  String get programsMarkedAllPerformedSetStatus =>
      'Toutes les danses marquées comme jouées, et statut passé à Joué.';

  @override
  String get programsMarkedAllPerformedExceptAlternatesSetStatus =>
      'Toutes les danses marquées comme jouées, sauf les alternatives, et statut passé à Joué. Marquez vous-même une alternative si vous l’avez appelée.';

  @override
  String programsSavedSnack(String title) {
    return '« $title » enregistré.';
  }

  @override
  String get programsSaveError =>
      'Impossible d’enregistrer le programme. Vos modifications sont toujours là. Réessayez.';

  @override
  String get programsUndoPerformedError =>
      'Impossible d’annuler. Les marques « joué » sont toujours enregistrées.';

  @override
  String get programsUndoRefreshError =>
      'L’annulation a été enregistrée, mais l’éditeur n’a pas pu s’actualiser. Rouvrez le programme pour la voir.';

  @override
  String programsDuplicatedSnack(String title) {
    return 'Dupliqué sous le nom « $title ».';
  }

  @override
  String programsDeletedSnack(String title) {
    return '« $title » supprimé.';
  }

  @override
  String get programsArchive => 'Archiver';

  @override
  String get programsUnarchive => 'Désarchiver';

  @override
  String programsArchivedSnack(String title) {
    return '« $title » archivé.';
  }

  @override
  String programsUnarchivedSnack(String title) {
    return '« $title » désarchivé.';
  }

  @override
  String get programsArchivedLabel => 'Archivé';

  @override
  String get programsShowArchived => 'Afficher les archivés';

  @override
  String get programsHideArchived => 'Masquer les archivés';

  @override
  String get programsAllArchivedTitle => 'Aucun programme à afficher';

  @override
  String get programsAllArchivedBody => 'Tous vos programmes sont archivés.';

  @override
  String get programsDiscardTitle => 'Abandonner les modifications ?';

  @override
  String get programsDiscardBody =>
      'Vous avez des modifications non enregistrées dans ce programme.';

  @override
  String get programsKeepEditing => 'Continuer la modification';

  @override
  String get programsDiscard => 'Abandonner';

  @override
  String get programsDraftTitle => 'Brouillon non enregistré';

  @override
  String get programsDraftBody =>
      'Vous avez un brouillon non enregistré pour ce programme. Voulez-vous le restaurer ?';

  @override
  String programsDraftAnotherNewProgramBody(String title) {
    return 'Vous avez un brouillon non enregistré d’un autre nouveau programme, « $title ». Voulez-vous le restaurer au lieu d’en commencer un nouveau ?';
  }

  @override
  String get programsDraftAnotherNewProgramUntitledBody =>
      'Vous avez un brouillon non enregistré d’un autre nouveau programme, encore sans titre. Voulez-vous le restaurer au lieu d’en commencer un nouveau ?';

  @override
  String get programsDraftRestore => 'Restaurer';

  @override
  String get programsDraftDiscard => 'Abandonner';

  @override
  String get programsBuildProgram => 'Construire le programme';

  @override
  String get programsBuildTab => 'Construire';

  @override
  String get programsMatrixTab => 'Matrice';

  @override
  String get programsPerformTooltip => 'Exécuter ce programme';

  @override
  String get programsMarkAllPerformedTooltip => 'Tout marquer comme joué';

  @override
  String get commonSave => 'Enregistrer';

  @override
  String get programsLoading => 'Chargement du programme';

  @override
  String get programsLoadError =>
      'Impossible de charger le programme. Rien n’a été modifié. Réessayez.';

  @override
  String get programsUndoRecoveryFailed =>
      'Impossible de recharger le programme après cette annulation. Revenez en arrière et rouvrez-le pour voir son état actuel.';

  @override
  String get programsDeletedDanceFallback => '(danse supprimée)';

  @override
  String get programsRestoreDeletedDance =>
      'Restaurer depuis Récemment supprimées';

  @override
  String programsRestoreDeletedDanceError(String title) {
    return 'Impossible de restaurer « $title ». La danse est toujours dans Récemment supprimées.';
  }

  @override
  String get programsBlankedDanceTitle => 'Danse supprimée';

  @override
  String get programsSlotsLabel => 'Créneaux';

  @override
  String get programsSlotsHelper =>
      'Chaque créneau est une place dans votre liste de danses : une danse, une note ou une pause.';

  @override
  String get programsAddDanceButton => 'Ajouter une danse';

  @override
  String get programsAddNoteBreakButton => 'Ajouter une note';

  @override
  String get programsInsertBreakButton => 'Insérer une pause';

  @override
  String get programsBreakSlotLabel => 'Pause';

  @override
  String get programsAddADanceSheetTitle => 'Ajouter une danse';

  @override
  String get commonClose => 'Fermer';

  @override
  String get viewDetails => 'Voir les détails';

  @override
  String get programsNoDateSet => 'Aucune date définie';

  @override
  String get programsTitleLabel => 'Titre';

  @override
  String get programsTitleHint => 'ex. Contra du vendredi soir';

  @override
  String get programsTitleRequired => 'Un titre est obligatoire.';

  @override
  String get programsEventDateLabel => 'Date de l’événement';

  @override
  String get programsSetDate => 'Définir la date';

  @override
  String get programsChangeDate => 'Modifier';

  @override
  String get programsClearEventDate => 'Effacer la date de l’événement';

  @override
  String get programsStartTimeLabel => 'Heure de début';

  @override
  String get programsEndTimeLabel => 'Heure de fin';

  @override
  String get programsLessonTimeLabel => 'Cours débutants';

  @override
  String get programsArrivalTimeLabel => 'Arrivée avant';

  @override
  String get programsNoTimeSet => 'Non définie';

  @override
  String get programsSetTime => 'Définir';

  @override
  String get programsChangeTime => 'Modifier';

  @override
  String programsSetTimeFor(String field) {
    return 'Définir : $field';
  }

  @override
  String programsChangeTimeFor(String field) {
    return 'Modifier : $field';
  }

  @override
  String programsClearTime(String field) {
    return 'Effacer : $field';
  }

  @override
  String get programsTimeNextDay => 'Se termine le lendemain';

  @override
  String programsVenueUsualTimeHint(String time) {
    return 'Horaire habituel du lieu : $time';
  }

  @override
  String programsSummaryLessonTime(String time) {
    return 'Cours $time';
  }

  @override
  String programsSummaryDanceTime(String times) {
    return 'Bal $times';
  }

  @override
  String programsSummaryArriveBy(String time) {
    return 'Arrivée avant $time';
  }

  @override
  String get programsVenueLabel => 'Lieu';

  @override
  String get programsVenueHint => 'ex. Salle polyvalente';

  @override
  String programsVenueLinkedHint(String venueName) {
    return 'Également lié au lieu enregistré : $venueName. Activez les lieux réutilisables dans les Paramètres pour le consulter ou le modifier.';
  }

  @override
  String get programsVenueLinkedHintNoName =>
      'Également lié à un lieu enregistré. Activez les lieux réutilisables dans les Paramètres pour le consulter ou le modifier.';

  @override
  String get programsVenueLinkedHintFallbackName => 'un lieu enregistré';

  @override
  String programsVenueLegacyTextHint(String venueText) {
    return 'Lieu saisi précédemment : « $venueText ». Liez un lieu enregistré ci-dessous pour utiliser des détails réutilisables — votre texte saisi est conservé.';
  }

  @override
  String get programsBandLabel => 'Orchestre';

  @override
  String get programsBandHint => 'ex. Les Violoneux';

  @override
  String get programsCallerLabel => 'Caller';

  @override
  String get programsCallerHint => 'Caller principal de l’événement';

  @override
  String get programsDancerLevelLabel => 'Niveau des danseurs';

  @override
  String get programsDancerLevelHint => 'ex. Tous niveaux, Expérimenté';

  @override
  String get programsNotesLabel => 'Notes';

  @override
  String get programsPayLabel => 'Cachet';

  @override
  String get programsPayHint => 'ex. 250,00';

  @override
  String get programsPayCurrencyLabel => 'Devise';

  @override
  String get programsPayInvalid =>
      'Saisissez un montant comme 250 ou 250,50 dans cette devise.';

  @override
  String get programsAutoSavePausedNoTitle =>
      'Enregistrement automatique en pause : donnez un titre au programme.';

  @override
  String get programsAutoSavePausedPay =>
      'Enregistrement automatique en pause : corrigez le montant du cachet.';

  @override
  String get programsAutoSavePausedInvalid =>
      'Enregistrement automatique en pause : ces modifications ne peuvent pas encore être enregistrées.';

  @override
  String get programsStatusFieldLabel => 'Statut';

  @override
  String get programsStatusHelper =>
      'Enregistrer le passage à Joué marque comme jouée chaque danse non marquée, sauf les alternatives. Revenir à un autre statut conserve les marques.';

  @override
  String get programsStatusHelperMarkAllSetsStatus =>
      'Enregistrer le passage à Joué marque comme jouée chaque danse non marquée, sauf les alternatives, et Tout marquer comme joué choisit ce statut. Revenir à un autre statut conserve les marques.';

  @override
  String get programsHideAlternatesTitle =>
      'Masquer les alternatives dans la liste de danses';

  @override
  String get programsHideAlternatesSubtitle =>
      'Omet les créneaux ALT du PDF et de la liste de danses exportée, et du résumé tant qu’ils ne sont pas marqués comme joués. L’éditeur de programme affiche toujours tous les créneaux.';

  @override
  String get programsDialectFieldLabel => 'Dialecte pour Perform';

  @override
  String get programsDialectUseApp => 'Utiliser le dialecte de l’application';

  @override
  String programsDialectUnavailable(String name) {
    return '$name (indisponible)';
  }

  @override
  String get programsDialectHelper =>
      'Utilisé uniquement dans le mode Perform de ce programme. L’éditeur, le résumé et les exports gardent le dialecte de l’application.';

  @override
  String programsWarningCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count avertissements',
      one: '$count avertissement',
    );
    return '$_temp0';
  }

  @override
  String get programsAddNoteBreakDialogTitle => 'Ajouter une note';

  @override
  String get programsFreeTextLabel => 'Texte';

  @override
  String get programsFreeTextHint => 'ex. Valse, annonce';

  @override
  String get commonAdd => 'Ajouter';

  @override
  String get programsTitle => 'Programmes';

  @override
  String get programsSearchTooltip => 'Rechercher des programmes';

  @override
  String get programsSearchHint => 'Rechercher des programmes…';

  @override
  String get programsSortTitle => 'Titre';

  @override
  String get programsSortRecentlyUpdated => 'Récemment mis à jour';

  @override
  String get programsSortEventDate => 'Date de l’événement';

  @override
  String programsSortByTooltip(String label) {
    return 'Trier par ($label)';
  }

  @override
  String get programsListLoadError =>
      'Impossible de charger vos programmes. Rien n’a été modifié. Réessayez.';

  @override
  String get programsListEmptyBody =>
      'Créez des listes de danses pour vos événements ici. Créez votre premier programme pour commencer.';

  @override
  String programsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programmes',
      one: '$count programme',
    );
    return '$_temp0';
  }

  @override
  String get programsSummaryTitle => 'Programme';

  @override
  String get programsEditProgram => 'Modifier le programme';

  @override
  String get programsSummaryUnavailable =>
      'Ce programme n’est plus disponible.';

  @override
  String get programsPerformDisabledTooltip =>
      'Ajoutez au moins un créneau pour exécuter ce programme';

  @override
  String programsSummaryBand(String band) {
    return 'Orchestre : $band';
  }

  @override
  String programsSummaryCaller(String caller) {
    return 'Caller : $caller';
  }

  @override
  String programsSummaryLevel(String level) {
    return 'Niveau : $level';
  }

  @override
  String programsSummaryPay(String amount) {
    return 'Cachet : $amount';
  }

  @override
  String programsSetListHeader(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danses',
      one: '$count danse',
    );
    return 'Liste de danses ($_temp0)';
  }

  @override
  String programsSetListHeaderWithNotes(int dances, int notes) {
    String _temp0 = intl.Intl.pluralLogic(
      dances,
      locale: localeName,
      other: '$dances danses',
      one: '$dances danse',
    );
    String _temp1 = intl.Intl.pluralLogic(
      notes,
      locale: localeName,
      other: '$notes notes',
      one: '$notes note',
    );
    return 'Liste de danses ($_temp0 · $_temp1)';
  }

  @override
  String get programsSummaryEmptySetList =>
      'Aucun créneau pour l’instant — ouvrez l’éditeur de programme pour ajouter des danses.';

  @override
  String programsSummaryGuest(String caller) {
    return 'Invité : $caller';
  }

  @override
  String programsPlannedMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get programsAltBadge => 'Alt';

  @override
  String get programsDanceUnavailable => 'Danse indisponible';

  @override
  String get programsSummaryNoCues => 'Aucune figure, note ni déroulé';

  @override
  String programsSummaryNote(String note) {
    return 'Note : $note';
  }

  @override
  String programsSummaryAlternateSemantic(String title) {
    return 'Alternative : $title';
  }

  @override
  String get programsPerformed => 'Joué';

  @override
  String programsDanceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danses',
      one: '$count danse',
    );
    return '$_temp0';
  }

  @override
  String programsDanceAndNoteCount(int dances, int notes) {
    String _temp0 = intl.Intl.pluralLogic(
      dances,
      locale: localeName,
      other: '$dances danses',
      one: '$dances danse',
    );
    String _temp1 = intl.Intl.pluralLogic(
      notes,
      locale: localeName,
      other: '$notes notes',
      one: '$notes note',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String programsMarkAllBothMarkedCue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count positions ont maintenant la danse prévue et son alternative marquées.',
      one:
          '$count position a maintenant la danse prévue et son alternative marquées.',
    );
    return '$_temp0';
  }

  @override
  String get programsMarkAllBothMarkedReview => 'Examiner';

  @override
  String programsMarkAllBothMarkedRevealed(String dance) {
    return '$dance et son alternative sont toutes deux marquées comme jouées.';
  }

  @override
  String get programsSlotNoteFallback => 'Note';

  @override
  String get programsSlotEditorEmptyTitle => 'Aucun créneau pour l’instant';

  @override
  String get programsSlotEditorEmptyBody =>
      'Ajoutez une danse ou une note pour commencer.';

  @override
  String get programsSlotMovedUp => 'Créneau déplacé vers le haut.';

  @override
  String get programsSlotMovedDown => 'Créneau déplacé vers le bas.';

  @override
  String get programsMarkedPrimary => 'Marqué comme principal.';

  @override
  String get programsMarkedAlternate => 'Marqué comme alternative.';

  @override
  String get programsMarkedPerformed => 'Marqué comme joué.';

  @override
  String programsSummaryPerformedToggleOn(String title) {
    return '$title : joué';
  }

  @override
  String programsSummaryPerformedToggleOff(String title) {
    return '$title : non joué';
  }

  @override
  String programsSummaryMarkPerformedTooltip(String title) {
    return 'Marquer $title comme joué';
  }

  @override
  String programsSummaryClearPerformedTooltip(String title) {
    return 'Effacer la marque « joué » sur $title';
  }

  @override
  String programsSummaryMarkedPerformedSnack(String title) {
    return '$title marqué comme joué.';
  }

  @override
  String programsSummaryClearedPerformedSnack(String title) {
    return 'Marque « joué » effacée sur $title.';
  }

  @override
  String get programsSummaryPerformedToggleError =>
      'Impossible de mettre à jour la marque « joué ». Réessayez.';

  @override
  String get programsSummaryUndoPerformedToggleError =>
      'Impossible d’annuler ce changement de la marque « joué ». Réessayez.';

  @override
  String get programsPerformedCleared => 'Marque « joué » effacée.';

  @override
  String programsRemovedSlot(String name) {
    return '« $name » retiré.';
  }

  @override
  String programsAlternatePromoted(String name) {
    return '$name prend sa place.';
  }

  @override
  String programsAltMoveOutTitle(String name) {
    return 'Où placer « $name » ?';
  }

  @override
  String programsAltMoveOutBody(String name, String target) {
    return '« $name » est une danse alternative et a été éloignée de sa danse principale. La définir comme principale ici, ou comme alternative de « $target » ?';
  }

  @override
  String programsAltMoveOutBodyPrimaryOnly(String name) {
    return '« $name » est une danse alternative et a été éloignée de sa danse principale. La définir comme principale ici ?';
  }

  @override
  String get programsAltMoveOutMakePrimary => 'Définir comme principal';

  @override
  String programsAltMoveOutMakeAlternate(String target) {
    return 'Définir comme alternative de « $target »';
  }

  @override
  String programsAltMovedOutPrimary(String name) {
    return '« $name » est maintenant principale.';
  }

  @override
  String programsAltMovedOutAlternate(String name, String target) {
    return '« $name » est maintenant une alternative de « $target ».';
  }

  @override
  String get programsAltOrdinal => 'ALT';

  @override
  String programsDragToReorder(String title) {
    return 'Faire glisser pour réorganiser $title';
  }

  @override
  String programsMoveSlotUp(String title) {
    return 'Déplacer $title vers le haut';
  }

  @override
  String programsMoveSlotDown(String title) {
    return 'Déplacer $title vers le bas';
  }

  @override
  String programsCutSlot(String title) {
    return 'Couper $title';
  }

  @override
  String programsMoreActionsForSlot(String title) {
    return 'Plus d’actions pour $title';
  }

  @override
  String get programsAddDanceBeforeMenu => 'Ajouter une danse avant';

  @override
  String get programsAddDanceAfterMenu => 'Ajouter une danse après';

  @override
  String programsAddBeforeSheetTitle(String title) {
    return 'Ajouter avant $title';
  }

  @override
  String programsAddAfterSheetTitle(String title) {
    return 'Ajouter après $title';
  }

  @override
  String programsAddingBeforeBanner(String title) {
    return 'Ajout avant $title';
  }

  @override
  String programsAddingAfterBanner(String title) {
    return 'Ajout après $title';
  }

  @override
  String programsAddedDanceBeforeAnnounce(String title, String target) {
    return '$title ajoutée avant $target.';
  }

  @override
  String programsAddedDanceAfterAnnounce(String title, String target) {
    return '$title ajoutée après $target.';
  }

  @override
  String get programsInsertionCancelledAnnounce =>
      'Annulé. Les nouvelles danses s’ajoutent à la fin.';

  @override
  String get programsEditSlotMenu => 'Modifier le créneau';

  @override
  String get programsMakePrimaryMenu => 'Définir comme principal';

  @override
  String get programsSwapWithPrimaryMenu => 'Échanger avec le principal';

  @override
  String get programsMarkAlternateMenu => 'Marquer comme alternative';

  @override
  String get programsClearPerformedMenu => 'Effacer la marque « joué »';

  @override
  String get programsMarkPerformedMenu => 'Marquer comme joué';

  @override
  String get programsCreateDanceFromNoteMenu =>
      'Créer une danse à partir de ceci';

  @override
  String programsCreatedDanceFromNoteAnnounce(String title) {
    return '$title créée et liée à ce créneau.';
  }

  @override
  String get programsSlotTextRequiredError =>
      'Saisissez un texte pour ce créneau.';

  @override
  String get programsWholeNumberError => 'Saisissez un entier ≥ 0.';

  @override
  String get programsEditDanceSlotTitle => 'Modifier le créneau de danse';

  @override
  String get programsCurrentDanceLabel => 'Danse';

  @override
  String get programsReplaceDanceButton => 'Remplacer…';

  @override
  String get programsReplaceDanceSheetTitle => 'Remplacer la danse';

  @override
  String programsReplacedDanceAnnounce(String title) {
    return 'Remplacé par $title.';
  }

  @override
  String get programsEditNoteTitle => 'Modifier la note';

  @override
  String get programsCallerNoteLabel => 'Note du caller (facultatif)';

  @override
  String get programsCallerNoteHint => 'ex. enseigner le hey en premier';

  @override
  String get programsGuestCallerLabel => 'Caller invité (facultatif)';

  @override
  String get programsPlannedTimingHeader => 'Durées prévues';

  @override
  String get programsWalkthroughMinutesLabel =>
      'Minutes de déroulé (facultatif)';

  @override
  String get programsDanceMinutesLabel => 'Minutes de danse (facultatif)';

  @override
  String get programsAlternateDanceTitle => 'Danse alternative';

  @override
  String get programsAlternateDanceSubtitle =>
      'Définir comme alternative à la ligne au-dessus';

  @override
  String get commonDone => 'Terminé';

  @override
  String programsMatrixSemanticLabel(int danceCount, int moveCount) {
    String _temp0 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount danses',
      one: '$danceCount danse',
    );
    String _temp1 = intl.Intl.pluralLogic(
      moveCount,
      locale: localeName,
      other: '$moveCount mouvements',
      one: '$moveCount mouvement',
    );
    return 'Matrice de programmation : $_temp0 par $_temp1';
  }

  @override
  String programsMatrixOmittedCaption(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count créneaux texte libre',
      one: '$count créneau texte libre',
    );
    return '$_temp0 (pauses, notes) omis — la matrice affiche uniquement les danses.';
  }

  @override
  String programsMatrixMoveHeaderSemantic(String label) {
    return 'Mouvement : $label';
  }

  @override
  String programsMatrixHideColumnSemantic(String label) {
    return 'Masquer la colonne $label';
  }

  @override
  String get programsMatrixShowAllColumnsSemantic =>
      'Afficher toutes les colonnes';

  @override
  String programsMatrixHiddenColumns(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count colonnes masquées dans cette vue uniquement.',
      one: '$count colonne masquée dans cette vue uniquement.',
    );
    return '$_temp0';
  }

  @override
  String get programsMatrixChangeColumns =>
      'Modifier les colonnes pour tous les programmes';

  @override
  String get programsMatrixHideAlternatesSemantic =>
      'Masquer les lignes alternatives';

  @override
  String get programsMatrixShowAlternatesSemantic =>
      'Afficher les lignes alternatives';

  @override
  String get programsMatrixShowPhrasesSemantic =>
      'Afficher les libellés de phrase';

  @override
  String get programsMatrixHidePhrasesSemantic =>
      'Afficher les glyphes de présence';

  @override
  String programsMatrixSectionShort(String sectionKey, String sectionNumber) {
    String _temp0 = intl.Intl.selectLogic(sectionKey, {
      's1': '1re',
      's2': '2e',
      's3': '3e',
      's4': '4e',
      's5': '5e',
      's6': '6e',
      's7': '7e',
      's8': '8e',
      's9': '9e',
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
      'none': 'Danse alternative : $title',
      'other': 'Danse alternative : $title, section $section',
    });
    String _temp1 = intl.Intl.selectLogic(section, {
      'none': 'Danse : $title',
      'other': 'Danse : $title, section $section',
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
      'none': '$title (danse alternative)',
      'other': '$title (danse alternative, section $section)',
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
    return '$dance, formation : $label';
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
      'phrase': ', se répète dans la même phrase qu’une danse voisine',
      'beats': ', partage des temps avec une danse voisine',
      'other': '',
    });
    String _temp1 = intl.Intl.selectLogic(debut, {
      'yes': ', introduit ici',
      'other': '',
    });
    String _temp2 = intl.Intl.selectLogic(first, {
      'yes': ', première figure de la danse',
      'other': '',
    });
    String _temp3 = intl.Intl.selectLogic(present, {
      'no': 'absent',
      'other': 'présent$_temp0$_temp1$_temp2',
    });
    String _temp4 = intl.Intl.selectLogic(phrases, {
      'none': '',
      'other': ', phrase(s) : $phrases',
    });
    return '$dance, $move : $_temp3$_temp4';
  }

  @override
  String programsMatrixMoveUsedInSemantic(String label, int count, int total) {
    return 'Mouvement : $label, utilisé dans $count danse(s) sur $total';
  }

  @override
  String programsMatrixNOfTotal(int count, int total) {
    return '$count sur $total';
  }

  @override
  String get programsMatrixNoComparableMoves =>
      'Aucune de ces danses n’a encore de figures structurées, il n’y a donc pas de mouvements à comparer.';

  @override
  String get programsMatrixRepeatedMovesHeader => 'Mouvements répétés';

  @override
  String get programsMatrixRepeatedMovesSubtitle =>
      'Mouvements partagés entre deux danses ou plus, les plus répétés en premier.';

  @override
  String get programsMatrixNoRepeatsNote =>
      'Aucun mouvement ne se répète dans ces danses — chaque mouvement ci-dessous est utilisé par une seule danse.';

  @override
  String get programsMatrixUsedOnceHeader => 'Utilisés une seule fois';

  @override
  String get programsMatrixLegendIntroduced => 'Introduit ici';

  @override
  String get programsMatrixLegendFirstFigure => 'Première figure de la danse';

  @override
  String get programsMatrixLegendNoFigures => 'Pas de figures structurées';

  @override
  String programsMatrixRowNoFigures(String row) {
    return '$row, pas de figures structurées';
  }

  @override
  String programsMatrixCellNoFiguresSemantic(String dance, String move) {
    return '$dance, $move : pas de figures structurées';
  }

  @override
  String get programsMatrixLegendPresent => 'Présent';

  @override
  String get programsMatrixLegendCollision =>
      'Même phrase qu’une danse voisine';

  @override
  String get programsMatrixLegendCollisionBeats =>
      'Partage des temps avec une danse voisine';

  @override
  String get programsMatrixEmptyTitle => 'Pas encore de figures structurées';

  @override
  String get programsMatrixEmptyBody =>
      'La matrice se remplit automatiquement au fur et à mesure que les danses du programme acquièrent des figures structurées.';

  @override
  String get performTitle => 'Perform';

  @override
  String get performExitTooltip => 'Quitter Perform';

  @override
  String get performExitTitle => 'Quitter Perform ?';

  @override
  String get performExitBody =>
      'Quitter Perform ? Votre position et le chronomètre en cours sont conservés, vous pouvez reprendre là où vous en étiez.';

  @override
  String get performDanceExitBody =>
      'Quitter Perform ? La présentation d’une seule danse ne conserve pas votre position ; la prochaine fois, elle repartira de zéro.';

  @override
  String get performExitCancel => 'Continuer';

  @override
  String get performExitConfirm => 'Quitter';

  @override
  String get performTapTempo => 'Tap tempo';

  @override
  String performBpmReadout(int bpm) {
    return '$bpm BPM';
  }

  @override
  String get performTapToSetTempo => 'Appuyez pour définir le tempo';

  @override
  String performBpmSemantic(int bpm) {
    return '$bpm battements par minute';
  }

  @override
  String get performNoTempoSemantic =>
      'Aucun tempo défini. Appuyez sur la cible pour définir un tempo.';

  @override
  String get performRecordBeatHint => 'enregistrer un temps';

  @override
  String get performTapRefineHint =>
      'Continuez d’appuyer pour affiner · Réinitialiser pour recommencer';

  @override
  String get performTapTwiceHint => 'Appuyez au moins deux fois en rythme';

  @override
  String get performResetTempo => 'Réinitialiser';

  @override
  String get performUntitledSlot => 'Créneau sans titre';

  @override
  String performMarkedPerformedAnnounce(String label) {
    return '$label marqué comme joué';
  }

  @override
  String get performClearedPerformedAnnounce => 'Marque « joué » effacée';

  @override
  String performMovedToPosition(String label, int position) {
    return '$label déplacé à la position $position';
  }

  @override
  String get performDanceFallback => 'danse';

  @override
  String performInsertedAnnounce(String title) {
    return '$title insérée';
  }

  @override
  String get performAddedNoteAnnounce => 'Note ajoutée';

  @override
  String get performInsertADance => 'Insérer une danse';

  @override
  String get performAdjustProgram => 'Ajuster le programme';

  @override
  String get performAdjustKeepsCaption =>
      'Fermer conserve ces changements · annulables ensemble';

  @override
  String get performCurrentSlotSection => 'Créneau actuel';

  @override
  String get performPerformedTapToClear => 'Joué — appuyez pour effacer';

  @override
  String get performReorderSection => 'Réorganiser les créneaux suivants';

  @override
  String get performNoLaterSlots => 'Aucun créneau suivant à réorganiser.';

  @override
  String get performInsertDanceFromSearch =>
      'Insérer une danse depuis la recherche';

  @override
  String get performAdHocNoteLabel => 'Note / pause ad hoc';

  @override
  String get performAdHocNoteHint => 'ex. Valse, annonces';

  @override
  String get performAddNote => 'Ajouter une note';

  @override
  String performAlternatesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count alternatives',
      one: '$count alternative',
    );
    return '$_temp0';
  }

  @override
  String performJumpOpensAlternate(
    int alternate,
    int alternates,
    String label,
  ) {
    return 'Ouvre l’alternative $alternate sur $alternates : $label';
  }

  @override
  String performMoveLabelUp(String label) {
    return 'Déplacer « $label » vers le haut';
  }

  @override
  String performMoveLabelDown(String label) {
    return 'Déplacer « $label » vers le bas';
  }

  @override
  String performSlotPosition(int current, int total) {
    return 'Créneau $current sur $total';
  }

  @override
  String performSlotPositionAlternate(
    int current,
    int total,
    int alternate,
    int alternates,
  ) {
    return 'Créneau $current sur $total · alternative $alternate sur $alternates';
  }

  @override
  String performResumeDanceChanged(int slot) {
    return 'La danse du créneau $slot a changé depuis votre départ, son chronomètre a donc redémarré. Le chronomètre du programme est conservé.';
  }

  @override
  String performResumeSlotChanged(int slot) {
    return 'Le créneau $slot a changé depuis votre départ, son chronomètre a donc redémarré. Le chronomètre du programme est conservé.';
  }

  @override
  String performResumeSlotRemoved(int slot) {
    return 'La fiche que vous affichiez n’est plus dans le programme, voici donc le créneau $slot, avec son chronomètre redémarré. Le chronomètre du programme est conservé.';
  }

  @override
  String get performProgramClockLabel => 'Programme';

  @override
  String get performSlotClockLabel => 'Créneau';

  @override
  String performShowingSlot(String label) {
    return 'Affichage de $label';
  }

  @override
  String get performAdjustmentUndone => 'Ajustement annulé';

  @override
  String get performUndoNoLongerAvailable =>
      'Annulation impossible : le programme a été modifié depuis.';

  @override
  String get performProgramChangedElsewhere =>
      'Ce programme avait été modifié ailleurs depuis l’ouverture du mode Perform. Le mode Perform affiche maintenant la dernière version, avec votre modification.';

  @override
  String get performProgramAdjustedSnack => 'Programme ajusté.';

  @override
  String get performProgramAdjustedAnnounce => 'Programme ajusté';

  @override
  String get performNoSlots => 'Ce programme n’a aucun créneau.';

  @override
  String get performJumpToSlot => 'Aller au créneau';

  @override
  String get performShowAlternate => 'Afficher l’alternative';

  @override
  String get performPreviousSlot => 'Créneau précédent';

  @override
  String get performNextSlot => 'Créneau suivant';

  @override
  String get performResumeTimers => 'Reprendre les chronomètres';

  @override
  String get performPauseTimers => 'Mettre en pause les chronomètres';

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
      one: '$planned minute',
    );
    String _temp1 = intl.Intl.selectLogic(hasPlanned, {
      'yes': ', prévu $_temp0 : $walkthrough de déroulé et $dance de danse',
      'other': '',
    });
    String _temp2 = intl.Intl.selectLogic(direction, {
      'over': ', $delta de plus que prévu',
      'under': ', $delta de moins que prévu',
      'other': ', comme prévu',
    });
    String _temp3 = intl.Intl.selectLogic(manual, {
      'yes': ', déroulé terminé à $actual$_temp2',
      'other': '',
    });
    String _temp4 = intl.Intl.selectLogic(walkthroughComplete, {
      'yes': ', déroulé terminé',
      'other': '',
    });
    String _temp5 = intl.Intl.selectLogic(over, {
      'yes': ', dépassement du temps prévu',
      'other': '',
    });
    String _temp6 = intl.Intl.selectLogic(paused, {
      'yes': ', en pause',
      'other': '',
    });
    return 'Temps du programme $programTime, temps du créneau $slotTime$_temp1$_temp3$_temp4$_temp5$_temp6';
  }

  @override
  String performIndividualTimingSemantic(String elapsedTime, String paused) {
    String _temp0 = intl.Intl.selectLogic(paused, {
      'yes': ', en pause',
      'other': '',
    });
    return 'Temps écoulé $elapsedTime$_temp0';
  }

  @override
  String performPlannedSplit(int planned, int walkthrough, int dance) {
    return 'prévu $planned min ($walkthrough + $dance)';
  }

  @override
  String get performDanceStartUnused => 'Déroulé terminé — lancer la danse';

  @override
  String get performDanceStartUsed => 'Danse lancée — appuyez pour annuler';

  @override
  String get performDanceStartCaption => 'Chrono seul';

  @override
  String performWalkthroughActual(
    String actual,
    String direction,
    String delta,
  ) {
    String _temp0 = intl.Intl.selectLogic(direction, {
      'over': ' (+$delta)',
      'under': ' (−$delta)',
      'other': ' (comme prévu)',
    });
    return 'déroulé $actual$_temp0';
  }

  @override
  String get performWalkthroughCompleteSuffix => ' déroulé terminé';

  @override
  String get performOverSuffix => ' dépassé';

  @override
  String get performSlotCallerNote => 'Note du caller';

  @override
  String get performCallingNotes => 'Notes d’appel';

  @override
  String get performWalkthrough => 'Déroulé';

  @override
  String get performShowWalkthrough => 'Afficher le déroulé';

  @override
  String get performFullScreen => 'Plein écran';

  @override
  String get performWalkthroughEmpty => 'Aucun déroulé pour cette danse.';

  @override
  String get performNoFigures => 'Aucune figure pour l’instant.';

  @override
  String get performNoFiguresWalkthrough =>
      'Aucune figure pour l’instant. Cette danse a un déroulé.';

  @override
  String get performDecreaseTextSize => 'Réduire la taille du texte';

  @override
  String get performIncreaseTextSize => 'Augmenter la taille du texte';

  @override
  String get performShowCanonicalTerms => 'Afficher les termes canoniques';

  @override
  String get performMoreActions => 'Plus d’actions';

  @override
  String get performAutoSizeMenuLabel => 'Ajuster le texte à l’écran';

  @override
  String get performAutoSizeOnTooltip =>
      'Ajustement automatique activé — appuyez pour la taille manuelle';

  @override
  String get performAutoSizeOffTooltip =>
      'Ajustement automatique désactivé — appuyez pour adapter le texte à l’écran';

  @override
  String get performStageThemeOnTooltip =>
      'Thème de scène activé — appuyez pour utiliser le thème de l’application';

  @override
  String get performStageThemeOffTooltip =>
      'Thème de scène désactivé — appuyez pour la scène sombre';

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
      'yes': ', note : $note',
      'other': '',
    });
    return '$main$_temp0$_temp1, $timing$_temp2';
  }

  @override
  String get programsSelectTitle => 'Résumé du programme';

  @override
  String get programsSelectBody =>
      'Lorsque vous ouvrez un programme depuis la liste, son résumé apparaît ici.';

  @override
  String get commonEdit => 'Modifier';

  @override
  String get commonChange => 'Modifier';

  @override
  String get commonTryAgain => 'Réessayer';

  @override
  String get exportTooltip => 'Exporter';

  @override
  String get exportShareDanceText => 'Partager la danse (texte)';

  @override
  String get exportShareDanceBundle => 'Partager le fichier de danse';

  @override
  String get exportSaveDanceBundle => 'Enregistrer le fichier de danse…';

  @override
  String get exportShowCode => 'Afficher le code';

  @override
  String get exportShowCodeError =>
      'Impossible d’afficher le code. Votre danse est inchangée. Réessayez.';

  @override
  String get danceCodeScreenTitle => 'Code de la danse';

  @override
  String danceCodeSemanticLabel(String title) {
    return 'Code QR de $title';
  }

  @override
  String get danceCodeTooLong =>
      'Cette danse est trop longue pour être partagée sous forme de code. Partagez-la plutôt comme fichier.';

  @override
  String get exportCopyDance => 'Copier la danse';

  @override
  String get exportShareDanceJson => 'Exporter la danse en JSON';

  @override
  String get exportPrintPdf => 'Exporter / imprimer en PDF';

  @override
  String get exportDanceCopied => 'Danse copiée dans le presse-papiers.';

  @override
  String get exportShareDanceError =>
      'Impossible de partager cette danse. Votre danse est inchangée. Réessayez.';

  @override
  String get exportDanceError =>
      'Impossible d’exporter cette danse. Votre danse est inchangée. Réessayez.';

  @override
  String get exportShareSetListText => 'Partager la liste de danses (texte)';

  @override
  String get exportShareProgramBundle => 'Partager le programme et les danses';

  @override
  String get exportSaveProgramBundle => 'Enregistrer le fichier de programme…';

  @override
  String get exportCopySetList => 'Copier la liste de danses';

  @override
  String get exportSetListCopied =>
      'Liste de danses copiée dans le presse-papiers.';

  @override
  String get exportShareProgramJson => 'Exporter en fichier JSON';

  @override
  String get exportJsonDialogTitle => 'Exporter en JSON';

  @override
  String get exportJsonDialogMessage =>
      'Choisissez comment fournir ce fichier JSON.';

  @override
  String get exportJsonSave => 'Enregistrer';

  @override
  String get exportJsonCopy => 'Copier le JSON brut';

  @override
  String get exportJsonShare => 'Partager';

  @override
  String get exportSaveEllipsis => 'Enregistrer…';

  @override
  String get exportJsonCancel => 'Annuler';

  @override
  String get exportJsonCopied => 'JSON copié dans le presse-papiers.';

  @override
  String exportJsonSaved(String fileName) {
    return '« $fileName » enregistré.';
  }

  @override
  String get exportJsonSavedGeneric => 'Fichier JSON enregistré.';

  @override
  String exportJsonSavedTo(String fileName, String destination) {
    return '« $fileName » enregistré dans $destination.';
  }

  @override
  String get exportJsonSaveError =>
      'Impossible d’enregistrer ce fichier JSON. Réessayez.';

  @override
  String get exportJsonCopyError => 'Impossible de copier ce JSON. Réessayez.';

  @override
  String get exportJsonShareError =>
      'Impossible de partager ce fichier JSON. Réessayez.';

  @override
  String get exportShareSetListError =>
      'Impossible de partager cette liste de danses. Réessayez.';

  @override
  String get exportShareProgramError =>
      'Impossible de partager ce programme. Votre programme est inchangé. Réessayez.';

  @override
  String get exportSetListError =>
      'Impossible d’exporter cette liste de danses. Réessayez.';

  @override
  String get exportIncludeFiguresTitle => 'Inclure les figures ?';

  @override
  String get exportIncludeFiguresSetListOnly => 'Liste de danses uniquement';

  @override
  String get exportIncludeFiguresSetListAndFigures =>
      'Liste de danses et figures';

  @override
  String get exportIncludeFiguresAlternate => 'Alternative';

  @override
  String get exportMatrixPdfTooltip => 'Exporter ou imprimer la matrice en PDF';

  @override
  String get exportMatrixPdfFilename => 'Matrice de programmation';

  @override
  String get exportLabelFormation => 'Formation';

  @override
  String get exportLabelLevel => 'Niveau';

  @override
  String get exportLabelMixer => 'Mixer';

  @override
  String get exportLabelStatus => 'Statut';

  @override
  String get exportLabelPhrase => 'Phrase';

  @override
  String get exportLabelFigures => 'Figures';

  @override
  String get exportLabelCallingNotes => 'Notes d’appel';

  @override
  String get exportLabelWalkthrough => 'Déroulé';

  @override
  String get exportLabelTunes => 'Airs';

  @override
  String get exportLabelHook => 'Accroche';

  @override
  String get exportLabelSources => 'Sources';

  @override
  String exportSlotAuthorSuffix(String names) {
    return 'par $names';
  }

  @override
  String exportBeatsLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count temps',
      one: '$count temps',
    );
    return '$_temp0';
  }

  @override
  String get exportLevelMixedOnly => 'Mixte';

  @override
  String exportLevelWithMixed(String level) {
    return '$level (mixte)';
  }

  @override
  String get exportLabelBand => 'Orchestre';

  @override
  String get exportLabelCaller => 'Caller';

  @override
  String get exportLabelNotes => 'Notes';

  @override
  String get exportLabelAlt => 'ALT';

  @override
  String get exportLabelGuest => 'invité';

  @override
  String get exportUnknownDanceLabel => 'Danse sans titre';

  @override
  String exportMinutesLabel(int count) {
    return '$count min';
  }

  @override
  String exportPageOfPages(int page, int pages) {
    return 'Page $page sur $pages';
  }

  @override
  String exportContinuedTitle(String title) {
    return '$title (suite)';
  }

  @override
  String exportContinuedPhrase(String phrase) {
    return '$phrase (suite)';
  }

  @override
  String get exportLabelLesson => 'Cours';

  @override
  String exportTimeRange(String start, String end) {
    return '$start–$end';
  }

  @override
  String exportEndsAt(String end) {
    return 'jusqu’à $end';
  }

  @override
  String exportNextDay(String times) {
    return '$times (lendemain)';
  }

  @override
  String get exportLabelVenue => 'Lieu';

  @override
  String get exportLabelTime => 'Heure';

  @override
  String get exportLabelSchedule => 'Calendrier';

  @override
  String get exportLabelPrice => 'Tarif';

  @override
  String get exportLabelSponsor => 'Sponsor';

  @override
  String get exportMatrixDefaultTitle => 'Matrice de programmation';

  @override
  String get exportMatrixDanceColumn => 'Danse';

  @override
  String get exportMatrixFormationColumn => 'Formation';

  @override
  String get exportMatrixEmptyState =>
      'Pas encore de figures structurées — la matrice se remplit automatiquement au fur et à mesure que les danses du programme acquièrent des figures structurées.';

  @override
  String get exportMatrixLegendDebut => 'Introduit ici';

  @override
  String get exportMatrixLegendFirst => 'Première figure de la danse';

  @override
  String get exportMatrixLegendPresent => 'Présent';

  @override
  String get exportMatrixLegendCollision => 'Même phrase qu’une danse voisine';

  @override
  String get exportMatrixLegendCollisionBeats =>
      'Partage des temps avec une danse voisine';

  @override
  String exportMatrixOmittedCaption(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count créneaux texte libre',
      one: '$count créneau texte libre',
    );
    return '$_temp0 (pauses, notes) omis — la matrice affiche uniquement les danses.';
  }

  @override
  String get exportMatrixShortenedInTable => 'Abrégé dans le tableau';

  @override
  String get exportVenueContactTitle =>
      'Inclure les coordonnées du lieu dans cet export ?';

  @override
  String get exportVenueContactBody =>
      'Ce sont des coordonnées personnelles du lieu. Elles sont exclues de cet export à moins que vous ne choisissiez de les inclure.';

  @override
  String get exportVenueContact1Name => 'Nom du contact 1';

  @override
  String get exportVenueContact1Phone => 'Téléphone du contact 1';

  @override
  String get exportVenueContact1Email => 'E-mail du contact 1';

  @override
  String get exportVenueContact2Name => 'Nom du contact 2';

  @override
  String get exportVenueContact2Phone => 'Téléphone du contact 2';

  @override
  String get exportVenueContact2Email => 'E-mail du contact 2';

  @override
  String get onlineSearchToggleTitle => 'Recherche en ligne';

  @override
  String get onlineSearchToggleSubtitle =>
      'Recherchez et importez des danses directement en ligne (nécessite internet). Les filtres locaux ne s’appliquent pas.';

  @override
  String onlineSearchFieldLabel(String source) {
    return 'Rechercher sur $source';
  }

  @override
  String get collectionOnlineSearchFieldHint =>
      'Rechercher des danses en ligne par titre, auteur ou figure…';

  @override
  String onlineResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count résultats en ligne',
      one: '$count résultat en ligne',
    );
    return '$_temp0';
  }

  @override
  String onlineResultCountCapped(int count) {
    return '$count résultats en ligne affichés. Il peut y en avoir d’autres : faites défiler pour les charger.';
  }

  @override
  String onlineResultCountOfTotal(int count, int total) {
    return '$count résultats en ligne affichés sur $total. Faites défiler pour en charger davantage.';
  }

  @override
  String onlineResultCountOfTotalStopped(int count, int total) {
    return '$count résultats en ligne affichés sur $total.';
  }

  @override
  String onlineResultCountMaybeMore(int count) {
    return '$count résultats en ligne affichés. Il peut y en avoir d’autres.';
  }

  @override
  String get onlineAdvancedPartlyApplied =>
      'Certaines conditions avancées n’existent pas dans ContraDB et ont été ignorées.';

  @override
  String onlineSearchHintByPhrase(String source) {
    return 'Saisissez un titre ou un auteur, ou ajoutez des figures par phrase pour rechercher dans $source.';
  }

  @override
  String onlineSearchHintTitle(String source) {
    return 'Saisissez un titre ou un auteur pour rechercher dans $source.';
  }

  @override
  String collectionOnlineSearchHintByPhrase(String source) {
    return 'Saisissez un titre, un auteur ou une figure, ou ajoutez des figures par phrase pour rechercher dans $source.';
  }

  @override
  String collectionOnlineSearchHintTitle(String source) {
    return 'Saisissez un titre, un auteur ou une figure pour rechercher dans $source.';
  }

  @override
  String onlineNoResults(String source) {
    return 'Aucune danse sur $source ne correspond à votre recherche.';
  }

  @override
  String onlineLoadError(String source) {
    return 'Impossible de charger cette danse depuis $source. Réessayez.';
  }

  @override
  String get onlineImportError =>
      'Impossible d’importer cette danse. Réessayez.';

  @override
  String onlineSearchFailed(String source) {
    return 'Impossible de rechercher dans $source. Réessayez.';
  }

  @override
  String onlineImportCreated(String title) {
    return '« $title » importée.';
  }

  @override
  String onlineImportUpdated(String title) {
    return '« $title » mise à jour avec la version en ligne.';
  }

  @override
  String onlineImportUndoKeptChanged(String title) {
    return '« $title » a été modifiée depuis son import, donc Annuler l’a laissée telle quelle.';
  }

  @override
  String onlineImportAlreadyInCollection(String title) {
    return '« $title » est déjà dans votre collection.';
  }

  @override
  String onlineImportVariationDialogBody(String existingTitle) {
    return 'Le titre et l’auteur de cette danse correspondent à « $existingTitle », mais ses figures sont différentes. Comment voulez-vous l’importer ?';
  }

  @override
  String get onlineImportVariationDialogActionVariation =>
      'Importer comme variante';

  @override
  String get onlineImportVariationDialogActionLink =>
      'Même danse (mettre à jour l’existante)';

  @override
  String onlineImportVariationDialogLinkWarning(String existingTitle) {
    return 'Votre version de « $existingTitle » sera remplacée par l’enregistrement en ligne — y compris son titre, ses figures, ses notes d’appel et ses tags. Elle conserve votre note, vos champs personnalisés, sa place dans vos programmes et son historique d’appel.';
  }

  @override
  String get onlineImportCrossSourceDuplicateDialogTitle =>
      'Vous avez déjà cette danse';

  @override
  String onlineImportChosenDanceDetails(String details) {
    return 'Celle que vous avez choisie : $details';
  }

  @override
  String onlineImportCrossSourceDuplicateDialogBody(String existingTitle) {
    return 'Votre collection contient déjà « $existingTitle ». Les deux versions ont la même séquence de mouvements.';
  }

  @override
  String get onlineImportCrossSourceDuplicateDialogActionDuplicate =>
      'Importer une seconde copie';

  @override
  String get onlineImportPossibleMatchDialogTitle =>
      'Avez-vous déjà cette danse ?';

  @override
  String onlineImportPossibleMatchDialogBody(String incomingTitle) {
    return '« $incomingTitle » est peut-être une danse que vous avez déjà sous un autre titre. Choisissez la danse à remplacer par cette version, ou importez celle-ci comme nouvelle danse.';
  }

  @override
  String get onlineImportPossibleMatchDialogLinkWarning =>
      'La danse que vous choisissez sera remplacée par l’enregistrement en ligne — y compris son titre, ses figures, ses notes d’appel et ses tags. Elle conserve votre note, vos champs personnalisés, sa place dans vos programmes et son historique d’appel.';

  @override
  String get importFigurelessCannotReplace =>
      'Cet enregistrement ne contient aucune figure : il ne peut donc pas remplacer l’une de vos danses. Il peut toutefois être importé comme nouvelle danse.';

  @override
  String get onlineImportPossibleMatchDialogActionNew =>
      'Importer comme nouvelle danse';

  @override
  String get onlineImportConfidentMatchDialogTitle =>
      'Laquelle de vos danses est-ce ?';

  @override
  String onlineImportConfidentMatchDialogBody(String incomingTitle) {
    return 'Plusieurs danses de votre collection ont le titre et l’auteur de « $incomingTitle ». Choisissez celle avec laquelle la comparer, ou importez-la comme nouvelle danse.';
  }

  @override
  String onlineImportConfidentMatchNoneOffered(String incomingTitle) {
    return 'Plusieurs danses de votre collection ont le titre et l’auteur de « $incomingTitle » et se ressemblent exactement : aucune ne peut donc être choisie ici. Vous pouvez importer celle-ci comme nouvelle danse.';
  }

  @override
  String get onlineImportConfidentMatchWithheld =>
      'Certaines se ressemblent exactement : elles ne sont donc pas proposées ici. Vous pouvez toujours importer celle-ci comme nouvelle danse.';

  @override
  String get onlineAttributionCallersBox =>
      'Depuis The Caller\'s Box (en ligne)';

  @override
  String get onlineAttributionContraDb => 'Depuis ContraDB (en ligne)';

  @override
  String get importDances => 'Importer des danses';

  @override
  String get importAction => 'Importer';

  @override
  String get importProgramTooltip => 'Importer un programme';

  @override
  String get importFromTitleList => 'Depuis une liste de titres';

  @override
  String get importProgramFromTitleList =>
      'Importer depuis une liste de titres';

  @override
  String get importFromContraDb => 'Depuis ContraDB';

  @override
  String get importProgramFromContraDb => 'Importer depuis ContraDB';

  @override
  String get importProgramTitleLabel => 'Titre du programme';

  @override
  String get importProgramCreateError =>
      'Impossible d’enregistrer le programme importé. Réessayez.';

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
      other: '$slots créneaux',
      one: '$slots créneau',
    );
    String _temp1 = intl.Intl.pluralLogic(
      notes,
      locale: localeName,
      other: '$notes notes',
      one: '$notes note',
    );
    return '« $title » importé — $_temp0 ($linked liés, $_temp1).';
  }

  @override
  String get importContraDbTitle => 'Importer depuis ContraDB';

  @override
  String get importContraDbPasteUrl => 'Coller l’URL';

  @override
  String get importContraDbSearchByName => 'Rechercher par nom';

  @override
  String get importContraDbUrlLabel => 'URL du programme ContraDB';

  @override
  String get importContraDbUrlHint => 'ex. https://contradb.com/programs/33';

  @override
  String get importContraDbFetching => 'Récupération…';

  @override
  String get importContraDbFetch => 'Récupérer le programme';

  @override
  String get importContraDbSearchLabel => 'Rechercher des programmes ContraDB';

  @override
  String get importContraDbSearchHint =>
      'Saisissez une partie du nom du programme';

  @override
  String get importContraDbListError =>
      'Impossible de charger la liste des programmes ContraDB. Rien n’a été importé. Réessayez.';

  @override
  String get importContraDbSearchPrompt =>
      'Saisissez une partie d’un nom de programme pour rechercher dans ContraDB.';

  @override
  String get importContraDbNoMatches => 'Aucun programme correspondant.';

  @override
  String get importContraDbMarkerImported => 'Importé';

  @override
  String importContraDbMarkerImportedTooltip(String date) {
    return 'Importé le $date';
  }

  @override
  String get importContraDbMarkerImportedTooltipNoDate =>
      'Déjà importé depuis ContraDB';

  @override
  String get importContraDbMarkerPossible => 'Peut-être importé';

  @override
  String get importContraDbMarkerPossibleTooltip =>
      'Un programme portant ce titre existe déjà';

  @override
  String importContraDbFetchError(String error) {
    return 'Impossible de récupérer ce programme.\n$error';
  }

  @override
  String get importContraDbFetchGenericError =>
      'Impossible de récupérer ce programme. Réessayez.';

  @override
  String get importContraDbPastePrompt =>
      'Collez une URL de programme ContraDB ci-dessus et appuyez sur « Récupérer le programme ».';

  @override
  String get importContraDbEmptyProgram =>
      'Aucune danse ni note trouvée sur cette page de programme.';

  @override
  String get importContraDbResolveError =>
      'Impossible d’importer le programme ContraDB. Réessayez.';

  @override
  String importContraDbProgramProgress(int done, int total) {
    return 'Import de la danse $done sur $total…';
  }

  @override
  String get importContraDbProgramConnectionFailed =>
      'Impossible d’atteindre les archives en ligne, rien n’a donc été importé. Réessayez une fois en ligne.';

  @override
  String get importContraDbProgramCancelled =>
      'Import annulé — rien n’a été ajouté.';

  @override
  String importContraDbActivityCount(int activities, int dances, int notes) {
    String _temp0 = intl.Intl.pluralLogic(
      activities,
      locale: localeName,
      other: '$activities activités',
      one: '$activities activité',
    );
    String _temp1 = intl.Intl.pluralLogic(
      dances,
      locale: localeName,
      other: '$dances danses',
      one: '$dances danse',
    );
    String _temp2 = intl.Intl.pluralLogic(
      notes,
      locale: localeName,
      other: '$notes notes',
      one: '$notes note',
    );
    return '$_temp0 ($_temp1, $_temp2)';
  }

  @override
  String get importContraDbDanceFallback => 'Danse ContraDB';

  @override
  String get importEventDateNone => 'Aucune date définie';

  @override
  String get importEventDateLabel => 'Date de l’événement';

  @override
  String get importEventDateSet => 'Définir la date';

  @override
  String get importEventDateClear => 'Effacer la date de l’événement';

  @override
  String get importEventDateDetected =>
      'Date détectée depuis le titre — vérifiez-la avant d’importer.';

  @override
  String get importTitleListTitle => 'Importer depuis une liste de titres';

  @override
  String get importCollectionLoadError =>
      'Impossible de charger votre collection. Rien n’a été modifié. Réessayez.';

  @override
  String get importTitleListDancesLabel => 'Titres de danses (un par ligne)';

  @override
  String get importTitleListDancesHint =>
      'Collez un titre de danse par ligne.\nLes lignes non reconnues sont conservées comme notes.';

  @override
  String get importTitleListEmptyHint =>
      'Collez une liste de titres de danses ci-dessus pour prévisualiser le programme.';

  @override
  String get importResolving => 'Recherche…';

  @override
  String get importResolveOnline => 'Rechercher le reste en ligne';

  @override
  String get importPlaintextImportedOnline => 'Importé en ligne';

  @override
  String get importPlaintextLinked => 'Lié à la danse';

  @override
  String get importPlaintextAmbiguous =>
      'Plusieurs correspondances — ajouté comme note';

  @override
  String get importPlaintextUnmatched =>
      'Aucune correspondance — ajouté comme note';

  @override
  String get importPlaintextSearchError =>
      'Impossible de rechercher en ligne. Réessayez.';

  @override
  String importPlaintextSlotCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count créneaux',
      one: '$count créneau',
    );
    return '$_temp0';
  }

  @override
  String importPlaintextResolvedNone(int remaining) {
    String _temp0 = intl.Intl.pluralLogic(
      remaining,
      locale: localeName,
      other: '$remaining titres conservés en notes',
      one: '$remaining titre conservé en note',
    );
    return 'Aucune correspondance en ligne fiable trouvée — $_temp0.';
  }

  @override
  String importPlaintextResolvedLinked(int linked, int remaining) {
    String _temp0 = intl.Intl.pluralLogic(
      linked,
      locale: localeName,
      other: '$linked titres liés',
      one: '$linked titre lié',
    );
    String _temp1 = intl.Intl.pluralLogic(
      remaining,
      locale: localeName,
      other: ' ; $remaining encore en notes.',
      one: ' ; $remaining encore en note.',
      zero: '.',
    );
    return '$_temp0 en ligne$_temp1';
  }

  @override
  String importPlaintextResolveConnectionFailed(int linked) {
    String _temp0 = intl.Intl.pluralLogic(
      linked,
      locale: localeName,
      other: ' — $linked titres liés en ligne.',
      one: ' — $linked titre lié en ligne.',
      zero: '.',
    );
    return 'La recherche des titres s’est arrêtée après une erreur de connexion$_temp0 Réessayez les autres une fois en ligne.';
  }

  @override
  String importPlaintextResolveCancelled(int linked) {
    String _temp0 = intl.Intl.pluralLogic(
      linked,
      locale: localeName,
      other: ' — $linked titres liés en ligne.',
      one: ' — $linked titre lié en ligne.',
      zero: '.',
    );
    return 'La recherche des titres a été arrêtée$_temp0';
  }

  @override
  String get importReviewClose => 'Fermer l’import';

  @override
  String get importReviewDiscardTitle => 'Abandonner cet import ?';

  @override
  String get importReviewDiscardBody =>
      'Si vous quittez maintenant, la liste en cours de vérification et vos choix sont abandonnés.';

  @override
  String importReviewDiscardBodyImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danses déjà importées restent dans votre collection.',
      one: '$count danse déjà importée reste dans votre collection.',
    );
    return 'Si vous quittez maintenant, la liste en cours de vérification et vos choix sont abandonnés. $_temp0';
  }

  @override
  String importReviewAlreadyImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count déjà importées · elles restent si vous quittez',
      one: '$count déjà importée · elle reste si vous quittez',
    );
    return '$_temp0';
  }

  @override
  String importReviewSelectedOnly(int count) {
    return 'Vérifier la sélection ($count)';
  }

  @override
  String importReviewShowingSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danses sélectionnées affichées',
      one: '$count danse sélectionnée affichée',
    );
    return '$_temp0';
  }

  @override
  String get importReviewShowAll => 'Tout afficher';

  @override
  String get importReviewKeepReviewing => 'Continuer la vérification';

  @override
  String get importReviewSourceLabel => 'Source';

  @override
  String importReviewFromSource(String source) {
    return 'Importer depuis $source.';
  }

  @override
  String importReviewDancesFromSource(String source) {
    return 'Importer des danses depuis $source.';
  }

  @override
  String get importSourceLabelGenericJson =>
      'un fichier JSON Caller\'s Compendium';

  @override
  String get fileDialogTypeBackupJson => 'Sauvegarde (JSON)';

  @override
  String get fileDialogTypeCompendiumShare => 'Fichier de partage Compendium';

  @override
  String get fileDialogTypeCompanionUsr => 'Caller\'s Companion .USR';

  @override
  String get fileDialogTypeDanceOrganiser => 'Base de données Dance Organiser';

  @override
  String get fileDialogTypeDiagnosticsLog => 'Journal de diagnostic';

  @override
  String get fileDialogTypeMacosUpdate => 'Mise à jour de Caller\'s Compendium';

  @override
  String get fileDialogTypeImages => 'Images';

  @override
  String get importSourceLabelCallersBox => 'The Caller\'s Box';

  @override
  String get importSourceLabelContraDb => 'ContraDB';

  @override
  String get importSourceLabelCallersCompanionUsr =>
      'un fichier .USR de Caller\'s Companion';

  @override
  String get importSourceLabelDanceOrganiser =>
      'une base de données Dance Organiser';

  @override
  String get importSourceLabelTitleList => 'une liste de titres';

  @override
  String get importReviewTitleListSubtitle =>
      'Collez un titre de danse par ligne. Chaque titre est listé pour vérification — ceux que vous avez déjà sont affichés mais jamais réimportés, et rien n’est ajouté à votre collection avant votre confirmation.';

  @override
  String get importReviewPasteTitles => 'Titres de danses, un par ligne';

  @override
  String importReviewTitleListCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count titres',
      one: '1 titre',
      zero: 'Aucun titre pour l’instant',
    );
    return '$_temp0';
  }

  @override
  String importReviewTitleListDuplicates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count titres répétés ignorés',
      one: '$count titre répété ignoré',
    );
    return '$_temp0';
  }

  @override
  String importTitleListTooManyTitles(int count, int max) {
    return 'Cela fait $count titres. Importez-en jusqu’à $max à la fois.';
  }

  @override
  String get importTitleListTextTooLong =>
      'Ce texte collé est trop long pour être lu comme une liste de titres. Essayez de coller une liste plus courte.';

  @override
  String importReviewTitleListProgress(int done, int total) {
    return 'Recherche de $done sur $total…';
  }

  @override
  String importReviewCommitProgress(int done, int total) {
    return '$done / $total';
  }

  @override
  String get importReviewCommitFinishing => 'Finalisation de l’import…';

  @override
  String importReviewTitleListPasted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count titres collés',
      one: '$count titre collé',
    );
    return '$_temp0';
  }

  @override
  String importReviewProgramAmbiguousLine(String title) {
    return '« $title » — choisissez-en un, ou laissez en note';
  }

  @override
  String importReviewAmbiguousGroup(String title) {
    return '« $title » — choisissez-en un, ou laissez-le ignoré';
  }

  @override
  String importReviewMetadataAuthor(String author) {
    return 'Par $author';
  }

  @override
  String importReviewMetadataFormation(String formation) {
    return '$formation';
  }

  @override
  String importReviewMetadataSource(String source) {
    return 'Depuis $source';
  }

  @override
  String importReviewTitleListToImport(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count à importer',
      one: '$count à importer',
    );
    return '$_temp0';
  }

  @override
  String importReviewTitleListAmbiguous(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nécessitent un choix',
      one: '$count nécessite un choix',
    );
    return '$_temp0';
  }

  @override
  String importReviewTitleListOwned(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count déjà dans votre collection',
      one: '$count déjà dans votre collection',
    );
    return '$_temp0';
  }

  @override
  String importReviewTitleListNotFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count introuvables',
      one: '$count introuvable',
    );
    return '$_temp0';
  }

  @override
  String importReviewTitleListOwnedBy(String authors) {
    return 'Vous avez déjà cette danse, de $authors.';
  }

  @override
  String get importReviewTitleListOwnedUnknownAuthor =>
      'Vous avez déjà cette danse.';

  @override
  String importReviewTitleListOwnedMany(int count) {
    return 'Vous avez $count danses portant ce titre.';
  }

  @override
  String get importTitleListReasonNoResults =>
      'The Caller\'s Box n’a aucune danse de ce nom.';

  @override
  String get importTitleListReasonNoExactMatch =>
      'Seulement des correspondances approchantes — rien avec exactement ce titre.';

  @override
  String get importTitleListReasonMultipleExactMatches =>
      'Plusieurs danses portent exactement ce titre, on ne sait donc pas laquelle vous vouliez.';

  @override
  String get importTitleListReasonFetchError =>
      'Impossible d’atteindre The Caller\'s Box pour ce titre.';

  @override
  String get importTitleListReasonConnectionFailed =>
      'Impossible d’atteindre The Caller\'s Box — vérifiez votre connexion.';

  @override
  String get importTitleListConnectionBanner =>
      'La recherche des titres s’est arrêtée après une erreur de connexion. Les titres déjà dans votre collection sont listés ; essayez les autres une fois en ligne.';

  @override
  String get importTitleListReasonLineTooLong =>
      'Trop long pour un titre de danse, la recherche n’a donc pas été lancée.';

  @override
  String get importReviewTitleListNothingToImport =>
      'Rien à importer ici — chaque titre est soit déjà dans votre collection, soit introuvable.';

  @override
  String importReviewSummaryAlreadyOwned(int count) {
    return 'Déjà dans votre collection : $count';
  }

  @override
  String importReviewSummaryNotFound(int count) {
    return 'Introuvables : $count';
  }

  @override
  String importErrorFileTooLarge(int megabytes) {
    return 'Ce fichier dépasse la limite de $megabytes Mo. Choisissez un fichier plus petit, puis réessayez.';
  }

  @override
  String get archiveIntakeRejectedTooLarge =>
      'Ce fichier est trop volumineux pour être importé.';

  @override
  String get archiveIntakeRejectedUnreadable =>
      'Impossible de lire le fichier partagé. Réessayez, ou demandez à l’expéditeur de le partager à nouveau.';

  @override
  String get archiveIntakeRejectedEmpty => 'Ce fichier est vide.';

  @override
  String get danceLinkRefusedNewerVersion =>
      'Ce code de danse a été créé par une version plus récente de Caller\'s Compendium. Mettez l’application à jour pour l’ouvrir.';

  @override
  String get danceLinkRefusedDamaged =>
      'Ce code de danse est endommagé ou incomplet ; impossible de l’ouvrir.';

  @override
  String get danceLinkRefusedNotADance =>
      'Ce code n’est pas un code de danse de Caller\'s Compendium.';

  @override
  String get danceLinkRefusedNoContent =>
      'Ce code de danse ne contient aucune danse ni aucun programme.';

  @override
  String get importScanDanceCode => 'Scanner un code de danse';

  @override
  String get importScanNoCode =>
      'Aucun code de danse n’a été trouvé dans l’image. Vérifiez que le code y figure en entier et qu’il est net.';

  @override
  String get importScanUnreadable => 'Impossible de lire l’image.';

  @override
  String get importDanceCodePicture => 'Code de danse depuis une image…';

  @override
  String get importPhotoText => 'À partir d’une photo de texte…';

  @override
  String get importPhotoTextTitle => 'Importer à partir d’une photo de texte';

  @override
  String get importPhotoTextHelp =>
      'Lisez une danse écrite ou imprimée à partir d’une image, puis corrigez le texte ici. Mettez le titre sur la première ligne, puis les détails comme « Formation: Improper », puis une figure par ligne, chacune commençant par une phrase ou un nombre de temps, par exemple « A1 (8) neighbor swing ». Le texte d’une autre image est ajouté à la fin. Ne laissez une ligne vide qu’avant le titre d’une autre danse. Rien n’est ajouté tant que vous n’avez pas vérifié et confirmé.';

  @override
  String get importPhotoTextFieldLabel => 'Texte de la danse';

  @override
  String get importPhotoTextChosen => 'Texte d’une photo';

  @override
  String importScanTooLarge(int limit) {
    return 'Cette image dépasse $limit Mo ; elle n’a pas été lue. Choisissez-en une plus petite.';
  }

  @override
  String get importScanNoCamera =>
      'Cet appareil n’a pas d’app appareil photo pour prendre la photo. Choisissez plutôt « Code de danse depuis une image… ».';

  @override
  String get importScanCameraOff =>
      'L’accès à l’appareil photo est désactivé pour Caller\'s Compendium. Pour scanner un code, activez-le dans l’app Réglages.';

  @override
  String get archiveIntakeRejectedNotArchive =>
      'Ce fichier n’est pas un fichier de partage Caller\'s Compendium.';

  @override
  String get archiveIntakeRejectedNoContent =>
      'Ce fichier ne contenait aucune danse ni aucun programme.';

  @override
  String get archiveIntakeRejectedBackup =>
      'Ce fichier est une sauvegarde, pas un fichier de partage. Pour l’importer sur cet appareil, allez dans Paramètres ▸ Général et choisissez Restaurer depuis une sauvegarde.';

  @override
  String get importErrorInsecureScheme =>
      'Les imports doivent utiliser une URL https:// sécurisée.';

  @override
  String get importErrorBlockedHost =>
      'Cette URL pointe vers un emplacement réseau depuis lequel l’application ne peut pas importer. Vérifiez l’URL et réessayez.';

  @override
  String get importErrorInvalidUrl =>
      'Cela ne ressemble pas à une URL http(s) valide.';

  @override
  String get importErrorUnsupportedSharedLink =>
      'Ce lien n’est pas pris en charge pour l’import.';

  @override
  String get importErrorTooManyRedirects =>
      'Cette URL a été redirigée trop de fois. Ouvrez-la dans un navigateur pour trouver son adresse finale, puis utilisez-la à la place.';

  @override
  String get importErrorResponseTooLarge =>
      'Cette réponse est trop volumineuse pour être importée.';

  @override
  String get importErrorEmptyUrl => 'Saisissez une URL pour importer.';

  @override
  String importErrorTimeout(int seconds) {
    return 'La requête a expiré après $seconds s. Vérifiez l’URL et votre connexion, puis réessayez.';
  }

  @override
  String get importErrorUnreachable =>
      'Impossible d’atteindre cette URL. Vérifiez l’URL et votre connexion, puis réessayez.';

  @override
  String importErrorHttpStatus(int status) {
    return 'Le serveur a envoyé une réponse inattendue (code $status). Vérifiez l’URL, puis réessayez.';
  }

  @override
  String get importErrorHttpNotFound =>
      'Rien n’a été trouvé à cette adresse. Vérifiez l’URL, puis réessayez.';

  @override
  String get importErrorHttpBusy =>
      'Ce serveur est occupé ou rencontre un problème. Réessayez dans une minute.';

  @override
  String get importErrorEmptyResponse =>
      'L’URL a renvoyé une réponse vide. Vérifiez que le lien pointe vers les données à importer, puis réessayez.';

  @override
  String get importErrorCallersBoxEmptyInput =>
      'Saisissez une URL ou un identifiant de danse Caller\'s Box pour importer.';

  @override
  String get importErrorCallersBoxInvalidUrl =>
      'Cela ne ressemble ni à une URL de danse Caller\'s Box ni à un identifiant numérique.';

  @override
  String get importErrorCallersBoxMissingId =>
      'Cette URL Caller\'s Box ne contient pas d’identifiant de danse (…dance.php?id=N).';

  @override
  String get importErrorCallersBoxUnsupportedHost =>
      'Ce lien n’est pas un lien Caller\'s Box pris en charge. Collez un lien d’ibiblio.org ou de www.ibiblio.org sous /contradance/thecallersbox/, ou saisissez l’identifiant numérique de la danse.';

  @override
  String get importErrorCallersBoxEmptySearch =>
      'Saisissez un titre ou des figures par phrase pour rechercher sur The Caller\'s Box.';

  @override
  String importErrorSearchTimeout(int seconds) {
    return 'La recherche a expiré après $seconds s. Vérifiez votre connexion, puis réessayez.';
  }

  @override
  String get importErrorCallersBoxUnreachable =>
      'Impossible d’atteindre The Caller\'s Box. Vérifiez votre connexion, puis réessayez.';

  @override
  String importErrorCallersBoxTimeout(int seconds) {
    return 'The Caller\'s Box n’a pas répondu dans les $seconds s. Vérifiez votre connexion, puis réessayez.';
  }

  @override
  String importErrorCallersBoxHttpStatus(int status) {
    return 'The Caller\'s Box a envoyé une réponse inattendue (code $status). Réessayez dans une minute.';
  }

  @override
  String get importErrorCallersBoxHttpNotFound =>
      'The Caller\'s Box n’a aucune danse avec cet identifiant. Vérifiez le numéro ou le lien, puis réessayez.';

  @override
  String get importErrorCallersBoxHttpBusy =>
      'The Caller\'s Box est occupé en ce moment. Réessayez dans une minute.';

  @override
  String get importErrorCallersBoxEmptyPage =>
      'The Caller\'s Box a renvoyé une page vide. Réessayez dans une minute.';

  @override
  String get importErrorCallersBoxNoDance =>
      'The Caller\'s Box n’a renvoyé aucune danse importable. Vérifiez l’identifiant ou le lien, puis réessayez.';

  @override
  String get importErrorCallersBoxImportFailed =>
      'Impossible d’importer la danse Caller\'s Box.';

  @override
  String get importErrorContraDbEmptyTitle =>
      'Saisissez un titre ou un auteur pour rechercher dans ContraDB.';

  @override
  String get importErrorContraDbUnsupportedFigure =>
      'Les recherches de figures dans ContraDB utilisent un nom de mouvement complet, par exemple « box circulate ».';

  @override
  String get importErrorContraDbUnsupportedAdvanced =>
      'ContraDB ne peut exécuter que des recherches avancées composées de groupes « Toutes », « L’une de » et « Aucune de » contenant des conditions « Contient une figure » et « Séquence (puis) ». Retirez les tags, les sections de figure, les mouvements sans équivalent exact dans ContraDB et les autres conditions pour rechercher dans ContraDB.';

  @override
  String get importErrorContraDbEmptyDanceInput =>
      'Saisissez une URL ou un identifiant de danse ContraDB pour importer.';

  @override
  String get importErrorContraDbInvalidDanceUrl =>
      'Cela ne ressemble pas à une URL ou un identifiant numérique de danse ContraDB.';

  @override
  String get importErrorContraDbMissingDanceId =>
      'Cette URL ContraDB ne contient pas d’identifiant de danse (…/dances/N).';

  @override
  String get importErrorContraDbEmptyProgramInput =>
      'Saisissez une URL ou un identifiant de programme ContraDB pour importer.';

  @override
  String get importErrorContraDbInvalidProgramUrl =>
      'Cela ne ressemble pas à une URL ou un identifiant numérique de programme ContraDB.';

  @override
  String get importErrorContraDbMissingProgramId =>
      'Cette URL ContraDB ne contient pas d’identifiant de programme (…/programs/N).';

  @override
  String get importErrorContraDbInvalidProgramLink =>
      'Cela ne ressemble pas à un lien de programme ContraDB.';

  @override
  String get importErrorContraDbUnsupportedHost =>
      'Ce lien ne provient pas d’un hôte ContraDB pris en charge. Collez un lien de contradb.com ou de www.contradb.com, ou saisissez l’identifiant numérique de la danse ou du programme.';

  @override
  String get importErrorContraDbUnreachable =>
      'Impossible d’atteindre ContraDB. Vérifiez votre connexion, puis réessayez.';

  @override
  String importErrorContraDbTimeout(int seconds) {
    return 'ContraDB n’a pas répondu dans les $seconds s. Vérifiez votre connexion, puis réessayez.';
  }

  @override
  String importErrorContraDbHttpStatus(int status) {
    return 'ContraDB a envoyé une réponse inattendue (code $status). Réessayez dans une minute.';
  }

  @override
  String get importErrorContraDbHttpNotFound =>
      'ContraDB n’a aucune danse avec cet identifiant. Vérifiez le numéro ou le lien, puis réessayez.';

  @override
  String get importErrorContraDbHttpBusy =>
      'ContraDB est occupé en ce moment. Réessayez dans une minute.';

  @override
  String get importErrorContraDbEmptyResponse =>
      'ContraDB a renvoyé une réponse vide. Réessayez dans une minute.';

  @override
  String get importErrorContraDbNoDance =>
      'ContraDB n’a renvoyé aucune danse importable. Vérifiez l’identifiant ou le lien, puis réessayez.';

  @override
  String get importErrorContraDbImportFailed =>
      'Impossible d’importer la danse ContraDB.';

  @override
  String get importIssueGeneric => 'Cet élément a été importé avec une note.';

  @override
  String get importIssueProgramEmptySlot =>
      'Un créneau vide dans un programme a été ignoré.';

  @override
  String get importIssueProgramDeletedDance =>
      'Un programme référençait une danse supprimée dans Caller\'s Companion ; le créneau a été omis.';

  @override
  String get importIssueProgramUnresolvedDance =>
      'Un programme référençait une danse non importée ; le créneau a été conservé comme texte de substitution.';

  @override
  String get importIssueProgramUnresolvedVenue =>
      'Un programme référençait un lieu non importé ; le programme a été conservé sans lien vers un lieu.';

  @override
  String get importIssueArchiveReadError =>
      'Une entrée du fichier partagé n’a pas pu être lue et a été ignorée.';

  @override
  String get importIssueArchiveReadWarning =>
      'Le fichier partagé a signalé un avertissement lors du décodage.';

  @override
  String get importIssueArchiveNewerSchema =>
      'Ceci a été créé avec une version plus récente de Caller\'s Compendium. Mettez l’application à jour avant d’importer, sinon certains détails risquent d’être omis.';

  @override
  String importIssueArchiveEntriesUnreadable(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count entrées n’ont pas pu être lues et ne seront pas importées.',
      one: '$count entrée n’a pas pu être lue et ne sera pas importée.',
    );
    return '$_temp0';
  }

  @override
  String importIssueArchiveCustomFieldKeyConflict(String label, String key) {
    return 'Votre champ personnalisé « $label » a un autre type ou d’autres choix dans ce fichier : ses valeurs venant du fichier vont donc dans le champ avec la clé « $key », qui est ajouté si vous ne l’avez pas encore. Votre champ n’est pas modifié.';
  }

  @override
  String get importIssueArchiveCustomFieldKeyConflictGeneric =>
      'Un champ personnalisé de ce fichier n’a pas pu utiliser sa clé, déjà prise ; ses valeurs vont donc dans un champ à clé numérotée.';

  @override
  String get importIssueUsrFileTruncated =>
      'Ce fichier semble incomplet : seule une partie a pu être lue. Copiez-le de nouveau depuis l’original, puis réimportez-le.';

  @override
  String get importIssueUsrFiguresFromDanceRows =>
      'Les figures n’ont pas pu être lues dans ce fichier ; des danses risquent donc d’arriver sans figures. Vérifiez le fichier d’origine ou réexportez-le depuis Caller\'s Companion.';

  @override
  String get importIssueUsrPhraseGroupsOrphaned =>
      'Certaines figures n’ont pas pu être associées à une danse et ont été omises. Vérifiez que vos danses sont bien arrivées en entier, ou copiez de nouveau le fichier depuis l’original.';

  @override
  String get importIssueUsrLinesDropped =>
      'Certaines lignes de figures très longues ont été omises. Le reste de chaque danse a été importé.';

  @override
  String get importIssueUsrSetsSkipped =>
      'Les programmes n’ont pas pu être lus en entier dans ce fichier ; certains peuvent manquer ou arriver sans leurs danses. Vérifiez-les après l’import.';

  @override
  String get importIssueUsrRelatedRowsSkipped =>
      'Certains liens entre danses de ce fichier étaient invalides et ont été ignorés.';

  @override
  String get importIssueUsrTermsSkipped =>
      'Certains termes de glossaire de ce fichier étaient trop longs pour être conservés ou illisibles, et ont été ignorés.';

  @override
  String get importIssueDirectionUnmapped =>
      'Une direction Becket n’a pas été reconnue ; sens horaire par défaut.';

  @override
  String get importIssueBecketAssumedClockwise =>
      'Une formation Becket n’indiquait pas son sens de rotation ; lue comme sens horaire (CW).';

  @override
  String get importIssueCsvValueKeptInNotes =>
      'Une valeur n’entrait pas dans son champ ; elle a été conservée dans les notes d’appel.';

  @override
  String importIssueCsvValueKeptInNotesColumn(int column) {
    return 'La valeur de la colonne $column n’entrait pas dans son champ ; elle a été conservée dans les notes d’appel.';
  }

  @override
  String get importIssueFormationUnclassified =>
      'Une formation n’a pas pu être reconnue ; conservée comme détail sur « Autre ».';

  @override
  String get importIssuePhraseStructureUnreadable =>
      'Une structure de phrase n’a pas pu être lue ; une structure par défaut a été utilisée.';

  @override
  String get importIssueProgressionUnmapped =>
      'Une progression n’a pas été reconnue ; enregistrée comme « Autre ».';

  @override
  String get importIssueMetadataOnlyStub =>
      'Seules les informations de la danse étaient disponibles (aucune figure) ; elle a donc été importée sans figures.';

  @override
  String importIssueDateAssumedMdy(String field) {
    return 'Une date $field ambiguë a été lue comme mois/jour (ordre américain) ; vérifiez-la si la source utilisait l’ordre jour d’abord.';
  }

  @override
  String importIssueDateReducedPrecision(int year, String field) {
    return 'Seule l’année $year a pu être lue de la date $field ; aucun mois ni jour n’était présent.';
  }

  @override
  String get importIssueMissingTitle =>
      'La danse n’avait pas de titre ; un titre de substitution a été utilisé. Modifiez-le avant de valider.';

  @override
  String get importIssueProgramUnparsedDate =>
      'Une date d’événement n’a pas pu être lue ; non définie.';

  @override
  String get importIssueRatingOutOfRange =>
      'Une note était hors de l’échelle 1–5 ; danse non notée.';

  @override
  String get importIssueUnmappedFormation =>
      'Une formation n’a pas été reconnue ; conservée comme détail en texte libre.';

  @override
  String get importIssueUnmappedLevel =>
      'Un niveau n’a pas été reconnu ; non spécifié.';

  @override
  String importIssueNewLevel(String level) {
    return 'Le niveau « $level » est ajouté à vos niveaux de difficulté.';
  }

  @override
  String get importIssueUnmappedProgression =>
      'Une progression n’a pas été reconnue ; simple par défaut.';

  @override
  String get importIssueBarsMeterUnstated =>
      'Cette danse compte en mesures mais n’indique aucune métrique ; chaque mesure a donc été comptée pour 2 temps. Vérifiez ses comptes.';

  @override
  String get importIssueBarsMeterMixed =>
      'Cette danse compte en mesures mais indique des métriques de longueurs de mesure différentes ; chaque mesure a donc été comptée pour 2 temps. Vérifiez ses comptes.';

  @override
  String get importIssueUnmappedType =>
      'Un type de danse n’a pas été reconnu ; importé comme contra et conservé dans les notes.';

  @override
  String get importIssueDanceOrganiserFormUndecided =>
      'Son style ne dit pas s’il s’agit de contra, de danse anglaise ou de square. Elle sera importée comme contra, avec son style et son format dans les notes ; changez le type en la modifiant.';

  @override
  String get importIssueDanceOrganiserInstructionsIncomplete =>
      'Ses instructions n’ont pas pu être lues en entier ; ce qui a été lu est conservé.';

  @override
  String get importIssueDanceOrganiserProgrammeIncomplete =>
      'Certains programmes d’événements étaient trop longs pour être lus en entier ; ce qui a été lu est conservé.';

  @override
  String get importIssueDanceOrganiserEventsSkipped =>
      'Le fichier contient plus d’événements qu’il n’est possible d’en importer en une fois ; les autres ont été laissés de côté.';

  @override
  String get importIssueDanceOrganiserEventsUnreadable =>
      'Les événements de ce fichier n’ont pas pu être lus : seules ses danses peuvent être importées.';

  @override
  String importIssueUnparsedDate(String field) {
    return 'La date $field n’a pas pu être lue ; non définie.';
  }

  @override
  String get importIssueCcUserFieldKeyAdjusted =>
      'La clé d’un champ de Caller\'s Companion a été ajustée pour rester valide et unique ; son nom est conservé.';

  @override
  String get importIssueCcUserFieldLabelMissing =>
      'Un champ de Caller\'s Companion n’avait pas de nom ; un nom générique lui a été donné.';

  @override
  String get importIssueUnparsedRating =>
      'Une note n’a pas pu être lue ; danse non notée.';

  @override
  String get importIssueFiguresUnreadable =>
      'Les figures n’ont pas pu être lues ; aucune figure importée.';

  @override
  String get importIssueBeatsUnreadable =>
      'Un nombre de temps n’a pas pu être lu ; 0 utilisé.';

  @override
  String get importIssueNoFiguresTable =>
      'La page ne contenait aucune figure ; la danse a donc été importée sans figures.';

  @override
  String get importIssueMoveFallback =>
      'Une figure n’a pas pu être associée à un mouvement connu ; importée comme figure non reconnue.';

  @override
  String importIssueMoveFallbackAt(int position) {
    return 'La figure $position n’a pas pu être associée à un mouvement connu ; importée comme figure non reconnue.';
  }

  @override
  String get importIssueParamUnmapped =>
      'Un réglage d’une figure n’a pas pu être associé ; la valeur par défaut a donc été utilisée.';

  @override
  String importIssueParamValueUnmapped(String param) {
    return 'Le réglage $param n’a pas pu être converti ; la valeur par défaut a donc été utilisée.';
  }

  @override
  String importIssueParamCountUnmapped(int provided, int mapped) {
    return 'Une figure avait $provided réglages mais seulement $mapped ont pu être associés ; les réglages en trop ont été ignorés.';
  }

  @override
  String get importIssueRelatedDanceUnresolved =>
      'Un lien vers une danse associée pointait vers une danse non importée ; le lien a été ignoré.';

  @override
  String get importIssueDuplicateExternalIdInBatch =>
      'La source a répertorié cette danse deux fois dans un même import ; la copie répétée a été laissée de côté.';

  @override
  String get importDateFieldComposed => 'de composition';

  @override
  String get importDateFieldRevised => 'de révision';

  @override
  String get importRecordErrorDiscover => 'Cet enregistrement est introuvable.';

  @override
  String get importRecordErrorEmptyFile =>
      'Ce fichier ou ce texte est vide. Choisissez un fichier qui a du contenu, ou collez à nouveau le texte.';

  @override
  String get importRecordErrorNotJson =>
      'Ce n’est pas du JSON valide. Choisissez le fichier .json exporté par la source, ou collez à nouveau son JSON.';

  @override
  String get importRecordErrorNotCompendiumArchive =>
      'Ce n’est pas un fichier de partage. Choisissez un fichier .json ou .ccshare exporté depuis cette application.';

  @override
  String get importRecordErrorNotCallersBoxDance =>
      'Ce n’est pas une danse Caller\'s Box. Vérifiez que vous avez copié une danse depuis The Caller\'s Box, puis réessayez.';

  @override
  String get importRecordErrorNotContraDbDance =>
      'Ce n’est pas une danse ContraDB. Vérifiez que vous avez copié une page de danse depuis ContraDB, puis réessayez.';

  @override
  String get importRecordErrorNotUsrDatabase =>
      'Ce n’est pas un fichier de données Caller\'s Companion (.USR). Dans Caller\'s Companion, cherchez le fichier .USR dans son dossier de données.';

  @override
  String get importRecordErrorNotAccessDatabase =>
      'Ce n’est pas une base de données Dance Organiser. Choisissez DanceOrg.mdb dans le dossier de Dance Organiser.';

  @override
  String get importRecordErrorEncryptedDatabase =>
      'Cette base de données est chiffrée, et Caller\'s Compendium ne peut pas lire une base chiffrée.';

  @override
  String get importRecordErrorNotDanceOrganiserDatabase =>
      'Cette base de données ne contient aucune danse Dance Organiser. Choisissez DanceOrg.mdb dans le dossier de Dance Organiser.';

  @override
  String get importRecordErrorFileTooLarge =>
      'Ce fichier est trop volumineux pour être importé. Choisissez un fichier plus petit, ou découpez-le en plusieurs parties.';

  @override
  String get importRecordErrorNoDanceAtId =>
      'Aucune danse n’a été trouvée à cet endroit. Vérifiez l’identifiant ou le lien de la danse Caller\'s Box, puis réessayez.';

  @override
  String get importRecordErrorFetch =>
      'Impossible de récupérer cet enregistrement.';

  @override
  String get importRecordErrorParse => 'Impossible de lire cet enregistrement.';

  @override
  String get importRecordErrorDedupe =>
      'Impossible de traiter cet enregistrement.';

  @override
  String get importRecordErrorCommit =>
      'Impossible d’enregistrer cet enregistrement.';

  @override
  String get importReviewUsrSubtitle =>
      'Choisissez le fichier .USR de Caller\'s Companion pour migrer ses danses et son historique de programme. Rien n’est ajouté à votre bibliothèque tant que vous n’avez pas vérifié et confirmé.';

  @override
  String get importReviewChooseUsr => 'Choisir un fichier .USR…';

  @override
  String get importDanceOrganiserHint =>
      'Choisissez votre base de données Dance Organiser, DanceOrg.mdb, pour en reprendre les danses et les événements. Elle contient le répertoire de Colin Hume en plus du vôtre. Aucune danse n’est sélectionnée au départ. Choisissez les danses à importer pendant la vérification. Les événements sont sélectionnés s’il y en a ; décochez-les si vous les avez déjà importés. Rien n’est ajouté à votre bibliothèque avant votre confirmation.';

  @override
  String get importDanceOrganiserPickFile => 'Choisir DanceOrg.mdb…';

  @override
  String get importDanceOrganiserFiltersTitle => 'Choisir des danses';

  @override
  String get importDanceOrganiserFiltersHint =>
      'Rien n’est encore sélectionné. Réglez un de ces filtres et sélectionnez les danses qui y correspondent, ou choisissez les danses une par une ci-dessous.';

  @override
  String get importDanceOrganiserFilterHasInstructions =>
      'Seulement les danses avec des instructions';

  @override
  String get importDanceOrganiserFilterMinCalled => 'Appelée au moins';

  @override
  String get importDanceOrganiserFilterMinCalledHelp =>
      'Nombre de fois appelée, tel que Dance Organiser le compte';

  @override
  String get importDanceOrganiserFilterFormat => 'Format';

  @override
  String get importDanceOrganiserFilterStyle => 'Style';

  @override
  String get importDanceOrganiserFilterAny => 'Tous';

  @override
  String get importDanceOrganiserSelectMatching =>
      'Sélectionner les danses correspondantes';

  @override
  String get importDanceOrganiserSelectNone => 'Ne rien sélectionner';

  @override
  String importDanceOrganiserSelectedCount(int selected, int total) {
    return 'Sélection : $selected sur $total';
  }

  @override
  String get importDanceOrganiserEventsTitle => 'Événements';

  @override
  String importDanceOrganiserEventsImport(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Reprendre ses $count événements comme programmes',
      one: 'Reprendre son $count événement comme programme',
    );
    return '$_temp0';
  }

  @override
  String importDanceOrganiserEventsSummary(int performed, int drafts) {
    return 'Déjà passés, marqués comme joués : $performed. À venir, en brouillon : $drafts.';
  }

  @override
  String importDanceOrganiserVenuesNew(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nouveaux lieux : $names',
      one: '$count nouveau lieu : $names',
    );
    return '$_temp0';
  }

  @override
  String importDanceOrganiserVenuesMatched(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lieux que vous avez déjà : $names',
      one: '$count lieu que vous avez déjà : $names',
    );
    return '$_temp0';
  }

  @override
  String get importDanceOrganiserVenuesAsText =>
      'Les fiches de lieux sont désactivées : chaque programme garde son lieu en texte, et les contacts des lieux ne sont pas repris.';

  @override
  String get importDanceOrganiserEventsNotes =>
      'Les notes de ces événements, ainsi que les horaires ou cachets qui ne peuvent pas être lus comme tels, deviennent des notes de programme, qui se synchronisent avec vos appareils et peuvent figurer dans les listes de danses et les fichiers que vous partagez.';

  @override
  String get importDanceOrganiserEventTimeLabel => 'Horaire';

  @override
  String get importDanceOrganiserEventFeeLabel => 'Cachet';

  @override
  String get importDanceOrganiserEventUntitled => 'Événement Dance Organiser';

  @override
  String importReviewChosenFileKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'share': 'Fichier de partage Caller\'s Compendium',
      'json': 'Fichier JSON',
      'usr': 'Fichier Caller\'s Companion',
      'mdb': 'Base de données Dance Organiser',
      'csv': 'Tableur (CSV)',
      'text': 'Fichier texte ou Markdown',
      'other': 'Fichier',
    });
    return '$_temp0';
  }

  @override
  String importReviewChosenFileSizeKb(int size) {
    final intl.NumberFormat sizeNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String sizeString = sizeNumberFormat.format(size);

    return '$sizeString Ko';
  }

  @override
  String importReviewChosenFileSizeMb(double size) {
    final intl.NumberFormat sizeNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String sizeString = sizeNumberFormat.format(size);

    return '$sizeString Mo';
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
      other: '$dances danses',
      one: '$dances danse',
    );
    return '$_temp0';
  }

  @override
  String importReviewChosenFileDancesAndPrograms(int dances, int programs) {
    String _temp0 = intl.Intl.pluralLogic(
      dances,
      locale: localeName,
      other: '$dances danses',
      one: '$dances danse',
    );
    String _temp1 = intl.Intl.pluralLogic(
      programs,
      locale: localeName,
      other: '$programs programmes',
      one: '$programs programme',
    );
    return '$_temp0, $_temp1';
  }

  @override
  String get importReviewChosenFileClear => 'Effacer';

  @override
  String get importReviewGenericSubtitle =>
      'Choisissez un fichier, collez son contenu ou récupérez-le depuis une URL. Rien n’est ajouté à votre collection tant que vous n’avez pas vérifié et confirmé.';

  @override
  String get importReviewChooseFile => 'Choisir un fichier…';

  @override
  String get importReviewUrlLabel => 'URL ou identifiant de danse';

  @override
  String get importReviewUrlLabelGeneric => 'Importer depuis une URL';

  @override
  String get importReviewUrlHint =>
      'https://www.ibiblio.org/contradance/thecallersbox/dance.php?id=1  · ou · 1';

  @override
  String get importReviewUrlHintGeneric => 'https://…';

  @override
  String get importReviewFetch => 'Récupérer';

  @override
  String get importReviewPasteJson => 'Ou coller le JSON';

  @override
  String get importReviewReviewButton => 'Vérifier l’import';

  @override
  String importReviewWillImport(int importable, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      importable,
      locale: localeName,
      other: '$importable danses',
      one: '$importable danse',
    );
    return 'À importer : $_temp0 (sur $total)';
  }

  @override
  String importReviewWillImportPrograms(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programmes',
      one: '$count programme',
    );
    return 'Programmes à importer : $_temp0';
  }

  @override
  String get importReviewCouldNotRead => 'Impossible de lire l’import';

  @override
  String get importReviewPlanFailedBody =>
      'Impossible de lire cet import. Rien n’a été ajouté. Réessayez ; si le problème persiste, le fichier est peut-être endommagé.';

  @override
  String get importReviewNoDancesTitle => 'Aucune danse trouvée';

  @override
  String get importReviewNoDancesBody =>
      'Le fichier ne contient aucune danse à importer.';

  @override
  String get importReviewTryAnother => 'Essayer un autre fichier';

  @override
  String get importReviewImported => 'Importée';

  @override
  String get importReviewImportAndEdit => 'Importer et modifier';

  @override
  String importReviewStructured(int structured, int total) {
    return '$structured/$total structurées';
  }

  @override
  String get importReviewCustom => 'Non reconnues';

  @override
  String get importReviewNoFigures => 'Aucune figure';

  @override
  String get importReviewOptionNewDance => 'Nouvelle danse';

  @override
  String get importReviewBulkSetAllLabel =>
      'Définir toutes les danses correspondantes sur :';

  @override
  String get importReviewBulkReimport => 'Réimporter';

  @override
  String get importReviewBulkSkip => 'Ignorer';

  @override
  String get importReviewBulkSkipAmbiguous =>
      'Ignorer toutes les correspondances possibles';

  @override
  String get importReviewOptionSkip => 'Ignorer';

  @override
  String importReviewOptionReimport(String title) {
    return 'Réimporter sur « $title »';
  }

  @override
  String get importReviewReimportTitleAndCredit =>
      'Mettre aussi à jour le titre et l’auteur';

  @override
  String importReviewReimportTitleAndCreditHint(String title) {
    return 'Reprend le titre et l’auteur de ce fichier pour « $title ». Votre note, vos tags, notes et liens restent tels quels.';
  }

  @override
  String importReviewLeaveOutPassage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ces $count figures',
      one: '$count figure',
    );
    return 'Laisser $_temp0 hors compte';
  }

  @override
  String importReviewLeaveOutPassageHint(String heading, String label) {
    return '« $heading » reprend $label. Cochez si c’est dansé à la place de figures au-dessus, comme une autre fin. Si c’est la suite de la danse, ne cochez pas.';
  }

  @override
  String importReviewPassagesNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count danses ont des figures qui ne sont peut-être pas à compter. Elles sont comptées sauf si vous cochez la case de chaque danse.',
      one:
          '$count danse a des figures qui ne sont peut-être pas à compter. Elles sont comptées sauf si vous cochez la case de la danse.',
    );
    return '$_temp0';
  }

  @override
  String get importReviewOptionDuplicate =>
      'Importer comme nouvelle danse (doublon)';

  @override
  String get importReviewPossibleMatch =>
      'Correspondance possible — choisissez la méthode d’import :';

  @override
  String get importReviewPossibleTitleMatch =>
      'Peut-être une danse que vous avez déjà, sous un autre titre — choisissez la méthode d’import :';

  @override
  String get importReviewUncheckedTitle => 'Doublons non vérifiés';

  @override
  String importReviewCandidateFigures(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figures',
      one: '$count figure',
    );
    return '$_temp0';
  }

  @override
  String get importReviewCompareChoose =>
      'Choisissez l’une de vos danses ci-dessous pour la comparer à celle-ci.';

  @override
  String get importReviewCandidatesIndistinguishable =>
      'Certaines danses de votre collection se ressemblent exactement : aucune n’est donc proposée ici pour être remplacée ou liée. Vous pouvez toujours importer celle-ci comme nouvelle danse ou l’ignorer.';

  @override
  String importReviewOptionPossibleTitle(String title) {
    return 'Même danse sous un autre titre — remplacer « $title » par cette version';
  }

  @override
  String importReviewOptionLink(String title, int percent) {
    return 'Même danse — remplacer « $title » par cette version ($percent % de correspondance)';
  }

  @override
  String importReviewOverwriteWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danses existantes seront écrasées',
      one: '$count danse existante sera écrasée',
    );
    return '$_temp0';
  }

  @override
  String importReviewReimportWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Réimporter remplace les figures, la formation et la progression de $count danses existantes, et peut changer leur forme de danse. Leur note, leurs tags et leurs notes restent.',
      one:
          'Réimporter remplace les figures, la formation et la progression d’une danse existante, et peut changer sa forme de danse. Sa note, ses tags et ses notes restent.',
      zero:
          'Réimporter remplace les figures, la formation et la progression de $count danses existantes, et peut changer leur forme de danse. Leur note, leurs tags et leurs notes restent.',
    );
    return '$_temp0';
  }

  @override
  String importReviewReimportTitleWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count d’entre elles reprennent aussi le titre et l’auteur du fichier.',
      one: 'L’une d’elles reprend aussi le titre et l’auteur du fichier.',
      zero:
          '$count d’entre elles reprennent aussi le titre et l’auteur du fichier.',
    );
    return '$_temp0';
  }

  @override
  String importReviewReimportRemovesWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count d’entre elles changent de forme de danse et perdent leur référence Barnes, leur marque « Commence improper », leur tempo ou leurs temps par mesure, comme l’indiquent leurs lignes.',
      one:
          'L’une d’elles change de forme de danse et perd sa référence Barnes, sa marque « Commence improper », son tempo ou ses temps par mesure, comme l’indique sa ligne.',
      zero:
          '$count d’entre elles changent de forme de danse et perdent leur référence Barnes, leur marque « Commence improper », leur tempo ou leurs temps par mesure, comme l’indiquent leurs lignes.',
    );
    return '$_temp0';
  }

  @override
  String importReviewWarningPrefix(String message) {
    return 'Avertissement : $message';
  }

  @override
  String get importReviewComplete => 'Import terminé';

  @override
  String sharedImportSoftCapWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Cet import contient $count éléments — plus que prévu pour un partage normal.',
      one:
          'Cet import contient $count élément — plus que prévu pour un partage normal.',
    );
    return '$_temp0';
  }

  @override
  String sharedImportFileContents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count éléments',
      one: '$count élément',
    );
    return 'Dans ce fichier · $_temp0';
  }

  @override
  String sharedImportChoreographerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count auteurs',
      one: '$count auteur',
    );
    return '$_temp0';
  }

  @override
  String sharedImportDeletedTagCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tags supprimés',
      one: '$count tag supprimé',
    );
    return '$_temp0';
  }

  @override
  String importReviewSkippedDances(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danses ignorées',
      one: '$count danse ignorée',
    );
    return '$_temp0';
  }

  @override
  String get sharedImportSaving => 'Enregistrement de la collection partagée…';

  @override
  String sharedImportProgramsOnly(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ce partage contient $count programmes et aucune danse.',
      one: 'Ce partage contient $count programme et aucune danse.',
    );
    return '$_temp0';
  }

  @override
  String importReviewSummaryCreated(int count) {
    return 'Créées : $count';
  }

  @override
  String importReviewSummaryReimported(int count) {
    return 'Réimportées : $count';
  }

  @override
  String importReviewSummaryLinked(int count) {
    return 'Liées : $count';
  }

  @override
  String importReviewSummaryDuplicated(int count) {
    return 'Dupliquées : $count';
  }

  @override
  String importReviewSummaryVariation(int count) {
    return 'Importées comme variante : $count';
  }

  @override
  String importReviewSummarySkipped(int count) {
    return 'Ignorées : $count';
  }

  @override
  String importReviewSummaryUnreadable(int count) {
    return 'Illisibles : $count';
  }

  @override
  String importReviewSummaryPrograms(int count) {
    return 'Programmes : $count';
  }

  @override
  String importReviewSummaryFigures(int count) {
    return 'Figures ajoutées ou mises à jour dans votre glossaire : $count';
  }

  @override
  String importReviewProgramsUpdated(int count) {
    return '$count mis à jour (réimportés)';
  }

  @override
  String importReviewProgramNotes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes de programme :',
      one: '$count note de programme :',
    );
    return '$_temp0';
  }

  @override
  String importReviewNotes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count remarques :',
      one: '$count remarque :',
    );
    return '$_temp0';
  }

  @override
  String importReviewRecordsFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count enregistrements n’ont pas pu être importés :',
      one: '$count enregistrement n’a pas pu être importé :',
    );
    return '$_temp0';
  }

  @override
  String importReviewDancesUnreadableProgramsRemain(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count danses n’ont pas pu être lues ; les programmes peuvent toujours être importés :',
      one:
          '$count danse n’a pas pu être lue ; les programmes peuvent toujours être importés :',
    );
    return '$_temp0';
  }

  @override
  String importReviewUsrProgramsOnly(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Ce fichier contient $count programmes et aucune danse à importer.',
      one: 'Ce fichier contient $count programme et aucune danse à importer.',
    );
    return '$_temp0';
  }

  @override
  String importReviewBatchErrors(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count enregistrements n’ont pas pu être lus (les autres peuvent toujours être importés) :',
      one:
          '$count enregistrement n’a pas pu être lu (les autres peuvent toujours être importés) :',
    );
    return '$_temp0';
  }

  @override
  String get importReviewUntitledProgram => 'Programme sans titre';

  @override
  String get importReviewUndoWithPrograms =>
      'Annuler (supprime les danses et programmes importés)';

  @override
  String get importReviewUndone => 'Import annulé.';

  @override
  String get importReviewEditError =>
      'Impossible d’importer cette danse pour la modifier. Réessayez.';

  @override
  String get importUsrEnglishTitle => 'S’agit-il de danses anglaises ?';

  @override
  String get importUsrEnglishBody =>
      'Caller\'s Companion classe souvent les danses anglaises comme Contra. Si ce fichier contient des danses anglaises, elles sont lues avec des figures, des formations et des comptes en mesures anglais, et une danse classée Square devient une danse anglaise en carré.';

  @override
  String get importUsrEnglishNo => 'Non, lire leur type';

  @override
  String get importUsrEnglishYes => 'Oui, danses anglaises';

  @override
  String get importReviewEditOverwriteTitle =>
      'Remplacer la danse existante maintenant ?';

  @override
  String importReviewEditOverwriteBody(String title) {
    return 'L’import pour modification remplace immédiatement « $title » dans votre collection. L’annulation de l’import groupé ne la restaurera pas.';
  }

  @override
  String get importReviewEditOverwriteConfirm => 'Remplacer';

  @override
  String get importReviewEditReimportTitle =>
      'Réimporter sur la danse existante maintenant ?';

  @override
  String importReviewEditReimportBody(String title) {
    return 'L’import pour modification remplace immédiatement les figures, la formation et la progression de « $title » dans votre collection, et peut changer sa forme de danse. L’annulation de l’import groupé ne les restaurera pas.';
  }

  @override
  String importReviewEditReimportTitleAndCreditBody(String title) {
    return 'L’import pour modification remplace immédiatement les figures, la formation, la progression, le titre et l’auteur de « $title » dans votre collection, et peut changer sa forme de danse. L’annulation de l’import groupé ne les restaurera pas.';
  }

  @override
  String get importReviewImportError =>
      'Impossible de terminer l’import. Réessayez.';

  @override
  String get importFileNotText =>
      'Impossible de lire ce fichier : ce n’est ni un fichier de partage, ni du texte que l’application sait lire. S’il a été enregistré en texte par une autre application, enregistrez-le à nouveau en UTF-8, puis réessayez.';

  @override
  String get importFileUnreadable =>
      'Impossible d’ouvrir ce fichier. Une autre application l’utilise peut-être, ou il se trouve sur un lecteur qui n’est pas connecté.';

  @override
  String importReviewVariationTitle(String title) {
    return 'Variante de « $title » ?';
  }

  @override
  String importReviewVariationBody(String title) {
    return 'Le titre et l’auteur de cette danse correspondent à « $title », mais les figures sont différentes. Consultez les différences, puis choisissez comment l’importer.';
  }

  @override
  String importReviewOptionVariation(String title) {
    return 'Importer comme variante de « $title »';
  }

  @override
  String importReviewOptionSameDance(String title) {
    return 'Même danse — remplacer « $title » par cette version';
  }

  @override
  String importReviewOptionLinkBack(String title) {
    return 'Aussi relier à « $title » comme danse associée';
  }

  @override
  String get importReviewVariationAdded => 'Ajoutées';

  @override
  String get importReviewVariationRemoved => 'Retirées';

  @override
  String get importReviewVariationShowNote => 'Afficher la note';

  @override
  String get importReviewVariationHideNote => 'Masquer la note';

  @override
  String importReviewVariationNote(String note) {
    return 'Note : $note';
  }

  @override
  String importReviewVariationMoreDifferences(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count différences supplémentaires non affichées',
      one: '$count différence supplémentaire non affichée',
    );
    return '$_temp0';
  }

  @override
  String get danceEditorDetailsSection => 'Détails';

  @override
  String get danceEditorTitleRequiredLabel => 'Titre';

  @override
  String get danceEditorTitleRequired => 'Un titre est obligatoire';

  @override
  String get danceEditorAuthorsLabel => 'Auteurs';

  @override
  String get danceEditorFormLabel => 'Type';

  @override
  String get danceEditorFormationLabel => 'Formation';

  @override
  String get danceEditorFormationDetailLabel =>
      'Détail de formation (facultatif)';

  @override
  String get danceEditorPhraseStructureLabel => 'Structure de phrase';

  @override
  String get danceEditorPhraseStructureHint =>
      'Vide = standard A1 A2 B1 B2 ; sinon ex. 6*8*2';

  @override
  String get danceEditorPhrasesNameThem => 'Nommer les phrases';

  @override
  String get danceEditorPhrasesTitle => 'Phrases';

  @override
  String get danceEditorPhrasesHelp =>
      'Nommez chaque partie de l’air A, B ou C, indiquez ses mesures et les temps de chaque mesure, et si elle est jouée une ou deux fois. Une phrase jouée deux fois est notée A1 et A2.';

  @override
  String get danceEditorPhrasesAdd => 'Ajouter une phrase';

  @override
  String danceEditorPhrasesInvalid(int maxBars, int maxBeats) {
    return 'Donnez à chaque phrase de 1 à $maxBars mesures et de 1 à $maxBeats temps par mesure. D’ici là, la danse garde ses dernières phrases valides, et Enregistrer enregistre celles-ci.';
  }

  @override
  String danceEditorPhraseBarsLabel(String name) {
    return 'Mesures de $name';
  }

  @override
  String danceEditorPhraseBarsRange(int max) {
    return '1 à $max';
  }

  @override
  String danceEditorPhraseBeatsPerBarLabel(String name) {
    return 'Temps par mesure de $name';
  }

  @override
  String danceEditorPhraseBeatsPerBarRange(int max) {
    return '1 à $max';
  }

  @override
  String get danceEditorPhraseNameLabel => 'Nom de la phrase';

  @override
  String danceEditorPhrasePlaysLabel(String name) {
    return 'Combien de fois $name est jouée';
  }

  @override
  String get danceEditorPhrasePlaysOnce => 'Une fois';

  @override
  String get danceEditorPhrasePlaysTwice => 'Deux fois';

  @override
  String danceEditorPhraseRemove(String name) {
    return 'Retirer la phrase $name';
  }

  @override
  String get danceEditorPhraseRowsHelp =>
      'Chaque ligne est une suite de phrases identiques : leur nombre, les mesures de chacune et les temps d’une mesure. La structure de phrase ci-dessous suit les lignes.';

  @override
  String get danceEditorPhraseRowsPhrasesLabel => 'Phrases';

  @override
  String get danceEditorPhraseRowsBarsLabel => 'Mesures par phrase';

  @override
  String get danceEditorPhraseRowsBeatsLabel => 'Temps par mesure';

  @override
  String danceEditorPhraseRowsRange(int max) {
    return '1 à $max';
  }

  @override
  String get danceEditorPhraseRowsAdd => 'Ajouter une ligne';

  @override
  String danceEditorPhraseRowsRemove(int number) {
    return 'Retirer la ligne $number';
  }

  @override
  String danceEditorPhraseRowsRow(int number) {
    return 'Ligne $number';
  }

  @override
  String danceEditorPhraseRowsInvalid(int max) {
    return 'Saisissez dans chaque champ un nombre entier de 1 à $max, dans une structure qui n’est pas trop longue. D’ici là, la dernière structure de phrase valide est conservée.';
  }

  @override
  String danceEditorPhraseRowsSummary(String labels, int beats) {
    String _temp0 = intl.Intl.pluralLogic(
      beats,
      locale: localeName,
      other: '$beats temps',
      one: '$beats temps',
    );
    return '$labels · $_temp0';
  }

  @override
  String get danceEditorPhraseRowsDisabledNote =>
      'Ces lignes montrent la dernière structure de phrase valide. Corrigez la structure de phrase ci-dessous pour les modifier de nouveau.';

  @override
  String get danceEditorFiguresSection => 'Figures';

  @override
  String get danceEditorFiguresHelp =>
      'Saisissez un mouvement et choisissez-le parmi les suggestions, ou saisissez une ligne entière (ex. « neighbor balance & swing »), puis appuyez sur Entrée. Une ligne saisie dans le mouvement d’une figure existante remplace cette figure. Tout texte que l’application ne peut pas lire devient une figure non reconnue.';

  @override
  String get danceEditorNotesSection => 'Notes';

  @override
  String get danceEditorCallingNotesLabel => 'Notes d’appel';

  @override
  String get danceEditorHookLabel => 'Accroche';

  @override
  String get danceEditorHookHint =>
      'Une ligne « pourquoi appeler cette danse »';

  @override
  String get danceEditorHookHelper =>
      'Pourquoi vous appelleriez cette danse, en une ligne. Elle peut apparaître sur les fiches d’appel et dans ce que vous partagez.';

  @override
  String get danceEditorWalkthroughLabel => 'Déroulé';

  @override
  String get danceEditorWalkthroughHelper =>
      'Description étape par étape de la danse et de ses transitions';

  @override
  String get danceEditorAddWalkthroughStep => 'Ajouter une étape de déroulé';

  @override
  String get danceEditorWalkthroughStepLabel => 'Étape de déroulé (facultatif)';

  @override
  String danceEditorWalkthroughStepHelper(String managerPath) {
    return 'Saisissez une étape puis quittez ce champ pour enregistrer un texte par défaut réutilisable pour les figures correspondantes, même sans enregistrer cette danse. Gérez ces textes dans $managerPath.';
  }

  @override
  String danceEditorWalkthroughStepDefaultHelper(String managerPath) {
    return 'Les figures correspondantes utilisent votre texte par défaut réutilisable. Si vous le modifiez, quitter ce champ vous demande de mettre à jour ce texte ou de garder la modification pour cette danse uniquement. Gérez ces textes dans $managerPath.';
  }

  @override
  String danceEditorWalkthroughStepOverrideHelper(String managerPath) {
    return 'Ce texte diffère de votre texte par défaut réutilisable. Quitter ce champ vous demande de mettre à jour le texte par défaut ou de garder la modification pour cette danse uniquement. Fermer la boîte de dialogue garde la modification locale. Gérez ces textes dans $managerPath.';
  }

  @override
  String get danceEditorWalkthroughStepLocalHelper =>
      'Cette étape reste propre à cette danse ; quitter ce champ n’enregistre aucun texte par défaut réutilisable.';

  @override
  String get danceEditorAddWordingOverride =>
      'Personnaliser la formulation pour cette danse';

  @override
  String get danceEditorGroupTitleLabel => 'Titre du groupe (facultatif)';

  @override
  String get danceEditorGroupTitleHelper =>
      'Un nom pour l’ensemble du groupe, par exemple Flutterwheel. Il s’affiche avant les figures du groupe, suivi d’un tiret.';

  @override
  String get danceEditorWordingOverrideLabel =>
      'Formulation de la figure pour cette danse';

  @override
  String get danceEditorWordingOverrideHelper =>
      'Remplace la ligne rendue pour cette figure dans cette danse. La figure canonique reste trouvable par la recherche.';

  @override
  String get danceEditorResetWordingOverride =>
      'Utiliser la formulation par défaut';

  @override
  String danceEditorWordingOverridePreview(Object text) {
    return 'Aperçu : $text';
  }

  @override
  String get danceEditorSnippetDivergenceTitle =>
      'Mettre à jour votre extrait enregistré ?';

  @override
  String get danceEditorSnippetDivergenceBody =>
      'Ce texte diffère de l’extrait de déroulé enregistré pour cette figure. Utiliser le nouveau texte partout, ou seulement dans cette danse ?';

  @override
  String get danceEditorSnippetUseEverywhere => 'Utiliser partout';

  @override
  String get danceEditorSnippetJustThisDance => 'Seulement cette danse';

  @override
  String get danceEditorFillWalkthroughFromSnippets =>
      'Remplir à partir des extraits';

  @override
  String get danceEditorFillWalkthroughReplaceTitle => 'Remplacer le déroulé ?';

  @override
  String get danceEditorFillWalkthroughReplaceBody =>
      'Cela remplace le déroulé actuel par un texte assemblé à partir de vos extraits de figures.';

  @override
  String get danceEditorFillWalkthroughReplaceConfirm => 'Remplacer';

  @override
  String get danceEditorFillWalkthroughEmpty =>
      'Aucune de ces figures n’a encore d’extrait de déroulé enregistré.';

  @override
  String get settingsWalkthroughSnippetsTitle => 'Extraits de déroulé';

  @override
  String get settingsWalkthroughSnippetsSubtitle =>
      'Vos descriptions d’étapes enregistrées par figure';

  @override
  String get settingsWalkthroughSnippetsHeader =>
      'Extraits de déroulé enregistrés';

  @override
  String get settingsWalkthroughSnippetsDescription =>
      'Ces descriptions d’étapes par figure préremplissent les déroulés lorsque vous modifiez une danse. En modifier une ici met à jour la valeur par défaut utilisée partout.';

  @override
  String get settingsWalkthroughSnippetsEmptyTitle =>
      'Aucun extrait enregistré pour l’instant';

  @override
  String get settingsWalkthroughSnippetsEmptyBody =>
      'Ajoutez des descriptions d’étapes de déroulé pendant que vous modifiez les figures d’une danse.';

  @override
  String settingsWalkthroughSnippetsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count extraits',
      one: '$count extrait',
    );
    return '$_temp0';
  }

  @override
  String get settingsWalkthroughSnippetEditTitle => 'Modifier l’extrait';

  @override
  String get danceEditorSetupTitle => 'Crédits, formation et musique';

  @override
  String get danceEditorMoreDetailsTitle => 'Plus de détails';

  @override
  String get danceEditorStatusLabel => 'Statut';

  @override
  String get danceEditorMixedLevelSubtitle =>
      'Couvre toute l’échelle de difficulté';

  @override
  String get danceEditorMixerSubtitle =>
      'Les danseurs changent de partenaire à chaque passage';

  @override
  String danceDetailSquareField(String field, String value) {
    return '$field : $value';
  }

  @override
  String get danceEditorSquareKindLabel => 'Type de square';

  @override
  String get squareKindMain => 'Partie principale';

  @override
  String get squareKindBreak => 'Break';

  @override
  String get squareKindPatter => 'Patter';

  @override
  String get danceEditorRepeatOrderLabel => 'Ordre de répétition';

  @override
  String get squareRepeatOrderUnstated => 'Non précisé';

  @override
  String get squareRepeatOrderHeadsHeadsSidesSides =>
      'Heads deux fois, puis sides deux fois';

  @override
  String get squareRepeatOrderHeadsSidesHeadsSides =>
      'Heads et sides en alternance';

  @override
  String get squareRepeatOrderAllFour => 'Quatre fois, tout le monde actif';

  @override
  String get squareRepeatOrderOther => 'Autre';

  @override
  String get danceEditorRepeatOrderOtherLabel =>
      'Ordre de répétition, dans vos propres mots';

  @override
  String get danceEditorNewPartnerLabel => 'Nouveau partenaire';

  @override
  String get squareNewPartnerUnstated => 'Non précisé';

  @override
  String get squareNewPartnerNone => 'Les partenaires restent les mêmes';

  @override
  String get squareNewPartnerCorner => 'Corner';

  @override
  String squareNewPartnerRightHand(String role) {
    return '$role de droite';
  }

  @override
  String get squareNewPartnerOpposite => 'Opposite';

  @override
  String get squareNewPartnerOther => 'Autre';

  @override
  String get danceEditorNewPartnerOtherLabel =>
      'Nouveau partenaire, dans vos propres mots';

  @override
  String get danceEditorSingingLabel => 'Singing call';

  @override
  String get danceEditorSingingSubtitle => 'La chanson se saisit dans « Airs »';

  @override
  String get danceEditorFreeFormLabel => 'Forme libre';

  @override
  String get danceEditorFreeFormSubtitle =>
      'Ne suit aucun phrasé : ni étiquettes de phrase ni vérification des phrases';

  @override
  String get danceEditorImproperLabel => 'Commence improper';

  @override
  String get danceEditorImproperSubtitle =>
      'Laissez désactivé pour une danse qui commence proper.';

  @override
  String get danceEditorSetTitle => 'Détails du set';

  @override
  String get danceEditorSetNotStated => 'Non précisé';

  @override
  String get danceEditorSetSize => 'Taille du set';

  @override
  String get danceEditorSetSizeMany => 'Autant qu’on veut';

  @override
  String get danceEditorSetUnit => 'Se danse en';

  @override
  String get danceEditorSetUnitCouples => 'Couples';

  @override
  String get danceEditorSetUnitTrios => 'Trios';

  @override
  String get danceEditorSetUnitPeople => 'Danseurs seuls';

  @override
  String get danceEditorMinorSet => 'Couples par minor set';

  @override
  String get danceEditorMinorSetNone => 'Pas de minor set';

  @override
  String get danceEditorBecket => 'Becket';

  @override
  String get danceEditorBecketNone => 'Pas en Becket';

  @override
  String get danceEditorBecketClockwise => 'Sens horaire';

  @override
  String get danceEditorBecketCounterclockwise => 'Sens antihoraire';

  @override
  String get danceEditorBecketDirectionNotStated => 'Sens non précisé';

  @override
  String get danceEditorImproperCouples => 'Couples qui commencent improper';

  @override
  String get danceEditorImproperCouplesNotStated =>
      'La danse commence improper, sans préciser quels couples.';

  @override
  String danceEditorCouplesBeyondSet(int count, String couples) {
    return 'Absents d’un set de $count : $couples.';
  }

  @override
  String get danceEditorFinishingOrder => 'Ordre final';

  @override
  String get danceEditorFinishingOrderHelper =>
      'Les numéros des couples depuis le haut du set après une fois la danse.';

  @override
  String get danceEditorFinishingOrderInvalid =>
      'Utilisez le numéro de chaque couple une seule fois, à partir de 1, par exemple 3142.';

  @override
  String get danceEditorComposedLabel => 'Composée';

  @override
  String get danceEditorComposedHelper =>
      'Quand la danse a été composée (année, ou ajoutez mois/jour)';

  @override
  String get danceEditorInterpretedByLabel => 'Interprétée par';

  @override
  String get danceEditorInterpretedOnLabel => 'Interprétée';

  @override
  String get danceEditorInterpretedOnHelper =>
      'Quand la danse a été interprétée (année, ou ajoutez mois/jour)';

  @override
  String get danceEditorRevisedLabel => 'Révisée';

  @override
  String get danceEditorRevisedHelper =>
      'Quand la danse a été révisée pour la dernière fois par son auteur';

  @override
  String get danceEditorTagsLabel => 'Tags';

  @override
  String get danceEditorTunesLabel => 'Airs';

  @override
  String get danceEditorLinksLabel => 'Liens';

  @override
  String get danceEditorPublishedSourcesLabel => 'Sources publiées';

  @override
  String get danceEditorRelatedDancesLabel => 'Danses associées';

  @override
  String get danceEditorCustomFieldsLabel => 'Champs personnalisés';

  @override
  String get danceEditorRatingLabel => 'Note';

  @override
  String get danceEditorRatingUnrated => 'non noté';

  @override
  String danceEditorRatingValue(int rating, int max) {
    return '$rating sur $max étoiles';
  }

  @override
  String danceEditorSetRatingTooltip(int rating, int max) {
    return 'Définir la note à $rating sur $max étoiles';
  }

  @override
  String get danceEditorClearRating => 'Effacer la note';

  @override
  String get danceEditorLevelLabel => 'Niveau';

  @override
  String get danceEditorLevelUnspecified => 'Non spécifié';

  @override
  String get danceEditorYearLabel => 'Année';

  @override
  String get danceEditorYearHint => 'ex. 1989';

  @override
  String get danceEditorYearRangeError => '1–9999';

  @override
  String get danceEditorMonthLabel => 'Mois';

  @override
  String get danceEditorDayLabel => 'Jour';

  @override
  String get danceEditorMonthJan => 'janv.';

  @override
  String get danceEditorMonthFeb => 'févr.';

  @override
  String get danceEditorMonthMar => 'mars';

  @override
  String get danceEditorMonthApr => 'avr.';

  @override
  String get danceEditorMonthMay => 'mai';

  @override
  String get danceEditorMonthJun => 'juin';

  @override
  String get danceEditorMonthJul => 'juil.';

  @override
  String get danceEditorMonthAug => 'août';

  @override
  String get danceEditorMonthSep => 'sept.';

  @override
  String get danceEditorMonthOct => 'oct.';

  @override
  String get danceEditorMonthNov => 'nov.';

  @override
  String get danceEditorMonthDec => 'déc.';

  @override
  String get monthFullJanuary => 'janvier';

  @override
  String get monthFullFebruary => 'février';

  @override
  String get monthFullMarch => 'mars';

  @override
  String get monthFullApril => 'avril';

  @override
  String get monthFullMay => 'mai';

  @override
  String get monthFullJune => 'juin';

  @override
  String get monthFullJuly => 'juillet';

  @override
  String get monthFullAugust => 'août';

  @override
  String get monthFullSeptember => 'septembre';

  @override
  String get monthFullOctober => 'octobre';

  @override
  String get monthFullNovember => 'novembre';

  @override
  String get monthFullDecember => 'décembre';

  @override
  String get danceEditorAddTuneHint => 'Ajouter un air suggéré…';

  @override
  String get danceEditorAddTuneTooltip => 'Ajouter un air';

  @override
  String get danceEditorWarningsTitle => 'Avertissements';

  @override
  String validationPhraseBeatMismatch(int actual, int expected) {
    return 'Les figures totalisent $actual temps ; la structure de phrase en attend $expected.';
  }

  @override
  String validationSequenceExceedsPhrase(int position, int actual, int limit) {
    return 'Une séquence de la figure $position dure $actual temps, plus que sa phrase ($limit temps).';
  }

  @override
  String validationSequenceSpanMismatch(
    int position,
    int actual,
    int expected,
  ) {
    return 'Les étapes de la séquence de la figure $position durent $actual temps ; la séquence en dure $expected.';
  }

  @override
  String validationPhraseCountMismatch(String actual, String expected) {
    return 'Les figures totalisent $actual ; la structure de phrase attend $expected.';
  }

  @override
  String validationSequenceExceedsPhraseCount(
    int position,
    String actual,
    String limit,
  ) {
    return 'Une séquence de la figure $position dure $actual, plus que sa phrase ($limit).';
  }

  @override
  String validationSequenceSpanNoRoomCount(
    int position,
    String actual,
    String expected,
  ) {
    return 'Les étapes de la séquence de la figure $position qui ont leur propre durée occupent $actual, sans rien laisser de ses $expected aux autres.';
  }

  @override
  String validationSequenceSpanMismatchCount(
    int position,
    String actual,
    String expected,
  ) {
    return 'Les étapes de la séquence de la figure $position durent $actual ; la séquence dure $expected.';
  }

  @override
  String validationSequenceSpanNoRoom(int position, int actual, int expected) {
    return 'Les étapes de la séquence de la figure $position qui ont leurs propres temps durent $actual temps, sans rien laisser de ses $expected aux autres.';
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
      other: '$count figures viennent',
      one: '$count figure vient',
    );
    return 'Cette danse est de type $danceForm, mais $_temp0 de $figureForm, et le type $danceForm a sa propre figure pour chacune. Elles restent telles quelles.';
  }

  @override
  String validationFigureCrossesPhrase(int position, String label) {
    return 'La figure $position dépasse la fin de $label. Dans un square, les appels de chaque phrase doivent la remplir exactement.';
  }

  @override
  String validationIncompleteFigure(int position) {
    return 'La figure $position n’est pas complète : Enregistrer la laisse de côté.';
  }

  @override
  String get validationPhraseInvalid =>
      'Cette structure de phrase n’est pas valide.';

  @override
  String get validationPhraseNamedEnglishOnly =>
      'Les noms de phrase (A:, B:, C:) sont réservés aux danses anglaises.';

  @override
  String validationOrphanedAlt(int position) {
    return 'L’alternative à la position $position n’a pas de créneau principal précédent.';
  }

  @override
  String validationOrphanedAltNamed(int position, String text) {
    return 'L’alternative à la position $position (« $text ») n’a pas de créneau principal précédent.';
  }

  @override
  String validationEmptySubstitution(String term) {
    return 'La substitution pour « $term » est vide.';
  }

  @override
  String validationDialectCollision(
    String source,
    String existing,
    String substitution,
  ) {
    return '« $source » et « $existing » correspondent tous deux à « $substitution » — l’inversion serait ambiguë.';
  }

  @override
  String get validationGeneric =>
      'Cet élément présente un problème de validation.';

  @override
  String danceEditorDiscouragedTermSemantic(String term) {
    return 'Terme déconseillé : $term';
  }

  @override
  String danceEditorDiscouragedTermText(String term) {
    return 'Déconseillé : $term';
  }

  @override
  String get danceEditorLinkKindSource => 'Source';

  @override
  String get danceEditorLinkKindVideo => 'Vidéo';

  @override
  String get danceEditorLinkKindOther => 'Autre';

  @override
  String get danceEditorUrlLabel => 'URL';

  @override
  String get danceEditorLabelOptional => 'Étiquette (facultatif)';

  @override
  String get danceEditorRemoveLinkTooltip => 'Retirer le lien';

  @override
  String get danceEditorAddLink => 'Ajouter un lien';

  @override
  String get danceEditorMissingDance => '(danse manquante)';

  @override
  String get danceEditorNoteOptionalLabel => 'Note (facultatif)';

  @override
  String get danceEditorRemoveRelatedDanceTooltip =>
      'Retirer la danse associée';

  @override
  String get danceEditorAddRelatedDance => 'Ajouter une danse associée';

  @override
  String get danceEditorRelatedDanceLabel => 'Danse associée';

  @override
  String get danceEditorRelatedDanceUnresolved =>
      'Choisissez une danse dans la liste, ou retirez cette ligne';

  @override
  String get danceEditorRelatedDanceUnresolvedBanner =>
      'Danses associées : une ligne n’a pas de danse choisie. Choisissez-en une dans la liste, ou retirez la ligne.';

  @override
  String danceEditorCustomNumberInvalidNamed(String field) {
    return '$field : saisissez un nombre';
  }

  @override
  String get danceEditorTypeToSearchHint => 'Tapez pour rechercher…';

  @override
  String get danceEditorTransitiveGroup =>
      'Inclure dans le groupe de danses associées';

  @override
  String get danceEditorTransitiveGroupHint =>
      'Toutes les danses de ce groupe seront liées entre elles.';

  @override
  String danceEditorEditItemTooltip(String item) {
    return 'Modifier $item';
  }

  @override
  String get danceEditorTypeToAddOrCreateHint => 'Tapez pour ajouter ou créer…';

  @override
  String get danceEditorChooseHint => 'Choisir…';

  @override
  String danceEditorCreateQuotedName(String name) {
    return 'Créer « $name »';
  }

  @override
  String get danceEditorUnknownSource => '(source inconnue)';

  @override
  String get danceEditorPageOptionalLabel => 'Page (facultatif)';

  @override
  String get danceEditorNumberOptionalLabel => 'Numéro (facultatif)';

  @override
  String get danceEditorCiteSourceHint =>
      'Citer une source : tapez pour ajouter ou créer…';

  @override
  String get danceEditorSaveError =>
      'Impossible d’enregistrer la danse. Vos modifications sont toujours là. Réessayez.';

  @override
  String danceEditorChoreographerDuplicate(String name) {
    return 'Un auteur nommé « $name » existe déjà. Le nom n’a pas été modifié.';
  }

  @override
  String danceEditorChoreographerCreateDuplicate(String name) {
    return 'Un auteur nommé « $name » existe déjà. Le nouvel auteur n’a pas été créé — sélectionnez celui qui existe déjà.';
  }

  @override
  String get danceEditorFallbackDanceTitle => 'Danse';

  @override
  String get danceEditorUnsavedDraftTitle => 'Brouillon non enregistré';

  @override
  String get danceEditorUnsavedDraftMessage =>
      'Vous avez un brouillon non enregistré pour cette danse. Voulez-vous le restaurer ?';

  @override
  String danceEditorUnsavedNewDanceDraftMessage(String title) {
    return 'Vous avez un brouillon non enregistré d’une autre nouvelle danse, « $title ». Voulez-vous le restaurer au lieu d’en commencer une nouvelle ?';
  }

  @override
  String get danceEditorUnsavedNewDanceDraftUntitledMessage =>
      'Vous avez un brouillon non enregistré d’une autre nouvelle danse, encore sans titre. Voulez-vous le restaurer au lieu d’en commencer une nouvelle ?';

  @override
  String danceEditorUnsavedDraftSavedAt(String when) {
    return 'Brouillon enregistré le $when.';
  }

  @override
  String get danceEditorUnsavedDraftChangedSince =>
      'Cette danse a été modifiée depuis l’enregistrement du brouillon. Restaurer le brouillon remplace ces modifications.';

  @override
  String get danceEditorDiscard => 'Abandonner';

  @override
  String get danceEditorDraftRollAwayMessage =>
      'Ce brouillon a été enregistré avant que le sens des roll away soit conservé de façon fiable. Choisissez le mouvement voulu pour chaque figure avant de restaurer. Annuler conserve le brouillon pour plus tard.';

  @override
  String danceEditorDraftRollAwayFigure(String path) {
    return 'Roll away à la figure $path';
  }

  @override
  String get danceEditorRestore => 'Restaurer';

  @override
  String get danceEditorDiscardChangesTitle => 'Abandonner les modifications ?';

  @override
  String get danceEditorDiscardChangesMessage =>
      'Vous avez des modifications non enregistrées dans cette danse.';

  @override
  String get danceEditorKeepEditing => 'Continuer la modification';

  @override
  String get danceEditorNewDanceTitle => 'Nouvelle danse';

  @override
  String get danceEditorEditDanceTitle => 'Modifier la danse';

  @override
  String get danceEditorRedoLabel => 'Rétablir';

  @override
  String get editorDraftNotSaved =>
      'Brouillon non enregistré — vos dernières modifications ne sont pas encore conservées';

  @override
  String danceEditorUndoShortcutTooltip(String platform) {
    String _temp0 = intl.Intl.selectLogic(platform, {
      'apple': 'Annuler (⌘Z)',
      'other': 'Annuler (Ctrl+Z)',
    });
    return '$_temp0';
  }

  @override
  String danceEditorRedoShortcutTooltip(String platform) {
    String _temp0 = intl.Intl.selectLogic(platform, {
      'apple': 'Rétablir (⇧⌘Z)',
      'other': 'Rétablir (Ctrl+Shift+Z)',
    });
    return '$_temp0';
  }

  @override
  String get danceEditorDeleteDanceTooltip => 'Supprimer la danse';

  @override
  String get danceEditorLoadError =>
      'Impossible de charger la danse. Rien n’a été modifié. Réessayez.';

  @override
  String get danceEditorChoreographerDetailsTitle => 'Détails de l’auteur';

  @override
  String get danceEditorChoreographerDetailsIntro =>
      'Ces détails sont partagés entre toutes les danses créditées à cet auteur. L’e-mail, le lieu et la mention « décédé(e) » sont privés : ils ne figurent dans rien de ce que vous partagez, ni dans la synchronisation des appareils. Votre propre sauvegarde les contient.';

  @override
  String get danceEditorNameRequiredLabel => 'Nom';

  @override
  String get danceEditorNameRequired => 'Un nom est obligatoire';

  @override
  String get danceEditorWebsiteLabel => 'Site web';

  @override
  String get danceEditorEmailPrivateLabel => 'E-mail (privé)';

  @override
  String get danceEditorLocationPrivateLabel => 'Lieu (privé)';

  @override
  String get danceEditorNotesLabel => 'Notes';

  @override
  String get danceEditorDeceasedLabel => 'Décédé(e)';

  @override
  String get danceEditorSourceDetailsTitle => 'Détails de la source';

  @override
  String get danceEditorSourceDetailsIntro =>
      'Ces détails sont partagés entre toutes les danses qui citent cette source. Les modifier ici met à jour la source partout où elle est référencée.';

  @override
  String get danceEditorSourceAuthorEditorLabel => 'Auteur / éditeur';

  @override
  String get danceEditorEnterWholeNumber => 'Saisissez un entier';

  @override
  String get danceEditorEnterPositiveYear => 'Saisissez une année positive';

  @override
  String danceEditorAddedFigureChooseMove(int count) {
    return 'Figure $count ajoutée. Choisissez un mouvement.';
  }

  @override
  String danceEditorFigurePastedAnnouncement(int position) {
    return 'Figure collée à la position $position.';
  }

  @override
  String danceEditorFigureMovedAnnouncement(int position, int total) {
    return 'Déplacée à la position $position sur $total.';
  }

  @override
  String danceEditorEditingFigureAnnouncement(int position, String name) {
    return 'Modification de la figure $position, $name.';
  }

  @override
  String danceEditorCollapsedFigureAnnouncement(int position) {
    return 'Figure $position réduite.';
  }

  @override
  String danceEditorFreeTextFinishedAnnouncement(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figures ajoutées.',
      one: '$count figure ajoutée.',
    );
    return '$_temp0';
  }

  @override
  String danceEditorFreeTextRowReplacedAnnouncement(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Figure remplacée par $count figures.',
      one: 'Figure remplacée.',
      zero: 'Figure remplacée par $count figures.',
    );
    return '$_temp0';
  }

  @override
  String danceEditorDeletedFigureAnnouncement(int position) {
    return 'Figure $position supprimée. Annulation disponible.';
  }

  @override
  String danceEditorDuplicatedFigureAnnouncement(int position) {
    return 'Figure $position dupliquée.';
  }

  @override
  String get danceEditorAddFirstFigure => 'Ajouter la première figure';

  @override
  String danceEditorCutBanner(String figure) {
    return '« $figure » est coupée — appuyez sur Coller pour la placer.';
  }

  @override
  String get danceEditorPasteBeforeFirstFigure =>
      'Coller avant la première figure';

  @override
  String danceEditorPasteAfterFigure(String figure) {
    return 'Coller après $figure';
  }

  @override
  String get danceEditorAddFigure => 'Ajouter une figure';

  @override
  String get danceEditorAddMeanwhile => 'Ajouter un groupe simultané';

  @override
  String get danceEditorAddModifier => 'Ajouter un modificateur';

  @override
  String get danceEditorAddSequence => 'Ajouter une séquence';

  @override
  String get danceEditorAddFiguresFromText =>
      'Ajouter des figures depuis un texte…';

  @override
  String get figureTextSheetTitle => 'Ajouter des figures depuis un texte';

  @override
  String get figureTextSheetHelp =>
      'Saisissez ou collez une figure par ligne, par exemple « (8) neighbor balance & swing ». Les lignes que l’application ne reconnaît pas sont conservées telles que vous les avez saisies. Rien n’est enregistré tant que vous n’avez pas enregistré la danse.';

  @override
  String get figureTextSheetHelpDropsLabels =>
      'Saisissez ou collez une figure par ligne, par exemple « A1 (8) neighbor balance & swing ». Une étiquette de phrase comme A1 en début de ligne est ignorée. Les lignes que l’application ne reconnaît pas sont conservées telles que vous les avez saisies. Rien n’est enregistré tant que vous n’avez pas enregistré la danse.';

  @override
  String get figureTextSheetFieldLabel => 'Figures, une par ligne';

  @override
  String figureTextSheetSummary(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString figures à ajouter',
      one: '1 figure à ajouter',
      zero: 'Aucune figure à ajouter pour l’instant',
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
      other: '$countString titres, commentaires et schémas à ajouter',
      one: '$countString titre, commentaire ou schéma à ajouter',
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
          '$countString lignes ne sont pas reconnues. Elles seront ajoutées comme figures non reconnues avec leur texte, pour que vous les corrigiez.',
      one:
          '$countString ligne n’est pas reconnue. Elle sera ajoutée comme figure non reconnue avec son texte, pour que vous la corrigiez.',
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
      zero: 'Aucune figure',
    );
    return '$_temp0';
  }

  @override
  String get figureTextSheetLineUnrecognized =>
      'Non reconnue : ajoutée comme figure non reconnue';

  @override
  String get figureTextSheetLineJoinsAbove => 'Ajoutée à la figure ci-dessus';

  @override
  String figureTextSheetTooLong(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Cela dépasse $maxString caractères, plus que ce qui peut être lu en une fois. Rien ne sera ajouté. Ajoutez-le en plusieurs fois.';
  }

  @override
  String figureTextSheetTooManyLines(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Cela dépasse $maxString lignes, plus que ce qui peut être lu en une fois. Rien ne sera ajouté. Ajoutez-le en plusieurs fois.';
  }

  @override
  String figureTextSheetLineTooLong(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Une ligne dépasse $maxString caractères, plus que ce qui peut être lu comme une ligne de figure. Rien ne sera ajouté. Coupez-la en plusieurs lignes.';
  }

  @override
  String get figureTextSheetAdd => 'Ajouter les figures';

  @override
  String get figureTextSheetFromImage => 'À partir d’une image…';

  @override
  String get figureTextSheetTakePhoto => 'Prendre une photo';

  @override
  String get figureTextSheetCameraOff =>
      'L’accès à l’appareil photo est désactivé pour Caller\'s Compendium. Pour prendre une photo, activez-le dans l’app Réglages.';

  @override
  String get figureTextSheetReadingImage => 'Lecture de l’image…';

  @override
  String get figureTextSheetImageUnavailable =>
      'Cet appareil ne peut pas lire le texte des images dans la langue de l’application ni en anglais.';

  @override
  String get figureTextSheetImageEnglishOnly =>
      'Cet appareil lit les images en anglais, pas dans la langue de l’application.';

  @override
  String figureTextSheetImageTooLarge(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'Cette image dépasse $limitString Mo, elle n’a donc pas été lue. Choisissez-en une plus petite.';
  }

  @override
  String get figureTextSheetImageTooManyPixels =>
      'Cette image a trop de pixels pour être lue. Choisissez-en une plus petite, ou recadrez-la.';

  @override
  String get figureTextSheetImageUnreadable =>
      'Ce fichier n’est pas une image que cet appareil peut ouvrir.';

  @override
  String get figureTextSheetImageNoText =>
      'Aucun texte n’a été trouvé dans cette image.';

  @override
  String get figureTextSheetImageFailed =>
      'Le texte de l’image n’a pas pu être lu.';

  @override
  String get danceEditorPasteAtEndOfFigureList =>
      'Coller à la fin de la liste des figures';

  @override
  String get danceEditorPasteHere => 'Coller ici';

  @override
  String get danceEditorEmptyFigureName => 'Figure vide';

  @override
  String get danceEditorCustomFigureName => 'Figure non reconnue';

  @override
  String danceFigureDiagram(String words) {
    return 'schéma : $words';
  }

  @override
  String danceLineNamed(String kind, String words) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Titre : $words',
      'comment': 'Commentaire : $words',
      'other': 'Schéma : $words',
    });
    return '$_temp0';
  }

  @override
  String danceLineKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Titre',
      'comment': 'Commentaire',
      'other': 'Schéma',
    });
    return '$_temp0';
  }

  @override
  String get danceEditorAddHeading => 'Ajouter un titre';

  @override
  String get danceEditorAddComment => 'Ajouter un commentaire';

  @override
  String get danceEditorAddDiagram => 'Ajouter un schéma';

  @override
  String get danceEditorMakeHeading => 'En faire un titre';

  @override
  String get danceEditorMakeComment => 'En faire un commentaire';

  @override
  String get danceEditorLeaveOutFigure => 'Ne pas compter cette figure';

  @override
  String get danceEditorCountFigure => 'Compter de nouveau cette figure';

  @override
  String get danceEditorLeaveOutPassage =>
      'Ne pas compter les figures en dessous';

  @override
  String get danceEditorCountPassage =>
      'Compter de nouveau les figures en dessous';

  @override
  String danceEditorLeftOutAnnouncement(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figures ne sont plus comptées.',
      one: '$count figure n’est plus comptée.',
    );
    return '$_temp0';
  }

  @override
  String danceEditorCountedAnnouncement(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figures sont de nouveau comptées.',
      one: '$count figure est de nouveau comptée.',
    );
    return '$_temp0';
  }

  @override
  String get danceEditorNotCounted => 'hors compte';

  @override
  String get danceEditorNotCountedSemantic => 'Hors compte.';

  @override
  String get danceEditorPhraseLabelField => 'Repère de phrase';

  @override
  String get danceEditorPhraseLabelHelper =>
      'Seulement pour un repère que l’appli ne calcule pas elle-même, comme A3 ou Tag. Sinon, laissez vide.';

  @override
  String danceEditorMadeLineAnnouncement(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'comment': 'Ligne changée en commentaire.',
      'other': 'Ligne changée en titre.',
    });
    return '$_temp0';
  }

  @override
  String danceEditorEmptyLine(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': '(titre vide)',
      'comment': '(commentaire vide)',
      'other': '(schéma vide)',
    });
    return '$_temp0';
  }

  @override
  String danceEditorLineHelper(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading':
          'Nomme une partie de la danse, par exemple « Part 2 ». Ne prend pas de temps.',
      'other': 'Une remarque sur sa propre ligne. Ne prend pas de temps.',
    });
    return '$_temp0';
  }

  @override
  String get danceEditorDiagramCaptionLabel => 'Légende (facultatif)';

  @override
  String get danceEditorDiagramPictureLabel => 'Dessin';

  @override
  String get danceEditorDiagramPictureHelper =>
      'Tous les caractères ont la même largeur : alignez les danseurs avec des espaces.';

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
      'heading': 'Titre : $words',
      'comment': 'Commentaire : $words',
      'other': 'Schéma : $words',
    });
    String _temp1 = intl.Intl.selectLogic(hasNote, {
      'yes': ', note : $note',
      'other': '',
    });
    return '$_temp0$_temp1. Ligne $position sur $total.';
  }

  @override
  String danceEditorAddedLineAnnouncement(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Titre ajouté.',
      'comment': 'Commentaire ajouté.',
      'other': 'Schéma ajouté.',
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
      other: '$countString titres, commentaires et schémas ajoutés.',
      one: '$countString titre, commentaire ou schéma ajouté.',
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
      'heading': 'Modification du titre',
      'comment': 'Modification du commentaire',
      'other': 'Modification du schéma',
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
      'heading': 'Titre réduit.',
      'comment': 'Commentaire réduit.',
      'other': 'Schéma réduit.',
    });
    return '$_temp0';
  }

  @override
  String danceEditorDeletedLineAnnouncement(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Titre supprimé. Annulation disponible.',
      'comment': 'Commentaire supprimé. Annulation disponible.',
      'other': 'Schéma supprimé. Annulation disponible.',
    });
    return '$_temp0';
  }

  @override
  String danceEditorDuplicatedLineAnnouncement(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Titre dupliqué.',
      'comment': 'Commentaire dupliqué.',
      'other': 'Schéma dupliqué.',
    });
    return '$_temp0';
  }

  @override
  String get danceEditorEmptyFigureSummary =>
      '(vide — choisissez un mouvement)';

  @override
  String get danceEditorEmptyFigureSemantic =>
      'figure vide, choisissez un mouvement';

  @override
  String danceEditorCompoundSummary(String name, String values) {
    return '$name : $values';
  }

  @override
  String danceEditorCompoundSemantic(String summary, String unavailable) {
    String _temp0 = intl.Intl.selectLogic(unavailable, {
      'yes': ', ne peut pas être développée',
      'other': '',
    });
    return '$summary, votre figure$_temp0';
  }

  @override
  String danceEditorCompoundExpandsTo(int count, String timing) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figures',
      one: '$count figure',
    );
    return 'Devient $_temp0 ($timing) à l’enregistrement de la danse.';
  }

  @override
  String get danceEditorCompoundUnavailable =>
      'Votre figure ne peut pas être développée : elle a été supprimée ou modifiée, ou n’accepte pas ces valeurs. L’enregistrement ne conserve que son nom, ses temps, sa note et sa marque de progression.';

  @override
  String get danceEditorIncompleteFigure =>
      'Pas complète : Enregistrer la laisse de côté.';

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
      'yes': ', note : $note',
      'other': '',
    });
    return '$main$_temp0$_temp1$_temp2$_temp3. Figure $position sur $total.';
  }

  @override
  String get danceEditorActivateToEditHint => 'Activer pour modifier';

  @override
  String danceEditorDragToReorderFigure(String figure) {
    return 'Faire glisser pour réorganiser $figure';
  }

  @override
  String danceEditorFigureActionsTooltip(String figure) {
    return 'Actions pour $figure';
  }

  @override
  String get danceEditorMoveUp => 'Déplacer vers le haut';

  @override
  String get danceEditorMoveDown => 'Déplacer vers le bas';

  @override
  String commonMoveItemUp(String name) {
    return 'Déplacer $name vers le haut';
  }

  @override
  String commonMoveItemDown(String name) {
    return 'Déplacer $name vers le bas';
  }

  @override
  String commonMovedItemPosition(String name, int position, int count) {
    return '$name déplacé à la position $position sur $count';
  }

  @override
  String get danceEditorFigureCutState => 'Coupée';

  @override
  String get danceEditorCut => 'Couper';

  @override
  String get danceEditorClearProgression => 'Effacer la progression';

  @override
  String get danceEditorMarkProgression => 'Marquer la progression';

  @override
  String get danceEditorGroupWithNext =>
      'Grouper avec la suivante en simultané';

  @override
  String get danceEditorGroupWithNextAsModifier =>
      'Grouper avec la suivante comme modificateur';

  @override
  String get danceEditorGroupWithNextAsSequence =>
      'Grouper avec la suivante comme séquence';

  @override
  String get danceEditorConvertToMeanwhile => 'Convertir en groupe simultané';

  @override
  String get danceEditorConvertToModifier => 'Convertir en modificateur';

  @override
  String get danceEditorConvertToSequence => 'Convertir en séquence';

  @override
  String get danceEditorUngroupMeanwhile => 'Dissocier le groupe simultané';

  @override
  String get danceEditorUngroupModifier => 'Dissocier le modificateur';

  @override
  String get danceEditorUngroupSequence => 'Dissocier la séquence';

  @override
  String get danceEditorSequenceOptionLabel => 'séquence';

  @override
  String danceEditorSequenceGroupLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Séquence ($count figures)',
    );
    return '$_temp0';
  }

  @override
  String danceEditorSequenceGroupSemantic(int count, String timing) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figures',
      one: '$count figure',
    );
    return 'Groupe de séquence, $_temp0 dans l’ordre, $timing au total.';
  }

  @override
  String danceEditorSequenceTotalBeats(int beats) {
    String _temp0 = intl.Intl.pluralLogic(
      beats,
      locale: localeName,
      other: '$beats temps au total',
      one: '$beats temps au total',
    );
    return '$_temp0';
  }

  @override
  String danceEditorSequenceOverPhrase(int beats, int limit) {
    return 'Cette séquence dure $beats temps, plus que sa phrase ($limit temps).';
  }

  @override
  String danceEditorSequencePhraseFull(int limit) {
    return 'Ces figures remplissent leur phrase ($limit temps).';
  }

  @override
  String danceEditorSequenceStepsCapReached(int max) {
    return 'Maximum de $max figures dans une séquence.';
  }

  @override
  String danceEditorSequenceStepLabel(int number) {
    return 'Figure $number';
  }

  @override
  String danceEditorSequenceStepSemantic(int number, int total) {
    return 'Figure $number sur $total de la séquence.';
  }

  @override
  String get danceEditorAddSequenceStep => 'Ajouter la figure suivante';

  @override
  String get danceEditorRemoveSequenceStep => 'Retirer cette figure';

  @override
  String danceEditorModifierGroupLabel(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Modificateur ($count figures)',
    );
    return '$_temp0';
  }

  @override
  String danceEditorModifierGroupSemantic(String timing, num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figures',
      one: '$count figure',
    );
    return 'Groupe modificateur, $_temp0, $timing.';
  }

  @override
  String get danceEditorAddModifierChild => 'Ajouter un modificateur';

  @override
  String get danceEditorModifierCoreLabel => 'Noyau';

  @override
  String get danceEditorModifierChildLabel => 'Modificateur';

  @override
  String get danceEditorModifierCoreSemantic =>
      'Figure noyau du groupe modificateur.';

  @override
  String danceEditorModifierChildSemantic(int number, int total) {
    return 'Figure modificateur $number sur $total.';
  }

  @override
  String get danceEditorRemoveModifierCore => 'Retirer la figure noyau';

  @override
  String get danceEditorRemoveModifierChild => 'Retirer la figure modificateur';

  @override
  String danceEditorMeanwhileGroupLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Simultané ($count côtés)',
    );
    return '$_temp0';
  }

  @override
  String danceEditorMeanwhileGroupSemantic(int count, String timing) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figures simultanées',
      one: '$count figure simultanée',
    );
    return 'Groupe simultané, $_temp0, partageant $timing.';
  }

  @override
  String danceEditorMeanwhileSideLabel(int number) {
    return 'Côté $number';
  }

  @override
  String danceEditorMeanwhileSideSemantic(int number, int total) {
    return 'Côté $number sur $total.';
  }

  @override
  String get danceEditorAddMeanwhileSide => 'Ajouter un côté';

  @override
  String get danceEditorRemoveMeanwhileSide => 'Retirer ce côté';

  @override
  String danceEditorMeanwhileSidesCapReached(int max) {
    return 'Maximum de $max figures simultanées.';
  }

  @override
  String danceEditorModifierChildrenCapReached(int max) {
    return 'Maximum de $max figures de modificateur ordonnées.';
  }

  @override
  String danceEditorUnrecognizedMoveReadOnly(String move) {
    return 'Mouvement non reconnu « $move » : cette version de l’application ne le connaît pas. Il est affiché en lecture seule pour préserver ses données, et redeviendra modifiable s’il est reconnu. Vous pouvez toujours le réorganiser ou le supprimer.';
  }

  @override
  String get danceEditorFewerOptions => 'Moins d’options';

  @override
  String danceEditorMoreOptions(int count) {
    return 'Plus d’options ($count)';
  }

  @override
  String get danceEditorAddNote => 'Ajouter une note';

  @override
  String get danceEditorBoldTooltip => 'Gras (*texte*)';

  @override
  String get danceEditorUnderlineTooltip => 'Souligné (_texte_)';

  @override
  String get danceEditorCustomFigureTextLabel =>
      'Texte de la figure non reconnue';

  @override
  String get danceEditorLingoStylingHelper =>
      'Les noms de mouvements sont soulignés en pointillés, les termes de rôles soulignés et les termes déconseillés barrés';

  @override
  String danceCountTimesThrough(String structure, String count, int times) {
    final intl.NumberFormat timesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String timesString = timesNumberFormat.format(times);

    String _temp0 = intl.Intl.pluralLogic(
      times,
      locale: localeName,
      other: '$timesString fois',
      one: '$timesString fois',
    );
    String _temp1 = intl.Intl.selectLogic(structure, {
      'tune': 'l’air',
      'other': 'la structure de phrase',
    });
    return '$count, soit $_temp0 $_temp1 en entier';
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
      other: '$timesString fois',
      one: '$timesString fois',
    );
    String _temp1 = intl.Intl.selectLogic(structure, {
      'tune': 'l’air',
      'other': 'la structure de phrase',
    });
    return '$count, soit $extra de plus que $_temp0 $_temp1 en entier';
  }

  @override
  String danceCountUnderOnce(String structure, String count, String missing) {
    String _temp0 = intl.Intl.selectLogic(structure, {
      'tune': 'l’air',
      'other': 'la structure de phrase',
    });
    return '$count, soit $missing de moins qu’une fois $_temp0 en entier';
  }

  @override
  String danceCountLeftOut(String total, String count) {
    return '$total ; $count hors compte';
  }

  @override
  String danceEditorBeatTotalFreeForm(int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'Total : $total temps',
      one: 'Total : $total temps',
    );
    return '$_temp0';
  }

  @override
  String danceEditorBeatTotal(int total, int expected) {
    return 'Total : $total / $expected temps';
  }

  @override
  String danceEditorOverByBeats(int beats) {
    return 'Dépassement de $beats temps';
  }

  @override
  String danceEditorUnderByBeats(int beats) {
    return 'Manque de $beats temps';
  }

  @override
  String danceEditorBarTotal(
    String total,
    String expected,
    int expectedHalfBars,
    int expectedWholeBars,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      expectedWholeBars,
      locale: localeName,
      other: 'mesures',
      one: 'mesure',
    );
    String _temp1 = intl.Intl.pluralLogic(
      expectedHalfBars,
      locale: localeName,
      other: '$_temp0',
      one: 'mesure',
    );
    return 'Total : $total / $expected $_temp1';
  }

  @override
  String danceEditorOverByBars(String count) {
    return 'Dépassement de $count';
  }

  @override
  String danceEditorUnderByBars(String count) {
    return 'Manque de $count';
  }

  @override
  String get danceEditorLessTooltip => 'Moins';

  @override
  String get danceEditorParamNotStated => 'non précisé';

  @override
  String get figureParamFacingStarBackingUp => 'à reculons';

  @override
  String get figureParamHeyShoulderToStart => 'épaule pour commencer';

  @override
  String get figureParamHeyFirstPass => 'premier croisement';

  @override
  String get figureParamHeySecondPass => 'second croisement';

  @override
  String get figureParamHeyUntilMeeting => 'jusqu’à la rencontre';

  @override
  String get figureParamHeyEndsFacing => 'finit face à';

  @override
  String figureParamHeyRicochetFirstTime(String dancers) {
    return 'ricochet : $dancers, 1re fois';
  }

  @override
  String figureParamHeyRicochetSecondTime(String dancers) {
    return 'ricochet : $dancers, 2e fois';
  }

  @override
  String get figureParamHeyRicochetFirstPairFirstTime =>
      'ricochet de la première paire, 1re fois';

  @override
  String get figureParamHeyRicochetFirstPairSecondTime =>
      'ricochet de la première paire, 2e fois';

  @override
  String get figureParamHeyRicochetSecondPairFirstTime =>
      'ricochet de la seconde paire, 1re fois';

  @override
  String get figureParamHeyRicochetSecondPairSecondTime =>
      'ricochet de la seconde paire, 2e fois';

  @override
  String get figureParamHeyStarts => 'commence';

  @override
  String get figureParamHeyDolphin => 'dauphin';

  @override
  String get figureParamHeyPassedFirst => 'croisé en premier';

  @override
  String get figureParamSetAndRight => 'et à droite';

  @override
  String get figureParamSetAndLeft => 'et à gauche';

  @override
  String get figureParamSetBothSides => 'des deux côtés';

  @override
  String get figureParamFormationText => 'formation ou danseurs';

  @override
  String get danceEditorParamChooseValue => 'choisissez une valeur';

  @override
  String get danceEditorParamClearTooltip => 'Effacer (non précisé)';

  @override
  String danceEditorIntParamRangeError(int min, int max) {
    return 'Saisissez un nombre entier de $min à $max';
  }

  @override
  String get danceEditorMoreTooltip => 'Plus';

  @override
  String danceEditorTurnCount(num count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted tours',
      one: '$formatted tour',
    );
    return '$_temp0';
  }

  @override
  String danceEditorFractionAmountValue(String amount) {
    return '$amount×';
  }

  @override
  String get figureParamFractionOther => 'autre quantité';

  @override
  String get figureParamFractionOtherPick => 'autre quantité…';

  @override
  String get commonBack => 'Retour';

  @override
  String get commonRemove => 'Retirer';

  @override
  String updateBannerDownloading(String appName, String version) {
    return 'Téléchargement de $appName $version…';
  }

  @override
  String updateBannerDownloadingPct(String appName, String version, int pct) {
    return 'Téléchargement de $appName $version… $pct %';
  }

  @override
  String updateBannerVerifying(String appName, String version) {
    return 'Vérification de $appName $version…';
  }

  @override
  String get updateBannerPreparingInstaller =>
      'Préparation du programme d’installation…';

  @override
  String updateBannerCompletedRevealed(String appName, String version) {
    return '$appName $version téléchargé et vérifié — le programme d’installation a été affiché dans votre gestionnaire de fichiers. Exécutez-le pour terminer la mise à jour.';
  }

  @override
  String updateBannerCompletedManual(String appName, String version) {
    return '$appName $version téléchargé — suivez le programme d’installation pour terminer la mise à jour.';
  }

  @override
  String updateBannerMacosReady(String appName, String version) {
    return '$appName $version est prêt à être installé.';
  }

  @override
  String get updateBannerDownloadFailed =>
      'Impossible de télécharger la mise à jour. Réessayez.';

  @override
  String get updateDownloadFailureDestination =>
      'Impossible de choisir un emplacement pour télécharger la mise à jour. Réessayez, ou utilisez « Voir la version ».';

  @override
  String get updateDownloadFailureDestinationOccupied =>
      'Un élément se trouve déjà à cet emplacement. Choisissez un autre nom ou un autre dossier, ou utilisez « Voir la version ».';

  @override
  String get updateDownloadFailureIncomplete =>
      'Impossible de terminer le téléchargement, et le fichier incomplet a été supprimé. Réessayez, ou utilisez « Voir la version ».';

  @override
  String get updateDownloadFailureRefusedHost =>
      'Le téléchargement de la mise à jour a été refusé car il pointait vers un emplacement inattendu. Utilisez « Voir la version » pour la télécharger manuellement.';

  @override
  String get updateDownloadFailureUnreachable =>
      'Impossible de télécharger la mise à jour. Vérifiez votre connexion et réessayez, ou utilisez « Voir la version ».';

  @override
  String get updateDownloadFailureServerError =>
      'Le serveur de mise à jour n’a pas pu fournir le fichier. Réessayez plus tard, ou utilisez « Voir la version ».';

  @override
  String get updateDownloadFailureDiskFull =>
      'Il n’y a pas assez d’espace disque libre pour enregistrer la mise à jour. Libérez de l’espace et réessayez, ou utilisez « Voir la version ».';

  @override
  String get updateDownloadFailureUnwritable =>
      'Impossible d’enregistrer la mise à jour, car l’emplacement de téléchargement n’est pas accessible en écriture. Vérifiez ses autorisations et réessayez, ou utilisez « Voir la version ».';

  @override
  String get updateDownloadFailureChecksumMismatch =>
      'La mise à jour téléchargée a échoué à la vérification de sécurité et a été supprimée. Réessayez ou utilisez « Voir la version » pour la télécharger manuellement.';

  @override
  String get updateDownloadFailureHandoffFailed =>
      'La mise à jour a été téléchargée et vérifiée, mais n’a pas pu être ouverte automatiquement. Utilisez « Voir la version » pour terminer l’installation.';

  @override
  String get updateDownloadFailureInstallFailed =>
      'Impossible d’installer la mise à jour. Réessayez, ou utilisez « Voir la version » pour la télécharger manuellement.';

  @override
  String get startupIntegrityCheckIncomplete =>
      'Impossible de terminer la vérification de vos données cette fois, elles n’ont donc pas pu être contrôlées. Si les problèmes persistent, pensez à restaurer une sauvegarde. Les détails techniques ont été enregistrés dans Paramètres ▸ Diagnostic.';

  @override
  String get startupIntegrityCheckFailed =>
      'Vos données ont échoué à leur contrôle de sécurité et sont peut-être endommagées. Pensez à restaurer une sauvegarde.';

  @override
  String get appClosingMessage => 'Fermeture…';

  @override
  String updateBannerAvailable(String appName, String version) {
    return 'Une nouvelle version de $appName ($version) est disponible.';
  }

  @override
  String updateBannerPortable(String appName, String version) {
    return 'Une version plus récente de $appName ($version) est disponible. Il s’agit d’une copie portable : téléchargez le nouveau zip ou tar.gz depuis la version publiée.';
  }

  @override
  String retirementNoticeUpcoming(String appName, String version, String date) {
    return 'La prise en charge de cette version de $appName ($version) prend fin le $date. Passez à une version plus récente d’ici là.';
  }

  @override
  String retirementNoticePast(String appName, String version, String date) {
    return 'La prise en charge de cette version de $appName ($version) a pris fin le $date. Passez dès maintenant à une version plus récente.';
  }

  @override
  String get retirementBannerGetUpdate => 'Obtenir la mise à jour';

  @override
  String get retirementBannerLater => 'Ignorer';

  @override
  String installLocationBannerMessage(String appName) {
    return '$appName n’est peut-être pas installé. L’application s’exécute depuis l’image disque ou l’archive téléchargée, ou depuis un emplacement temporaire en lecture seule que macOS a mis en place pour elle. Quittez-la, puis, dans le Finder, faites-la glisser ou copiez-la dans le dossier Applications et ouvrez-la depuis ce dossier. Si elle se trouve déjà dans le dossier Applications, vous pouvez ignorer cet avis.';
  }

  @override
  String get installLocationBannerDismiss => 'Ignorer';

  @override
  String get settingsUpdatesRetirementTitle => 'Fin de la prise en charge';

  @override
  String get updateBannerViewRelease => 'Voir la version';

  @override
  String get updateBannerDismiss => 'Ignorer';

  @override
  String get updateBannerDownloadInstall => 'Télécharger et installer';

  @override
  String get updateBannerUpdateRestart => 'Mettre à jour et redémarrer';

  @override
  String get updateMacosReadyTitle => 'Prêt à mettre à jour ?';

  @override
  String get updateMacosReadyBody =>
      'La mise à jour a été vérifiée. Mettre à jour maintenant ouvrira l’image disque et fermera Caller\'s Compendium afin que vous puissiez le remplacer dans Applications.';

  @override
  String get updateMacosNotNow => 'Pas maintenant';

  @override
  String get updateMacosUpdateNow => 'Mettre à jour maintenant';

  @override
  String get commandPaletteBarrierLabel => 'Recherche globale';

  @override
  String get commandPaletteSearchHint =>
      'Rechercher des danses et des programmes…';

  @override
  String get commandPaletteProgramSubtitle => 'Programme';

  @override
  String get commandPaletteEmptyInitial => 'Rien à rechercher pour l’instant.';

  @override
  String get commandPaletteNoMatches => 'Aucun résultat pour cette recherche.';

  @override
  String commandPaletteDanceFigureCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figures',
      one: '1 figure',
      zero: 'Aucune figure',
    );
    return '$_temp0';
  }

  @override
  String get commandPaletteGroupDances => 'Danses';

  @override
  String get commandPaletteGroupPrograms => 'Programmes';

  @override
  String commandPaletteHighlightedResult(String name, int index, int count) {
    return '$name, $index sur $count';
  }

  @override
  String commandPaletteResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count résultats',
      one: '$count résultat',
    );
    return '$_temp0';
  }

  @override
  String commandPaletteResultCountCapped(int shown, int total) {
    return 'Affichage de $shown résultats sur $total';
  }

  @override
  String get collectionPickerSearchLabel => 'Trouver une danse';

  @override
  String collectionPickerFilters(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Filtres ($count actifs)',
      one: 'Filtres ($count actif)',
      zero: 'Filtres',
    );
    return '$_temp0';
  }

  @override
  String collectionPickerByPhrase(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Par phrase ($count actifs)',
      one: 'Par phrase ($count actif)',
      zero: 'Par phrase',
    );
    return '$_temp0';
  }

  @override
  String get collectionPickerAdvanced => 'Avancé';

  @override
  String collectionPickerAddSemantic(String title) {
    return 'Ajouter $title au programme';
  }

  @override
  String collectionPickerAddTooltip(String title) {
    return 'Ajouter $title';
  }

  @override
  String collectionPickerAddedTooltip(String title) {
    return '$title ajoutée';
  }

  @override
  String collectionPickerReplaceSemantic(String title) {
    return 'Remplacer par $title';
  }

  @override
  String collectionPickerReplaceTooltip(String title) {
    return 'Remplacer par $title';
  }

  @override
  String collectionPickerInProgramSemantic(String title) {
    return '$title est déjà dans le programme';
  }

  @override
  String collectionPickerInProgramCountSemantic(String title, int count) {
    return '$title est $count fois dans le programme';
  }

  @override
  String get userGuideTitle => 'Guide d’utilisation';

  @override
  String userGuideMissing(String label) {
    return 'Le guide « $label » n’est pas encore disponible.';
  }

  @override
  String get userGuideLoadError =>
      'Impossible de charger le guide d’utilisation. Réessayez.';

  @override
  String get userGuideOpenOnline => 'Ouvrir le guide en ligne';

  @override
  String get userGuideEnglishOnly => 'Le guide d’utilisation est en anglais.';

  @override
  String get userGuideFind => 'Rechercher dans ce guide';

  @override
  String get userGuideFindClose => 'Fermer la recherche';

  @override
  String get userGuideFindHintThisGuide => 'Rechercher dans ce guide';

  @override
  String get userGuideFindHintAllGuides => 'Rechercher un titre';

  @override
  String get userGuideFindClear => 'Effacer la recherche';

  @override
  String get userGuideFindThisGuide => 'Ce guide';

  @override
  String get userGuideFindAllGuides => 'Tous les guides';

  @override
  String userGuideFindMatches(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count résultats',
      one: '$count résultat',
    );
    return '$_temp0';
  }

  @override
  String userGuideFindSections(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sections',
      one: '$count section',
    );
    return '$_temp0';
  }

  @override
  String userGuideFindMatchCount(String matches, String sections) {
    return '$matches dans $sections';
  }

  @override
  String get userGuideFindNoMatches => 'Aucun résultat dans ce guide';

  @override
  String userGuideFindHeadingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count titres correspondent',
      one: '$count titre correspond',
    );
    return '$_temp0';
  }

  @override
  String get userGuideFindNoHeadings => 'Aucun titre ne correspond';

  @override
  String get userGuideFindSearchText => 'Rechercher dans le texte de ce guide';

  @override
  String userGuideFindOpened(String heading, String guide) {
    return '$heading, $guide';
  }

  @override
  String get shorthandMappingsTitle => 'Abréviations de figures';

  @override
  String get shorthandMappingsIntro =>
      'Les abréviations vous permettent de saisir un jeton court lors d’une saisie en texte libre et de le développer en une ou plusieurs figures que vous avez configurées ici.';

  @override
  String get shorthandMappingsNew => 'Nouvelle abréviation';

  @override
  String get shorthandMappingsEmptyTitle => 'Aucune abréviation pour l’instant';

  @override
  String get shorthandMappingsEmptyBody =>
      'Choisissez Nouvelle abréviation pour en ajouter une.';

  @override
  String shorthandMappingsLimitReached(int max) {
    return 'Vous avez atteint la limite de $max abréviations. Supprimez-en une pour en ajouter une autre.';
  }

  @override
  String get shorthandMappingsActionsTooltip => 'Actions de l’abréviation';

  @override
  String get shorthandsCompoundTitle => 'Abréviations pour vos propres figures';

  @override
  String get shorthandsUserFigureSyncLabel =>
      'Abréviations pour les nouvelles figures';

  @override
  String get syncSavedSearchLabel => 'Recherche enregistrée';

  @override
  String get syncWordingLessonLabel => 'Figure apprise';

  @override
  String get wordingLessonLine => 'Texte de la figure';

  @override
  String get wordingLessonOnlyThisLine => 'Uniquement cette ligne exacte';

  @override
  String get explainLineTitle => 'Créer une règle';

  @override
  String get explainLineEditTitle => 'Modifier la règle';

  @override
  String get explainLineHelp =>
      'Définissez la ou les figures que cette ligne décrit.';

  @override
  String get explainLineGuessHelp =>
      'Une correspondance suggérée est déjà indiquée. Corrigez-la si besoin, puis enregistrez.';

  @override
  String explainLineLeftOpen(String options) {
    return 'Non précisé dans la ligne : $options. À vérifier avant d’enregistrer.';
  }

  @override
  String get explainLineNoteOption => 'note';

  @override
  String get explainLineErrorNoFigures => 'Ajoutez au moins une figure.';

  @override
  String get explainLineErrorIncomplete =>
      'Il manque des informations requises dans au moins une figure. Complétez chaque figure, puis enregistrez.';

  @override
  String get explainLineErrorSide =>
      'Cette ligne est un côté d’un groupe simultané. Choisissez une figure, ou plusieurs sans groupe.';

  @override
  String get explainLineOnlyThisLineHelp =>
      'Les lignes de formulation semblable ne seront pas associées à cette figure.';

  @override
  String get explainLineLearnsLine =>
      'Après l’enregistrement, l’application lira cette ligne comme indiqué ci-dessus.';

  @override
  String explainLineLearnsPattern(String words) {
    return 'Après l’enregistrement, l’application lira cette ligne comme indiqué ci-dessus, ainsi que les lignes semblables. Ces mots peuvent changer : $words.';
  }

  @override
  String explainLineWord(String words) {
    return '« $words »';
  }

  @override
  String get unreadLineNotice => 'Cette ligne n’a pas été reconnue.';

  @override
  String get unreadLineGuessNotice =>
      'Une correspondance possible existe pour cette ligne.';

  @override
  String unreadSideNotice(String line) {
    return '« $line » n’a pas été reconnu.';
  }

  @override
  String unreadSideGuessNotice(String line) {
    return 'Une correspondance possible existe pour « $line ».';
  }

  @override
  String get unreadLineChoose => 'Créer une règle';

  @override
  String get unreadLineCheckGuess => 'Vérifier la correspondance';

  @override
  String get unreadLineSkip => 'Garder comme texte';

  @override
  String explainLineRemembered(String line) {
    return 'Enregistré. « $line » sera reconnu désormais.';
  }

  @override
  String get explainLineNotRemembered =>
      'La figure a été ajoutée, mais cette ligne n’a pas pu être enregistrée pour la suite.';

  @override
  String explainLineLimitReached(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'La figure a été ajoutée, mais cette ligne n’a pas pu être enregistrée : vous avez atteint la limite de $countString figures apprises. Pour faire de la place, supprimez-en sous « Figures apprises » dans les Paramètres.';
  }

  @override
  String explainLineRuleLimitReached(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'La règle n’a pas pu être enregistrée : vous avez atteint la limite de $countString figures apprises. Pour faire de la place, supprimez-en sous « Figures apprises » dans les Paramètres.';
  }

  @override
  String explainLineTotalLimitReached(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'La figure a été ajoutée, mais cette ligne n’a pas pu être enregistrée : vous avez atteint la limite de $countString lignes. Pour faire de la place, supprimez-en sous « Figures apprises » dans les Paramètres.';
  }

  @override
  String explainLineRuleTotalLimitReached(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'La règle n’a pas pu être enregistrée : vous avez atteint la limite de $countString lignes. Pour faire de la place, supprimez-en sous « Figures apprises » dans les Paramètres.';
  }

  @override
  String get explainLineKeepRemarks =>
      'Toujours garder les mots entre parenthèses comme note';

  @override
  String get explainLineKeepRemarksHelp =>
      'L’application ne vous interrogera plus à leur sujet en fin de ligne, même s’ils modifient la figure, comme « (no balance) ». Vous pouvez désactiver cette option sous « Figures apprises » dans les Paramètres.';

  @override
  String get keepRemarksTitle => 'Garder les mots entre parenthèses comme note';

  @override
  String get keepRemarksHelp =>
      'Lorsqu’une ligne se termine par des mots entre parenthèses, comme « hey for four (to a new neighbor) », l’application lit le reste et garde ces mots comme note de la figure sans vous demander, même s’ils modifient la figure, comme « (no balance) ».';

  @override
  String get explainLineOwnFigures =>
      'Vos propres figures ne sont pas disponibles ici. Pour en taper une, ajoutez-lui une abréviation dans les Paramètres.';

  @override
  String explainLineCountDiffers(int count, int beats) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count temps',
      one: '$count temps',
    );
    return 'La ligne indique $_temp0, mais les figures en totalisent $beats.';
  }

  @override
  String unreadLinesAlsoRead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count autres lignes ont aussi été reconnues.',
      one: '$count autre ligne a aussi été reconnue.',
    );
    return '$_temp0';
  }

  @override
  String get importLinesReadAgainFailed =>
      'Vos choix ont été enregistrés, mais les danses importées n’ont pas pu être mises à jour.';

  @override
  String unreadLinesAskTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lignes n’ont pas été reconnues',
      one: '$count ligne n’a pas été reconnue',
    );
    return '$_temp0';
  }

  @override
  String unreadLinesAskBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Choisissez-leur des figures maintenant, ou gardez-les comme texte.',
      one: 'Choisissez-lui une figure maintenant, ou gardez-la comme texte.',
    );
    return '$_temp0';
  }

  @override
  String get unreadLinesAskNotNow => 'Pas maintenant';

  @override
  String get unreadLinesAskReview => 'Passer les lignes en revue';

  @override
  String get unreadLinesTitle => 'Figures non reconnues';

  @override
  String get unreadLinesIntro =>
      'Sélectionnez une ligne pour choisir sa figure. Les lignes les plus fréquentes viennent en premier. Celles auxquelles vous n’associez pas de figure restent sous forme de texte.';

  @override
  String unreadLinesTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Apparaît $count fois',
      one: 'Apparaît $count fois',
    );
    return '$_temp0';
  }

  @override
  String get explainLineCorrectHelp =>
      'Voici comment la ligne a été lue. Corrigez-la si besoin, puis enregistrez.';

  @override
  String get lineReadingTitle => 'Pourquoi cette figure a été choisie';

  @override
  String lineReadingBuiltIn(String line) {
    return '« $line » correspond aux règles intégrées de l’application. Aucune de vos figures apprises n’a été utilisée.';
  }

  @override
  String lineReadingExact(String line) {
    return '« $line » correspondait à une règle que vous aviez enregistrée.';
  }

  @override
  String lineReadingPattern(String line, String lessons) {
    return '« $line » suivait une règle que vous aviez enregistrée pour $lessons.';
  }

  @override
  String lineReadingWords(String line, String lessons) {
    return '« $line » correspondait aux règles intégrées de l’application, avec des mots que vous avez expliqués dans $lessons.';
  }

  @override
  String lineReadingParts(String line, String lessons) {
    return '« $line » contient plusieurs figures, lues chacune séparément. Figures apprises utilisées : $lessons.';
  }

  @override
  String get lineReadingChanged => 'Vous avez modifié la figure depuis.';

  @override
  String get lineReadingReadAs => 'Résultat';

  @override
  String lineReadingOption(String option, String value) {
    return '$option : $value';
  }

  @override
  String get lineReadingName => 'nom de la figure';

  @override
  String get lineReadingNote => 'ajouté à la note de la figure';

  @override
  String get lineReadingUnused => 'aucune correspondance trouvée';

  @override
  String get lineReadingCorrect => 'Corriger…';

  @override
  String get explainLineLessonHelp =>
      'Voici la règle enregistrée pour cette figure. Modifiez-la si besoin, puis enregistrez.';

  @override
  String get explainedLinesTitle => 'Figures apprises';

  @override
  String get explainedLinesSettingsEmpty =>
      'Les figures que vous avez appris à l’application à comprendre';

  @override
  String explainedLinesSettingsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figures apprises',
      one: '$count figure apprise',
    );
    return '$_temp0';
  }

  @override
  String get explainedLinesIntro =>
      'Ces lignes, et celles qui leur ressemblent, sont reconnues comme les figures que vous avez choisies.';

  @override
  String get explainedLinesEmptyTitle => 'Aucune figure apprise';

  @override
  String get explainedLinesEmptyBody =>
      'Quand vous saisissez une figure que l’application ne reconnaît pas, vous pouvez lui apprendre à la comprendre à l’avenir. La règle apparaît alors ici.';

  @override
  String get explainedLinesActionsTooltip => 'Plus d’options';

  @override
  String explainedLinesUnreadable(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Cette version de l’application ne peut pas lire $count figures ou règles définies. Une version plus récente le pourra peut-être.',
      one:
          'Cette version de l’application ne peut pas lire $count figure ou règle définie. Une version plus récente le pourra peut-être.',
    );
    return '$_temp0';
  }

  @override
  String get explainedLinesWordsTitle => 'Abréviations apprises';

  @override
  String get explainedLinesWordsHelp =>
      'Ces abréviations ont été trouvées automatiquement à partir des règles ci-dessus. Pour en corriger une, modifiez la règle dont elle vient.';

  @override
  String explainedLinesWordsFrom(String lessons) {
    return 'Source : $lessons';
  }

  @override
  String explainedLinesWord(String word, String meaning) {
    return '« $word » : $meaning';
  }

  @override
  String explainedLinesWordsFromMore(String lessons, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Source : $lessons et $count autres lignes',
      one: 'Source : $lessons et $count autre ligne',
    );
    return '$_temp0';
  }

  @override
  String get explainedLinesNotChanged =>
      'Impossible d’enregistrer vos modifications. Réessayez.';

  @override
  String explainedLinesAdded(String words) {
    return '+ $words';
  }

  @override
  String explainedLinesDeleteReadAs(String figures) {
    return 'L’application lira alors cette ligne ainsi : $figures.';
  }

  @override
  String explainedLinesDeleteRules(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Les règles pour $lines s’appliqueront à d’autres lignes qu’actuellement.',
      one:
          'La règle pour $lines s’appliquera à d’autres lignes qu’actuellement.',
    );
    return '$_temp0';
  }

  @override
  String explainedLinesDeleteWord(String word, String meaning) {
    return '« $word » ne signifiera plus « $meaning ».';
  }

  @override
  String explainedLinesDeleteLineReadAs(String line, String figures) {
    return 'L’application lira alors $line ainsi : $figures.';
  }

  @override
  String explainedLinesNearlyFull(int count, int max) {
    return 'Vous avez $count figures apprises sur un maximum de $max.';
  }

  @override
  String explainedLinesNearlyFullOfLines(int count, int max) {
    return 'Vos figures apprises comptent $count lignes sur un maximum de $max.';
  }

  @override
  String explainedLinesUnused(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count n’ont pas été utilisées récemment.',
      one: '$count n’a pas été utilisée récemment.',
    );
    return '$_temp0';
  }

  @override
  String explainedLinesUnusedLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lignes n’ont pas été utilisées récemment.',
      one: '$count ligne n’a pas été utilisée récemment.',
    );
    return '$_temp0';
  }

  @override
  String get explainedLinesReviewUnused => 'Voir les inutilisées';

  @override
  String get unusedLinesTitle => 'Figures apprises inutilisées';

  @override
  String get unusedLinesIntro =>
      'Aucune ligne n’a utilisé ces figures depuis que vous les avez apprises à l’application, ou depuis plus d’un an. Les plus longtemps inutilisées sont en premier. Sélectionnez celles à supprimer.';

  @override
  String get unusedLinesNone =>
      'Toutes vos figures apprises ont été utilisées récemment.';

  @override
  String unusedLinesNeverUsed(String date) {
    return 'Apprise le $date, pas utilisée depuis';
  }

  @override
  String unusedLinesLastUsed(String date) {
    return 'Dernière utilisation le $date';
  }

  @override
  String get unusedLinesFigureInUse =>
      'Une autre ligne pour cette figure est utilisée';

  @override
  String get unusedLinesSelectAll => 'Tout sélectionner';

  @override
  String get unusedLinesSelectNone => 'Effacer la sélection';

  @override
  String unusedLinesDelete(int count) {
    return 'Supprimer ($count)';
  }

  @override
  String unusedLinesDeleteBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figures apprises seront supprimées. Vous pourrez annuler.',
      one: '$count figure apprise sera supprimée. Vous pourrez annuler.',
    );
    return '$_temp0';
  }

  @override
  String unusedLinesDeleteLinesBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lignes seront supprimées. Vous pourrez annuler.',
      one: '$count ligne sera supprimée. Vous pourrez annuler.',
    );
    return '$_temp0';
  }

  @override
  String unusedLinesDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figures apprises supprimées.',
      one: '$count figure apprise supprimée.',
    );
    return '$_temp0';
  }

  @override
  String unusedLinesDeletedLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lignes supprimées.',
      one: '$count ligne supprimée.',
    );
    return '$_temp0';
  }

  @override
  String get unusedLinesFailed =>
      'Impossible de supprimer les figures apprises. Réessayez.';

  @override
  String get shorthandsCompoundIntro =>
      'Taper l’une de ces abréviations seule sur une ligne pendant que vous modifiez une danse ajoute l’une de vos propres figures, avec les valeurs choisies ici.';

  @override
  String get shorthandsCompoundNew =>
      'Nouvelle abréviation pour l’une de vos figures';

  @override
  String get shorthandsCompoundEmpty =>
      'Aucune abréviation pour vos propres figures pour l’instant.';

  @override
  String get shorthandsCompoundUnavailable =>
      'Inutilisable : sa figure a été supprimée ou modifiée, ou n’accepte pas ces valeurs. Une fois tapée, elle est lue comme une ligne ordinaire.';

  @override
  String get shorthandsCompoundShadowed =>
      'Non utilisée : une abréviation de figures a le même texte.';

  @override
  String get shorthandsUserFigureShadowedByCompound =>
      'Non utilisée : l’abréviation d’une combinaison a le même texte.';

  @override
  String get compoundShorthandEditorFigureLabel => 'Votre figure';

  @override
  String get compoundShorthandEditorNoFigure =>
      'Choisissez l’une de vos figures.';

  @override
  String get compoundShorthandEditorNoCompounds =>
      'Vous n’avez pas encore de figures personnalisées. Ajoutez-en une d’abord dans le glossaire.';

  @override
  String get compoundShorthandEditorInvalidValues =>
      'Ces valeurs ne conviennent pas à cette figure. Choisissez-en d’autres.';

  @override
  String get shorthandEditorTitleNew => 'Nouvelle abréviation';

  @override
  String get shorthandEditorTitleEdit => 'Modifier l’abréviation';

  @override
  String get shorthandEditorTokenLabel => 'Abréviation';

  @override
  String get shorthandEditorTokenHelper =>
      'Saisissez cette ligne exacte lors d’une saisie en texte libre pour insérer les figures ci-dessous. Correspondance insensible à la casse.';

  @override
  String shorthandEditorTokenShadowsFigure(String token) {
    return 'Saisir « $token » suffit déjà à insérer une figure. Si vous enregistrez cette abréviation, la saisir insérera à la place ce que vous avez défini ici. Vous pouvez quand même l’enregistrer.';
  }

  @override
  String get shorthandEditorExpandsTo => 'Se développe en';

  @override
  String get shorthandEditorExpandsToHelp =>
      'La ou les figure(s) que cette abréviation insère, dans l’ordre. Construite exactement comme une figure normale, donc les paramètres et la validation sont les mêmes.';

  @override
  String get shorthandEditorErrorEmpty => 'Saisissez un jeton d’abréviation.';

  @override
  String shorthandEditorErrorTooLong(int max) {
    return 'L’abréviation est trop longue (max $max caractères).';
  }

  @override
  String shorthandEditorErrorDuplicate(String token) {
    return 'Une autre abréviation utilise déjà « $token » (les abréviations sont insensibles à la casse).';
  }

  @override
  String shorthandEditorErrorDuplicateHidden(String token) {
    return '« $token » est déjà une abréviation pour l’une de vos propres figures. Celles-ci sont listées ici quand « Figures personnalisées » est activé.';
  }

  @override
  String get shorthandEditorErrorNoFigures =>
      'Ajoutez au moins une figure que cette abréviation développera.';

  @override
  String get importShorthandSeedTitle => 'Créer des abréviations de figures';

  @override
  String get importShorthandSeedIntro =>
      'Les boutons d’appel de votre fichier Caller\'s Companion peuvent devenir des abréviations de figures. Choisissez ceux que vous voulez ; chacun se développe en les figures affichées. Rien n’est ajouté avant votre confirmation, et vos abréviations existantes ne sont jamais écrasées.';

  @override
  String get importShorthandSeedAvailableHeader => 'Depuis vos boutons d’appel';

  @override
  String get importShorthandSeedUsePrimary => 'Principal';

  @override
  String get importShorthandSeedUseAlt => 'Alternative';

  @override
  String get importShorthandSeedConflictHeader => 'Déjà définies — ignorées';

  @override
  String importShorthandSeedConflictNote(String token) {
    return 'Une abréviation nommée « $token » existe déjà, donc ce bouton a été laissé tel quel.';
  }

  @override
  String get importShorthandSeedSkip => 'Ignorer';

  @override
  String importShorthandSeedConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Créer $count abréviations',
      one: 'Créer 1 abréviation',
      zero: 'Créer des abréviations',
    );
    return '$_temp0';
  }

  @override
  String get importUserFiguresTitle => 'Figures de ce fichier';

  @override
  String get importUserFiguresIntro =>
      'Les danses importées utilisent des figures créées par l’expéditeur. Choisissez ce qu’il faut ajouter à votre glossaire. Une danse dont vous n’ajoutez pas la figure affiche la ligne avec laquelle elle a été partagée.';

  @override
  String get importUserFiguresNewHeader => 'Nouvelles pour vous';

  @override
  String get importUserFiguresDiffersHeader => 'Différentes des vôtres';

  @override
  String get importUserFiguresCopyHeader => 'Ajoutées comme copie';

  @override
  String get importUserFiguresCopyNote =>
      'Cet appareil a déjà utilisé son identifiant, elle est donc ajoutée sous un nouveau. Les danses importées utilisent la copie.';

  @override
  String get importUserFiguresSameHeader => 'Déjà dans votre glossaire';

  @override
  String get importUserFiguresNameTaken =>
      'Son nom est déjà pris ici, votre glossaire la marquera donc « À renommer ».';

  @override
  String get importUserFiguresKeepMine => 'Garder la mienne';

  @override
  String get importUserFiguresUseTheirs => 'Prendre la leur';

  @override
  String get importUserFiguresSkip => 'Ignorer';

  @override
  String importUserFiguresConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Appliquer $count modifications',
      one: 'Appliquer 1 modification',
      zero: 'Terminé',
    );
    return '$_temp0';
  }

  @override
  String importUserFiguresFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Impossible d’enregistrer $count figures dans votre glossaire.',
      one: 'Impossible d’enregistrer $count figure dans votre glossaire.',
    );
    return '$_temp0';
  }

  @override
  String importShorthandSeedComplete(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count abréviations créées',
      one: '$count abréviation créée',
    );
    return '$_temp0';
  }

  @override
  String importShorthandSeedUnreadableNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count boutons d’appel ont été ignorés, car leur texte n’est pas lisible comme des figures.',
      one:
          '$count bouton d’appel a été ignoré, car son texte n’est pas lisible comme des figures.',
    );
    return '$_temp0';
  }

  @override
  String importShorthandSeedRoomHint(int free, int max) {
    String _temp0 = intl.Intl.pluralLogic(
      free,
      locale: localeName,
      other:
          'Il reste de la place pour $free abréviations (limite $max). Seules les $free premières sélectionnées seront ajoutées.',
      one:
          'Il reste de la place pour 1 abréviation (limite $max). Seule la première sélectionnée sera ajoutée.',
      zero:
          'Votre liste d’abréviations est pleine ($max) : rien ne peut être ajouté.',
    );
    return '$_temp0';
  }

  @override
  String importShorthandSeedLimitSkipped(int skipped, int max) {
    String _temp0 = intl.Intl.pluralLogic(
      skipped,
      locale: localeName,
      other:
          '$skipped abréviations n’ont pas été ajoutées car la liste est pleine (limite $max). Supprimez-en une pour en ajouter une autre.',
      one:
          '$skipped abréviation n’a pas été ajoutée car la liste est pleine (limite $max). Supprimez-en une pour en ajouter une autre.',
    );
    return '$_temp0';
  }

  @override
  String get themeEditorTitle => 'Modifier le thème';

  @override
  String get themeEditorNameLabel => 'Nom du thème';

  @override
  String get themeEditorContrastAllPass =>
      'Toutes les paires vérifiées satisfont le contraste WCAG AA.';

  @override
  String themeEditorContrastFailing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count paires de contraste inférieures au WCAG AA. Vous pouvez quand même enregistrer, mais certains textes pourraient être difficiles à lire.',
      one:
          '$count paire de contraste inférieure au WCAG AA. Vous pouvez quand même enregistrer, mais certains textes pourraient être difficiles à lire.',
    );
    return '$_temp0';
  }

  @override
  String themeEditorRatioPass(String ratio) {
    return '$ratio:1 AA';
  }

  @override
  String themeEditorRatioFail(String ratio) {
    return '$ratio:1 échec';
  }

  @override
  String get themeEditorPreviewHeading => 'Aa Aperçu';

  @override
  String get themeEditorBodySample => 'Exemple de texte courant';

  @override
  String get themeEditorSwatchPrimary => 'Primaire';

  @override
  String get themeEditorSwatchSecondary => 'Secondaire';

  @override
  String get themeEditorSwatchTertiary => 'Tertiaire';

  @override
  String get themeEditorSwatchError => 'Erreur';

  @override
  String get reparseConfirmTitle =>
      'Mettre à niveau les figures non reconnues ?';

  @override
  String reparseConfirmBody(int figureCount, int danceCount) {
    String _temp0 = intl.Intl.pluralLogic(
      figureCount,
      locale: localeName,
      other: '$figureCount figures',
      one: '$figureCount figure',
    );
    String _temp1 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount danses',
      one: '$danceCount danse',
    );
    return 'Cette action va revérifier $_temp0 dans $_temp1. Vos tags, notes, évaluations et tout le reste sur chaque danse sont conservés exactement tels quels. Seules les figures reconnaissant désormais un mouvement connu sont remplacées.';
  }

  @override
  String get reparseConfirmUpgrade => 'Mettre à niveau';

  @override
  String get reparseFailed =>
      'Impossible de mettre à niveau les figures. Réessayez.';

  @override
  String get reparseNothingUpgradedSnack => 'Rien à mettre à niveau.';

  @override
  String reparseUpgradedSnack(int danceCount) {
    String _temp0 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount danses',
      one: '$danceCount danse',
    );
    return 'Figures non reconnues mises à niveau dans $_temp0.';
  }

  @override
  String get reparseScreenTitle => 'Revérifier les figures non reconnues';

  @override
  String reparseIntro(int figureCount, int danceCount) {
    String _temp0 = intl.Intl.pluralLogic(
      figureCount,
      locale: localeName,
      other: '$figureCount figures',
      one: '$figureCount figure',
    );
    String _temp1 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount danses',
      one: '$danceCount danse',
    );
    String _temp2 = intl.Intl.pluralLogic(
      figureCount,
      locale: localeName,
      other: 'peuvent maintenant être reconnues',
      one: 'peut maintenant être reconnue',
    );
    return '$_temp0 dans $_temp1 $_temp2. Vérifiez ci-dessous, puis confirmez — rien ne change tant que vous ne le faites pas, et tous vos tags, évaluations et notes sont préservés.';
  }

  @override
  String reparsePreviewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figures',
      one: '$count figure',
    );
    return '$_temp0 à mettre à niveau';
  }

  @override
  String reparseUpgradeButton(int danceCount) {
    String _temp0 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount danses',
      one: '$danceCount danse',
    );
    return 'Mettre à niveau $_temp0';
  }

  @override
  String get reparseHeadingsTitle => 'Lignes qui ressemblent à des titres';

  @override
  String get reparseHeadingsBody =>
      'Chaque ligne cochée devient un titre dans sa danse. Elle ne prend alors aucun temps et une nouvelle vérification n’y touche pas. Décochez les lignes qui se dansent. Une ligne qui a un nombre de temps n’est pas cochée au départ, car un titre n’en a pas.';

  @override
  String get reparseMakeChanges => 'Appliquer';

  @override
  String get reparseConfirmChangesTitle => 'Appliquer ces changements ?';

  @override
  String reparseConfirmHeadings(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString lignes deviennent des titres.',
      one: '$countString ligne devient un titre.',
    );
    return '$_temp0';
  }

  @override
  String get reparseHeadingsCheckAll => 'Tout cocher';

  @override
  String get reparseHeadingsUncheckAll => 'Tout décocher';

  @override
  String reparseConfirmUpgrades(int figureCount, int danceCount) {
    String _temp0 = intl.Intl.pluralLogic(
      figureCount,
      locale: localeName,
      other: '$figureCount figures',
      one: '$figureCount figure',
    );
    String _temp1 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount danses',
      one: '$danceCount danse',
    );
    String _temp2 = intl.Intl.pluralLogic(
      figureCount,
      locale: localeName,
      other: 'seront mises',
      one: 'sera mise',
    );
    return '$_temp0 dans $_temp1 $_temp2 à niveau.';
  }

  @override
  String get reparseConfirmRest =>
      'Tout le reste de vos danses reste tel quel.';

  @override
  String get reparseNothingChangedSnack => 'Rien n’a changé.';

  @override
  String reparseHeadingsSnack(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString lignes changées en titres.',
      one: '$countString ligne changée en titre.',
    );
    return '$_temp0';
  }

  @override
  String get reparseChangesFailed =>
      'Impossible d’appliquer les changements. Réessayez.';

  @override
  String get reparseEmptyTitle => 'Rien à mettre à niveau';

  @override
  String get reparseEmptyBody =>
      'Aucune de vos figures non reconnues issues d’imports ne peut être reconnue comme mouvement connu pour l’instant. Revenez après une mise à jour de l’application, ou après avoir ajouté une règle pour une ligne similaire.';

  @override
  String get reparseErrorTitle => 'Impossible de vérifier vos figures';

  @override
  String get reparseErrorBody =>
      'Impossible d’analyser votre collection. Rien n’a été modifié. Réessayez.';

  @override
  String customFieldsDeleteInUse(String label, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danses',
      one: '$count danse',
    );
    return 'Impossible de supprimer « $label » : encore utilisé par $_temp0. Retirez d’abord la valeur de toutes les danses.';
  }

  @override
  String customFieldsDeleteFailed(String label) {
    return 'Impossible de supprimer « $label ». Réessayez.';
  }

  @override
  String customFieldsKeyDuplicate(String key) {
    return 'Un champ avec la clé « $key » existe déjà. La clé n’a pas été modifiée.';
  }

  @override
  String customFieldsKeyDuplicateNew(String key) {
    return 'Un champ avec la clé « $key » existe déjà. Le nouveau champ n’a pas été créé.';
  }

  @override
  String get customFieldsTitle => 'Champs personnalisés';

  @override
  String get customFieldsNewField => 'Nouveau champ';

  @override
  String get customFieldsLoadError =>
      'Impossible de charger les champs personnalisés. Rien n’a été modifié. Réessayez.';

  @override
  String get customFieldsEmptyTitle =>
      'Aucun champ personnalisé pour l’instant';

  @override
  String get customFieldsEmptyBody =>
      'Choisissez Nouveau champ pour en ajouter un.';

  @override
  String get customFieldsFlagInList => 'Dans la liste';

  @override
  String get customFieldsSearchable => 'Filtrable';

  @override
  String get customFieldsTypeText => 'Texte';

  @override
  String get customFieldsTypeNumber => 'Nombre';

  @override
  String get customFieldsTypeBoolean => 'Oui/Non';

  @override
  String get customFieldsTypeChoice => 'Choix';

  @override
  String get customFieldsValidatorMinChoice => 'Ajoutez au moins un choix';

  @override
  String customFieldsRemoveValueError(String value) {
    return 'Impossible de retirer « $value » : défini sur au moins une danse.';
  }

  @override
  String get customFieldsEditorNewTitle => 'Nouveau champ personnalisé';

  @override
  String get customFieldsEditorEditTitle => 'Modifier le champ personnalisé';

  @override
  String get customFieldsLabelLabel => 'Libellé';

  @override
  String get customFieldsLabelRequired => 'Un libellé est obligatoire';

  @override
  String get customFieldsKeyLabel => 'Clé';

  @override
  String get customFieldsKeyHelper =>
      'Un court identifiant pour ce champ. Uniquement des lettres, chiffres et tirets bas ; doit commencer par une lettre ou un tiret bas. Ne peut plus être modifié une fois le champ utilisé dans des danses.';

  @override
  String get customFieldsKeyLocked =>
      'Clé verrouillée — le champ est utilisé sur des danses';

  @override
  String get customFieldsKeyRequired => 'Une clé est obligatoire';

  @override
  String get customFieldsKeyInvalid =>
      'La clé doit commencer par une lettre ou un tiret bas et ne contenir que des lettres, chiffres et tirets bas';

  @override
  String get customFieldsSaveFailed =>
      'Impossible d’enregistrer le champ. Vérifiez sa clé et ses choix, puis réessayez.';

  @override
  String get customFieldsTypeFieldLabel => 'Type';

  @override
  String get customFieldsTypeLocked =>
      'Type verrouillé — le champ a des valeurs sur des danses';

  @override
  String get customFieldsShowInList => 'Afficher dans la liste';

  @override
  String get customFieldsShowInListSubtitle =>
      'Afficher la valeur de ce champ dans la tuile de la liste des danses';

  @override
  String get customFieldsSearchableSubtitle =>
      'Proposer ce champ dans le panneau Filtres et laisser la barre de recherche trouver ses valeurs';

  @override
  String get customFieldsSearchableSubtitleYesNo =>
      'Proposer ce champ dans le panneau Filtres';

  @override
  String get customFieldsChoicesLabel => 'Choix';

  @override
  String get customFieldsChoiceInUseTooltip =>
      'Utilisé — ne peut pas être retiré';

  @override
  String get customFieldsNewChoiceHint => 'Nouveau choix…';

  @override
  String get customFieldsAddChoiceTooltip => 'Ajouter un choix';

  @override
  String get customFieldsChoiceDuplicate => 'Cette option existe déjà.';

  @override
  String get customFieldsChoiceEmpty => 'Saisissez une option.';

  @override
  String customFieldsAddOptionTooltip(String label) {
    return 'Ajouter une option à $label';
  }

  @override
  String customFieldsAddOptionTitle(String label) {
    return 'Ajouter une option à $label';
  }

  @override
  String get customFieldsShareable => 'Inclure lors du partage';

  @override
  String get customFieldsShareableSubtitle =>
      'Les valeurs de ce champ accompagnent votre collection lorsque vous la partagez ; les sauvegardes les incluent toujours';

  @override
  String get customFieldsSharingNoticeTitle =>
      'Les champs personnalisés accompagnent votre collection';

  @override
  String get customFieldsSharingNoticeBody =>
      'Le contenu de tout champ personnalisé que vous créez est inclus dans vos sauvegardes. Lorsque vous partagez votre collection, désactivez « Inclure lors du partage » dans les paramètres du champ pour le garder privé.';

  @override
  String get customFieldsSharingNoticeOk => 'Compris';

  @override
  String dialectEditorTitle(String name) {
    return 'Modifier $name';
  }

  @override
  String get dialectEditorSectionRoleTerms => 'Termes de rôles';

  @override
  String get dialectEditorSectionMoveSubs => 'Substitutions de mouvements';

  @override
  String get dialectEditorSectionDancerSubs => 'Substitutions de danseurs';

  @override
  String get dialectEditorSectionDiscouraged => 'Termes déconseillés';

  @override
  String get dialectEditorSectionPreview => 'Aperçu';

  @override
  String get dialectEditorRole1 => 'Rôle 1';

  @override
  String get dialectEditorRole2 => 'Rôle 2';

  @override
  String get dialectEditorRolesHelp =>
      'Laissez un rôle vide pour utiliser le terme canonique. Le pluriel est dérivé s’il est omis.';

  @override
  String get dialectEditorSingular => 'Singulier';

  @override
  String get dialectEditorPlural => 'Pluriel';

  @override
  String get dialectEditorMoveSubHint =>
      'substitution (utilisez %S pour la latéralité)';

  @override
  String get dialectEditorAddMove => 'Ajouter un mouvement…';

  @override
  String get dialectEditorDancerSubHint => 'substitution';

  @override
  String get dialectEditorAddDancerTerm => 'Ajouter un terme de danseur…';

  @override
  String get dialectEditorDiscouragedHelp =>
      'Termes que l’éditeur de saisie signale (barrés) — jamais bloqués.';

  @override
  String get dialectEditorDiscouragedEmpty => 'Aucun terme déconseillé.';

  @override
  String get dialectEditorAddTermLabel => 'Ajouter un terme';

  @override
  String get dialectEditorAddTermTooltip => 'Ajouter le terme';

  @override
  String get dialectEditorRestoreDefaults => 'Restaurer les valeurs par défaut';

  @override
  String get dialectEditorDiscouragedResetTitle =>
      'Restaurer les termes déconseillés par défaut ?';

  @override
  String get dialectEditorDiscouragedResetBody =>
      'Cela remplace vos termes déconseillés actuels par les valeurs par défaut.';

  @override
  String get dialectEditorExitTitle => 'Enregistrer les modifications ?';

  @override
  String get dialectEditorExitBody =>
      'Vous avez des modifications non enregistrées dans ce dialecte.';

  @override
  String get dialectEditorSaveAndExit => 'Enregistrer et quitter';

  @override
  String get dialectEditorExitWithoutSaving => 'Quitter sans enregistrer';

  @override
  String get dialectEditorPreviewHelp =>
      'Exemples de figures rendus avec ce dialecte. Mis à jour pendant la modification.';

  @override
  String get recentlyDeletedTitle => 'Récemment supprimées';

  @override
  String get recentlyDeletedLoadError =>
      'Impossible de charger vos éléments récemment supprimés. Rien n’a été retiré. Réessayez.';

  @override
  String get recentlyDeletedDeleteTitle => 'Supprimer définitivement ?';

  @override
  String recentlyDeletedDeleteBody(String title) {
    return '« $title » va être supprimé maintenant.';
  }

  @override
  String get recentlyDeletedDeleteConfirm => 'Supprimer définitivement';

  @override
  String recentlyDeletedDeletedSnack(String title) {
    return '« $title » définitivement supprimé.';
  }

  @override
  String recentlyDeletedDeletedSyncedSnack(String title) {
    return '« $title » définitivement supprimé. Une petite trace de suppression est conservée pour que vos autres appareils le suppriment aussi.';
  }

  @override
  String get recentlyDeletedRestore => 'Restaurer';

  @override
  String get recentlyDeletedPurgeKept =>
      'Conservé jusqu’à ce que vous le supprimiez';

  @override
  String recentlyDeletedPurgeCountdown(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days jours',
      one: '$days jour',
    );
    return 'Suppression automatique dans $_temp0';
  }

  @override
  String get recentlyDeletedPurgeScheduled => 'Suppression planifiée';

  @override
  String get recentlyDeletedLoadingDances =>
      'Chargement des danses récemment supprimées';

  @override
  String get recentlyDeletedLoadingPrograms =>
      'Chargement des programmes récemment supprimés';

  @override
  String get recentlyDeletedEmptyDancesKept =>
      'Aucune danse récemment supprimée. Les danses supprimées sont conservées ici jusqu’à ce que vous les supprimiez.';

  @override
  String recentlyDeletedKeptDays(int days) {
    return 'Conservés pendant $days jours';
  }

  @override
  String recentlyDeletedKeptDaysAllDevices(int days) {
    return 'Conservés pendant $days jours sur tous vos appareils';
  }

  @override
  String get recentlyDeletedKeptUntilRemoved =>
      'Conservés jusqu’à ce que vous les supprimiez';

  @override
  String get recentlyDeletedChangeRetention => 'Modifier la durée';

  @override
  String get recentlyDeletedEmptyTitle => 'Rien de supprimé';

  @override
  String recentlyDeletedEmptyDancesRetention(int days) {
    return 'Aucune danse récemment supprimée. Les danses supprimées apparaissent ici pendant $days jours avant d’être supprimées.';
  }

  @override
  String get recentlyDeletedEmptyProgramsKept =>
      'Aucun programme récemment supprimé. Les programmes supprimés sont conservés ici jusqu’à ce que vous les supprimiez.';

  @override
  String recentlyDeletedEmptyProgramsRetention(int days) {
    return 'Aucun programme récemment supprimé. Les programmes supprimés apparaissent ici pendant $days jours avant d’être supprimés.';
  }

  @override
  String recentlyDeletedRestoredDance(String title) {
    return '« $title » restaurée dans votre collection.';
  }

  @override
  String recentlyDeletedRestoredProgram(String title) {
    return '« $title » restauré.';
  }

  @override
  String get venueNew => 'Nouveau lieu';

  @override
  String get venueLoadError =>
      'Impossible de charger les lieux. Rien n’a été modifié. Réessayez.';

  @override
  String get venueManagerTitle => 'Lieux';

  @override
  String get venueManagerSearchHint => 'Rechercher des lieux…';

  @override
  String get venueManagerClearSearchTooltip => 'Effacer la recherche';

  @override
  String get venueManagerEmptyBody =>
      'Ajoutez-en un ici, ou depuis un programme lorsque les lieux réutilisables sont activés.';

  @override
  String get venueManagerEmptyTitle => 'Aucun lieu pour l’instant';

  @override
  String get venueManagerNoMatches =>
      'Aucun lieu ne correspond à votre recherche.';

  @override
  String get venueLinkOfferTitle => 'Lier les programmes précédents ?';

  @override
  String get venueLinkOfferBody =>
      'Certains programmes ont un lieu saisi en texte qui correspond à une fiche de lieu. Les lier permet à l’historique d’appel de les compter comme un seul lieu. Le texte saisi est conservé.';

  @override
  String venueLinkOfferRow(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programmes',
      one: '$count programme',
    );
    return '« $name » : $_temp0';
  }

  @override
  String get venueLinkOfferConfirm => 'Lier';

  @override
  String get venueLinkOfferDecline => 'Pas maintenant';

  @override
  String venueLinkOfferDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programmes liés.',
      one: '$count programme lié.',
    );
    return '$_temp0';
  }

  @override
  String venueManagerDeleteBlocked(String name) {
    return 'Impossible de supprimer « $name » tant qu’il est encore lié à un programme. Changez ou retirez d’abord le lieu sur ces programmes.';
  }

  @override
  String venueManagerDeleteTooltip(String name) {
    return 'Supprimer $name';
  }

  @override
  String get venueEditTitle => 'Modifier le lieu';

  @override
  String get venueEditorSaveError =>
      'Impossible d’enregistrer le lieu. Vos modifications sont toujours là. Réessayez.';

  @override
  String get venueEditorSharedNote =>
      'Un lieu est partagé entre tous les programmes qui y ont lieu ; les modifications de son adresse, de ses contacts ou de son calendrier apparaissent sur tous.';

  @override
  String get venueEditorPartialSyncHint =>
      'Les champs d’adresse et de contact ci-dessous de ce lieu restent sur cet appareil — la synchronisation des appareils ne les transmet pas à vos autres appareils, ils peuvent donc y être vides. Le champ Notes, lui, se synchronise : évitez d’y mettre des coordonnées si vous préférez les garder privées sur cet appareil.';

  @override
  String get venueEditorNameLabel => 'Nom';

  @override
  String get venueEditorNameRequired => 'Un nom est obligatoire';

  @override
  String get venueEditorWebsiteLabel => 'Site web';

  @override
  String get venueEditorSponsorLabel => 'Sponsor / organisation organisatrice';

  @override
  String get venueEditorAddressSection => 'Adresse';

  @override
  String get venueEditorAddress1Label => 'Ligne d’adresse 1';

  @override
  String get venueEditorAddress2Label => 'Ligne d’adresse 2';

  @override
  String get venueEditorCityLabel => 'Ville';

  @override
  String get venueEditorStateLabel => 'État / province';

  @override
  String get venueEditorCountryLabel => 'Pays';

  @override
  String get venueEditorPostalLabel => 'Code postal';

  @override
  String get venueEditorPlus4Label => 'ZIP+4';

  @override
  String get venueEditorScheduleSection => 'Calendrier';

  @override
  String get venueEditorEventNameLabel => 'Nom de l’événement';

  @override
  String get venueEditorTimeLabel => 'Heure';

  @override
  String get venueEditorScheduleLabel => 'Calendrier (ex. « 2e samedis »)';

  @override
  String get venueEditorPriceLabel => 'Tarif';

  @override
  String get venueEditorContactsSection => 'Contacts';

  @override
  String get venueEditorContact1NameLabel => 'Nom du contact 1';

  @override
  String get venueEditorContact1PhoneLabel => 'Téléphone du contact 1';

  @override
  String get venueEditorContact1EmailLabel => 'E-mail du contact 1';

  @override
  String get venueEditorContact2NameLabel => 'Nom du contact 2';

  @override
  String get venueEditorContact2PhoneLabel => 'Téléphone du contact 2';

  @override
  String get venueEditorContact2EmailLabel => 'E-mail du contact 2';

  @override
  String get venueEditorNotesSection => 'Notes';

  @override
  String get venuePickerLoading => 'Chargement des lieux…';

  @override
  String get venuePickerUnlinkTooltip => 'Dissocier le lieu';

  @override
  String get venuePickerUnresolvedTitle => 'Lieu lié introuvable';

  @override
  String get venuePickerUnresolvedSubtitle => 'Il a peut-être été supprimé.';

  @override
  String get venuePickerClearLinkTooltip => 'Effacer le lien';

  @override
  String get venuePickerSearchHint => 'Rechercher ou ajouter un lieu…';

  @override
  String get venuePickerChangeHint => 'Changer de lieu…';

  @override
  String venuePickerCreateOption(String name) {
    return 'Ajouter un nouveau lieu « $name »';
  }

  @override
  String get danceReimport => 'Réimporter la chorégraphie';

  @override
  String get danceReimportJson => 'JSON de Caller\'s Compendium';

  @override
  String get danceReimportLinkOrId => 'Lien ou identifiant';

  @override
  String get danceReimportNoResults =>
      'Aucune danse correspondante trouvée. Essayez un lien ou un identifiant, choisissez une autre source ou réessayez plus tard.';

  @override
  String get danceReimportFiguresUnavailable =>
      'Cette source n’a pas fourni les figures de cette danse : impossible de mettre à jour votre chorégraphie. Votre danse n’a pas été modifiée.';

  @override
  String get danceReimportChooseResult => 'Choisissez la danse à réimporter';

  @override
  String get danceReimportProgramArchive =>
      'Ce fichier contient un programme et ne peut pas servir à réimporter une seule danse.';

  @override
  String get danceReimportInvalidJson =>
      'Choisissez un fichier valide contenant exactement une danse.';

  @override
  String get danceReimportSourceFailed =>
      'Impossible de charger une danse depuis cette source. Votre danse n’a pas été modifiée. Réessayez.';

  @override
  String get danceReimportApplyFailed =>
      'Impossible de mettre à jour la danse depuis cette source. Votre danse n’a pas été modifiée. Réessayez.';

  @override
  String get danceReimported => 'Chorégraphie mise à jour.';

  @override
  String get danceReimportTargetMissing =>
      'Cette danse a été supprimée avant de pouvoir être mise à jour.';

  @override
  String get danceReimportTargetChanged =>
      'Cette danse a changé avant de pouvoir être mise à jour. Vérifiez-la et réessayez.';

  @override
  String danceReimportFormChangeNotice(String dropped, String form) {
    String _temp0 = intl.Intl.selectLogic(dropped, {
      'both':
          'L’import change la forme de cette danse en $form : sa référence Barnes et sa marque « Commence improper » seront supprimées.',
      'barnes':
          'L’import change la forme de cette danse en $form : sa référence Barnes sera supprimée.',
      'improper':
          'L’import change la forme de cette danse en $form : sa marque « Commence improper » sera supprimée.',
      'other': 'L’import change la forme de cette danse en $form.',
    });
    return '$_temp0';
  }

  @override
  String get danceReimportFormChangeTempoNotice => 'Son tempo sera supprimé.';

  @override
  String get danceReimportFormChangeBeatsPerBarNotice =>
      'Les temps par mesure dans lesquels elle est comptée seront supprimés.';

  @override
  String get publishedCollectionsTitle => 'Collections publiées';

  @override
  String get importSourceLabelPublishedCollection => 'une collection publiée';

  @override
  String get publishedCollectionsDescription =>
      'Importez des collections de danses signées et immuables depuis Compendium Analect.';

  @override
  String get publishedCollectionsLoading =>
      'Chargement des collections publiées…';

  @override
  String get publishedCollectionsUnavailable =>
      'Les collections publiées sont temporairement indisponibles.';

  @override
  String get publishedCollectionsUnverified =>
      'Impossible de vérifier les collections publiées, donc rien n’a été chargé. Si cela continue, mettez l’application à jour.';

  @override
  String get publishedCollectionsOffline =>
      'Impossible d’accéder aux collections publiées. Vérifiez votre connexion et réessayez.';

  @override
  String get publishedCollectionsNeedsNewerApp =>
      'Ces collections publiées nécessitent une version plus récente de l’application. Mettez l’application à jour pour les voir.';

  @override
  String get publishedCollectionImport => 'Importer la collection';

  @override
  String get publishedCollectionUnsupported =>
      'Cette collection nécessite une version plus récente de l’application.';

  @override
  String get publishedCollectionNoCoveredFields => 'aucun';

  @override
  String publishedCollectionSummary(int count, String version) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danses',
      one: '$count danse',
    );
    return '$_temp0 · version $version';
  }

  @override
  String publishedCollectionRightsLine(String label, String value) {
    return '$label : $value';
  }

  @override
  String get publishedCollectionLicenseLabel => 'Licence';

  @override
  String get licenseNone => 'Aucune licence';

  @override
  String get publishedCollectionGrantorLabel => 'Autorisation de';

  @override
  String get publishedCollectionHolderLabel => 'Accordée à';

  @override
  String get publishedCollectionBasisLabel => 'Fondement';

  @override
  String get publishedCollectionCoversLabel => 'Couvre';

  @override
  String get publishedCollectionNotImported =>
      'Pas encore dans votre bibliothèque';

  @override
  String publishedCollectionInLibrary(int held, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$held sur $total danses dans votre bibliothèque',
      one: '$held sur $total danse dans votre bibliothèque',
    );
    return '$_temp0';
  }

  @override
  String publishedCollectionUpdateAvailable(String version) {
    return 'Mise à jour disponible : vous avez la version $version';
  }

  @override
  String publishedCollectionNewerImported(String version) {
    return 'Vous avez déjà une version plus récente ($version), celle-ci ne peut donc pas être importée';
  }

  @override
  String get dialectEditorSectionMoveWordings =>
      'Modèles de formulation des mouvements';

  @override
  String get dialectEditorMoveWordingsHelp =>
      'Les modèles facultatifs, réservés à l’affichage, remplacent la phrase normale d’un mouvement. Le texte canonique et la recherche restent inchangés.';

  @override
  String get dialectEditorMoveWordingsConditionalHelp =>
      'Les modèles conditionnels d’un mouvement sont choisis selon les paramètres de la figure. Complétez chaque emplacement indiqué ; les modèles conditionnels incomplets sont ignorés.';

  @override
  String dialectEditorMoveWordingsForceHelp(String example) {
    return 'Certains emplacements sont omis lorsqu’ils n’apportent rien, comme la main d’une chaîne quand le rôle l’implique déjà. Placez un ! devant un emplacement, comme $example, pour qu’il s’affiche toujours.';
  }

  @override
  String dialectEditorMoveWordingsConditionalLabel(String move) {
    return '$move (conditionnel)';
  }

  @override
  String get dialectEditorMoveWordingBranchInOnly => 'Entrée seulement';

  @override
  String get dialectEditorMoveWordingBranchOutOnly => 'Sortie seulement';

  @override
  String get dialectEditorMoveWordingBranchInAndOut => 'Entrée et sortie';

  @override
  String get dialectEditorMoveWordingBranchNeither => 'Ni l’un ni l’autre';

  @override
  String get dialectEditorMoveWordingBranchOrdinary => 'Ordinaire';

  @override
  String get dialectEditorMoveWordingBranchSingleFile => 'File indienne';

  @override
  String get dialectEditorAddMoveWording => 'Ajouter un modèle de formulation…';

  @override
  String get dialectEditorMoveWordingLabel => 'Modèle d’affichage';

  @override
  String dialectEditorMoveWordingSlots(String slots) {
    return 'Emplacements disponibles : $slots';
  }

  @override
  String get dialectEditorMoveWordingInvalid =>
      'Ce modèle est invalide ; la formulation normale sera donc utilisée.';

  @override
  String dialectEditorMoveWordingSaveError(String figures) {
    return 'Corrigez les modèles de formulation de mouvements invalides avant d’enregistrer : $figures';
  }

  @override
  String dialectEditorMoveWordingUnknownSlots(String slots) {
    return 'Les emplacements inconnus sont vides : $slots';
  }

  @override
  String dialectEditorMoveWordingMissingSlots(String slots) {
    return 'Ce modèle omet des emplacements disponibles : $slots';
  }

  @override
  String get dialectEditorUserFigureGone =>
      'Une de vos figures, absente de cet appareil';

  @override
  String get dialectEditorUserFigureNameHint =>
      'Le nom que ce dialecte donne à votre figure';

  @override
  String get dialectEditorUserFigureNameSide =>
      'Votre figure n’a pas de côté que %S pourrait indiquer : elle garde donc son propre nom.';

  @override
  String dialectEditorUserFigureWordingUnknownSlots(String slots) {
    return 'Votre figure n’a pas de $slots : elle garde donc sa propre formulation tant que vous ne les retirez pas.';
  }

  @override
  String dialectEditorMoveWordingOptionalSlots(String slots) {
    return 'Ce modèle omet des emplacements facultatifs : $slots';
  }

  @override
  String dialectEditorMoveWordingPreview(String preview) {
    return 'Aperçu : $preview';
  }

  @override
  String get gerundWordingHelp =>
      '« Après une autre figure » montre comment une figure se lit quand elle dit comment une autre se danse, par exemple « ones lead up, neighbor turning single ».';

  @override
  String gerundWordingLine(String line) {
    return 'Après une autre figure : $line';
  }

  @override
  String get gerundWordingOpen => 'La formuler vous-même';

  @override
  String get gerundWordingLabel => 'Après une autre figure';

  @override
  String get gerundWordingRemove => 'Utiliser la formulation de l’application';

  @override
  String gerundWordingOf(String move) {
    return '$move, après une autre figure';
  }

  @override
  String get dialectEditorMoveWordingsReset =>
      'Réinitialiser les modèles de formulation';

  @override
  String get dialectEditorMoveWordingsResetTitle =>
      'Réinitialiser les modèles de formulation des mouvements ?';

  @override
  String get dialectEditorMoveWordingsResetBody =>
      'Cela supprime tous vos modèles personnalisés de formulation des mouvements.';

  @override
  String get dialectEditorMoveWordingConfirmTitle =>
      'Enregistrer les modèles de formulation incomplets ?';

  @override
  String dialectEditorMoveWordingConfirmBody(String figures) {
    return 'Ces modèles omettent des emplacements disponibles et peuvent masquer des détails de figure :\n$figures\n\nEnregistrer quand même ?';
  }

  @override
  String get settingsExperimentalShowCustomFiguresTitle =>
      'Figures personnalisées';

  @override
  String get settingsExperimentalShowCustomFiguresSubtitle =>
      'Vous permet d’ajouter et de modifier vos propres figures, et les propose quand vous modifiez une danse. Le glossaire n’est pas nécessaire. Désactiver cette option les masque sans les supprimer.';

  @override
  String get settingsExperimentalCustomFiguresManageTitle =>
      'Figures personnalisées';

  @override
  String get settingsExperimentalCustomFiguresManageSubtitle =>
      'Ajoutez, modifiez et supprimez vos propres figures.';

  @override
  String get customFiguresTitle => 'Figures personnalisées';

  @override
  String get customFiguresEmpty =>
      'Vous n’avez pas encore créé de figure personnalisée. Choisissez + pour en ajouter une.';

  @override
  String get customFiguresEmptyTitle => 'Aucune figure personnalisée';

  @override
  String get glossaryAddCustomFigure => 'Ajouter votre figure';

  @override
  String get customFiguresNewFigure => 'Ajouter votre figure';

  @override
  String get glossaryCustomMarker => 'Personnalisée';

  @override
  String get glossaryCustomNeedsRepair => 'À réparer';

  @override
  String get glossaryCustomNeedsRepairBody =>
      'Cette figure ne peut pas être utilisée telle quelle : l’une de ses figures ou l’un de ses paramètres n’est plus valide. Modifiez-la pour la réparer.';

  @override
  String get glossaryCustomRenameNeeded => 'À renommer';

  @override
  String get glossaryCustomRenameNeededBody =>
      'Une autre figure ou abréviation porte déjà ce nom. Renommez celle-ci pour pouvoir les distinguer.';

  @override
  String get glossaryCustomUnsupported => 'Version plus récente';

  @override
  String get glossaryCustomUnsupportedBody =>
      'Cette entrée a été créée avec une version plus récente de l’application. Mettez à jour l’application sur cet appareil pour la modifier ou l’utiliser.';

  @override
  String glossaryCustomExpandsTo(int beats) {
    return 'Se développe en ($beats temps)';
  }

  @override
  String get glossaryCustomGone => 'Cette figure a été supprimée.';

  @override
  String glossaryCustomDeleteTitle(String name) {
    return 'Supprimer « $name » ?';
  }

  @override
  String get glossaryCustomDeleteBody =>
      'Elle est retirée de votre glossaire. Les danses que vous avez déjà enregistrées avec elle conservent leurs figures.';

  @override
  String get glossaryNotes => 'Vos notes';

  @override
  String get glossaryNotesEmpty => 'Pas encore de notes.';

  @override
  String get glossaryNotesAdd => 'Ajouter des notes';

  @override
  String get glossaryNotesEdit => 'Modifier les notes';

  @override
  String get glossaryNotesEditTitle => 'Vos notes';

  @override
  String get glossaryNotesHint =>
      'Comment vous l’appelez, à quoi faire attention…';

  @override
  String get glossaryNotesTooLong =>
      'Vos notes sont trop longues pour être enregistrées. Raccourcissez-les et réessayez.';

  @override
  String get glossaryOverBudget =>
      'Votre glossaire a atteint sa limite de taille ; cet élément n’a donc pas pu être enregistré. Libérez de la place en supprimant ou en raccourcissant d’autres figures ou notes, puis réessayez.';

  @override
  String get compoundEditorTitleNew => 'Ajouter votre figure';

  @override
  String get compoundEditorTitleEdit => 'Modifier la figure';

  @override
  String get compoundEditorName => 'Nom';

  @override
  String get compoundEditorDefinition => 'Définition';

  @override
  String get compoundEditorDefinitionHelper =>
      'Une phrase, affichée dans la liste du glossaire.';

  @override
  String get compoundEditorDescription => 'Plus de détails';

  @override
  String get compoundEditorKeywords => 'Autres noms';

  @override
  String get compoundEditorKeywordsHelper =>
      'Facultatif. Séparez-les par des virgules.';

  @override
  String get compoundEditorNotes => 'Notes';

  @override
  String get compoundEditorOptional => 'Facultatif.';

  @override
  String get compoundEditorFieldRequired => 'Obligatoire';

  @override
  String get compoundEditorRequired =>
      'Donnez à la figure un nom et une définition.';

  @override
  String get compoundEditorParams => 'Paramètres';

  @override
  String get compoundEditorParamsHelp =>
      'Ce que vous choisissez chaque fois que vous utilisez la figure, par exemple qui et quelle main.';

  @override
  String get compoundEditorParamName => 'Nom du paramètre';

  @override
  String get compoundEditorParamKind => 'Type';

  @override
  String get compoundEditorAddParam => 'Ajouter un paramètre';

  @override
  String get compoundEditorRemoveParam => 'Retirer le paramètre';

  @override
  String get compoundEditorParamNames =>
      'Donnez un nom différent à chaque paramètre.';

  @override
  String get compoundEditorFigures => 'Figures';

  @override
  String get compoundEditorFiguresHelp =>
      'Les figures qu’elle devient lorsque vous enregistrez une danse, dans l’ordre.';

  @override
  String get compoundEditorBindings => 'Remplis par les paramètres';

  @override
  String get compoundEditorBindingsHelp =>
      'Pour chaque figure, choisissez quels réglages proviennent d’un paramètre. Les autres restent tels que vous les avez définis.';

  @override
  String compoundEditorFigureN(int number, String figure) {
    return 'Figure $number : $figure';
  }

  @override
  String get compoundBindingFixed => 'Tel que défini dans la figure';

  @override
  String compoundBindingOpposite(String param) {
    return 'Inverse de $param';
  }

  @override
  String compoundBindingUnavailable(String option, String reason) {
    return '$option (indisponible : $reason)';
  }

  @override
  String get compoundBindingNoName => 'il n’a pas encore de nom';

  @override
  String compoundBindingWrongKind(String paramKind, String slotKind) {
    return 'il est de type $paramKind ; ce réglage est de type $slotKind';
  }

  @override
  String get compoundBindingNoOpposite => 'ce type n’a pas d’inverse';

  @override
  String get compoundBindingNoSharedValues =>
      'aucune valeur ne convient à tous les réglages qu’il remplit';

  @override
  String compoundEditorNameTaken(String name) {
    return '« $name » est déjà le nom d’une figure ou d’une abréviation. Choisissez un autre nom.';
  }

  @override
  String compoundEditorNameTakenHidden(String name) {
    return '« $name » est déjà le nom d’une de vos propres figures. Elles figurent dans le glossaire quand Figures personnalisées est activé. Choisissez un autre nom.';
  }

  @override
  String compoundEditorNameTakenHiddenTerm(String name) {
    return '« $name » est déjà le nom de l’un de vos propres termes. Ils figurent dans le glossaire quand Afficher le glossaire est activé. Choisissez un autre nom.';
  }

  @override
  String get compoundEditorNoFigures => 'Ajoutez au moins une figure.';

  @override
  String compoundEditorEmptyDomain(String param) {
    return 'Aucune valeur de $param ne convient à tous les réglages qu’il remplit.';
  }

  @override
  String get compoundEditorTooLarge =>
      'Cette figure contient plus de figures ou de paramètres qu’elle ne peut en contenir.';

  @override
  String get compoundEditorBindingInvalid =>
      'Un réglage d’une figure est rempli par un paramètre qui ne lui convient plus. Vérifiez « Remplis par les paramètres ».';

  @override
  String get compoundEditorInvalidFigures =>
      'L’une des figures n’est pas encore complète ou valide.';

  @override
  String compoundEditorOtherFormFigures(
    int count,
    String figureForm,
    String entryForm,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figures sont',
      one: '$count figure est',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'retirez-les',
      one: 'retirez-la',
      zero: 'retirez-les',
    );
    return '$_temp0 du type $figureForm, et non $entryForm. Rétablissez le type de danse, ou $_temp1.';
  }

  @override
  String get compoundEditorTooLong => 'L’un des champs est trop long.';

  @override
  String get compoundEditorUnusedTitle =>
      'Certains paramètres ne sont pas utilisés';

  @override
  String compoundEditorUnusedBody(String params) {
    return 'Aucun réglage des figures n’est rempli par $params ; ce choix ne changera donc rien.';
  }

  @override
  String get compoundEditorUnusedBack => 'Retour à l’éditeur';

  @override
  String get compoundEditorUnusedSave => 'Enregistrer quand même';

  @override
  String get glossaryEntryKindHeading => 'Ce que c’est';

  @override
  String get glossaryEntryKindHelp =>
      'Une combinaison devient des figures intégrées quand une danse est enregistrée. Une nouvelle figure reste une seule figure, avec votre propre formulation. Un terme est un mot que vous définissez, sans figure ; vous pourrez lui en donner une plus tard.';

  @override
  String get glossaryEntryKindHelpFiguresOnly =>
      'Une combinaison devient des figures intégrées quand une danse est enregistrée. Une nouvelle figure reste une seule figure, avec votre propre formulation.';

  @override
  String get glossaryEntryKindCombination => 'Combinaison';

  @override
  String get glossaryEntryKindNewFigure => 'Nouvelle figure';

  @override
  String get glossaryEntryKindTerm => 'Terme';

  @override
  String get glossaryAddTerm => 'Ajouter un terme';

  @override
  String get glossaryTermTitleNew => 'Nouveau terme';

  @override
  String get glossaryTermMakeFigure => 'En faire une figure';

  @override
  String get glossaryTermMakeFigureTitle => 'En faire une figure';

  @override
  String get glossaryEntryFormLabel => 'Forme de danse';

  @override
  String get glossaryEntryFormHelper =>
      'Le type de danse auquel elle est destinée.';

  @override
  String get userFigureEditorParamNames =>
      'Commencez le nom de chaque paramètre par une lettre, n’utilisez que des lettres, des chiffres et _, et donnez à chacun un nom différent. Un nom ne peut pas être move, beats, text, un rôle, l’inverse d’un autre paramètre, comme otherHand, ou un mot qui sert à écrire les conditions : if, then, else, not, and, or, is.';

  @override
  String userFigureEditorChoiceLabel(int number) {
    return 'Option $number';
  }

  @override
  String get userFigureEditorAddChoice => 'Ajouter une option';

  @override
  String get userFigureEditorRemoveChoice => 'Retirer l’option';

  @override
  String get userFigureEditorDefault => 'Par défaut';

  @override
  String get userFigureEditorNoDefault => 'Aucune valeur par défaut';

  @override
  String get userFigureEditorFlagOff => 'Désactivé';

  @override
  String get userFigureEditorFlagLabel => 'Formulation si activé';

  @override
  String get userFigureEditorFlagLabelHelper =>
      'Affiché dans la formulation quand c’est activé, par exemple « avec panache ».';

  @override
  String get userFigureEditorWording => 'Formulation';

  @override
  String userFigureEditorWordingHelp(String example) {
    return 'Comment la figure se lit dans une danse. Mettez un paramètre entre accolades, comme $example ; une partie entre crochets est omise quand ses paramètres sont vides.';
  }

  @override
  String userFigureEditorWordingSlots(String slots) {
    return 'Vous pouvez utiliser : $slots';
  }

  @override
  String get userFigureEditorDefaultBeats => 'Temps par défaut';

  @override
  String get userFigureEditorDefaultBeatsHelper =>
      'Une danse peut les changer chaque fois qu’elle utilise la figure.';

  @override
  String userFigureEditorPreview(String text) {
    return 'Se lit : $text';
  }

  @override
  String get userFigureEditorPreviewUnavailable =>
      'Terminez la formulation pour voir comment elle se lit.';

  @override
  String get userFigureEditorBadWording =>
      'La formulation n’est pas complète : vérifiez ses accolades et ses crochets.';

  @override
  String userFigureEditorUnknownSlot(String slot) {
    return 'La formulation utilise $slot, qui n’est pas un paramètre de cette figure.';
  }

  @override
  String userFigureEditorBadChoices(String param) {
    return 'Donnez à $param au moins une option, chacune avec un nom différent.';
  }

  @override
  String get userFigureEditorBadBeats =>
      'Les temps par défaut doivent être compris entre 0 et 64.';

  @override
  String userFigureEditorUnusedBody(String params) {
    return 'Absents de la formulation ; les choisir ne change donc rien : $params.';
  }

  @override
  String get glossaryCustomWording => 'Formulation';

  @override
  String get glossaryCustomExample => 'Exemple';

  @override
  String glossaryCustomDeleteTrash(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count danses dans « Récemment supprimées » l’utilisent et gardent les lignes qu’elles ont enregistrées en dernier.',
      one:
          '$count danse dans « Récemment supprimées » l’utilise et garde la ligne qu’elle a enregistrée en dernier.',
    );
    return '$_temp0';
  }

  @override
  String get glossaryCustomDeleteDefaults =>
      'Vos figures par défaut dans les Paramètres l’utilisent et conservent sa formulation actuelle en texte simple.';

  @override
  String glossaryCustomDeleteShorthands(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Vos $count abréviations pour celle-ci sont conservées, et les saisir donnera des lignes ordinaires.',
      one:
          'Votre abréviation pour celle-ci est conservée, et la saisir donnera une ligne ordinaire.',
      zero:
          'Vos $count abréviations pour celle-ci sont conservées, et les saisir donnera des lignes ordinaires.',
    );
    return '$_temp0';
  }

  @override
  String glossaryCustomDeleteUses(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count danses l’utilisent. Elle est retirée de votre glossaire, et ces danses conservent leur formulation actuelle en texte simple.',
      one:
          '1 danse l’utilise. Elle est retirée de votre glossaire, et cette danse conserve sa formulation actuelle en texte simple.',
      zero:
          'Aucune danse de votre collection ne l’utilise. Elle est retirée de votre glossaire.',
    );
    return '$_temp0';
  }

  @override
  String get danceEditorUserFigureUnavailable =>
      'Votre figure n’est pas disponible, cette ligne garde donc sa formulation actuelle.';

  @override
  String get compoundEditorDiscardBody =>
      'Vous avez des modifications non enregistrées dans cette figure.';

  @override
  String compoundParamWithKind(String param, String kind) {
    return '$param ($kind)';
  }

  @override
  String get compoundParamKindDancers => 'danseurs';

  @override
  String get compoundParamKindDancerList => 'liste de danseurs';

  @override
  String get compoundParamKindDancerPair => 'paire de danseurs';

  @override
  String get compoundParamKindHand => 'main';

  @override
  String get compoundParamKindShoulder => 'épaule';

  @override
  String get compoundParamKindSpin => 'sens de rotation';

  @override
  String get compoundParamKindDirection => 'direction';

  @override
  String get compoundParamKindFraction => 'fraction';

  @override
  String get compoundParamKindRotation => 'amplitude de rotation';

  @override
  String get compoundParamKindPlaces => 'places';

  @override
  String get compoundParamKindNumber => 'nombre';

  @override
  String get compoundParamKindBeats => 'temps';

  @override
  String get compoundParamKindFlag => 'activé/désactivé';

  @override
  String get compoundParamKindChoice => 'option';

  @override
  String get compoundParamKindText => 'texte';

  @override
  String wordingConditionsHelp(String example) {
    return 'Pour formuler autrement dans certains cas, utilisez des crochets avec if, then et else, comme $example';
  }

  @override
  String wordingConditionsNames(String names) {
    return 'Une condition peut tester : $names';
  }

  @override
  String wordingIssueUnclosedGroup(String context) {
    return 'Un « [ » n’est pas fermé : « $context ». Ajoutez « ] » là où cette partie se termine.';
  }

  @override
  String wordingIssueStrayCloseBracket(String context) {
    return 'Il y a un « ] » sans « [ » avant lui, près de « $context ». Retirez-le, ou ajoutez « [ » là où cette partie commence.';
  }

  @override
  String wordingIssueUnclosedSlot(
    String brace,
    String closeBrace,
    String context,
    String example,
  ) {
    return 'L’accolade « $brace » dans « $context » n’est pas fermée. Ajoutez « $closeBrace » après le nom, comme $example.';
  }

  @override
  String wordingIssueStrayCloseBrace(
    String brace,
    String closeBrace,
    String context,
  ) {
    return 'Il y a une « $closeBrace » sans « $brace » avant elle, près de « $context ». Retirez-la, ou ajoutez « $brace » avant le nom.';
  }

  @override
  String wordingIssueBadSlot(String found, String fix) {
    return '« $found » n’est pas un emplacement : mettez un seul nom entre accolades, comme $fix.';
  }

  @override
  String wordingIssueConditionInBraces(String found, String fix) {
    return 'Les accolades contiennent un nom, pas une condition : « $found ». Pour n’afficher une formulation que dans certains cas, utilisez des crochets : $fix';
  }

  @override
  String wordingIssueTooLongStored(String max) {
    return 'Cette formulation est trop longue pour être enregistrée : enregistrée, elle dépasse $max caractères (une condition peut prendre un peu plus de place enregistrée que tapée). Raccourcissez-la ou utilisez moins de conditions.';
  }

  @override
  String wordingIssueMissingCondition(String word, String example) {
    return 'Après « $word », écrivez ce qu’il faut tester, par exemple « $example ».';
  }

  @override
  String wordingIssueMissingThen(String condition) {
    return 'Après la condition « $condition », écrivez « then » puis la formulation à afficher dans ce cas.';
  }

  @override
  String wordingIssueColonForThen(String condition) {
    return 'Écrivez « then » au lieu de « : » après « $condition ».';
  }

  @override
  String wordingIssueUnknownName(String found, String names) {
    return '« $found » n’est pas quelque chose que cette formulation peut tester. Vous pouvez tester : $names.';
  }

  @override
  String wordingIssueUnknownNameSuggest(
    String found,
    String suggestion,
    String names,
  ) {
    return '« $found » n’est pas quelque chose que cette formulation peut tester. Vouliez-vous dire « $suggestion » ? Vous pouvez tester : $names.';
  }

  @override
  String wordingIssueUnknownNameAfterIf(String found, String names) {
    return 'Des crochets qui commencent par « if » contiennent une condition, et « $found » n’est pas quelque chose que cette formulation peut tester. Vous pouvez tester : $names.';
  }

  @override
  String wordingIssueUnknownNameAfterIfSuggest(
    String found,
    String suggestion,
    String names,
  ) {
    return 'Des crochets qui commencent par « if » contiennent une condition, et « $found » n’est pas quelque chose que cette formulation peut tester. Vouliez-vous dire « $suggestion » ? Vous pouvez tester : $names.';
  }

  @override
  String wordingIssueNameInBraces(String name, String found) {
    return 'Dans une condition, écrivez le nom sans accolades : « $name », et non « $found ».';
  }

  @override
  String wordingIssueIsntForIsNot(String found, String fix) {
    return 'Écrivez « is not » au lieu de « $found » : « $fix ».';
  }

  @override
  String wordingIssueSymbolForWord(String word, String found, String fix) {
    return 'Écrivez « $word » au lieu de « $found » : « $fix ».';
  }

  @override
  String wordingIssueQuotedValue(String fix) {
    return 'Retirez les guillemets : « $fix ».';
  }

  @override
  String wordingIssueUnknownValue(String found, String name, String values) {
    return '« $found » ne fait pas partie des valeurs possibles de $name. $name peut être : $values.';
  }

  @override
  String wordingIssueUnknownValueSuggest(
    String found,
    String name,
    String suggestion,
    String values,
  ) {
    return '« $found » ne fait pas partie des valeurs possibles de $name. Vouliez-vous dire « $suggestion » ? $name peut être : $values.';
  }

  @override
  String wordingIssueExpectedValue(
    String before,
    String name,
    String example,
    String values,
  ) {
    return 'Après « $before », écrivez une valeur possible de $name, comme « $example ». $name peut être : $values.';
  }

  @override
  String wordingIssueListNeedsParens(String fix) {
    return 'Mettez les valeurs après « is in » entre parenthèses : « $fix ».';
  }

  @override
  String wordingIssueOneOfForIsIn(String word, String found, String fix) {
    return 'Écrivez « $word » au lieu de « $found » : « $fix ».';
  }

  @override
  String wordingIssueEmptyList(String example) {
    return 'Les parenthèses après « is in » sont vides. Indiquez au moins une valeur, comme « $example ».';
  }

  @override
  String wordingIssueUnclosedParen(String context, String before) {
    return 'Une « ( » n’est pas fermée : « $context ». Ajoutez « ) » après « $before ».';
  }

  @override
  String wordingIssueStrayCloseParen(String context) {
    return 'Il y a une « ) » sans « ( » avant elle, près de « $context ». Retirez-la, ou ajoutez la « ( » là où elle commence.';
  }

  @override
  String get wordingIssueEmptyParens =>
      'Il n’y a rien entre « ( » et « ) ». Mettez-y une condition, ou retirez-les.';

  @override
  String wordingIssueExpectedConnective(String before, String found) {
    return 'Après « $before », écrivez « and », « or » ou « then » : « $found » ne peut pas aller là.';
  }

  @override
  String wordingIssueExpectedConnectiveInParens(String before, String found) {
    return 'Après « $before », écrivez « and », « or » ou « ) » : « $found » ne peut pas aller là.';
  }

  @override
  String wordingIssueExpectedConnectiveList(String before, String fix) {
    return 'Après « $before », écrivez « and », « or » ou « then ». Pour tester plusieurs valeurs, listez-les : « $fix ».';
  }

  @override
  String wordingIssueExpectedListSeparator(String before, String found) {
    return 'Dans la liste « $before », mettez une virgule avant « $found », ou terminez la liste par « ) ».';
  }

  @override
  String wordingIssueMixedAndOr(String found, String fixA, String fixB) {
    return '« $found » mélange « and » et « or », on ne sait donc pas lequel passe en premier. Ajoutez des parenthèses : « $fixA » ou « $fixB ».';
  }

  @override
  String wordingIssueFlagCompare(String name) {
    return '$name est soit activé, soit désactivé : on ne le compare pas à une valeur. Écrivez « if $name » pour activé, ou « if not $name » pour désactivé.';
  }

  @override
  String wordingIssuePresenceOnly(String name) {
    return 'Pour $name, on peut seulement tester s’il est rempli. Écrivez « $name is empty », « $name is not empty » ou simplement « $name ».';
  }

  @override
  String wordingIssueNotANumber(String name, String op) {
    return '$name n’est pas un nombre, il ne peut donc pas être « $op » quelque chose. Utilisez « $name is … » ou « $name is in (…) ».';
  }

  @override
  String wordingIssueExpectedNumber(String op, String example, String found) {
    return 'Après « $op », écrivez un nombre, comme $example : « $found » n’en est pas un.';
  }

  @override
  String wordingIssueNumberOutOfRange(
    String name,
    String min,
    String max,
    String found,
  ) {
    return '$name va de $min à $max, donc $found est hors limites.';
  }

  @override
  String wordingIssueNumberNotWhole(String name, String found) {
    return '$name se compte en nombres entiers, donc $found ne peut pas être l’une de ses valeurs.';
  }

  @override
  String wordingIssueNumberNotQuarter(String name, String found) {
    return '$name se compte en quarts de tour, comme 0.25, 0.5, ¾ ou 1½, donc $found ne peut pas être l’une de ses valeurs.';
  }

  @override
  String wordingIssueNegatedComparison(String fix, String found) {
    return 'Écrivez « $fix » au lieu de « $found ».';
  }

  @override
  String wordingIssueAmbiguous(String found, String readingA, String readingB) {
    return '« $found » peut se lire de deux façons : « $readingA » ou « $readingB ». Écrivez celle que vous voulez dire.';
  }

  @override
  String get wordingIssueSecondElse =>
      'Cette partie a déjà un « else », un second ne peut donc pas le suivre. Si « else » fait partie de la formulation ici, mettez ces mots entre leurs propres crochets, comme « [everyone else] ».';

  @override
  String wordingIssueElseAfterWord(String phrase) {
    return 'Ici, « else » commence la formulation pour tous les autres cas. Si vous vouliez dire les mots « $phrase », mettez-les entre leurs propres crochets : « [$phrase] ».';
  }

  @override
  String wordingIssueOtherwiseWord(String found) {
    return '« $found » s’affiche ici comme formulation. Pour donner une formulation pour tous les autres cas, écrivez « else ».';
  }

  @override
  String wordingIssueEmptyMeansNoValue(String name, String fix) {
    return '« $name is empty » teste si $name n’a pas de valeur, et non son option « empty ». Pour tester cette option, écrivez « $fix ».';
  }

  @override
  String wordingIssueValueAfterConnective(
    String found,
    String word,
    String fixA,
    String fixB,
  ) {
    return '« $found » après « $word » est une valeur, pas quelque chose à tester. Répétez ce que vous testez, « $fixA », ou listez les valeurs : « $fixB ».';
  }

  @override
  String get wordingIssueNothingToTest =>
      'Cette formulation ne peut rien tester ici : la figure à laquelle elle appartient n’est pas sur cet appareil, ou cette version de l’application ne la connaît pas, ses conditions ne peuvent donc pas être vérifiées. Modifiez-la sur un appareil qui a la figure, ou retirez la condition.';

  @override
  String wordingIssueTooLongTyped(String max) {
    return 'Cette formulation est trop longue pour être lue : elle dépasse $max caractères telle que tapée. Raccourcissez-la.';
  }

  @override
  String wordingIssueTooDeep(String max) {
    return 'Cette formulation met trop de crochets ou de parenthèses les uns dans les autres : on peut en imbriquer $max au plus. Retirez-en.';
  }

  @override
  String wordingIssueTooManyNots(String max) {
    return 'Cette condition met trop de « not » les uns dans les autres : $max au plus. Retirez-en : deux « not » qui se suivent s’annulent.';
  }

  @override
  String get settingsCallingCardsHeader => 'Fiches d’appel';

  @override
  String get settingsCallingCardsEnableTitle => 'Imprimer des fiches d’appel';

  @override
  String get settingsCallingCardsEnableSubtitle =>
      'Ajoute « Imprimer la fiche d’appel » au menu Exporter d’une danse, et « Imprimer les fiches d’appel » à celui d’un programme : une petite fiche par danse, mise en page comme vous le choisissez ci-dessous.';

  @override
  String get settingsCallingCardsSizeTitle => 'Taille de la fiche';

  @override
  String settingsCallingCardsSizeIndexCard(String size) {
    return 'Fiche bristol, $size';
  }

  @override
  String settingsCallingCardsSizeIsoA(String name, String size) {
    return '$name ($size)';
  }

  @override
  String settingsCallingCardsSizeInches(String width, String height) {
    return '$width × $height po';
  }

  @override
  String settingsCallingCardsSizeMillimetres(String width, String height) {
    return '$width × $height mm';
  }

  @override
  String get settingsCallingCardsSizeCustom => 'Taille personnalisée';

  @override
  String get settingsCallingCardsWidthLabel => 'Largeur';

  @override
  String get settingsCallingCardsHeightLabel => 'Hauteur';

  @override
  String get settingsCallingCardsUnitLabel => 'Unité';

  @override
  String get settingsCallingCardsUnitInches => 'Pouces';

  @override
  String get settingsCallingCardsUnitMillimetres => 'Millimètres';

  @override
  String get settingsCallingCardsSizeInvalid =>
      'Chaque côté doit mesurer de 1 à 14 pouces (26 à 355 mm).';

  @override
  String get settingsCallingCardsLandscapeTitle => 'Paysage';

  @override
  String get settingsCallingCardsLandscapeSubtitle =>
      'Imprimer avec le grand côté en haut.';

  @override
  String get settingsCallingCardsLayoutTitle => 'Mise en page de la fiche';

  @override
  String get settingsCallingCardsLayoutSubtitle =>
      'Choisissez ce qui figure sur chaque fiche, et où.';

  @override
  String get callingCardEditorTitle => 'Mise en page de la fiche d’appel';

  @override
  String get callingCardEditorFieldLabel => 'Mise en page';

  @override
  String get callingCardEditorAutosaveHint =>
      'Les modifications sont enregistrées pendant la saisie.';

  @override
  String get callingCardEditorReset => 'Réinitialiser';

  @override
  String get callingCardEditorResetConfirmTitle =>
      'Réinitialiser la mise en page ?';

  @override
  String get callingCardEditorResetConfirmBody =>
      'Votre mise en page est remplacée par celle par défaut.';

  @override
  String get callingCardEditorReplaced => 'Mise en page remplacée.';

  @override
  String get callingCardEditorPreviewTitle => 'Aperçu';

  @override
  String callingCardEditorPreviewCaption(String size) {
    return 'Une danse d’exemple sur une fiche de $size.';
  }

  @override
  String get callingCardEditorPreviewError =>
      'Impossible de dessiner l’aperçu. Réessayez.';

  @override
  String callingCardEditorPreviewShrunk(int percent) {
    return 'Le texte est réduit à $percent % pour tenir sur cette fiche.';
  }

  @override
  String get callingCardEditorPreviewOverflow =>
      'Cette fiche ne tient même pas à demi-taille : le bas est donc coupé. Retirez un bloc, ou ajoutez lines= à un bloc long.';

  @override
  String get callingCardEditorIssuesTitle => 'Lignes illisibles';

  @override
  String callingCardIssueUnknownBlock(int line, String name) {
    return 'Ligne $line : « $name » n’est pas un bloc. Les blocs sont listés sous « Écrire une mise en page ».';
  }

  @override
  String callingCardIssueUnknownOption(int line, String name) {
    return 'Ligne $line : ce bloc n’a pas d’option « $name ».';
  }

  @override
  String callingCardIssueBadValue(int line, String option, String value) {
    return 'Ligne $line : « $value » ne convient pas pour $option.';
  }

  @override
  String callingCardIssueUnclosedQuote(int line) {
    return 'Ligne $line : un guillemet n’est jamais fermé, toute la ligne est donc ignorée.';
  }

  @override
  String callingCardIssueMissingText(int line) {
    return 'Ligne $line : text attend des mots entre guillemets, comme text \"Called by me\".';
  }

  @override
  String callingCardIssueCardNotAlone(int line) {
    return 'Ligne $line : card règle toute la fiche, il lui faut donc une ligne à elle seule.';
  }

  @override
  String callingCardIssueEmptyBlock(int line) {
    return 'Ligne $line : il n’y a rien d’un côté d’un |.';
  }

  @override
  String get callingCardHelpTitle => 'Écrire une mise en page';

  @override
  String get callingCardHelpIntro =>
      'Chaque ligne est une rangée de la fiche, de haut en bas. Commencez la ligne par le nom d’un bloc, puis ajoutez des options. Mettez | entre des blocs pour les placer côte à côte. Une ligne qui commence par # est une note pour vous et n’est pas imprimée.';

  @override
  String get callingCardHelpFields =>
      'Un bloc n’imprime que ce que contient la danse, et seulement les champs activés dans Paramètres ▸ Collection ▸ Champs de danse partagés. Une rangée sans rien à imprimer ne prend aucune place. Quand une fiche est trop remplie, tout ce qu’elle contient rétrécit uniformément pour tenir, jusqu’à la moitié de la taille.';

  @override
  String get callingCardHelpTapToInsert =>
      'Appuyez sur un nom pour l’ajouter à votre mise en page.';

  @override
  String get callingCardHelpBlocksTitle => 'Blocs';

  @override
  String get callingCardHelpOptionsTitle => 'Options';

  @override
  String get callingCardHelpExamplesTitle => 'Exemples';

  @override
  String get callingCardHelpExampleUse => 'Utiliser';

  @override
  String get callingCardHelpBlockTitle => 'Le titre de la danse.';

  @override
  String get callingCardHelpBlockAuthors =>
      'Qui a écrit la danse et quand, puis qui l’a interprétée et quand.';

  @override
  String get callingCardHelpBlockFormation =>
      'La formation, comme Improper ou Becket.';

  @override
  String get callingCardHelpBlockLevel => 'Le niveau de la danse.';

  @override
  String get callingCardHelpBlockMeta =>
      'Formation, niveau, mixer, statut et phrase sur une ligne, chacun avec son libellé.';

  @override
  String get callingCardHelpBlockMusic =>
      'La mesure et la tonalité de l’air, ainsi que sa référence Barnes, sur une ligne.';

  @override
  String get callingCardHelpBlockFigures =>
      'Les figures, regroupées par phrase (A1, A2, B1, B2), avec leur durée : en temps, ou en mesures pour une danse anglaise.';

  @override
  String get callingCardHelpBlockNotes => 'Vos notes d’appel.';

  @override
  String get callingCardHelpBlockWalkthrough => 'Le déroulé.';

  @override
  String get callingCardHelpBlockHook => 'L’accroche de la danse.';

  @override
  String get callingCardHelpBlockTunes => 'Les airs suggérés.';

  @override
  String get callingCardHelpBlockSources => 'Les sources publiées.';

  @override
  String get callingCardHelpBlockProgram =>
      'Le titre du programme, quand vous imprimez un programme.';

  @override
  String get callingCardHelpBlockNumber =>
      'La place de la danse dans le programme (1, 2, 3 ou Alternative), quand vous imprimez un programme.';

  @override
  String get callingCardHelpBlockText => 'Vos propres mots, entre guillemets.';

  @override
  String get callingCardHelpBlockRule => 'Un trait en travers de la fiche.';

  @override
  String get callingCardHelpBlockSpace =>
      'Un espace, en points (72 par pouce).';

  @override
  String get callingCardHelpBlockCard =>
      'Réglages de toute la fiche : margin est l’espace autour du bord, en points.';

  @override
  String get callingCardHelpOptionSize => 'Taille du texte, en points.';

  @override
  String get callingCardHelpOptionStyle => 'Texte gras ou penché.';

  @override
  String get callingCardHelpOptionAlign =>
      'Où le texte se place dans son espace.';

  @override
  String get callingCardHelpOptionColor =>
      'Couleur du texte ou du trait, en code hexadécimal.';

  @override
  String get callingCardHelpOptionLines =>
      'Imprimer au plus ce nombre de lignes d’un bloc long.';

  @override
  String get callingCardHelpOptionLabel =>
      'Des mots devant le texte. label=\"\" n’en imprime aucun.';

  @override
  String get callingCardHelpOptionWidth =>
      'Dans une rangée, un bloc avec width=2 prend deux fois plus de place qu’un bloc avec width=1.';

  @override
  String get callingCardHelpOptionFigures =>
      'Pour figures : omettre les durées, les notes propres aux figures, les noms des phrases ou les traits entre les phrases.';

  @override
  String get callingCardHelpOptionThickness =>
      'L’épaisseur d’un trait, en points.';

  @override
  String get callingCardExampleClassic => 'Classique';

  @override
  String get callingCardExampleBigPrint => 'Gros caractères';

  @override
  String get callingCardExampleProgram => 'Soirée de bal';

  @override
  String get callingCardExampleTeaching => 'Fiche pédagogique';

  @override
  String get callingCardSampleTitle => 'Contra d’exemple';

  @override
  String get callingCardSampleAuthor => 'A. Caller';

  @override
  String get callingCardSampleNotes =>
      'Glissez à gauche le long de la ligne pour progresser.';

  @override
  String get callingCardSampleFigureNote =>
      'Gardez la main pendant tout le tour.';

  @override
  String get callingCardSampleProgram => 'Bal du vendredi soir';

  @override
  String get exportPrintCallingCard => 'Imprimer la fiche d’appel';

  @override
  String get exportPrintCallingCards => 'Imprimer les fiches d’appel';

  @override
  String exportCallingCardsCutOff(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fiches ne tenaient pas et sont coupées en bas.',
      one: '$count fiche ne tenait pas et est coupée en bas.',
    );
    return '$_temp0';
  }

  @override
  String get callingCardHelpOptionHighlight =>
      'Pour figures : les mouvements en gras rouge foncé, les danseurs en gras, et les quantités comme ½ ou 3 places en gris bleuté.';

  @override
  String get settingsCallingCardsSheetsTitle => 'Plusieurs fiches par page';

  @override
  String get settingsCallingCardsSheetsSubtitle =>
      'Imprimer sur du papier ordinaire, autant de fiches par page qu’il en tient, avec des repères de coupe. Le papier est celui que vous choisissez à l’impression. Une seule danse s’imprime ainsi ; pour un programme ou des danses sélectionnées, vous choisissez à chaque fois, en partant de ce paramètre.';

  @override
  String get exportCallingCardsBiggerThanPaper =>
      'Ces fiches sont plus grandes que le papier : chacune a donc été imprimée en plus petit, une par page.';

  @override
  String get callingCardsPrintPromptTitle => 'Imprimer les fiches d’appel';

  @override
  String get callingCardsPrintPromptSheets => 'Plusieurs fiches par page';

  @override
  String get callingCardsPrintPromptSheetsDetail =>
      'Sur du papier ordinaire, avec des repères de coupe';

  @override
  String get callingCardsPrintPromptOnePerPage => 'Une fiche par page';

  @override
  String get callingCardsPrintPromptOnePerPageDetail =>
      'Chaque page a la taille de la fiche, pour du bristol';

  @override
  String get callingCardsPrintPromptConfirm => 'Imprimer';

  @override
  String get collectionPrintCallingCards => 'Imprimer les fiches d’appel';

  @override
  String get callingCardsPrintJobName => 'Fiches d’appel';

  @override
  String get collectionPrintCallingCardsNoneLeft =>
      'Aucune de ces danses n’est plus dans votre collection : il n’y a rien à imprimer.';

  @override
  String get collectionPrintCallingCardsError =>
      'Impossible d’imprimer ces fiches d’appel. Vos danses sont inchangées. Réessayez.';

  @override
  String get settingsProgramTemplatesTitle => 'Modèles de programme';

  @override
  String settingsProgramTemplatesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count modèles',
      one: '1 modèle',
      zero: 'Aucun modèle pour l’instant',
    );
    return '$_temp0';
  }

  @override
  String get settingsProgramTemplateDefaultTitle => 'Modèle par défaut';

  @override
  String get settingsProgramTemplateDefaultSubtitle =>
      'Point de départ d’un nouveau programme quand on ne vous demande pas de choisir.';

  @override
  String get settingsProgramTemplatesMigratedName => 'Programme de départ';

  @override
  String get programTemplateBlankProgram => 'Programme vide';

  @override
  String get programTemplateDefaultBadge => 'Par défaut';

  @override
  String get programTemplateChooserTitle => 'Partir d’un modèle';

  @override
  String get programTemplateNew => 'Nouveau modèle';

  @override
  String get programTemplatesEmptyTitle => 'Aucun modèle pour l’instant';

  @override
  String get programTemplatesEmptyBody =>
      'Un modèle est une liste de départ de danses, de notes et de pauses pour un type de soirée. À partir de deux modèles, Nouveau programme vous demande lequel utiliser.';

  @override
  String get programTemplateNameLabel => 'Nom du modèle';

  @override
  String get programTemplateRename => 'Renommer';

  @override
  String get programTemplateRenameTitle => 'Renommer le modèle';

  @override
  String programTemplateCopyName(String name) {
    return '$name (copie)';
  }

  @override
  String get programTemplateUntitled => 'Modèle sans nom';

  @override
  String programTemplateSlotCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count créneaux',
      one: '1 créneau',
      zero: 'Vide',
    );
    return '$_temp0';
  }

  @override
  String programTemplateDefaultWithSlots(String slots) {
    return 'Par défaut · $slots';
  }

  @override
  String programTemplateActionsTooltip(String name) {
    return 'Actions pour $name';
  }

  @override
  String get programTemplateEditorTitle => 'Modifier le modèle';

  @override
  String get programTemplateSlotsHeader => 'Créneaux';

  @override
  String get programTemplateSlotsSubtitle =>
      'Danses, notes et pauses par lesquelles commence un programme créé à partir de ce modèle.';

  @override
  String get programTemplatesLoadError =>
      'Impossible de charger vos modèles de programme.';

  @override
  String get programTemplateSaveError =>
      'Impossible d’enregistrer cette modification de vos modèles. Réessayez.';

  @override
  String get settingsSuggestionsHeader => 'Suggestions';

  @override
  String get settingsSuggestionsEnabledTitle => 'Suggérer la danse suivante';

  @override
  String get settingsSuggestionsEnabledSubtitle =>
      'Ajoute Suggéré au menu Trier des listes de danses de l’éditeur de programme. Les danses sont classées pour la place de la nouvelle danse, avec la raison.';

  @override
  String get settingsSuggestionsInPerformSwapTitle =>
      'Utiliser pour Échanger cette danse en mode Perform';

  @override
  String get settingsSuggestionsInPerformSwapSubtitle =>
      'Quand vous échangez une danse en mode Perform, liste les danses sous Vos alternatives dans l’ordre qui convient le mieux à cette place du programme, et dit pourquoi. Rien n’est écarté.';

  @override
  String get settingsSuggestionsEditorTitle =>
      'Ce que regardent les suggestions';

  @override
  String get settingsSuggestionsEditorSubtitle =>
      'Choisissez l’importance de chaque critère quand des danses sont suggérées.';

  @override
  String get suggestionFactorMatrixVarietyTitle => 'Variété dans la matrice';

  @override
  String get suggestionFactorMatrixVarietyHelp =>
      'Privilégie les danses avec des mouvements que le programme n’a pas encore utilisés. Évite les mouvements sur les mêmes temps que la danse précédente.';

  @override
  String get suggestionFactorFormationBalanceTitle =>
      'Équilibre des formations';

  @override
  String get suggestionFactorFormationBalanceHelp =>
      'Maintient une soirée de contra proche du mélange habituel : environ deux tiers en improper, un tiers en Becket, et toute autre formation une ou deux fois au plus.';

  @override
  String get suggestionFactorDifficultyCurveTitle => 'Courbe de difficulté';

  @override
  String get suggestionFactorDifficultyCurveHelp =>
      'Fait suivre à la difficulté de la soirée une forme choisie.';

  @override
  String get suggestionFactorVenueRecencyTitle => 'Appels récents dans ce lieu';

  @override
  String get suggestionFactorVenueRecencyHelp =>
      'Évite les danses appelées récemment dans le lieu du programme. Un programme sans lieu ignore ce critère.';

  @override
  String get suggestionWeightOff => 'Désactivé';

  @override
  String get suggestionWeightALittle => 'Un peu';

  @override
  String get suggestionWeightALot => 'Beaucoup';

  @override
  String suggestionWeightSemantic(String factor) {
    return 'Importance : $factor';
  }

  @override
  String get suggestionCurveShapeLabel => 'Forme';

  @override
  String get suggestionCurveBuildThenEase => 'Monter, puis relâcher';

  @override
  String get suggestionCurveEven => 'Régulière';

  @override
  String get suggestionsResetDefaults => 'Rétablir les valeurs par défaut';

  @override
  String get suggestionsResetDone =>
      'Les suggestions reprennent les critères par défaut.';

  @override
  String get suggestionsNewerVersion =>
      'Ces choix ont été enregistrés par une version plus récente de l’application et ne peuvent pas être modifiés ici. Mettez l’application à jour pour les modifier.';

  @override
  String get collectionSortSuggested => 'Suggéré';

  @override
  String suggestionReasonNewMoves(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nouveaux mouvements ce soir',
      one: 'Un nouveau mouvement ce soir',
      zero: '$count nouveaux mouvements ce soir',
    );
    return '$_temp0';
  }

  @override
  String suggestionReasonBeatOverlapPrevious(String move) {
    return '$move sur les mêmes temps que la danse précédente';
  }

  @override
  String suggestionReasonBeatOverlapNext(String move) {
    return '$move sur les mêmes temps que la danse suivante';
  }

  @override
  String suggestionReasonSameFormationPrevious(String formation) {
    return '$formation, comme la danse précédente';
  }

  @override
  String suggestionReasonSameFormationNext(String formation) {
    return '$formation, comme la danse suivante';
  }

  @override
  String suggestionReasonFormationCommon(int count, String formation) {
    return 'Déjà $count danses en $formation ce soir';
  }

  @override
  String suggestionReasonFirstFormation(String formation) {
    return '$formation : la première ce soir';
  }

  @override
  String suggestionReasonFormationBelowShare(String formation) {
    return 'Moins de danses en $formation que d’habitude ce soir';
  }

  @override
  String suggestionReasonUncommonFormations(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Déjà $count danses dans des formations moins courantes ce soir',
      one: 'Déjà $count danse dans une formation moins courante ce soir',
    );
    return '$_temp0';
  }

  @override
  String suggestionReasonFormationRun(int count, String formation) {
    return 'Ferait $count danses en $formation d’affilée';
  }

  @override
  String get suggestionReasonFitsCurve =>
      'Correspond à la courbe de difficulté ici';

  @override
  String get suggestionReasonHarderThanCurve =>
      'Plus difficile que ce que veut la courbe ici';

  @override
  String get suggestionReasonEasierThanCurve =>
      'Plus facile que ce que veut la courbe ici';

  @override
  String suggestionReasonCalledHereRecently(String venue, String date) {
    return 'Appelée à $venue le $date';
  }

  @override
  String suggestionReasonNotCalledHereSince(String venue, String date) {
    return 'Pas appelée à $venue depuis le $date';
  }

  @override
  String suggestionReasonNeverCalledHere(String venue) {
    return 'Jamais appelée à $venue';
  }

  @override
  String get suggestionReasonVenueSkipped =>
      'Appels récents dans ce lieu : ignorés, car le programme n’a pas de lieu';

  @override
  String get suggestionReasonNoFactor =>
      'Aucun critère n’a déplacé cette danse';

  @override
  String get suggestionReasonEnglishNotCovered =>
      'Les suggestions ne couvrent pas encore les danses anglaises';

  @override
  String suggestionReasonPhraseOverlapPrevious(String move) {
    return '$move dans la même phrase que la danse précédente';
  }

  @override
  String suggestionReasonPhraseOverlapNext(String move) {
    return '$move dans la même phrase que la danse suivante';
  }

  @override
  String suggestionReasonBeatOverlapAfterDance(String move, String dance) {
    return '$move sur les mêmes temps que $dance, juste avant';
  }

  @override
  String suggestionReasonBeatOverlapBeforeDance(String move, String dance) {
    return '$move sur les mêmes temps que $dance, juste après';
  }

  @override
  String suggestionReasonPhraseOverlapAfterDance(String move, String dance) {
    return '$move dans la même phrase que $dance, juste avant';
  }

  @override
  String suggestionReasonPhraseOverlapBeforeDance(String move, String dance) {
    return '$move dans la même phrase que $dance, juste après';
  }

  @override
  String suggestionReasonSameFormationAfterDance(
    String formation,
    String dance,
  ) {
    return '$formation, comme $dance, juste avant';
  }

  @override
  String suggestionReasonSameFormationBeforeDance(
    String formation,
    String dance,
  ) {
    return '$formation, comme $dance, juste après';
  }

  @override
  String get suggestionReasonAlreadyInProgram => 'Déjà dans ce programme';

  @override
  String get suggestionRankingFailed =>
      'Impossible de classer ces danses : elles sont dans leur ordre habituel.';

  @override
  String suggestionWhyTooltip(String title) {
    return 'Pourquoi $title est suggérée ici';
  }

  @override
  String suggestionWhyTitle(String title) {
    return 'Pourquoi $title';
  }

  @override
  String suggestionWhyRaises(String reason) {
    return 'La fait monter : $reason';
  }

  @override
  String suggestionWhyLowers(String reason) {
    return 'La fait descendre : $reason';
  }

  @override
  String suggestionWouldBreak(int count, String rules) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Enfreindrait $count règles : $rules',
      one: 'Enfreindrait : $rules',
      zero: 'Enfreindrait $count règles : $rules',
    );
    return '$_temp0';
  }

  @override
  String suggestionWouldBreakSemantic(int count, String rules) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Enfreindrait $count règles de soirée : $rules',
      one: 'Enfreindrait la règle de soirée : $rules',
      zero: 'Enfreindrait $count règles de soirée : $rules',
    );
    return '$_temp0';
  }

  @override
  String get figureParamSearchDancersHint => 'Rechercher des danseurs';

  @override
  String get exportAddToCalendar => 'Ajouter au calendrier (.ics)';

  @override
  String get programsExportCalendar => 'Exporter le calendrier (.ics)';

  @override
  String get exportCalendarPickTitle => 'Exporter le calendrier';

  @override
  String get exportCalendarPickBody =>
      'Choisissez les programmes à mettre dans le fichier de calendrier.';

  @override
  String get exportCalendarShowPast => 'Afficher les programmes passés';

  @override
  String get exportCalendarNoUpcoming =>
      'Aucun programme à venir à afficher. Les programmes archivés ne sont pas listés ici. Activez « Afficher les programmes passés » pour en choisir un plus ancien.';

  @override
  String get exportCalendarNoDated =>
      'Aucun programme n’a encore de date. Donnez une date à un programme pour l’ajouter à un calendrier.';

  @override
  String get exportCalendarPickConfirm => 'Exporter';

  @override
  String get exportCalendarAddressTitle => 'Inclure l’adresse du lieu ?';

  @override
  String get exportCalendarAddressBody =>
      'Le fichier de calendrier nomme le lieu. Son adresse postale est omise, sauf si vous l’incluez. Les calendriers sont souvent synchronisés ou partagés avec d’autres personnes.';

  @override
  String get exportCalendarAddressInclude => 'Inclure l’adresse du lieu';

  @override
  String get exportCalendarDialogTitle => 'Exporter le fichier de calendrier';

  @override
  String get exportCalendarDialogMessage =>
      'Choisissez comment transmettre ce fichier de calendrier.';

  @override
  String get exportCalendarSavedGeneric => 'Fichier de calendrier enregistré.';

  @override
  String get exportCalendarSaveError =>
      'Impossible d’enregistrer ce fichier de calendrier. Réessayez.';

  @override
  String get exportCalendarShareError =>
      'Impossible de partager ce fichier de calendrier. Réessayez.';

  @override
  String get importErrorNotACalendar =>
      'Cette adresse n’a pas renvoyé de calendrier. Pour un agenda Google, utilisez son adresse au format iCal (Paramètres et partage ▸ Intégrer l’agenda), pas le lien ordinaire.';

  @override
  String get importFromCalendar => 'Depuis un calendrier';

  @override
  String get importProgramFromCalendar => 'Importer depuis un calendrier';

  @override
  String get calendarImportTitle => 'Importer depuis un calendrier';

  @override
  String get calendarImportImport => 'Importer';

  @override
  String get calendarAddressLabel => 'Adresse du calendrier';

  @override
  String get calendarAddressHelper =>
      'L’adresse iCal du calendrier, commençant par https:// ou webcal://. L’adresse secrète d’un calendrier privé fonctionne aussi ; gardez-la pour vous.';

  @override
  String get calendarImportFetch => 'Récupérer les événements';

  @override
  String get calendarImportFailed =>
      'Impossible d’importer depuis le calendrier. Réessayez.';

  @override
  String get calendarImportUntitled => 'Événement sans titre';

  @override
  String calendarImportCommitted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programmes brouillons ajoutés depuis votre calendrier.',
      one: '$count programme brouillon ajouté depuis votre calendrier.',
    );
    return '$_temp0';
  }

  @override
  String get calendarImportNothingFound => 'Aucun événement dans la période.';

  @override
  String calendarImportSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nouveaux événements.',
      one: '1 nouvel événement.',
      zero: 'Aucun nouvel événement.',
    );
    return '$_temp0';
  }

  @override
  String get calendarImportNewHeader => 'Nouveau dans votre calendrier';

  @override
  String get calendarImportDeletedHeader =>
      'Programmes que vous avez supprimés';

  @override
  String get calendarImportDeletedNote =>
      'Vous avez supprimé le programme créé à partir de cet événement. Cochez-le pour l’importer à nouveau.';

  @override
  String get calendarImportAlreadyHeader => 'Déjà importé';

  @override
  String get calendarImportFromThisAppHeader => 'Depuis cette application';

  @override
  String get calendarImportUnreadableHeader =>
      'Événements récurrents que l’application ne sait pas lire';

  @override
  String get calendarImportUnreadableBody =>
      'Ils se répètent d’une façon que l’application ne comprend pas, ils ne sont donc pas importés.';

  @override
  String calendarImportSkippedNoUid(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count événements n’ont pas d’identifiant et ont été ignorés.',
      one: '$count événement n’a pas d’identifiant et a été ignoré.',
    );
    return '$_temp0';
  }

  @override
  String calendarImportTruncated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Le calendrier contient plus de $count événements à venir ou récurrents. Seuls les $count premiers ont été lus.',
    );
    return '$_temp0';
  }

  @override
  String get calendarImportDeviceTimeZoneNote =>
      'Les heures que votre calendrier enregistre en UTC sont affichées dans le fuseau horaire de cet appareil. Si vous importez depuis un autre fuseau horaire, ces événements gardent les heures de ce fuseau.';

  @override
  String get calendarSettingsHeader => 'Calendrier';

  @override
  String get calendarSettingsSaveError =>
      'Impossible d’enregistrer ce paramètre. Réessayez.';

  @override
  String get calendarAddressSet => 'Définie. Appuyez pour la modifier.';

  @override
  String get calendarAddressNotSet => 'Non définie';

  @override
  String get calendarWindowTitle => 'Quels événements';

  @override
  String get calendarWindowSubtitle =>
      'Événements d’aujourd’hui jusqu’à cette échéance. Les événements récurrents ne sont lus que sur les 30 prochains jours.';

  @override
  String calendarWindowOption(int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: '$months mois',
      one: '$months mois',
    );
    return '$_temp0';
  }

  @override
  String get calendarTitleFilterTitle =>
      'Seulement les événements dont le titre contient';

  @override
  String get calendarTitleFilterHelper =>
      'Pour un calendrier qui contient aussi d’autres événements. Laissez vide pour tous les événements.';

  @override
  String get calendarTitleFilterNone => 'Tous les événements';

  @override
  String calendarTitleFilterValue(String filter) {
    return '« $filter »';
  }

  @override
  String get calendarPullNowTitle => 'Récupérer maintenant';

  @override
  String get calendarPullNowSubtitle =>
      'Lire le calendrier et choisir les événements à ajouter comme programmes brouillons.';

  @override
  String get collectionExportCsv => 'Exporter en CSV';

  @override
  String get settingsExportDancesCsvTitle => 'Exporter les danses en tableur';

  @override
  String get settingsExportDancesCsvSubtitle =>
      'Toutes les danses de votre collection, dans un fichier CSV pour Excel, Numbers ou Google Sheets. Les règles de partage s’appliquent, avec en plus vos notes en étoiles. Ce n’est pas une sauvegarde et il ne peut pas être restauré.';

  @override
  String get settingsExportDancesCsvAction => 'Exporter';

  @override
  String get exportCsvDialogTitle => 'Exporter un tableur (CSV)';

  @override
  String get exportCsvDialogMessage =>
      'Choisissez comment fournir ce fichier de tableur. Il s’ouvre dans Excel, Numbers, LibreOffice ou Google Sheets.';

  @override
  String get exportCsvSavedGeneric => 'Tableur enregistré.';

  @override
  String get exportCsvSaveError =>
      'Impossible d’enregistrer ce tableur. Réessayez.';

  @override
  String get exportCsvShareError =>
      'Impossible de partager ce tableur. Réessayez.';

  @override
  String get exportCsvError => 'Impossible de créer ce tableur. Réessayez.';

  @override
  String get exportCsvInProgress => 'Préparation du tableur…';

  @override
  String get csvDancesFileStem => 'danses';

  @override
  String get csvColumnTitle => 'Titre';

  @override
  String get csvColumnAuthors => 'Auteurs';

  @override
  String get csvColumnInterpreters => 'Interprétée par';

  @override
  String get csvColumnForm => 'Type';

  @override
  String get csvColumnFormation => 'Formation';

  @override
  String get csvColumnProgression => 'Progression';

  @override
  String get csvColumnLevel => 'Niveau';

  @override
  String get csvColumnMixedLevel => 'Niveau mixte';

  @override
  String get csvColumnMixer => 'Mixer';

  @override
  String get csvColumnStatus => 'Statut';

  @override
  String get csvColumnRating => 'Note';

  @override
  String get csvColumnTags => 'Tags';

  @override
  String get csvColumnTunes => 'Airs';

  @override
  String get csvColumnMeter => 'Mesure';

  @override
  String get csvColumnKey => 'Tonalité';

  @override
  String get csvColumnSources => 'Sources publiées';

  @override
  String get csvColumnHook => 'Accroche';

  @override
  String get csvColumnCallingNotes => 'Notes d’appel';

  @override
  String get csvColumnWalkthrough => 'Déroulé';

  @override
  String get csvColumnFigures => 'Figures';

  @override
  String get csvColumnComposed => 'Composée';

  @override
  String get csvColumnInterpreted => 'Interprétée';

  @override
  String get csvColumnBarnes => 'Référence Barnes';

  @override
  String get csvColumnTempo => 'Tempo';

  @override
  String get csvColumnBeatsPerBar => 'Temps par mesure';

  @override
  String get programsExportCsv => 'Exporter les programmes en CSV';

  @override
  String get csvProgramsFileStem => 'programmes';

  @override
  String get csvColumnEventDate => 'Date de l’événement';

  @override
  String get csvColumnVenue => 'Lieu';

  @override
  String get csvColumnCaller => 'Caller';

  @override
  String get csvColumnBand => 'Orchestre';

  @override
  String get csvColumnDancerLevel => 'Niveau des danseurs';

  @override
  String get csvColumnPayAmount => 'Cachet';

  @override
  String get csvColumnPayCurrency => 'Devise';

  @override
  String get csvColumnNotes => 'Notes';

  @override
  String get csvColumnDanceCount => 'Nombre de danses';

  @override
  String get csvColumnDances => 'Danses';

  @override
  String get exportCsvPayHiddenNotice =>
      'Le cachet est masqué dans les Paramètres, il est donc omis. Activez « Afficher le cachet » dans Paramètres ▸ Programme pour l’inclure.';

  @override
  String exportProgramsCsvSummaryPrograms(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Le fichier contient $count programmes, dans l’ordre de la liste.',
      one: 'Le fichier contient $count programme.',
      zero: 'Le fichier ne contient aucun programme.',
    );
    return '$_temp0';
  }

  @override
  String exportProgramsCsvSummaryArchived(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count d’entre eux sont archivés.',
      one: '1 d’entre eux est archivé.',
      zero: 'Aucun n’est archivé.',
    );
    return '$_temp0';
  }

  @override
  String get exportProgramsCsvSummaryNotes =>
      'Il inclut les notes de chaque programme.';

  @override
  String get exportProgramsCsvIncludePay => 'Inclure le cachet dans ce fichier';

  @override
  String exportProgramsCsvPayRecorded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programmes ont un cachet enregistré.',
      one: '1 programme a un cachet enregistré.',
      zero: 'Aucun programme du fichier n’a de cachet enregistré.',
    );
    return '$_temp0';
  }

  @override
  String get performSwapThisDance => 'Échanger cette danse';

  @override
  String performSwapDanceNamed(String title) {
    return 'Échanger $title';
  }

  @override
  String performSwappedAnnounce(String title) {
    return '$title mise à la place';
  }

  @override
  String get performSwapKeepHeader => 'Conserver';

  @override
  String performSwapKeepFormation(String formation) {
    return 'Même formation : $formation';
  }

  @override
  String performSwapKeepLevel(String level) {
    return 'Même niveau ou plus facile : $level';
  }

  @override
  String performSwapKeepType(String type) {
    return 'Même type : $type';
  }

  @override
  String get performSwapKeepNotInProgram =>
      'Pas déjà dans le programme de ce soir';

  @override
  String get performSwapKeepTypeShort => 'Même type';

  @override
  String get performSwapKeepLevelShort => 'Même niveau ou plus facile';

  @override
  String get performSwapKeepFormationShort => 'Même formation';

  @override
  String get performSwapKeepNoRepeats => 'Sans répétition';

  @override
  String get performSwapKeepNoRepeatsSemantic =>
      'Sans répétition : pas déjà dans le programme de ce soir';

  @override
  String get performSwapFiguresHeader => 'Figures à conserver';

  @override
  String performSwapFigureInPhrase(String figure, String phrase) {
    return '$figure en $phrase';
  }

  @override
  String performSwapKeepFigureSemantic(String figure) {
    return 'Conserver $figure';
  }

  @override
  String performSwapSamePhrase(String phrase) {
    return 'Dans la même phrase ($phrase)';
  }

  @override
  String performSwapSamePhraseSemantic(String figure, String phrase) {
    return 'Conserver $figure dans la même phrase, $phrase';
  }

  @override
  String performSwapWithBefore(String figure) {
    return 'Avec ce qui la précède ($figure)';
  }

  @override
  String performSwapWithBeforeSemantic(String figure, String before) {
    return 'Conserver $figure juste après $before';
  }

  @override
  String get performSwapMoreFilters => 'Plus de filtres';

  @override
  String get performSwapKeepInPanels =>
      'Les autres choix de « Conserver » sont maintenant dans Filtres et Avancé.';

  @override
  String get performSwapEnglishNote =>
      'Pour les danses anglaises, la même formation et les précisions sur les figures ne sont pas encore proposées.';

  @override
  String get performSwapAlternatesHeading => 'Vos alternatives';

  @override
  String get performSwapResultsHeading => 'Danses correspondantes';

  @override
  String get performSwapRefused =>
      'Ce programme a été modifié sur un autre appareil : l’une de vos modifications n’a donc pas été enregistrée. Vérifiez le programme et refaites-la si vous le souhaitez toujours.';

  @override
  String get settingsPerformSwapTitle => 'Échanger une danse';

  @override
  String get settingsPerformSwapSubtitle =>
      'Choisissez quels choix de « Conserver » sont activés quand vous échangez une danse en mode Perform.';

  @override
  String get settingsPerformSwapTypeSubtitle =>
      'Proposé seulement dans un programme qui mélange les types, comme des contras et des danses anglaises.';

  @override
  String get settingsPerformSwapNewerVersion =>
      'Ces choix ont été enregistrés par une version plus récente de l’application. Cette version utilise ses choix de départ, tous activés, et n’écrasera pas les vôtres. Mettez l’application à jour pour les modifier.';

  @override
  String get settingsPerformSwapReadError =>
      'Vos choix pour « Échanger une danse » n’ont pas pu être lus et ne peuvent pas être modifiés pour l’instant. Fermez cet écran et réessayez.';

  @override
  String get collectionRepertoireMenuItem => 'Répertoire';

  @override
  String get repertoireTitle => 'Répertoire';

  @override
  String get repertoireLoadError => 'Impossible de calculer votre répertoire';

  @override
  String get repertoirePeriodLabel => 'Période';

  @override
  String get repertoirePeriodAllTime => 'Depuis toujours';

  @override
  String repertoirePeriodMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Les $count derniers mois',
      one: 'Le dernier mois',
      zero: 'Les $count derniers mois',
    );
    return '$_temp0';
  }

  @override
  String get repertoirePeriodSinceDate => 'Depuis une date…';

  @override
  String repertoirePeriodSince(String date) {
    return 'Depuis le $date';
  }

  @override
  String get repertoireTypeLabel => 'Type de danse';

  @override
  String get repertoireTypeAll => 'Tous les types';

  @override
  String repertoireSummary(int calls, int called, int total) {
    return 'Appels sur cette période : $calls. Danses appelées : $called sur $total.';
  }

  @override
  String get repertoireMostCalledHeader => 'Les plus appelées';

  @override
  String get repertoireLeastCalledHeader =>
      'Les moins appelées (parmi celles que vous avez appelées)';

  @override
  String get repertoireLeastCalledAllShown =>
      'Toutes les danses appelées sur cette période figurent déjà dans Les plus appelées.';

  @override
  String get repertoireNoCalls => 'Aucun appel compté sur cette période.';

  @override
  String repertoireDanceCalls(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'appelée $count fois',
      one: 'appelée une fois',
      zero: 'appelée $count fois',
    );
    return '$_temp0';
  }

  @override
  String repertoireDanceSemantics(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'appelée $count fois',
      one: 'appelée une fois',
      zero: 'appelée $count fois',
    );
    return '$title : $_temp0';
  }

  @override
  String get repertoireNeverCalledHeader => 'Jamais appelées';

  @override
  String get repertoireNeverCalledLabel => 'Jamais appelées';

  @override
  String repertoireOfDances(int count, int total) {
    return '$count sur $total danses';
  }

  @override
  String repertoireNeverCalledSemantics(int count, int total) {
    return 'Jamais appelées : $count sur $total danses';
  }

  @override
  String repertoireNeverCalledDanceSemantics(String title) {
    return '$title : jamais appelée';
  }

  @override
  String get repertoireNotCalledInPeriodLabel =>
      'Non appelées sur cette période';

  @override
  String repertoireNotCalledInPeriodSemantics(int count, int total) {
    return 'Non appelées sur cette période : $count sur $total danses';
  }

  @override
  String get repertoireFigureHeader => 'Fréquence des figures';

  @override
  String get repertoireNoFigures =>
      'Aucune de ces danses n’a de figures saisies.';

  @override
  String repertoireFigureValue(int dances, int total, int percent, int calls) {
    String _temp0 = intl.Intl.pluralLogic(
      calls,
      locale: localeName,
      other: '$calls appels',
      one: '$calls appel',
    );
    return 'dans $dances sur $total danses ($percent %) · $_temp0';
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
      other: '$calls appels',
      one: '$calls appel',
    );
    return '$move : dans $dances sur $total danses, $percent pour cent ; $_temp0 sur cette période';
  }

  @override
  String repertoireShowAll(int count) {
    return 'Tout afficher ($count)';
  }

  @override
  String get repertoireShowFewer => 'Afficher moins';

  @override
  String get repertoireAuthorsHeader => 'Auteurs dont vous appelez les danses';

  @override
  String repertoireAuthorsSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count auteurs appelés sur cette période.',
      one: '1 auteur appelé sur cette période.',
      zero: 'Aucun auteur appelé sur cette période.',
    );
    return '$_temp0';
  }

  @override
  String repertoireShareValue(int calls, int percent) {
    String _temp0 = intl.Intl.pluralLogic(
      calls,
      locale: localeName,
      other: '$calls appels',
      one: '$calls appel',
    );
    return '$_temp0 ($percent %)';
  }

  @override
  String repertoireShareSemantics(String label, int calls, int percent) {
    String _temp0 = intl.Intl.pluralLogic(
      calls,
      locale: localeName,
      other: '$calls appels',
      one: '$calls appel',
    );
    return '$label : $_temp0, $percent pour cent des appels sur cette période';
  }

  @override
  String get repertoireFormationHeader => 'Répartition des formations';

  @override
  String get repertoireVenuesHeader => 'Répétitions par lieu';

  @override
  String get repertoireNoRepeats =>
      'Aucune danse n’a été appelée plus d’une fois dans un même lieu sur cette période.';

  @override
  String get repertoireVenueUnnamed => 'Lieu sans nom';

  @override
  String repertoireVenueRepeats(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danses répétées',
      one: '$count danse répétée',
    );
    return '$_temp0';
  }

  @override
  String repertoireVenueSemantics(String venue, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danses appelées plus d’une fois',
      one: '$count danse appelée plus d’une fois',
    );
    return '$venue : $_temp0';
  }

  @override
  String get settingsExperimentalRepertoireHeader => 'Répertoire';

  @override
  String get settingsExperimentalShowRepertoireTitle => 'Répertoire';

  @override
  String get settingsExperimentalShowRepertoireSubtitle =>
      'Ajoute Répertoire au menu Plus d’actions de la Collection : vos danses les plus et les moins appelées, celles que vous n’avez jamais appelées, la fréquence des figures, les auteurs, les formations et les répétitions par lieu.';

  @override
  String get importSourceLabelCsv => 'votre propre tableur (CSV)';

  @override
  String get importCsvPickFile => 'Choisir un fichier CSV…';

  @override
  String get importSourceLabelTextDocument =>
      'votre propre fichier texte ou Markdown';

  @override
  String get importTextHint =>
      'Choisissez un fichier .txt ou .md. Commencez chaque danse par un intertitre (## Title), ou par son titre après une ligne vide. Mettez les détails sur des lignes « Label: value » (Formation: Improper) et une figure par ligne (A1 (8) Neighbor swing).';

  @override
  String get importTextPickFile => 'Choisir un fichier texte ou Markdown…';

  @override
  String get importTextMapTitle => 'Associer les étiquettes';

  @override
  String get importTextMapIntro =>
      'Choisissez ce que contient chaque étiquette du texte. Une étiquette qu’aucun champ ne prend est conservée dans les notes d’appel avec son nom ; choisissez Ignorer pour la laisser de côté. Rien n’est ajouté tant que vous n’avez pas vérifié et confirmé.';

  @override
  String get importTextDanceStartLabel => 'Chaque danse commence à';

  @override
  String importTextDanceStartHeading(String marks) {
    return 'Un intertitre $marks';
  }

  @override
  String get importTextDanceStartBlankLine => 'Un titre après une ligne vide';

  @override
  String get importTextTargetLabelledNotes => 'Notes d’appel, avec l’étiquette';

  @override
  String get importTextNotUtf8 =>
      'Ce fichier n’est pas enregistré en texte UTF-8, les lettres accentuées arriveraient donc mal. Enregistrez-le à nouveau en texte UTF-8 et choisissez ce fichier.';

  @override
  String importTextTooManyDances(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'Ce fichier contient plus de $limitString danses. Divisez-le en fichiers plus petits.';
  }

  @override
  String importTextLineTooLong(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'Une ligne de ce fichier dépasse $limitString caractères.';
  }

  @override
  String importTextDanceTooLong(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'Une danse de ce fichier dépasse $limitString caractères de figures, de notes ou d’un détail.';
  }

  @override
  String importTextTooManyLabels(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'Ce fichier utilise plus de $limitString étiquettes différentes.';
  }

  @override
  String get importCsvSaveAsHint =>
      'Dans votre tableur, choisissez Fichier ▸ Enregistrer sous (ou Télécharger) et « CSV UTF-8 », puis choisissez ce fichier ici.';

  @override
  String get importCsvMapTitle => 'Associer les colonnes';

  @override
  String get importCsvMapIntro =>
      'Choisissez ce que contient chaque colonne. Les colonnes sur « Ignorer » sont laissées de côté. Rien n’est ajouté avant que vous ne vérifiiez et confirmiez.';

  @override
  String get importCsvSeparatorLabel => 'Séparateur';

  @override
  String get importCsvSeparatorComma => 'Virgule (,)';

  @override
  String get importCsvSeparatorSemicolon => 'Point-virgule (;)';

  @override
  String get importCsvSeparatorTab => 'Tabulation';

  @override
  String get importCsvFirstRowHeader => 'La première ligne nomme les colonnes';

  @override
  String importCsvColumnFallback(int number) {
    return 'Colonne $number';
  }

  @override
  String get importCsvTargetIgnore => 'Ignorer';

  @override
  String importCsvTargetPhrase(String phrase) {
    return 'Figures, $phrase';
  }

  @override
  String importCsvTargetNewField(String type) {
    return 'Nouveau champ personnalisé ($type)';
  }

  @override
  String importCsvTargetExistingField(String name) {
    return 'Champ personnalisé : $name';
  }

  @override
  String get importCsvNeedsTitle =>
      'Choisissez la colonne qui contient le titre de chaque danse.';

  @override
  String get importCsvDefaultFormLabel =>
      'Type des danses qui ne le précisent pas';

  @override
  String get importCsvDefaultFormHint => 'Choisissez un type';

  @override
  String get importCsvNeedsDefaultForm =>
      'Choisissez le type des danses qui ne le précisent pas.';

  @override
  String get importCsvContinue => 'Continuer';

  @override
  String get importCsvPreviewHeading => 'Premières lignes';

  @override
  String get importCsvNotUtf8 =>
      'Ce fichier n’est pas enregistré en texte UTF-8 : les lettres accentuées arriveraient mal. Dans votre tableur, enregistrez-le de nouveau en « CSV UTF-8 » et choisissez ce fichier.';

  @override
  String get importCsvTooLarge =>
      'Ce fichier est trop volumineux pour être importé. Divisez-le en fichiers plus petits.';

  @override
  String importCsvTooManyRows(int limit) {
    return 'Ce fichier a plus de $limit lignes. Divisez-le en fichiers plus petits.';
  }

  @override
  String importCsvTooManyColumns(int limit) {
    return 'Une ligne de ce fichier a plus de $limit colonnes.';
  }

  @override
  String importCsvCellTooLong(int limit) {
    return 'Une cellule de ce fichier dépasse $limit caractères.';
  }

  @override
  String get importCsvUnterminatedQuote =>
      'Ce fichier contient une cellule entre guillemets qui ne se termine jamais : il ne peut pas être lu.';

  @override
  String importCsvLargeBatch(int count) {
    return 'Ce fichier a $count lignes. La vérification peut prendre un moment.';
  }

  @override
  String get importCsvNoRows =>
      'Ce fichier ne contient aucune ligne de danse, seulement les noms des colonnes.';

  @override
  String calendarImportUpdated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programmes mis à jour depuis votre calendrier.',
      one: '$count programme mis à jour depuis votre calendrier.',
    );
    return '$_temp0';
  }

  @override
  String get calendarImportReviewed =>
      'Calendrier vérifié. Rien n’a été ajouté ni modifié.';

  @override
  String calendarChangeDate(String before, String after) {
    return 'Date : $before → $after';
  }

  @override
  String calendarChangeTitle(String before, String after) {
    return 'Titre : $before → $after';
  }

  @override
  String calendarChangeTime(String before, String after) {
    return 'Heure : $before → $after';
  }

  @override
  String calendarChangeVenue(String before, String after) {
    return 'Lieu : $before → $after';
  }

  @override
  String get calendarImportUpdatedHeader => 'Mis à jour dans votre calendrier';

  @override
  String get calendarImportChangedHeader => 'Modifié dans votre calendrier';

  @override
  String get calendarImportChangedBody =>
      'Vous avez travaillé sur ces programmes : rien ne change sauf si vous cochez.';

  @override
  String get calendarImportFlaggedHeader =>
      'Annulé ou absent de votre calendrier';

  @override
  String get calendarImportFlaggedBody =>
      'Ces programmes restent tels quels et sont signalés. Archivez-les ou supprimez-les vous-même si vous n’en avez plus besoin.';

  @override
  String get calendarFlagCancelled => 'Annulé dans votre calendrier';

  @override
  String get calendarFlagMissing => 'N’est plus dans votre calendrier';

  @override
  String get calendarFlagOther => 'Signalé par votre calendrier';

  @override
  String get calendarFlagFieldLabel => 'Signalement du calendrier';

  @override
  String get calendarClearFlag => 'Retirer le signalement';

  @override
  String get calendarClearFlagError =>
      'Impossible de retirer le signalement du calendrier. Réessayez.';

  @override
  String get calendarOnStartupTitle =>
      'Importer le calendrier au démarrage de l’application';

  @override
  String get calendarOnStartupSubtitle =>
      'Désactivé par défaut. Activé, l’application lit votre calendrier une fois à chaque démarrage, sans rien signaler en cas d’échec.';

  @override
  String get calendarStartupModeTitle => 'Au démarrage';

  @override
  String get calendarStartupModeReport => 'Signaler les nouveaux événements';

  @override
  String get calendarStartupModeAdd => 'Les ajouter comme brouillons';

  @override
  String get calendarStartupModeReportSubtitle =>
      'Signale les nouveaux événements ; rien n’est ajouté avant que vous ne les examiniez.';

  @override
  String get calendarStartupModeAddSubtitle =>
      'Ajoute les nouveaux événements comme programmes brouillons, avec Annuler. Les événements modifiés ou annulés sont seulement signalés.';

  @override
  String calendarLastResultFailed(String when) {
    return 'Calendrier injoignable au démarrage ($when)';
  }

  @override
  String calendarLastResultAdded(String when, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count brouillons ajoutés',
      one: '$count brouillon ajouté',
    );
    return 'Vérifié au démarrage le $when : $_temp0';
  }

  @override
  String calendarLastResultNew(String when, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nouveaux événements',
      one: '1 nouvel événement',
      zero: 'aucun nouvel événement',
    );
    return 'Vérifié au démarrage le $when : $_temp0';
  }

  @override
  String calendarStartupFailureNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Le calendrier était injoignable lors des $count derniers démarrages de l’application.',
    );
    return '$_temp0';
  }

  @override
  String get calendarStartupFailureHint =>
      'Vérifiez l’adresse du calendrier ou votre connexion.';

  @override
  String calendarStartupNewEvents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nouveaux événements dans votre calendrier.',
      one: '$count nouvel événement dans votre calendrier.',
    );
    return '$_temp0';
  }

  @override
  String calendarStartupChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count modifications vous attendent.',
      one: '$count modification vous attend.',
    );
    return '$_temp0';
  }

  @override
  String get calendarStartupShow => 'Afficher';

  @override
  String get calendarStartupReview => 'Examiner';

  @override
  String calendarLastResultError(String when) {
    return 'Impossible d’importer depuis le calendrier au démarrage ($when)';
  }

  @override
  String get savedSearchSaveThis => 'Enregistrer cette recherche…';

  @override
  String savedSearchUpdate(String name) {
    return 'Mettre à jour « $name »';
  }

  @override
  String savedSearchRename(String name) {
    return 'Renommer « $name »…';
  }

  @override
  String savedSearchDelete(String name) {
    return 'Supprimer « $name »';
  }

  @override
  String get savedSearchNeedsAttention => 'À vérifier';

  @override
  String get savedSearchUnreadableItem =>
      'Une recherche enregistrée impossible à ouvrir';

  @override
  String get savedSearchUnreadableTitle =>
      'Impossible d’ouvrir cette recherche enregistrée';

  @override
  String get savedSearchUnreadableBody =>
      'Elle a été enregistrée par une version plus récente de l’application, ou elle est endommagée ; elle n’est donc pas utilisée. Vous pouvez la supprimer, et annuler cette suppression.';

  @override
  String get savedSearchSaveDialogTitle => 'Enregistrer cette recherche';

  @override
  String get savedSearchRenameDialogTitle =>
      'Renommer la recherche enregistrée';

  @override
  String get savedSearchNameLabel => 'Nom';

  @override
  String savedSearchWindowNotCalled(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Pas appelée au cours des $count derniers mois',
      one: 'Pas appelée au cours du dernier mois',
      zero: 'Pas appelée au cours des $count derniers mois',
    );
    return '$_temp0';
  }

  @override
  String savedSearchWindowCalled(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Appelée au cours des $count derniers mois',
      one: 'Appelée au cours du dernier mois',
      zero: 'Appelée au cours des $count derniers mois',
    );
    return '$_temp0';
  }

  @override
  String savedSearchWindowInert(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Période d’historique conservée : les $count derniers mois',
      one: 'Période d’historique conservée : le dernier mois',
      zero: 'Période d’historique conservée : les $count derniers mois',
    );
    return '$_temp0';
  }

  @override
  String get savedSearchTooLargeTitle => 'Recherche trop grande';

  @override
  String get savedSearchTooLargeBody =>
      'Cette recherche a trop de filtres ou de lignes pour être enregistrée. Retirez-en quelques-uns, puis enregistrez-la à nouveau.';

  @override
  String get savedSearchLimitTitle => 'Trop de recherches enregistrées';

  @override
  String savedSearchLimitBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Vous pouvez garder jusqu’à $count recherches enregistrées. Supprimez-en une pour en enregistrer une autre.',
      one:
          'Vous pouvez garder $count recherche enregistrée. Supprimez-la pour en enregistrer une autre.',
    );
    return '$_temp0';
  }

  @override
  String get savedSearchNameRefused =>
      'Ce nom ne peut pas être utilisé. Essayez-en un autre.';

  @override
  String get savedSearchFailed =>
      'Impossible de faire cela avec vos recherches enregistrées. Réessayez.';

  @override
  String savedSearchSavedSnack(String name) {
    return '« $name » enregistrée';
  }

  @override
  String savedSearchUpdatedSnack(String name) {
    return '« $name » mise à jour';
  }

  @override
  String savedSearchDeletedSnack(String name) {
    return '« $name » supprimée';
  }

  @override
  String savedSearchInUseTitle(String name) {
    return 'Impossible de supprimer « $name »';
  }

  @override
  String get savedSearchInUseBody =>
      'Elle est encore utilisée par ces éléments. Modifiez-les ou retirez-les d’abord, puis supprimez-la.';

  @override
  String savedSearchNoticeTitle(String name) {
    return '« $name » utilise des éléments qui n’existent plus :';
  }

  @override
  String get savedSearchNoticeRest =>
      'Le reste de la recherche est affiché. Retirez vous-même ces éléments pour la mettre à jour.';

  @override
  String get savedSearchNoticeFieldSkipped =>
      'Un filtre sur un champ personnalisé supprimé est ignoré dans les résultats.';

  @override
  String get savedSearchNoticeClose => 'Fermer l’avis';

  @override
  String savedSearchMissingTag(String name) {
    return 'Le tag $name, qui a été supprimé';
  }

  @override
  String get savedSearchMissingTagUnnamed => 'Un tag qui a été supprimé';

  @override
  String savedSearchMissingAuthor(String name) {
    return 'L’auteur $name, qui a été supprimé';
  }

  @override
  String get savedSearchMissingAuthorUnnamed => 'Un auteur qui a été supprimé';

  @override
  String savedSearchMissingSource(String name) {
    return 'La source $name, qui a été supprimée';
  }

  @override
  String get savedSearchMissingSourceUnnamed =>
      'Une source qui a été supprimée';

  @override
  String savedSearchMissingLevel(String name) {
    return 'Le niveau $name, qui a été supprimé';
  }

  @override
  String get savedSearchMissingLevelUnnamed => 'Un niveau qui a été supprimé';

  @override
  String savedSearchMissingVenue(String name) {
    return 'Le lieu $name, qui a été supprimé';
  }

  @override
  String get savedSearchMissingVenueUnnamed => 'Un lieu qui a été supprimé';

  @override
  String savedSearchMissingField(String name) {
    return 'Le champ personnalisé $name, qui a été supprimé';
  }

  @override
  String get savedSearchMissingFieldUnnamed =>
      'Un champ personnalisé qui a été supprimé';

  @override
  String savedSearchMissingFieldType(String name) {
    return 'Le champ personnalisé $name, dont le type a changé';
  }

  @override
  String savedSearchMissingFieldChoice(String choice, String name) {
    return 'Le choix $choice de $name, qui a été retiré';
  }

  @override
  String get savedSearchMissingFigureDetail =>
      'Un détail de figure dans Avancé qui ne peut pas être affiché';

  @override
  String get savedSearchMissingUserFigure =>
      'Une de vos propres figures, qui a été supprimée';

  @override
  String get savedSearchMissingInvalid =>
      'Quelque chose que cette version ne peut pas lire';

  @override
  String savedSearchSearchFor(String text) {
    return 'Rechercher « $text »';
  }

  @override
  String savedSearchHighlightedRow(String name, int index, int count) {
    return '$name, $index sur $count';
  }

  @override
  String get savedSearchSaveAsNewSearch =>
      'Enregistrer comme nouvelle recherche…';

  @override
  String get settingsCollectionTitle => 'Collection';

  @override
  String get settingsSavedSearchesHeader => 'Recherches enregistrées';

  @override
  String get settingsSavedSearchesLoadError =>
      'Impossible de charger vos recherches enregistrées. Rien n’a été modifié. Réessayez.';

  @override
  String get settingsSavedSearchesEmpty =>
      'Aucune recherche enregistrée pour l’instant. Enregistrez-en une depuis la collection : préparez une recherche, puis choisissez Enregistrer cette recherche… dans le menu Plus d’actions.';

  @override
  String settingsSavedSearchRenameTooltip(String name) {
    return 'Renommer « $name »';
  }

  @override
  String settingsSavedSearchDeleteTooltip(String name) {
    return 'Supprimer « $name »';
  }

  @override
  String savedSearchGone(String name) {
    return '« $name » a été supprimée, ici ou sur un autre appareil ; rien n’a donc été modifié.';
  }

  @override
  String get settingsExperimentalEventRulesHeader => 'Règles de soirée';

  @override
  String get settingsExperimentalEventRulesTitle =>
      'Vérifier les programmes selon vos règles';

  @override
  String get settingsExperimentalEventRulesSubtitle =>
      'Ajoutez des règles à un programme, par exemple pas deux danses Becket à la suite, et l’éditeur vous avertit quand le programme en enfreint une. Les avertissements ne vous empêchent jamais d’enregistrer ni d’appeler.';

  @override
  String get settingsEventRulesCheckPerformSwapTitle =>
      'Vérifier Échanger cette danse en mode Perform';

  @override
  String get settingsEventRulesCheckPerformSwapSubtitle =>
      'Quand vous échangez une danse en mode Perform, marque chaque danse qui enfreindrait une des règles du programme et la place en dernier. Rien n’est écarté.';

  @override
  String get eventRulesManageTitle => 'Gérer les règles';

  @override
  String get eventRulesManageSubtitle =>
      'Afficher, ajouter, modifier, réorganiser et supprimer vos règles.';

  @override
  String get eventRulesEmptyTitle => 'Aucune règle pour l’instant';

  @override
  String get eventRulesEmptyBody =>
      'Une règle utilise l’une de vos recherches enregistrées pour dire de quelles danses elle parle. Choisissez Nouvelle règle… pour en ajouter une.';

  @override
  String get eventRulesLoadError =>
      'Impossible de charger vos règles. Rien n’a été modifié. Réessayez.';

  @override
  String get eventRuleDeleteFailed =>
      'Impossible de supprimer la règle. Réessayez.';

  @override
  String get eventRuleMoveFailed =>
      'Impossible de déplacer la règle. Réessayez.';

  @override
  String get eventRulesNewRule => 'Nouvelle règle…';

  @override
  String get eventRuleEditorNewTitle => 'Nouvelle règle';

  @override
  String get eventRuleEditorEditTitle => 'Modifier la règle';

  @override
  String get eventRuleSearchLabel => 'Quelles danses';

  @override
  String get eventRuleNoSavedSearches =>
      'Enregistrez d’abord une recherche dans la Collection : une règle utilise une recherche enregistrée pour dire de quelles danses elle parle.';

  @override
  String get eventRuleSavedSearchGone =>
      'Cette recherche enregistrée vient d’être supprimée : la règle n’a donc pas été enregistrée. Choisissez-en une autre.';

  @override
  String get eventRuleSaveFailed =>
      'Impossible d’enregistrer la règle. Réessayez.';

  @override
  String eventRuleSaveLimit(int max) {
    return 'Cet appareil contient $max règles, le maximum possible. Supprimez-en une pour en ajouter une autre.';
  }

  @override
  String get eventRuleSearchesUnreadable =>
      'Vos recherches enregistrées ne peuvent pas être lues pour le moment ; aucune ne peut donc être choisie ici.';

  @override
  String get eventRuleQuantifierLabel => 'Combien';

  @override
  String get eventRuleQuantifierAtMost => 'Au plus';

  @override
  String get eventRuleQuantifierAtLeast => 'Au moins';

  @override
  String get eventRuleQuantifierNone => 'Aucune';

  @override
  String get eventRuleCountLabel => 'Nombre de danses';

  @override
  String eventRuleCountInvalid(int max) {
    return 'Saisissez un nombre entier de 1 à $max.';
  }

  @override
  String get eventRuleCountOnlyOne => 'Saisissez 1, le seul nombre permis ici.';

  @override
  String get eventRuleScopeLabel => 'Où';

  @override
  String get eventRuleScopeWholeProgram => 'Tout le programme';

  @override
  String get eventRuleScopeBeforeFirstBreak => 'Avant la première pause';

  @override
  String get eventRuleScopeAfterFirstBreak => 'Après la première pause';

  @override
  String get eventRuleScopeNeighbouring => 'Deux danses voisines quelconques';

  @override
  String get eventRuleNicknameLabel => 'Surnom (facultatif)';

  @override
  String get eventRuleNicknameHelp =>
      'Affiché au-dessus de la phrase de la règle, et trouvé par la recherche du sélecteur de règles.';

  @override
  String eventRuleSpokenTitle(String nickname, String sentence) {
    return '$nickname ($sentence)';
  }

  @override
  String get eventRulesOrderTitle => 'Ordre des règles';

  @override
  String get eventRulesOrderManual => 'Mon ordre';

  @override
  String get eventRulesOrderManualSubtitle =>
      'Le sélecteur de règles affiche vos règles dans l’ordre que vous leur avez donné dans Gérer les règles.';

  @override
  String get eventRulesOrderMostUsed => 'Les plus utilisées';

  @override
  String get eventRulesOrderMostUsedSubtitle =>
      'Le sélecteur de règles affiche d’abord les règles que vos programmes utilisent le plus, sans compter les programmes dans Récemment supprimées.';

  @override
  String eventRulesDragToReorder(String rule) {
    return 'Faire glisser pour réorganiser $rule';
  }

  @override
  String eventRuleSentenceAtMostWhole(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Au plus $count danses correspondant à « $search » dans tout le programme',
      one:
          'Au plus $count danse correspondant à « $search » dans tout le programme',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtMostBefore(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Au plus $count danses correspondant à « $search » avant la première pause',
      one:
          'Au plus $count danse correspondant à « $search » avant la première pause',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtMostAfter(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Au plus $count danses correspondant à « $search » après la première pause',
      one:
          'Au plus $count danse correspondant à « $search » après la première pause',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtMostNeighbouring(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Au plus $count danses correspondant à « $search » parmi deux danses voisines quelconques',
      one:
          'Au plus $count danse correspondant à « $search » parmi deux danses voisines quelconques',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtLeastWhole(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Au moins $count danses correspondant à « $search » dans tout le programme',
      one:
          'Au moins $count danse correspondant à « $search » dans tout le programme',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtLeastBefore(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Au moins $count danses correspondant à « $search » avant la première pause',
      one:
          'Au moins $count danse correspondant à « $search » avant la première pause',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtLeastAfter(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Au moins $count danses correspondant à « $search » après la première pause',
      one:
          'Au moins $count danse correspondant à « $search » après la première pause',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtLeastNeighbouring(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Au moins $count danses correspondant à « $search » parmi deux danses voisines quelconques',
      one:
          'Au moins $count danse correspondant à « $search » parmi deux danses voisines quelconques',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceNoneWhole(String search) {
    return 'Aucune danse correspondant à « $search » dans tout le programme';
  }

  @override
  String eventRuleSentenceNoneBefore(String search) {
    return 'Aucune danse correspondant à « $search » avant la première pause';
  }

  @override
  String eventRuleSentenceNoneAfter(String search) {
    return 'Aucune danse correspondant à « $search » après la première pause';
  }

  @override
  String eventRuleSentenceNoneNeighbouring(String search) {
    return 'Aucune danse correspondant à « $search » parmi deux danses voisines quelconques';
  }

  @override
  String get eventRuleSentenceUnreadable =>
      'Une règle d’une version plus récente de l’application';

  @override
  String get eventRuleSearchUnknown => '…';

  @override
  String get eventRuleAttentionUnreadable =>
      'Créée par une version plus récente de l’application ; elle n’est donc pas vérifiée.';

  @override
  String get eventRuleAttentionSearchGone =>
      'Sa recherche enregistrée a été supprimée ou ne peut pas être lue ; elle n’est donc pas vérifiée.';

  @override
  String get eventRuleAttentionUnresolvable =>
      'Sa recherche enregistrée utilise des éléments qui n’existent plus ; elle n’est donc pas vérifiée :';

  @override
  String programsRulesButton(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Règles ($count)',
      zero: 'Règles',
    );
    return '$_temp0';
  }

  @override
  String get programsRulesLabel => 'Règles';

  @override
  String get programsRulesPickerTitle => 'Règles de ce programme';

  @override
  String get programsRulesPickerEmpty => 'Vous n’avez encore aucune règle.';

  @override
  String get programsRulesPickerSearchHint => 'Rechercher une règle';

  @override
  String get programsRulesPickerSearchClear => 'Effacer la recherche';

  @override
  String programsRulesPickerNoMatches(String query) {
    return 'Aucune règle ne correspond à « $query ».';
  }

  @override
  String programsRulesPickerNewNamed(String nickname) {
    return 'Nouvelle règle « $nickname »…';
  }

  @override
  String programsRulesStripBroken(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count règles non respectées',
      one: '$count règle non respectée',
    );
    return '$_temp0';
  }

  @override
  String programsRulesStripAttention(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count règles à vérifier',
      one: '$count règle à vérifier',
    );
    return '$_temp0';
  }

  @override
  String programsRuleBreachMatching(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danses correspondantes',
      one: '1 danse correspondante',
      zero: 'Aucune danse correspondante',
    );
    return '$_temp0';
  }

  @override
  String programsRuleBreachPairs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count paires de danses voisines',
      one: '$count paire de danses voisines',
    );
    return '$_temp0';
  }

  @override
  String programsRuleBreachDances(String titles) {
    return 'Danses : $titles';
  }

  @override
  String programsRuleBreachIfCalled(String title) {
    return 'Si vous appelez $title';
  }

  @override
  String get programsSlotRuleMarker => 'Enfreint une règle';

  @override
  String get programsSlotRuleMarkerAlternate =>
      'Enfreint une règle si elle est appelée';

  @override
  String programsSlotRuleMarkerSemantic(int count, String rules) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Enfreint $count règles : $rules',
      one: 'Enfreint la règle : $rules',
      zero: 'Enfreint $count règles : $rules',
    );
    return '$_temp0';
  }

  @override
  String programsSlotRuleMarkerAlternateSemantic(int count, String rules) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Enfreint $count règles si elle est appelée : $rules',
      one: 'Enfreint la règle si elle est appelée : $rules',
      zero: 'Enfreint $count règles si elle est appelée : $rules',
    );
    return '$_temp0';
  }

  @override
  String get savedSearchInUseRulesOff =>
      'Les règles de soirée sont désactivées, mais Gérer les règles permet de modifier vos règles dès maintenant. Pour vérifier les programmes selon elles, activez « Vérifier les programmes selon vos règles » dans Paramètres ▸ Expérimental ▸ Règles de soirée.';

  @override
  String programsRulesPickerFull(int max) {
    return 'Ce programme utilise $max règles, le maximum possible. Décochez-en une pour en ajouter une autre.';
  }

  @override
  String get programTemplateRulesLabel => 'Règles';

  @override
  String get programTemplateRulesNone => 'Aucune';

  @override
  String programTemplateDuplicateSearchGone(String label) {
    return 'Impossible de dupliquer : la recherche enregistrée de la règle de créneau « $label » a été supprimée. Modifiez ou retirez cette règle, puis réessayez.';
  }

  @override
  String get programTemplateSlotRuleNotSavedSearchGone =>
      'Cette recherche enregistrée vient d’être supprimée : la règle de créneau n’a donc pas été enregistrée.';

  @override
  String get programTemplateRulesHelp =>
      'Ajoutées à chaque nouveau programme créé à partir de ce modèle.';

  @override
  String programTemplateRuleRemoved(String rule) {
    return 'Supprimée : $rule';
  }

  @override
  String get programTemplateRuleRemovedUnknown =>
      'Une règle absente de cet appareil';

  @override
  String get programTemplateRulesPickerTitle => 'Règles de ce modèle';

  @override
  String programTemplateRulesPickerFull(int max) {
    return 'Ce modèle utilise $max règles, le maximum possible. Décochez-en une pour en ajouter une autre.';
  }

  @override
  String programsRulesPickerNotHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count règles absentes de cet appareil',
      one: '$count règle absente de cet appareil',
    );
    return '$_temp0';
  }

  @override
  String get programsRulesPickerNotHereHelp =>
      'Ajoutées sur un autre appareil et encore en chemin, ou disparues pour de bon. Retirer les enlève de ce programme.';

  @override
  String get programTemplateRulesPickerNotHereHelp =>
      'Ajoutées sur un autre appareil et encore en chemin, ou disparues pour de bon. Retirer les enlève de ce modèle.';

  @override
  String get programsRulesPickerUnreadable =>
      'Vos règles ne peuvent pas être lues pour le moment.';

  @override
  String get programsRulesChangeFailed =>
      'Impossible de modifier les règles de ce programme. Réessayez.';

  @override
  String get eventRuleCountNeighbouringHelp =>
      'Deux danses voisines comptent au plus 2 danses correspondantes.';

  @override
  String settingsSyncNoticeCountEventRule(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count règles de soirée',
      one: '$count règle de soirée',
    );
    return '$_temp0';
  }

  @override
  String get syncReviewKindEventRule => 'Règle de soirée';

  @override
  String get danceEditorFigureNeedsValues =>
      'Remplissez chaque champ de cette figure avant d’enregistrer.';

  @override
  String get danceEditorSaveNeedsFigureValues =>
      'Certaines figures ont encore des champs vides. Remplissez-les pour enregistrer.';

  @override
  String get programTemplateAddSlotRule => 'Ajouter une règle de créneau';

  @override
  String get programTemplateSlotRuleBadge => 'Règle de créneau';

  @override
  String programTemplateSlotEditTooltip(int position, String name) {
    return 'Créneau $position, $name : modifier';
  }

  @override
  String programTemplateSlotDeleteTooltip(int position, String name) {
    return 'Créneau $position, $name : supprimer';
  }

  @override
  String programTemplateSlotMoveUpTooltip(int position, String name) {
    return 'Créneau $position, $name : déplacer vers le haut';
  }

  @override
  String programTemplateSlotMoveDownTooltip(int position, String name) {
    return 'Créneau $position, $name : déplacer vers le bas';
  }

  @override
  String programTemplateSlotRuleSubtitle(String name) {
    return 'Rempli à partir de la recherche enregistrée « $name »';
  }

  @override
  String get programTemplateSlotRuleSearchGone =>
      'Sa recherche enregistrée a été supprimée';

  @override
  String get programTemplateSlotRuleDialogTitle =>
      'Ajouter une règle de créneau';

  @override
  String get programTemplateSlotRuleDialogBody =>
      'Décrivez un type de danse au lieu d’en nommer une. Un programme créé à partir de ce modèle l’affiche comme un espace réservé, que vous remplissez à partir de la recherche enregistrée.';

  @override
  String get programTemplateSlotRuleLabel => 'Libellé';

  @override
  String get programTemplateSlotRuleLabelHint => 'Ouverture improper facile';

  @override
  String get programTemplateSlotRuleSearch => 'Recherche enregistrée';

  @override
  String get programTemplateSlotRuleNoSearches =>
      'Une règle de créneau utilise une recherche enregistrée. Enregistrez d’abord une recherche dans Collection, puis choisissez-la ici.';

  @override
  String get programsPlaceholderSubtitle => 'Espace réservé';

  @override
  String get programsFillPlaceholderButton => 'Remplir';

  @override
  String programsFillPlaceholderSemantics(String label) {
    return 'Remplir « $label » avec une danse';
  }

  @override
  String programsFillSheetTitle(String label) {
    return 'Remplir « $label »';
  }

  @override
  String programsFillSearchGone(String label) {
    return 'La recherche enregistrée de « $label » a été supprimée ; toutes les danses sont donc affichées.';
  }

  @override
  String programsFillSearchUnresolvable(String label, String name) {
    return '« $label » ne peut pas utiliser sa recherche enregistrée « $name », qui utilise des éléments qui n’existent plus ; toutes les danses sont donc affichées :';
  }

  @override
  String savedSearchUsedBySlotRule(String rule, String template) {
    return 'La règle de créneau « $rule » du modèle $template';
  }

  @override
  String get programTemplateSlotRuleSearchUnreadable =>
      'Sa recherche enregistrée ne peut pas être ouverte';

  @override
  String get programTemplateSlotRuleEditTitle => 'Modifier la règle de créneau';

  @override
  String get programTemplateSlotRuleLabelBreak =>
      '« Break » marque une pause dans le programme ; une règle de créneau ne peut donc pas l’utiliser comme libellé.';

  @override
  String programsFillSearchUnreadable(String label) {
    return 'La recherche enregistrée de « $label » ne peut pas être ouverte : elle a été enregistrée par une version plus récente de l’application, ou elle est endommagée. Toutes les danses sont affichées.';
  }

  @override
  String get settingsExperimentalSeriesHeader => 'Week-ends et séries';

  @override
  String get settingsExperimentalSeriesTitle =>
      'Vérifier plusieurs programmes ensemble';

  @override
  String get settingsExperimentalSeriesSubtitle =>
      'Dans la liste des programmes, choisissez Sélectionner des programmes dans Plus d’actions, sélectionnez-en deux ou plus, et voyez une seule matrice pour tous et les danses qui s’y répètent. Rien de nouveau n’est enregistré.';

  @override
  String get programsSelectPrograms => 'Sélectionner des programmes';

  @override
  String programsSelectProgramLabel(String title) {
    return 'Sélectionner $title';
  }

  @override
  String get programsCombinedView => 'Vue combinée';

  @override
  String get programsCombinedViewNeedsTwo =>
      'Sélectionnez au moins deux programmes';

  @override
  String get programsCombinedRepeatsTab => 'Répétitions';

  @override
  String get programsCombinedLoadError =>
      'Impossible de charger ces programmes. Rien n’a été modifié. Réessayez.';

  @override
  String get programsCombinedGoneTitle => 'Ces programmes n’existent plus';

  @override
  String get programsCombinedGoneBody =>
      'Les programmes sélectionnés ont été supprimés. Revenez à la liste des programmes pour en choisir d’autres.';

  @override
  String programsCombinedBlockLabel(String title, String date) {
    return '$title · $date';
  }

  @override
  String programsCombinedRowInProgram(String title, String program) {
    return '$title, dans $program';
  }

  @override
  String get programsCombinedPdfTitle => 'Matrice combinée';

  @override
  String get programsCombinedRepeatsEmptyTitle => 'Aucune danse répétée';

  @override
  String get programsCombinedRepeatsEmptyBody =>
      'Aucune danse n’apparaît dans plus d’un de ces programmes.';

  @override
  String programsCombinedRepeatsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danses apparaissent dans plus d’un programme',
      one: '$count danse apparaît dans plus d’un programme',
    );
    return '$_temp0';
  }

  @override
  String programsCombinedRepeatProgramCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Dans $count programmes',
      one: 'Dans $count programme',
    );
    return '$_temp0';
  }

  @override
  String get programsCombinedRepeatAlternateChip =>
      'Seulement alternative dans certains';

  @override
  String programsCombinedRepeatUse(String program, String position) {
    return '$program : $position';
  }

  @override
  String programsCombinedPositionDance(int number) {
    return 'danse $number';
  }

  @override
  String programsCombinedPositionAlternateFor(int number) {
    return 'alternative pour la danse $number';
  }

  @override
  String get programsCombinedPositionAlternate => 'alternative';

  @override
  String get programsCombinedRepeatAlternateEverywhereChip =>
      'Seulement alternative';

  @override
  String get danceCheckTooltip =>
      'Vérification de la chorégraphie (expérimentale)';

  @override
  String get danceCheckRunning => 'Vérification de la chorégraphie…';

  @override
  String get danceCheckWorks => 'Vérifiée';

  @override
  String get danceCheckWorksIfProgressionAssumed =>
      'Vérifiée, progression supposée';

  @override
  String get danceCheckDoesNotProgress => 'Ne progresse pas';

  @override
  String get danceCheckFigureDidNotFit => 'Une figure ne convenait pas';

  @override
  String get danceCheckCannotCheckYet => 'Pas encore vérifiable';

  @override
  String get danceCheckWorksBody =>
      'Chaque figure peut être dansée depuis la place des danseurs, et la ligne progresse comme la danse l’indique.';

  @override
  String get danceCheckWorksIfProgressionAssumedBody =>
      'Chaque figure peut être dansée, et la ligne progresse si la danse progresse là où la vérification l’a supposé.';

  @override
  String get danceCheckAssumedNote =>
      'La danse n’indique pas où elle progresse, donc la vérification a supposé que c’est ici :';

  @override
  String get danceCheckAssumedHint =>
      'Si la danse progresse ailleurs, marquez cette figure comme progression en modifiant la danse.';

  @override
  String get danceCheckDoesNotProgressBody =>
      'Chaque figure peut être dansée, mais les danseurs ne finissent pas là où la progression de la danse l’indique.';

  @override
  String get danceCheckFigureDidNotFitBody =>
      'Cette figure n’a pas pu être dansée depuis la place des danseurs :';

  @override
  String get danceCheckNoFigurePerformsProgression =>
      'Aucune figure n’effectue la progression décrite par la danse.';

  @override
  String get danceCheckFreeTextBody =>
      'Une figure est écrite en texte libre, que la vérification ne sait pas lire.';

  @override
  String get danceCheckFreeTextFigureBody =>
      'Cette figure est, en tout ou en partie, du texte libre, que la vérification ne sait pas lire :';

  @override
  String get danceCheckNoFiguresBody =>
      'Cette danse n’a aucune figure à vérifier.';

  @override
  String get danceCheckNotYetFigureBody =>
      'La vérification ne gère pas encore cette figure, ou l’une de ses options :';

  @override
  String get danceCheckNotYetDanceBody =>
      'La vérification ne gère pas encore l’une des figures de cette danse, sa formation ou sa progression.';

  @override
  String danceCheckProgressionNoneBody(String progression) {
    return 'La progression de cette danse est « $progression », et la vérification ne gère que les danses qui progressent.';
  }

  @override
  String get danceCheckUnreadableBody => 'Les figures n’ont pas pu être lues.';

  @override
  String get danceCheckInternalErrorBody =>
      'La vérification a rencontré un problème qui lui est propre avec cette danse.';

  @override
  String get danceCheckExperimentalNote =>
      'Cette vérification est expérimentale. Elle danse les figures dans l’ordre et rapporte ce qu’elle a trouvé, sans juger la danse : elle ne connaît peut-être pas encore la lecture habituelle de chaque figure.';

  @override
  String danceCheckFigureInPart(String part, String figure) {
    return '$part : $figure';
  }

  @override
  String danceCheckFigureNumbered(int number, String figure) {
    return 'Figure $number : $figure';
  }

  @override
  String get settingsExperimentalCheckChoreographyHeader =>
      'Validation de la danse';

  @override
  String get settingsExperimentalCheckChoreographyTitle =>
      'Vérifier la chorégraphie';

  @override
  String get settingsExperimentalCheckChoreographySubtitle =>
      'Indique dans les détails d’une danse contra et dans l’éditeur si ses figures peuvent être dansées dans l’ordre et font progresser la ligne. Ce que la vérification signale peut être une lacune de la vérification, non de la danse.';

  @override
  String get danceCheckFigureDidNotFitUnnamedBody =>
      'Une figure n’a pas pu être dansée depuis la place des danseurs.';

  @override
  String get danceCheckAssumedUnnamedNote =>
      'La danse n’indique pas où elle progresse, donc la vérification a supposé un endroit.';

  @override
  String get danceCheckNoProgressionBody =>
      'La danse n’indique pas quelle figure est sa progression, donc la vérification ne peut pas savoir où la ligne doit arriver.';

  @override
  String get danceCheckNoProgressionHint =>
      'Marquez la figure où la danse progresse en modifiant la danse, et la vérification pourra s’exécuter.';
}
