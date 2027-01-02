// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Danish (`da`).
class AppLocalizationsDa extends AppLocalizations {
  AppLocalizationsDa([String locale = 'da']) : super(locale);

  @override
  String get appTitle => 'Caller\'s Compendium';

  @override
  String get danceEditorAddedMeanwhileAnnouncement =>
      'Et meanwhile-element blev tilføjet.';

  @override
  String get danceEditorAddedModifierAnnouncement =>
      'Et modifikatorelement blev tilføjet.';

  @override
  String get danceEditorAddedSequenceAnnouncement =>
      'Et sekvenselement blev tilføjet.';

  @override
  String get navCollection => 'Samling';

  @override
  String get settingsDefaultsMeanwhileTitle => 'Meanwhile-standarder';

  @override
  String get settingsDefaultsMeanwhileSubtitle =>
      'De sidefigurer, der indsættes, når du tilføjer et meanwhile-element. Ryd listen for to tomme sider; én konfigureret side får en tom ledsagerside. Du kan redigere elementet efter indsættelsen.';

  @override
  String get settingsDefaultsModifierTitle => 'Modifikatorstandarder';

  @override
  String get settingsDefaultsModifierSubtitle =>
      'De figurer, der indsættes, når du tilføjer et modifikatorelement. Ryd listen for to tomme figurer; én konfigureret figur får én tom ledsager.';

  @override
  String get navPrograms => 'Programmer';

  @override
  String get navSettings => 'Indstillinger';

  @override
  String get navGlossary => 'Ordliste';

  @override
  String get navGuide => 'Vejledning';

  @override
  String get navGuideTooltip => 'Brugervejledning';

  @override
  String get navSearch => 'Søg';

  @override
  String navSearchTooltip(String hint) {
    return 'Søg ($hint)';
  }

  @override
  String get menuFile => 'Arkiv';

  @override
  String get menuNewDance => 'Ny dans';

  @override
  String get menuImportDances => 'Importér danse…';

  @override
  String get menuClose => 'Luk';

  @override
  String get menuSettings => 'Indstillinger…';

  @override
  String get menuView => 'Oversigt';

  @override
  String get menuWindow => 'Vindue';

  @override
  String get menuHelp => 'Hjælp';

  @override
  String get menuUserGuide => 'Brugervejledning';

  @override
  String get appBootstrapPreparing => 'Forbereder dit bibliotek';

  @override
  String get appBootstrapRebuildingIndex => 'Genopbygger søgeindeks';

  @override
  String appBootstrapRebuildingIndexProgress(int percent) {
    return 'Genopbygger søgeindeks… $percent %';
  }

  @override
  String get appBootstrapError =>
      'Kunne ikke forberede dit bibliotek. Prøv igen.';

  @override
  String get appBootstrapCopyDetails => 'Kopiér detaljer';

  @override
  String get appBootstrapCopiedDetails => 'Kopieret';

  @override
  String get appBootstrapLogHint =>
      'Detaljer blev også skrevet til diagnostikloggen i appens supportmappe.';

  @override
  String get appBootstrapReleasesLink => 'Åbn Releases-siden';

  @override
  String get appBootstrapBugReportLink => 'Rapportér en fejl';

  @override
  String appBootstrapEmailLink(String address) {
    return 'Send e-mail til $address';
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

    return 'Dine data bruger lagringsformat $fileVersionString. Denne version af appen kan læse op til format $appVersionString.';
  }

  @override
  String get migrationDowngradeMessage =>
      'Disse data blev oprettet med en nyere version af Caller\'s Compendium. Opdater appen, og åbn den derefter igen.';

  @override
  String get migrationRelocationBothExist =>
      'Caller\'s Compendium blev ikke startet, fordi der blev fundet gemte datafiler både på den nye placering og i en mappe, en tidligere version brugte. Intet blev ændret eller slettet. Behold den kopi, du vil bruge, flyt den anden væk, og åbn derefter appen igen. Spørgsmålet „Hvor er mine data gemt?“ i FAQ\'en angiver placeringerne.';

  @override
  String get migrationRelocationMultipleLegacy =>
      'Caller\'s Compendium blev ikke startet, fordi der blev fundet gemte data i mere end én mappe, som tidligere versioner brugte. Intet blev ændret eller slettet. Behold den kopi, du vil bruge, flyt de andre væk, og åbn derefter appen igen. Spørgsmålet „Hvor er mine data gemt?“ i FAQ\'en angiver placeringerne.';

  @override
  String get migrationRelocationFailed =>
      'Caller\'s Compendium blev ikke startet, fordi det ikke kunne færdiggøre flytningen af dine gemte data til deres nye placering. Intet blev slettet. Frigør plads, luk andre programmer, der muligvis bruger dem, eller kontrollér mappens tilladelser, og åbn derefter appen igen for at prøve igen.';

  @override
  String get migrationRelocationLegacyUnreachable =>
      'Caller\'s Compendium blev ikke startet, fordi appen ikke kunne få adgang til din Dokumenter-mappe, hvor tidligere versioner gemte dine data. Intet blev ændret eller oprettet. Hvis Dokumenter ligger på et andet drev eller i en netværksmappe, så tilslut den igen, og åbn derefter appen igen. Hvis du ikke har en Dokumenter-mappe, så opret en tom mappe, og åbn derefter appen igen. Spørgsmålet „Hvor er mine data gemt?“ i FAQ\'en fortæller mere.';

  @override
  String get migrationRelocationCopiesHeading =>
      'Hver kopis størrelse og hvornår den sidst blev ændret (den største og senest ændrede kopi er som regel dit bibliotek):';

  @override
  String get migrationRelocationCopyNewLocation => 'Ny placering';

  @override
  String get migrationRelocationCopyDocuments => 'Dokumenter-mappen';

  @override
  String get migrationRelocationCopyEarlierAppFolder =>
      'Tidligere appdatamappe';

  @override
  String migrationRelocationCopyDetails(
    String location,
    int kilobytes,
    String date,
  ) {
    final intl.NumberFormat kilobytesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String kilobytesString = kilobytesNumberFormat.format(kilobytes);

    return '$location: $kilobytesString KB, sidst ændret $date';
  }

  @override
  String migrationSnapshotAbortedMessage(String cause) {
    return 'Caller\'s Compendium startede ikke, fordi der ikke kunne oprettes en automatisk sikkerhedskopi, før der blev foretaget ændringer i dine gemte data. ${cause}Frigør plads (eller reparer sikkerhedskopimappen), og åbn derefter appen igen – eller åbn igen og vælg at fortsætte uden en sikkerhedskopi.';
  }

  @override
  String get migrationSnapshotCauseDiskFull =>
      'Din enhed ser ud til at have lidt ledig lagerplads.';

  @override
  String get migrationSnapshotCauseUnwritableBackupsDir =>
      'Kunne ikke skrive til mappen med automatiske sikkerhedskopier.';

  @override
  String get migrationSnapshotCauseDatabaseInUse =>
      'En anden app har dit bibliotek åbent, så en sikkerhedskopi lavet nu ville mangle dine seneste ændringer. Luk alle andre apps, der har dit bibliotek åbent, og prøv derefter igen.';

  @override
  String get migrationSnapshotInUseConsentBody =>
      'Før der foretages ændringer i dine gemte data, opretter Caller\'s Compendium en automatisk sikkerhedskopi, så ændringerne kan fortrydes, hvis noget går galt. En anden app har dit bibliotek åbent lige nu, så en sikkerhedskopi lavet nu ville mangle dine seneste ændringer.\n\nHvis du fortsætter uden en sikkerhedskopi, og ændringerne afbrydes, kan nogle af dine danse eller programmer gå tabt. Du kan afslutte, lukke alle andre apps, der har dit bibliotek åbent, og åbne Caller\'s Compendium igen for at prøve igen.';

  @override
  String get migrationSnapshotInUseAbortedMessage =>
      'Caller\'s Compendium startede ikke, fordi en anden app har dit bibliotek åbent, så den automatiske sikkerhedskopi, der laves før ændringer i dine gemte data, ville mangle dine seneste ændringer. Luk alle andre apps, der har dit bibliotek åbent, og åbn derefter Caller\'s Compendium igen – eller åbn den igen og vælg at fortsætte uden en sikkerhedskopi.';

  @override
  String get migrationSnapshotConsentTitle =>
      'Kunne ikke sikkerhedskopiere dine data';

  @override
  String migrationSnapshotConsentBody(String cause) {
    return 'Før der foretages ændringer i dine gemte data, opretter Caller\'s Compendium en automatisk sikkerhedskopi, så ændringerne kan fortrydes, hvis noget går galt. Den sikkerhedskopi kunne ikke oprettes denne gang.$cause\n\nHvis du fortsætter uden en sikkerhedskopi, og ændringerne afbrydes, kan nogle af dine danse eller programmer gå tabt. Du kan afslutte, frigøre plads (eller reparere sikkerhedskopimappen) og åbne appen igen for at prøve igen.';
  }

  @override
  String get migrationSnapshotConsentQuit => 'Afslut';

  @override
  String get migrationSnapshotConsentProceed => 'Fortsæt uden sikkerhedskopi';

  @override
  String get migrationBelowFloorHeadline =>
      'Disse data stammer fra en version, der er for gammel til at åbne';

  @override
  String migrationBelowFloorBody(String bridgeTag) {
    return 'Dine data kan gendannes. Installer $bridgeTag, åbn appen én gang for at lade den opdatere dine data, og installer derefter denne version igen.\n\nHvis du foretrækker at starte forfra, så brug mulighederne nedenfor – dine nuværende data vil gå tabt.';
  }

  @override
  String migrationBelowFloorBodyAndroid(String bridgeTag) {
    return 'Dine data er stadig på denne enhed, men denne version kan ikke opdatere dem her. Afinstaller ikke appen: Det sletter dine data, og Android vil alligevel ikke installere $bridgeTag oven på denne version. For at beholde dine data skal du vælge „Del en kopi af dine data“ og gemme filen uden for appen, for eksempel på en computer eller i et cloudlager. En computer med $bridgeTag kan opdatere dem, og derefter kan denne app gendanne dem: se „Sådan opdaterer du dem på en computer“.\n\nHvis du foretrækker at starte forfra, så brug mulighederne nedenfor – dine nuværende data vil gå tabt.';
  }

  @override
  String migrationBelowFloorBodyIos(String bridgeVersion) {
    return 'Dine data er stadig på denne enhed, men denne version kan ikke opdatere dem her. Slet ikke appen: Det sletter dine data. For at beholde dine data skal du vælge „Del en kopi af dine data“ og gemme filen uden for appen, for eksempel på en computer eller i et cloudlager. En computer med version $bridgeVersion kan opdatere dem, og derefter kan denne app gendanne dem: se „Sådan opdaterer du dem på en computer“.\n\nHvis du bruger betaversionen i TestFlight, har du måske ikke brug for en computer. Åbn Caller\'s Compendium i TestFlight, og kig under „Tidligere builds“ efter version $bridgeVersion. Hvis den står der, så installer den, åbn appen én gang for at lade den opdatere dine data, og installer derefter det nyeste build igen.\n\nHvis du foretrækker at starte forfra, så brug mulighederne nedenfor – dine nuværende data vil gå tabt.';
  }

  @override
  String get migrationBelowFloorShareCopy => 'Del en kopi af dine data';

  @override
  String get migrationBelowFloorShareBackup => 'Del en kopi';

  @override
  String get migrationBelowFloorBackupKeptInApp =>
      'Sikkerhedskopien ligger i appen, hvor du ikke kan åbne den. Hvis du vil beholde en kopi, du kan bruge på en computer, så vælg „Del en kopi“, før du nulstiller.';

  @override
  String get migrationBelowFloorShareCopyFailedTitle =>
      'Kunne ikke lave en kopi';

  @override
  String get migrationBelowFloorShareCopyFailedBody =>
      'Intet blev delt, og dine data er ikke ændret. Frigør noget plads, og prøv så igen.';

  @override
  String get migrationBelowFloorShareSheetFailedTitle =>
      'Kunne ikke åbne delingsmenuen';

  @override
  String get migrationBelowFloorShareSheetFailedBody =>
      'Kopien blev lavet, men den kunne ikke deles. Dine data er ikke ændret. Prøv igen.';

  @override
  String get migrationBelowFloorComputerGuide =>
      'Sådan opdaterer du dem på en computer';

  @override
  String migrationBelowFloorGetBridge(String bridgeTag) {
    return 'Hent $bridgeTag';
  }

  @override
  String get migrationBelowFloorStartFresh => 'Start forfra i stedet';

  @override
  String get migrationBelowFloorBackUpAndReset => 'Sikkerhedskopiér + nulstil';

  @override
  String get migrationBelowFloorResetOnly => 'Kun nulstil';

  @override
  String get migrationBelowFloorBackupFailedTitle =>
      'Sikkerhedskopi mislykkedes';

  @override
  String get migrationBelowFloorBackupFailedBody =>
      'Kunne ikke skrive sikkerhedskopien, så dine data er ikke nulstillet. Frigør noget plads, og prøv igen.';

  @override
  String get migrationBelowFloorResetConfirmTitle => 'Nulstil appdata?';

  @override
  String get migrationBelowFloorResetConfirmBody =>
      'En sikkerhedskopi er gemt. Nulstilling erstatter dine nuværende data med en ny, tom database.';

  @override
  String get migrationBelowFloorResetConfirmAction => 'Nulstil';

  @override
  String migrationBelowFloorBackupSavedAt(String backupPath) {
    return 'Sikkerhedskopi gemt til: $backupPath';
  }

  @override
  String migrationBelowFloorDiagnosticLogSavedAt(String logPath) {
    return 'Diagnostiklog gemt til: $logPath';
  }

  @override
  String get migrationBelowFloorResetOnlyConfirmBody =>
      'Der oprettes ingen sikkerhedskopi. Nulstilling sletter alle dine nuværende data permanent og erstatter dem med en ny, tom database. Det kan ikke fortrydes.';

  @override
  String get migrationBelowFloorWipeFailedTitle => 'Nulstilling mislykkedes';

  @override
  String get migrationBelowFloorWipeFailedBody =>
      'Kunne ikke slette databasefilen. Dine data er ikke ændret. Prøv at lukke andre apps, der kan bruge filen, og prøv igen.';

  @override
  String get confirmDeleteTitle => 'Slet?';

  @override
  String confirmDeleteBody(String itemLabel) {
    return '„$itemLabel“ slettes. Du kan fortryde dette.';
  }

  @override
  String confirmDeleteDancesBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danse slettes. Du kan fortryde dette.',
      one: '1 dans slettes. Du kan fortryde dette.',
    );
    return '$_temp0';
  }

  @override
  String confirmDeleteDancesNotShownBody(int count, int notShown) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count danse slettes, heraf $notShown skjult af din søgning. Du kan fortryde dette.',
      one: '1 dans slettes. Din søgning skjuler den. Du kan fortryde dette.',
    );
    return '$_temp0';
  }

  @override
  String confirmDeleteProgramHistoryBody(String itemLabel, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danse mister dette program fra deres callinghistorik.',
      one: '1 dans mister dette program fra sin callinghistorik.',
    );
    return '„$itemLabel“ slettes. $_temp0 Du kan fortryde dette.';
  }

  @override
  String get colorEditHexInvalid => 'Indtast seks hex-cifre, f.eks. #804020.';

  @override
  String get colorEditHexLabel => 'Hex';

  @override
  String get colorEditChannelRed => 'Rød';

  @override
  String get colorEditChannelGreen => 'Grøn';

  @override
  String get colorEditChannelBlue => 'Blå';

  @override
  String get settingsTitle => 'Indstillinger';

  @override
  String get settingsGeneralTitle => 'Generelt';

  @override
  String get settingsProgramTitle => 'Program';

  @override
  String get settingsAppearanceTitle => 'Udseende';

  @override
  String get settingsDialectTitle => 'Dialekt';

  @override
  String get settingsDefaultsTitle => 'Standardværdier';

  @override
  String get settingsUpdatesTitle => 'Opdateringer';

  @override
  String get settingsDiagnosticsTitle => 'Diagnostik';

  @override
  String get settingsExperimentalTitle => 'Eksperimentelt';

  @override
  String get settingsDeveloperOptionsHeader => 'Udviklerindstillinger';

  @override
  String get settingsDeveloperResetTitle => 'Nulstil databasen';

  @override
  String get settingsDeveloperResetSubtitle =>
      'Slet alt på denne enhed og start forfra, som på en ny installation.';

  @override
  String get settingsDeveloperResetConfirmTitle => 'Nulstille databasen?';

  @override
  String get settingsDeveloperResetConfirmBody =>
      'Dette sletter permanent hele dit bibliotek på denne enhed (alle danse, programmer, indstillinger og noter) og genstarter appen, som om den lige var installeret. Det kan ikke fortrydes.';

  @override
  String get settingsDeveloperResetConfirmSyncNote =>
      'Denne enhed er forbundet til et synkroniseringslager. Den fjerner først sig selv fra lageret, så den ikke efterlades som en forældreløs enhed. Alt, den endnu ikke har synkroniseret til dine andre enheder, går tabt.';

  @override
  String get settingsDeveloperResetConfirmCheckbox =>
      'Jeg forstår, at det ikke kan fortrydes, og jeg har allerede taget en sikkerhedskopi, hvis jeg ønsker en.';

  @override
  String get settingsDeveloperResetConfirmAction => 'Nulstil databasen';

  @override
  String get settingsDeveloperResetLeaveFailed =>
      'Denne enhed kunne ikke fjernes fra synkroniseringslageret, så intet blev nulstillet. Tjek din forbindelse, og prøv igen.';

  @override
  String get settingsDeveloperResetFailed =>
      'Databasen kunne ikke nulstilles. Hvis denne enhed var forbundet til et synkroniseringslager, har den allerede forladt det.';

  @override
  String get settingsExperimentalPlaceholder =>
      'Nye funktioner kan dukke op her, mens de stadig er under udvikling. Disse funktioner er eksperimentelle, og resultaterne kan være svingende.';

  @override
  String get settingsSearchLabel => 'Søg i indstillinger';

  @override
  String get settingsSearchClear => 'Ryd søgning';

  @override
  String get settingsSearchAliasesDialects =>
      'lærker, rødhalse, førere, følgere, rollenavne, roller, herrer, damer, forudindstilling, forudindstillinger, aktiv dialekt, terminologi, betegnelser, larks, robins, leads, follows, gents, ladies, role names, roles';

  @override
  String get settingsSearchAliasesTextSize =>
      'tekststørrelse, skriftstørrelse, større tekst, mindre tekst, zoom';

  @override
  String settingsSearchNoMatches(String query) {
    return 'Ingen indstillinger matcher „$query“.';
  }

  @override
  String get glossaryTitle => 'Ordliste';

  @override
  String get glossarySearchHint => 'Søg i figurer';

  @override
  String get glossaryFormEcdShort => 'ECD';

  @override
  String glossaryNoMatches(String query) {
    return 'Ingen figurer matcher „$query“.';
  }

  @override
  String get glossarySelectPrompt => 'Vælg en figur for at se dens definition.';

  @override
  String get glossaryCopyAsOwnFigure => 'Kopiér til Egne figurer';

  @override
  String glossaryCustomCopiedFrom(String name) {
    return 'Kopieret fra $name';
  }

  @override
  String get importCcTermsTitle => 'Termer i denne fil';

  @override
  String get importCcTermsIntro =>
      'Din Caller\'s Companion-fil har sine egne termer. Vælg, hvilke der skal føjes til din ordliste som termer. Hver beskrivelse starter som termens definition: rediger en term for at ændre den, definitionen eller navnet.';

  @override
  String get importCcTermsNameTaken =>
      'En figur, kortform eller term har allerede dette navn. Omdøb den for at tilføje den, eller udelad den.';

  @override
  String get importCcTermsNeedsDefinition =>
      'Den har ingen definition. Rediger den for at give den en og tilføje den.';

  @override
  String get importCcTermsIncomplete =>
      'Den skal have et navn, en definition og en beskrivelse. Rediger den for at udfylde dem og tilføje den.';

  @override
  String get importCcTermsTooLong =>
      'Den er længere, end en ordlistepost kan være. Rediger den for at forkorte den og tilføje den.';

  @override
  String get importCcTermsEditTitle => 'Rediger term';

  @override
  String importCcTermsEditLabel(String name) {
    return 'Rediger $name';
  }

  @override
  String get importCcTermsSkip => 'Spring over';

  @override
  String importCcTermsConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tilføj $count termer',
      one: 'Tilføj 1 term',
      zero: 'Tilføj termer',
    );
    return '$_temp0';
  }

  @override
  String importCcTermsAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Føjede $count termer til din ordliste.',
      one: 'Føjede 1 term til din ordliste.',
    );
    return '$_temp0';
  }

  @override
  String importCcTermsFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count termer kunne ikke tilføjes: de er for lange, eller din ordliste er fuld.',
      one:
          '1 term kunne ikke tilføjes: den er for lang, eller din ordliste er fuld.',
    );
    return '$_temp0';
  }

  @override
  String glossaryTermSource(String source) {
    return 'Kilde: $source';
  }

  @override
  String glossaryCustomShippedNameBody(String name) {
    return 'Appen har nu sin egen figur ved navn $name. Omdøb din, eller skift dine danse over til appens figur og fjern din.';
  }

  @override
  String get glossaryCustomRenameMine => 'Omdøb min';

  @override
  String get glossaryCustomSwitchToShipped => 'Skift til appens figur';

  @override
  String userFigureSwitchTitle(String name) {
    return 'Skift til $name';
  }

  @override
  String userFigureSwitchIntro(String name) {
    return 'Vælg, hvilken af ${name}s parametre hver af din figurs parametre bliver til, og hvilken af dens værdier hver af dine valgmuligheder bliver til. Alle skal vælges, før du kan skifte.';
  }

  @override
  String userFigureSwitchParam(String param) {
    return 'Din $param bliver til';
  }

  @override
  String userFigureSwitchChoice(String choice) {
    return 'Din $choice bliver til';
  }

  @override
  String userFigureSwitchNoTarget(String name, String param) {
    return '$name har intet, som din $param kan blive til. Fjern den fra din figur først, eller omdøb din i stedet.';
  }

  @override
  String userFigureSwitchAllTaken(String name, String param) {
    return 'Alle ${name}s parametre, som din $param kunne blive til, er allerede valgt til en anden af dine. Vælg anderledes der først.';
  }

  @override
  String get userFigureSwitchAction => 'Skift';

  @override
  String userFigureSwitchConfirmTitle(String name) {
    return 'Skift til $name?';
  }

  @override
  String userFigureSwitchConfirmUses(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count danse bruger din figur og vil bruge $name i stedet. Din fjernes fra din ordliste.',
      one:
          '1 dans bruger din figur og vil bruge $name i stedet. Din fjernes fra din ordliste.',
      zero:
          'Ingen dans i din samling bruger din figur. Den fjernes fra din ordliste.',
    );
    return '$_temp0';
  }

  @override
  String get userFigureSwitchConfirmDefaults =>
      'Dine standardfigurer bruger den også og skifter på samme måde.';

  @override
  String userFigureSwitchConfirmKeepsWording(String name) {
    return 'Enhver brug af en dansergruppe, som $name ikke har, beholder i stedet sin formulering.';
  }

  @override
  String userFigureSwitchConfirmShorthands(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Dens $count kortformer vil indsætte $name.',
      one: 'Dens kortform vil indsætte $name.',
    );
    return '$_temp0';
  }

  @override
  String get userFigureSwitchFailed =>
      'Intet blev skiftet: din figur er ændret eller væk. Åbn den igen for at skifte.';

  @override
  String get glossaryNoDefinition => 'Ingen definition endnu.';

  @override
  String glossaryVariantOf(String figure) {
    return 'En variant af $figure.';
  }

  @override
  String glossaryNameWithDetail(String name, String detail) {
    return '$name ($detail)';
  }

  @override
  String get glossaryExample => 'Eksempel';

  @override
  String get glossaryParameters => 'Parametre';

  @override
  String get glossaryAlsoKnownAs => 'Også kendt som';

  @override
  String get settingsGlossaryTitle => 'Ordliste og egne figurer';

  @override
  String get settingsExperimentalShowGlossaryTitle => 'Vis ordliste';

  @override
  String get settingsExperimentalShowGlossarySubtitle =>
      'Tilføjer en ordliste over de indbyggede figurer til navigationen, mellem Programmer og Indstillinger.';

  @override
  String get settingsSyncHeader => 'Enhedssynkronisering';

  @override
  String get settingsSyncIntro =>
      'Hold dit bibliotek ajour på tværs af dine egne enheder. Enhedssynkronisering er slået fra, indtil du slår den til, og der sendes intet nogen steder hen, mens den er slået fra.';

  @override
  String get settingsSyncExperimentalNote =>
      'Enhedssynkronisering er eksperimentel, så den kan ændre sig, før den bliver en almindelig funktion.';

  @override
  String get settingsSyncEnableTitle => 'Slå Enhedssynkronisering til';

  @override
  String get settingsSyncEnableSubtitle =>
      'Slået fra som standard. Når du slår det til, sendes intet, før du har tilsluttet et lager.';

  @override
  String get settingsSyncWifiOnlyTitle => 'Synkronisér kun på Wi-Fi';

  @override
  String get settingsSyncWifiOnlySubtitle =>
      'Slået til som standard. På en mobildataforbindelse venter synkroniseringen, til du er på Wi-Fi.';

  @override
  String get settingsSyncExcludeImportsTitle =>
      'Spring ubrugte importerede danse over';

  @override
  String get settingsSyncExcludeImportsSubtitle =>
      'Slået fra som standard. Reducerer, hvad denne enhed uploader, hvis du har en stor importeret samling; en dans, der bruges i et program eller er linket fra en anden dans, er altid inkluderet. Intet fjernes fra dine andre enheder, og slår du den fra igen, uploades de oversprungne danse på ny.';

  @override
  String get settingsSyncStatusHeader => 'Status';

  @override
  String get settingsSyncIdTitle => 'Din synkroniseringssætning';

  @override
  String get settingsSyncIdMasked => 'Skjult';

  @override
  String get settingsSyncIdShow => 'Vis synkroniseringssætning';

  @override
  String get settingsSyncIdHide => 'Skjul synkroniseringssætning';

  @override
  String get settingsSyncIdCopy => 'Kopiér synkroniseringssætning';

  @override
  String get settingsSyncIdCopied =>
      'Synkroniseringssætning kopieret. Enhver, der har den, kan åbne dit delte bibliotek, så indsæt den kun på en enhed, du selv ejer.';

  @override
  String get settingsSyncIdCaution =>
      'Indtast den på din anden enhed for at forbinde den. Det er dér, dit delte bibliotek ligger, så enhver, der har den, kan åbne det bibliotek: læse alt, hvad du synkroniserer, ændre eller slette hvad som helst af det på alle forbundne enheder og slette hele lageret fra serveren. At skifte til en anden sætning betyder at flytte alle enheder til den.';

  @override
  String get settingsSyncStatusNotPaired => 'Ikke tilsluttet et lager endnu.';

  @override
  String get settingsSyncStatusNeverSynced =>
      'Tilsluttet. Endnu ikke synkroniseret.';

  @override
  String settingsSyncStatusLastSynced(String when) {
    return 'Sidst synkroniseret $when';
  }

  @override
  String settingsSyncEndpointStatus(String url) {
    return 'Synkroniserer med $url';
  }

  @override
  String settingsSyncCustomEndpointStatus(String url) {
    return 'Synkroniserer med en brugerdefineret server: $url';
  }

  @override
  String settingsSyncMergedDuplicates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dublerede danse fundet og flettet.',
      one: '$count dubleret dans fundet og flettet.',
    );
    return '$_temp0';
  }

  @override
  String get settingsSyncStatusSyncing => 'Synkroniserer…';

  @override
  String get settingsSyncStatusFailed => 'Sidste synkronisering mislykkedes.';

  @override
  String get settingsSyncStatusSettingsUnreadable =>
      'Indstillingerne for Enhedssynkronisering kunne ikke læses, så de indstillinger, der vises her, kan være forældede, og Enhedssynkronisering kan være slået fra, selvom du har slået den til. Genstart appen for at prøve igen.';

  @override
  String get syncRestoredCopyNotice =>
      'Enhedssynkronisering er slået fra, fordi dette bibliotek er gendannet fra en sikkerhedskopi af enheden. Slå den til igen under Indstillinger ▸ Enhedssynkronisering, så synkroniserer denne enhed som en ny enhed og ikke som den enhed, sikkerhedskopien kom fra.';

  @override
  String get settingsSyncFailureUnreachable =>
      'Synkroniseringsserveren kunne ikke nås.';

  @override
  String get settingsSyncFailureUnreachableAdvice =>
      'Tjek, at denne enhed er online. Hvis du kører din egen server, så tjek, at den kører, og at dens adresse er rigtig.';

  @override
  String get settingsSyncFailureTimedOut =>
      'Synkroniseringsserveren var for længe om at svare.';

  @override
  String get settingsSyncFailureTimedOutAdvice =>
      'En langsom eller ustabil forbindelse er den sædvanlige årsag. Prøv igen, når forbindelsen er bedre.';

  @override
  String get settingsSyncFailureServerError =>
      'Synkroniseringsserveren løb selv ind i et problem.';

  @override
  String get settingsSyncFailureServerErrorAdvice =>
      'Der er intet galt med denne enhed eller dit bibliotek. Vent et stykke tid, og prøv igen. Hvis det bliver ved, så giv den, der driver serveren, besked, og oplys de detaljer, der vises her.';

  @override
  String get settingsSyncFailureRateLimited =>
      'Synkroniseringsserveren bad denne enhed om at sætte tempoet ned.';

  @override
  String get settingsSyncFailureRateLimitedAdvice =>
      'Den har fået for mange forespørgsler på kort tid. Vent et par minutter, før du prøver igen.';

  @override
  String get settingsSyncFailureStoreFull =>
      'Synkroniseringsserveren kan ikke gemme mere lige nu.';

  @override
  String get settingsSyncFailureStoreFullAdvice =>
      'Ændringer fra denne enhed kan ikke gemmes, før der er plads. Hvis du slår Spring ubrugte importerede danse over til, kan denne enhed uploade mindre. Hvis du kører din egen server, så hæv dens lagergrænse eller frigør diskplads.';

  @override
  String get settingsSyncFailureTooLarge =>
      'Noget, denne enhed forsøgte at uploade, er større, end synkroniseringsserveren accepterer.';

  @override
  String get settingsSyncFailureTooLargeAdvice =>
      'Hvis du har en stor importeret samling, kan det bringe den under grænsen at slå Spring ubrugte importerede danse over til. Hvis du kører din egen server, så tjek dens grænse for uploadstørrelse.';

  @override
  String get settingsSyncFailureRejected =>
      'Synkroniseringsserveren afviste det, denne enhed sendte.';

  @override
  String get settingsSyncFailureRejectedAdviceDefaultServer =>
      'Denne version af appen er nyere end synkroniseringsserveren. Dine ændringer er gemt her og bliver synkroniseret, når serveren er opdateret.';

  @override
  String get settingsSyncFailureRejectedAdviceCustomServer =>
      'Opdater din synkroniseringsserver, så den passer til denne version af appen.';

  @override
  String get settingsSyncStatusWaiting =>
      'Venter på at synkronisere. Dine ændringer er gemt her.';

  @override
  String get settingsSyncQuotaNearlyFull => 'Dit lager er næsten fuldt.';

  @override
  String get settingsSyncQuotaExcludeImports =>
      'Spring ubrugte importerede danse over';

  @override
  String settingsSyncNoticeNewerVersionItems(String items) {
    return 'En anden enhed bruger en nyere version af appen. Opdater appen på denne enhed for at modtage $items. Hvis du redigerer dem her, før du opdaterer, kan den anden enheds ændringer i dem gå tabt.';
  }

  @override
  String settingsSyncNoticeCountDance(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danse',
      one: '1 dans',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountProgram(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programmer',
      one: '1 program',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountChoreographer(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count forfattere',
      one: '1 forfatter',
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
      other: '$count brugerdefinerede felter',
      one: '1 brugerdefineret felt',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountDifficulty(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sværhedsgrader',
      one: '1 sværhedsgrad',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountPublishedSource(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count udgivne kilder',
      one: '1 udgivet kilde',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountVenue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count spillesteder',
      one: '1 spillested',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountSetting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count indstillinger',
      one: '1 indstilling',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountGlossaryEntry(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count af dine egne figurer',
      one: '1 af dine egne figurer',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountFigureNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'dine noter til $count figurer',
      one: 'dine noter til 1 figur',
    );
    return '$_temp0';
  }

  @override
  String get settingsSyncNoticeNewerVersionUncounted =>
      'En anden enhed bruger en nyere version af appen. Opdater appen på denne enhed for at modtage dens ændringer. Hvis du her redigerer noget, den har ændret, før du opdaterer, kan dens ændringer gå tabt.';

  @override
  String settingsSyncNoticeKeptNewerItems(String items) {
    return 'Gemt til en nyere version af appen: $items. De synkroniseres stadig, med detaljer denne version ikke kan vise. Opdater appen på denne enhed for at se dem.';
  }

  @override
  String get settingsSyncCopyDetails => 'Kopiér detaljer';

  @override
  String get settingsSyncDetailsCopied => 'Detaljer kopieret.';

  @override
  String get settingsSyncFailureAccessDenied =>
      'Synkroniseringsserveren accepterede ikke denne enheds synkroniseringssætning.';

  @override
  String get settingsSyncFailureAccessDeniedAdvice =>
      'Tjek sætningen mod den på din anden enhed, og tjek, at serveradressen er rigtig.';

  @override
  String get settingsSyncFailureUnexpectedResponse =>
      'Synkroniseringsserveren sendte et svar, som denne app ikke kunne bruge.';

  @override
  String get settingsSyncFailureUnexpectedResponseAdvice =>
      'Hvis du kører din egen server, så tjek dens adresse, og at den har en version, som denne app understøtter. Ellers kan du opdatere appen og prøve igen senere.';

  @override
  String get settingsSyncFailurePeerUnavailable =>
      'Det, en af dine andre enheder sidst delte, kunne ikke læses.';

  @override
  String get settingsSyncFailurePeerUnavailableAdvice =>
      'For at forbinde til et lager skal den nyeste liste fra hver enhed på det bruges. Åbn appen på dine andre enheder, lad dem synkronisere, og prøv så igen. Hvis en enhed er væk for altid, så fjern den under Andre enheder.';

  @override
  String get settingsSyncFailureInternal =>
      'Synkroniseringen stoppede på grund af et problem inde i appen.';

  @override
  String get settingsSyncFailureInternalAdvice =>
      'Det er ikke et problem med din forbindelse eller serveren. Prøv igen. Hvis det bliver ved, så eksportér loggen fra Indstillinger ▸ Diagnostik, og vedhæft den, når du rapporterer problemet.';

  @override
  String settingsSyncFailureStep(String step) {
    String _temp0 = intl.Intl.selectLogic(step, {
      'lookup': 'Stoppet under opslag af lageret.',
      'download': 'Stoppet under download fra dine andre enheder.',
      'upload': 'Stoppet under upload af denne enheds ændringer.',
      'publish': 'Stoppet under udgivelse af denne enheds ændringer.',
      'createStore': 'Stoppet under oprettelse af lageret.',
      'other': 'Stoppet undervejs.',
    });
    return '$_temp0';
  }

  @override
  String settingsSyncFailureStatusCode(int code) {
    return 'Serverens statuskode: $code.';
  }

  @override
  String settingsSyncFailureDetails(String details) {
    return 'Detaljer: $details';
  }

  @override
  String commonSyncFailed(String explanation) {
    return 'Synkroniseringen blev ikke færdig. $explanation';
  }

  @override
  String settingsSyncNoticeAffected(String records) {
    return 'Berører: $records';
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
    return '$kind „$name“';
  }

  @override
  String settingsSyncNoticeRecordNotHere(String kind) {
    return '$kind, ikke på denne enhed';
  }

  @override
  String settingsSyncNoticeRecordNewerFigures(String kind, String name) {
    return '$kind „$name“ (har figurer, som kun en nyere version kan læse)';
  }

  @override
  String settingsSyncNoticeRecordNotHereNewerFigures(String kind) {
    return '$kind ikke på denne enhed (har figurer, som kun en nyere version kan læse)';
  }

  @override
  String settingsSyncNoticeAffectedMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'og $count til',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeFromDevices(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Fra $count andre enheder.',
      one: 'Fra 1 anden enhed.',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncDevicesFailedBecause(String explanation) {
    return 'Enhedslisten kunne ikke indlæses. $explanation';
  }

  @override
  String settingsSyncAdminFailedBecause(String message, String explanation) {
    return '$message $explanation';
  }

  @override
  String get settingsSyncStatusStaleStore =>
      'Dette lager er blevet erstattet af en anden enhed siden din sidste synkronisering. Næste synkronisering tilslutter sig det nye.';

  @override
  String get settingsSyncStatusStoreUnavailable =>
      'Dette lager kan være udløbet på grund af inaktivitet eller være blevet fjernet.';

  @override
  String get settingsSyncStatusStoreNotFound =>
      'Intet lager har denne synkroniseringssætning. Tjek den mod din anden enhed.';

  @override
  String get settingsSyncStatusPaused =>
      'Synkronisering er sat på pause, fordi det lager, denne enhed brugte, ikke længere findes. Tryk på Synkronisér nu for at tage stilling igen.';

  @override
  String get settingsSyncNoticeDivergence =>
      'Nogle elementer blev ændret på to enheder i samme øjeblik og er stadig forskellige. Hvis de står under Synkroniseringsbeslutninger, så vælg der; ellers kan du redigere et af dem for at afgøre det.';

  @override
  String get syncConflictTitle => 'Vælg hvilken version du vil beholde';

  @override
  String get syncConflictIntro =>
      'Disse blev ændret på mere end én enhed, og appen kan ikke afgøre, hvilken ændring der skal gælde. Begge versioner bevares, indtil du vælger.';

  @override
  String get syncConflictThisDevice => 'Denne enhed';

  @override
  String get syncConflictOtherDevice => 'En anden enhed';

  @override
  String syncConflictOtherDeviceNumbered(int number) {
    return 'En anden enhed ($number)';
  }

  @override
  String get syncConflictKeepAllThisDevice => 'Behold alle fra denne enhed';

  @override
  String get syncConflictKeepAllOtherDevice =>
      'Behold alle fra den anden enhed';

  @override
  String get syncConflictApply => 'Behold valgte';

  @override
  String get syncConflictDecideLater => 'Annuller';

  @override
  String get syncConflictShowDifferences => 'Vis forskelle';

  @override
  String syncConflictChangedAt(String when) {
    return 'Ændret $when';
  }

  @override
  String get syncConflictOnlyHereHeader => 'Kun på denne enhed';

  @override
  String get syncConflictOnlyThereHeader => 'Kun på den anden enhed';

  @override
  String get syncConflictDifferentHeader => 'Forskellig på hver enhed';

  @override
  String syncConflictSameCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count flere er ens på begge',
      one: '1 mere er ens på begge',
    );
    return '$_temp0';
  }

  @override
  String syncConflictSummaryOnlyHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kun på denne enhed',
      one: '1 kun på denne enhed',
    );
    return '$_temp0';
  }

  @override
  String syncConflictSummaryOnlyThere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kun på den anden enhed',
      one: '1 kun på den anden enhed',
    );
    return '$_temp0';
  }

  @override
  String syncConflictSummaryChanged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count forskellige',
      one: '1 forskellig',
    );
    return '$_temp0';
  }

  @override
  String syncConflictDiffersInFields(String fields) {
    return 'Forskelle i: $fields';
  }

  @override
  String syncConflictComparedWith(String version) {
    return 'Sammenlignet med $version';
  }

  @override
  String get syncConflictNothingToShow =>
      'Disse versioner er kun forskellige i detaljer, der ikke vises her.';

  @override
  String get syncConflictFiguresUnreadable =>
      'Figurerne kan ikke sammenlignes her.';

  @override
  String get syncConflictSlotsReordered =>
      'De samme danse i en anden rækkefølge.';

  @override
  String get syncConflictSlotsDetailsDiffer =>
      'De samme danse med andre detaljer, f.eks. tider eller alternativer.';

  @override
  String get syncConflictUnknownItem => 'Ikke på denne enhed';

  @override
  String syncConflictVersionLine(String device, String value) {
    return '$device: $value';
  }

  @override
  String syncConflictFieldValue(String field, String value) {
    return '$field: $value';
  }

  @override
  String get syncConflictFieldName => 'Navn';

  @override
  String get syncConflictCombineBoth => 'Kombinér begge';

  @override
  String syncConflictCombineSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Beholder alle $count elementer fra begge enheder',
      one: 'Beholder det 1 element fra begge enheder',
    );
    return '$_temp0';
  }

  @override
  String syncConflictCombineOverLimit(int count, int limit) {
    return 'Kan ikke kombineres: tilsammen ville det være $count, og denne liste kan højst rumme $limit.';
  }

  @override
  String get syncConflictCombineSnippetVersions =>
      'Nogle ældre formuleringer af dine uddrag går tabt: tilsammen er der flere, end appen kan beholde.';

  @override
  String get syncConflictCombinePickEach =>
      'Begge enheder har ændret disse. Vælg for hver, hvilken du vil beholde:';

  @override
  String get syncConflictCombineUnavailable =>
      'Disse kan ikke kombineres, så intet blev ændret.';

  @override
  String get syncConflictCombineOverLimitError =>
      'Tilsammen ville det være mere, end appen kan beholde, så intet blev ændret.';

  @override
  String get syncConflictVersionsChanged =>
      'Nogle af disse versioner er blevet ændret, så intet er gemt. Se dine valg igennem, og gem igen. Hvis det ikke virker, så synkroniser først.';

  @override
  String get syncConflictNotApplied =>
      'Denne enhed kunne ikke gemme en af de versioner, du valgte, så intet er gemt. Den henviser måske til noget, som denne enhed ikke har.';

  @override
  String get syncConflictSaved => 'Dine valg er gemt.';

  @override
  String get syncConflictUndo => 'Fortryd';

  @override
  String get syncConflictReconsiderIntro =>
      'Vælg igen mellem de versioner, du havde. Intet ændres, før du gemmer.';

  @override
  String get syncConflictUndoChanged =>
      'Der kom noget nyere efter dit valg, så intet blev ændret.';

  @override
  String get syncConflictFieldProvenance => 'Oprindelse';

  @override
  String get syncConflictFieldColour => 'Farve';

  @override
  String get syncConflictThemeBrightness => 'Lys eller mørk';

  @override
  String syncConflictFigureWalkthrough(String text) {
    return 'gennemgang: $text';
  }

  @override
  String syncConflictFigureWording(String text) {
    return 'formulering: $text';
  }

  @override
  String syncConflictFigureDetailsDiffer(String figure) {
    return '$figure (andre detaljer er forskellige)';
  }

  @override
  String get syncConflictLinkInGroup => 'i gruppen af beslægtede danse';

  @override
  String get syncConflictValueNotSet => 'Ikke angivet';

  @override
  String get syncConflictValueOn => 'Til';

  @override
  String get syncConflictValueOff => 'Fra';

  @override
  String syncConflictValueItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementer',
      one: '1 element',
      zero: 'Ingen',
    );
    return '$_temp0';
  }

  @override
  String syncConflictValueNamesAndMore(String names, int count) {
    return '$names og $count til';
  }

  @override
  String get syncConflictNone => 'Der er intet at vælge lige nu.';

  @override
  String get syncConflictClockWrong =>
      'Dato og klokkeslæt på denne enhed ser forkerte ud, så dit valg kunne ikke gemmes. Ret dato og klokkeslæt, og prøv så igen.';

  @override
  String get syncConflictFailed => 'Dit valg kunne ikke gemmes. Prøv igen.';

  @override
  String get syncSettingActiveCustomTheme => 'Brugerdefineret tema i brug';

  @override
  String get syncSettingActiveDialect => 'Dialekt i brug';

  @override
  String get syncSettingLastCollectionSort =>
      'Samlingens sortering (senest brugt)';

  @override
  String get syncSettingLastCollectionSortDirection =>
      'Samlingens sorteringsretning (senest brugt)';

  @override
  String get syncSettingLastProgramSort =>
      'Programmernes sortering (senest brugt)';

  @override
  String get syncSettingLastProgramSortDirection =>
      'Programmernes sorteringsretning (senest brugt)';

  @override
  String get syncSettingDefaultCollectionSortDirection =>
      'Samlingens sorteringsretning (standard)';

  @override
  String get syncSettingDefaultProgramSortDirection =>
      'Programmernes sorteringsretning (standard)';

  @override
  String get syncSettingPerformStageTheme => 'Scenetema i Fremfør';

  @override
  String settingsSyncConflictsSubtitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count elementer blev ændret på to enheder og venter på dit valg.',
      one: '1 element blev ændret på to enheder og venter på dit valg.',
    );
    return '$_temp0';
  }

  @override
  String get settingsSyncConflictsCheckFailed =>
      'Kunne ikke tjekke for konflikter. Prøv igen.';

  @override
  String commonSyncNowConflictsTooltip(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Synkronisér nu ($count elementer venter på dit valg)',
      one: 'Synkronisér nu (1 element venter på dit valg)',
    );
    return '$_temp0';
  }

  @override
  String get settingsSyncNoticeKeptLocalCreation =>
      'Noget, der blev oprettet på denne enhed, ville være blevet fjernet af en anden enhed, der aldrig havde set det. Det blev beholdt her i stedet.';

  @override
  String get settingsSyncNoticeQuarantinedLocal =>
      'Nogle elementer på denne enhed har en dato, appen ikke kan stole på, så de bliver ikke sendt til dine andre enheder. Tjek dato og klokkeslæt på denne enhed, og rediger derefter et af elementerne for at give det en ny dato.';

  @override
  String get settingsSyncNoticeWithheldUnreadable =>
      'Nogle danse på denne enhed har gemte figurer eller melodier, som appen ikke kan læse, så de bliver ikke sendt til dine andre enheder. Intet er blevet slettet – åbn en af dem, og indtast dens figurer eller melodier igen for at få den med.';

  @override
  String get settingsSyncNoticeTooLarge =>
      'Nogle elementer på denne enhed indeholder for meget til at blive synkroniseret, så dine andre enheder har ikke din nyeste version af dem, og ændringer af dem på de andre enheder når ikke hertil. Det, der bruger dem, venter måske også. Forkort deres noter eller anden lang tekst for at synkronisere dem igen. Hvis du har slettet en dans eller et program, så slet elementet permanent.';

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

    return 'Nogle elementer på denne enhed har tekst, der er for lang til at blive synkroniseret, eller som ligner et billede eller en fil gemt som tekst. Dine andre enheder har måske ikke din nyeste version af dem, og alt, der bruger dem, venter måske også. Forkort navne og anden kort tekst til $shortString tegn, noter til $longString og weblinks til $linkString, og fjern enhver række på mere end $runString bogstaver og tal uden mellemrum. Hvis du har slettet en dans eller et program, skal du slette det permanent.';
  }

  @override
  String get settingsSyncNoticeSkippedRecord =>
      'Nogle poster fra en anden enhed kunne ikke bruges og blev sprunget over. Tjek, at dine andre enheder kører den samme appversion, og synkronisér igen.';

  @override
  String get settingsSyncNoticeClock =>
      'En anden enheds ur ser ud til at afvige meget fra denne enheds. Tjek dato og klokkeslæt på dine enheder – synkronisering bruger dem til at afgøre, hvilken ændring der er nyest.';

  @override
  String get settingsSyncNoticeDeferredInbound =>
      'En opdatering fra en anden enhed kom, mens du redigerede den samme post, så den blev ikke anvendt. Næste synkronisering tager den med.';

  @override
  String settingsSyncNoticePeerNotTaking(int count, String tag) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Enheden $tag synkroniserer, men tager ikke imod $count ændringer fra denne enhed. De er i sikkerhed her. Den anden enhed skal måske have en opdatering af appen, eller også er dato og klokkeslæt forkert på denne enhed.',
      one:
          'Enheden $tag synkroniserer, men tager ikke imod 1 ændring fra denne enhed. Ændringen er i sikkerhed her. Den anden enhed skal måske have en opdatering af appen, eller også er dato og klokkeslæt forkert på denne enhed.',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeAwaitingDevice(String tag) {
    return 'Nogle nye typer data på denne enhed begynder at synkronisere, når enhed $tag er opdateret til den nyeste version af appen eller fjernet fra Andre enheder. De er sikre her.';
  }

  @override
  String get settingsSyncNoticeNeedsYou => 'Venter på dig';

  @override
  String get settingsSyncNoticeSeeDevices => 'Se andre enheder';

  @override
  String get settingsSyncNotBackup =>
      'Synkronisering er ikke en sikkerhedskopi. Et lager, der ikke bruges i 30 dage, bliver fjernet, så bliv ved med at lave filsikkerhedskopier.';

  @override
  String get settingsSyncExpiryWarning =>
      'Dette lager har ikke været synkroniseret i et stykke tid og fjernes efter 30 dage uden brug. Åbn appen på en tilsluttet enhed, og synkronisér for at beholde det.';

  @override
  String get settingsSyncNowTitle => 'Synkronisér nu';

  @override
  String get settingsSyncDisconnectTitle =>
      'Afbryd forbindelsen på denne enhed';

  @override
  String get settingsSyncDisconnectSubtitle =>
      'Stop synkroniseringen her. Dit bibliotek forbliver, som det er, her og på dine andre enheder.';

  @override
  String get settingsSyncDisconnectConfirmTitle =>
      'Afbryd forbindelsen på denne enhed?';

  @override
  String get settingsSyncDisconnectConfirmBody =>
      'Denne enhed stopper med at synkronisere og glemmer sin synkroniseringssætning. Dit bibliotek på denne enhed forbliver, som det er, og det samme gør dine andre enheder. Når du afbryder forbindelsen, fjernes denne enhed fra synkroniseringslageret, hvis dine andre enheder allerede har alt fra den. Hvis de ikke har, bliver den stående under Andre enheder, indtil du fjerner den der. For at forbinde igen senere skal du bruge sætningen, så sørg for, at du har den.';

  @override
  String get settingsSyncDisconnectConfirmAction => 'Afbryd';

  @override
  String get settingsSyncDisconnectFailed =>
      'Forbindelsen på denne enhed kunne ikke afbrydes. Den er stadig forbundet; prøv igen.';

  @override
  String get settingsSyncDevicesTitle => 'Andre enheder';

  @override
  String get settingsSyncDevicesSubtitle =>
      'Se hvad der ellers er forbundet til dette lager, og fjern en enhed, du ikke længere bruger.';

  @override
  String get settingsSyncDevicesScreenTitle => 'Andre enheder';

  @override
  String get settingsSyncDevicesCaution =>
      'Hver enhed finder selv på sin egen tilfældige identifikator og en ny, hver gang den forbinder, så enhederne vises her med et kort mærke fra identifikatoren i stedet for et navn. Denne enhed er ikke med på listen; dens eget mærke står nedenfor, så du kan finde den på dine andre enheder. Hvis du er i tvivl om, hvilken du skal fjerne, er det trygt at lade den stå: En enhed, du fjerner, kan forbinde igen med synkroniseringssætningen.';

  @override
  String settingsSyncDevicesThisDevice(String tag) {
    return 'Denne enhed: $tag';
  }

  @override
  String settingsSyncDeviceTag(String tag) {
    return 'Enhed $tag';
  }

  @override
  String get settingsSyncDeviceLastSharedToday => 'Delte sidst ændringer i dag';

  @override
  String settingsSyncDeviceLastSharedDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delte sidst ændringer for $count dage siden',
      one: 'Delte sidst ændringer i går',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncDeviceLastSharedWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delte sidst ændringer for cirka $count uger siden',
      one: 'Delte sidst ændringer for cirka en uge siden',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncDeviceWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ændringer fra denne enhed venter på at nå frem til den.',
      one: '1 ændring fra denne enhed venter på at nå frem til den.',
    );
    return '$_temp0';
  }

  @override
  String get settingsSyncDevicesEmptyTitle => 'Ingen andre enheder endnu';

  @override
  String get settingsSyncDevicesEmptyBody =>
      'Andre enheder, der er forbundet til dette lager, vises her.';

  @override
  String get settingsSyncDevicesFailed =>
      'Enhedslisten kunne ikke indlæses. Tjek din forbindelse, og prøv igen.';

  @override
  String get settingsSyncDevicesStoreMissing =>
      'Dette lager findes ikke længere på serveren, så der er ingen enheder at vise.';

  @override
  String get settingsSyncDevicesRetry => 'Prøv igen';

  @override
  String get settingsSyncDeviceRemoveTooltip => 'Fjern denne enhed';

  @override
  String get settingsSyncDeviceRemoveTitle => 'Fjern denne enhed?';

  @override
  String get settingsSyncDeviceRemoveBody =>
      'Lageret dropper denne enheds liste over det, den delte, og frigør den plads, den brugte. Der slettes intet fra den enhed, og der slettes intet fra din. Det er til en enhed, der er helt væk: at fjerne en enhed afbryder den ikke, så en enhed, der stadig kører, offentliggør sin liste igen, næste gang den synkroniserer, og enhver enhed kan forbinde igen med synkroniseringssætningen.';

  @override
  String get settingsSyncDeviceRemoveAction => 'Fjern';

  @override
  String get settingsSyncDeviceRemoveFailed =>
      'Enheden kunne ikke fjernes. Den er stadig forbundet; prøv igen.';

  @override
  String get settingsSyncWipeTitle => 'Afbryd alle enheder, og slet lageret';

  @override
  String get settingsSyncWipeSubtitle =>
      'Fjern alt, hvad dette lager indeholder, for alle enheder på én gang. Det kan ikke fortrydes.';

  @override
  String get settingsSyncWipeConfirmTitle => 'Slet dette lager fra serveren?';

  @override
  String get settingsSyncWipeConfirmBody =>
      'Alt, hvad lageret indeholder, slettes fra serveren, for alle enheder på én gang. Det kan ikke fortrydes. Dit bibliotek bliver på denne enhed og på hver af dine andre enheder, men alt, der kun nogensinde var nået frem til en anden enhed via synkronisering, kommer ikke hertil. Denne enhed afbryder forbindelsen og glemmer sin synkroniseringssætning; dine andre enheder vil opdage, at lageret er væk, næste gang de synkroniserer, og vil tilbyde at oprette en ny sætning. Brug det, når du vil holde op med at bruge dette lagers adresse: Det er det eneste, der straks fjerner det, lageret indeholder. For at blive ved med at synkronisere skal du oprette en ny sætning på hver enhed. Genforbinder du med den gamle, kommer der et nyt lager på samme adresse igen.';

  @override
  String get settingsSyncWipeConfirmAction => 'Slet lageret';

  @override
  String get settingsSyncWipeFailed =>
      'Lageret kunne ikke slettes, eller det kunne ikke bekræftes, at det blev slettet. Denne enhed er stadig forbundet. Tjek dine andre enheder, før du prøver igen.';

  @override
  String get settingsSyncWipeDetachFailed =>
      'Lageret blev slettet fra serveren, men denne enhed kunne ikke afbryde forbindelsen til det. Lageret er væk og kan ikke hentes tilbage. Brug Afbryd forbindelsen på denne enhed for at gøre det færdigt.';

  @override
  String get settingsSyncWipeDetachFailedTitle =>
      'Lageret er slettet, men denne enhed er stadig forbundet';

  @override
  String get settingsSyncMeteredRouted =>
      'Du bruger mobildata, og Synkronisér kun på Wi-Fi er slået til. Slå den indstilling fra nedenfor for at synkronisere nu.';

  @override
  String get settingsSyncOffline =>
      'Ingen forbindelse lige nu. Synkroniseringen kører ved næste mulighed.';

  @override
  String get settingsSyncNotPairedNow =>
      'Tilslut et lager, før du synkroniserer.';

  @override
  String get commonSyncNowTooltip => 'Synkronisér nu';

  @override
  String get commonSyncMeteredBlocked =>
      'Du bruger mobildata, og Synkronisér kun på Wi-Fi er slået til for denne enhed.';

  @override
  String get commonSyncSettings => 'Synkroniseringsindstillinger';

  @override
  String get settingsSyncConnectTitle => 'Forbind';

  @override
  String get settingsSyncPairingTitle => 'Forbind Enhedssynkronisering';

  @override
  String get settingsSyncPairingChooseHeading =>
      'Er dette den første enhed, eller tilføjer du en til?';

  @override
  String get settingsSyncPairingCreateTitle => 'Opret et nyt lager';

  @override
  String get settingsSyncPairingCreateSubtitle =>
      'Start forfra. Du får en sætning, du kan læse op for dine andre enheder.';

  @override
  String get settingsSyncPairingConnectTitle =>
      'Forbind til et eksisterende lager';

  @override
  String get settingsSyncPairingConnectSubtitle =>
      'Indtast sætningen, der vises på den enhed, du allerede har sat op.';

  @override
  String get settingsSyncPairingYourPhrase => 'Din synkroniseringssætning';

  @override
  String get settingsSyncPairingYourPhraseHelper =>
      'Fire ord adskilt af bindestreger. Behold den genererede sætning, eller skriv din egen.';

  @override
  String get settingsSyncPairingRegenerate => 'Generér en anden sætning';

  @override
  String get settingsSyncPairingPersonalInfoTitle =>
      'Skriv ikke personlige oplysninger i sætningen';

  @override
  String get settingsSyncPairingPersonalInfoBody =>
      'Hvis du skriver din egen sætning, så hold navne, adresser, fødselsdatoer og alt andet om dig selv ude af den. Sætningen sendes til serveren ved hver forespørgsel, og den læses højt eller tastes ind på hver enhed, du forbinder, så betragt den som noget, der står uden på en kasse, snarere end et sted til private oplysninger.';

  @override
  String get settingsSyncPairingWeakPhraseTitle =>
      'Denne sætning kan være nem at gætte';

  @override
  String get settingsSyncPairingWeakPhraseBody =>
      'Enhver, der gætter den, kan læse og ændre alt, hvad du synkroniserer. En genereret sætning er meget sværere at gætte. Du kan bruge denne alligevel.';

  @override
  String get settingsSyncPairingEnterPhrase => 'Synkroniseringssætning';

  @override
  String get settingsSyncPairingEnterPhraseHint => 'ord-ord-ord-ord';

  @override
  String get settingsSyncPairingEndpointLabel => 'Server';

  @override
  String get settingsSyncPairingEndpointHelper =>
      'Lad dette stå, som det er, medmindre du kører din egen synkroniseringsserver.';

  @override
  String get settingsSyncPairingInvalidPhrase =>
      'Det ligner ikke en fuldstændig synkroniseringssætning.';

  @override
  String get settingsSyncPairingInvalidEndpoint =>
      'Det er ikke en gyldig serveradresse. Brug en https://-adresse uden brugernavn og uden ?- eller #-del (almindelig http:// virker kun for localhost eller 127.0.0.1).';

  @override
  String get settingsSyncPairingNotFound =>
      'Intet lager har den sætning. Tjek den mod den anden enhed, og prøv igen.';

  @override
  String get settingsSyncPairingAlreadyInUse =>
      'Den sætning er allerede i brug af et andet lager. Generér en anden.';

  @override
  String settingsSyncPairingCustomEndpointTitle(String host) {
    return 'Brugerdefineret server: $host';
  }

  @override
  String get settingsSyncPairingCustomEndpointBody =>
      'Dette er ikke standardserveren til Enhedssynkronisering. Den, der driver den, kan læse, ændre og slette alt, hvad du synkroniserer, så brug kun en server, du stoler på.';

  @override
  String get settingsSyncPairingSharingTitle => 'Deling er ikke samarbejde';

  @override
  String get settingsSyncPairingSharingBody =>
      'En anden person kan bruge den samme sætning på sin enhed. Hvis I begge redigerer den samme dans eller det samme program på samme tid, overskriver den ene redigering stille den anden – der er ingen advarsel og ingen måde at kombinere dem på.';

  @override
  String get settingsSyncPairingNewerDataTitle =>
      'Alle enheder skal have en opdateret app';

  @override
  String get settingsSyncPairingNewerDataBody =>
      'Denne version synkroniserer nogle ting, som tidligere versioner af appen ikke kan læse. Opdater hver enhed, før du forbinder den: en enhed med en tidligere version kan muligvis ikke forbinde. Indtil alle forbundne enheder er opdateret, bliver de ting ikke sendt til dine andre enheder.';

  @override
  String get settingsSyncPairingBearerTitle =>
      'Enhver med denne sætning kan åbne dit bibliotek';

  @override
  String get settingsSyncPairingBearerBody =>
      'Sætningen er dér, hvor dit delte bibliotek ligger – ikke en adgangskode foran det. Der er intet at logge ind på. Enhver, du giver den til, og enhver, der tilfældigvis får fat i den, kan åbne det bibliotek fra sin egen enhed: læse alt, hvad du synkroniserer, ændre eller slette hvad som helst af det, overalt hvor det er nået hen, og slette det hele fra serveren. Der findes ikke en udgave af en sætning, der kan mindre.';

  @override
  String get settingsSyncPairingCredentialTitle =>
      'Der findes ingen kopi af denne sætning, og den kan ikke tages tilbage';

  @override
  String get settingsSyncPairingCredentialBody =>
      'Intet andet noget sted kender denne sætning, så mister du den, bliver biblioteket på den adresse liggende, uden at nogen kan nå det igen. At fortælle nogen sætningen kan heller ikke gøres om. Flytter du dine enheder til en ny sætning, starter du blot endnu et bibliotek et andet sted: det første ligger der stadig, og enhver, der har beholdt den gamle sætning, kan stadig åbne og ændre det. Kun sletning af lageret fjerner det med det samme.';

  @override
  String get settingsSyncPairingBackupOfferTitle =>
      'Vil du sikkerhedskopiere dit bibliotek først?';

  @override
  String get settingsSyncPairingBackupOfferBody =>
      'Dette er valgfrit og kun til din egen sikkerhed – selve forbindelsen sikkerhedskopierer ikke noget.';

  @override
  String get settingsSyncPairingBackupOfferAccept => 'Sikkerhedskopiér nu';

  @override
  String get settingsSyncPairingBackupOfferSkip => 'Ikke nu';

  @override
  String get settingsSyncPairingContinue => 'Fortsæt';

  @override
  String get settingsSyncPairingComplete => 'Forbundet';

  @override
  String get settingsSyncPairingCompleteBody =>
      'Dit bibliotek er forbundet, og den første synkronisering er færdig.';

  @override
  String get settingsSyncPairingCompleteFailed =>
      'Dit bibliotek er forbundet, men den første synkronisering blev ikke færdig. Den prøver igen af sig selv.';

  @override
  String get settingsSyncPairingCompleteMetered =>
      'Dit bibliotek er forbundet. Den første synkronisering venter på Wi-Fi, fordi Synkronisér kun på Wi-Fi er slået til.';

  @override
  String get settingsSyncPairingCompleteOffline =>
      'Dit bibliotek er forbundet. Den første synkronisering kører, når du er online igen.';

  @override
  String get settingsSyncPairingCompletePending =>
      'Dit bibliotek er forbundet. Den første synkronisering er ikke kørt endnu; den kører, næste gang denne enhed synkroniserer.';

  @override
  String get settingsSyncReplacementTitle => 'Dette lager findes ikke længere';

  @override
  String get settingsSyncReplacementBody =>
      'Lageret, denne enhed plejede at synkronisere med, findes ikke længere. Det kan være udløbet på grund af inaktivitet, eller det kan være blevet fjernet. For at holde op med at bruge dette lagers adresse skal du konfigurere en ny sætning: Denne enhed afbryder forbindelsen, og derefter opretter du et nyt lager eller forbinder til et, du har konfigureret på en anden enhed. Gør det på hver af dine enheder. Genforbind opretter i stedet et nyt lager på samme adresse, med samme sætning, og sender hele dit bibliotek dertil; hvis en anden enhed allerede har gjort det, slutter denne enhed sig til det lager.';

  @override
  String get settingsSyncReplacementConfirm => 'Genforbind';

  @override
  String get settingsSyncReplacementNewPhrase => 'Konfigurer med en ny sætning';

  @override
  String get settingsSyncReplacementCancel => 'Ikke nu';

  @override
  String get settingsSyncReplacementFailed =>
      'Sidste forsøg på at genforbinde gik ikke igennem. Du kan prøve igen eller vælge Ikke nu og tage stilling senere.';

  @override
  String get settingsAboutTitle => 'Om';

  @override
  String get commonSystemDefault => 'Systemstandard';

  @override
  String get settingsRegionalFormatsHeader => 'Formater';

  @override
  String get settingsRegionalLanguageHeader => 'Sprog';

  @override
  String get settingsDateFormatTitle => 'Datoformat';

  @override
  String settingsDateFormatSubtitle(String example) {
    return 'Hvordan programdatoer vises. Eksempel: $example';
  }

  @override
  String get settingsDateFormatYmd => 'År-måned-dag (2026-07-15)';

  @override
  String get settingsDateFormatDmy => 'Dag/måned/år (15/07/2026)';

  @override
  String get settingsDateFormatMdy => 'Måned/dag/år (07/15/2026)';

  @override
  String get settingsDateFormatCustom => 'Brugerdefineret…';

  @override
  String get settingsDateFormatCustomPatternLabel =>
      'Brugerdefineret datomønster';

  @override
  String get settingsDateFormatCustomPatternHint => 'MM.DD.YY';

  @override
  String get settingsDateFormatCustomLegend =>
      'Tokens: yyyy eller yy = år, MM = måned (MMM = kort navn, MMMM = fuldt navn), d eller dd = dag. Separatorer: - / . , eller mellemrum.';

  @override
  String get settingsDateFormatCustomInvalid =>
      'Ukendt mønster – bruger systemstandarden, indtil det rettes.';

  @override
  String get settingsFirstDayOfWeekTitle => 'Ugens første dag';

  @override
  String get settingsFirstDayOfWeekSubtitle =>
      'Hvilken dag ugen starter på i appens egne datovisninger, f.eks. programlistens ugestribe.';

  @override
  String get settingsFirstDayOfWeekSunday => 'Søndag';

  @override
  String get settingsFirstDayOfWeekMonday => 'Mandag';

  @override
  String get settingsFirstDayOfWeekSaturday => 'Lørdag';

  @override
  String get settingsAppLanguageTitle => 'Appsprog';

  @override
  String get settingsAppLanguageSubtitle =>
      'Vælg sproget for appens grænseflade.';

  @override
  String get settingsTranslationFeedbackTitle => 'Ret en oversættelse';

  @override
  String get settingsTranslationFeedbackSubtitle =>
      'Oversættelserne er maskingenererede, så nogle formuleringer kan være forkerte. Åbner en formular på GitHub.';

  @override
  String get settingsAboutHelpHeader => 'Hjælp';

  @override
  String get settingsAboutUserGuideTitle => 'Brugervejledning';

  @override
  String get settingsAboutUserGuideSubtitle =>
      'Læs de indbyggede vejledninger – kom i gang, dialekter, import og mere. Virker offline.';

  @override
  String get settingsAboutLicenseHeader => 'Licens';

  @override
  String get settingsAboutLicenseBody =>
      'Caller\'s Compendium er fri software, licenseret under GNU Affero General Public License, version 3 (AGPL-3.0-only). Du er fri til at bruge, studere, dele og ændre det under den licens. Da AGPL kræver det, tilbydes den komplette tilsvarende kildekode til alle, der bruger appen.';

  @override
  String get settingsAboutViewSourceTitle => 'Se kildekode på GitHub';

  @override
  String get settingsAboutFontsHeader => 'Skrifttyper';

  @override
  String get settingsAboutFontsBody =>
      'Denne app inkluderer følgende skrifttyper, hver under den licens, der står ved den. De fulde licenstekster er tilgængelige under „Se licenser“ nedenfor.';

  @override
  String get settingsAboutFontFrauncesSubtitle =>
      'SIL Open Font License 1.1 · © The Fraunces Project Authors – displaytekst og overskrifter';

  @override
  String get settingsAboutFontAtkinsonSubtitle =>
      'SIL Open Font License 1.1 · © Braille Institute of America, Inc. – brødtekst, UI og Fremfør';

  @override
  String get settingsAboutFontRobotoSubtitle =>
      'SIL Open Font License 1.1 · © The Roboto Project Authors – reserveskrifttype';

  @override
  String get settingsAboutFontDejaVuSubtitle =>
      'Bitstream Vera-licens · © Bitstream, Inc. og Tavmjong Bah – diagrammer';

  @override
  String get settingsAboutThemesHeader => 'Temaer';

  @override
  String get settingsAboutThemesBody =>
      'Flere valgfri farvetemaer er inspireret af populære kodeeditor-paletter – heriblandt One Dark, Dracula, Nord, Tokyo Night, Gruvbox og Catppuccin – genafledt og kontrasttilpasset til denne app. Temanavne bruges kun for at kreditere denne inspiration.';

  @override
  String get settingsAboutDanceDataHeader => 'Dansdata';

  @override
  String get settingsAboutDanceDataBody =>
      'Dansdata trækker på The Caller\'s Box (Chris Page og Michael Dyck), hvis samling er udgivet under Creative Commons Attribution-NonCommercial-licensen (CC BY-NC), med taknemmelighed.';

  @override
  String get settingsAboutLicensesHeader => 'Licenser';

  @override
  String get settingsAboutViewLicensesTitle => 'Se licenser';

  @override
  String get settingsAboutViewLicensesSubtitle =>
      'Fulde open source-licenstekster, inkl. de medfølgende skrifttyper.';

  @override
  String get settingsAboutLegalese =>
      '© The Caller\'s Compendium contributors. Licenseret under AGPL-3.0-only.';

  @override
  String get settingsAboutTagline => 'Din callers værktøjskasse i håndfladen';

  @override
  String settingsAboutVersion(String version, String codename) {
    return 'Version $version, „$codename“';
  }

  @override
  String settingsAboutVersionLine(
    String appName,
    String codename,
    String license,
  ) {
    return '$appName · „$codename“ · $license';
  }

  @override
  String get settingsUpdatesHeader => 'Opdateringer';

  @override
  String get settingsUpdatesCheckNowTitle => 'Søg efter opdateringer';

  @override
  String settingsUpdatesStatusIdle(String version) {
    return 'Du bruger version $version.';
  }

  @override
  String get settingsUpdatesStatusChecking => 'Søger…';

  @override
  String settingsUpdatesStatusNoUpdate(String version) {
    return 'Ingen opdatering fundet. Du bruger version $version.';
  }

  @override
  String settingsUpdatesStatusCouldNotCheck(String version) {
    return 'Kunne ikke søge efter opdateringer lige nu. Du bruger version $version.';
  }

  @override
  String get settingsUpdatesStatusNewerFormat =>
      'En nyere version er tilgængelig på Releases-siden.';

  @override
  String settingsUpdatesStatusAvailable(String version) {
    return 'Version $version er tilgængelig. Se banneret for at se den.';
  }

  @override
  String get settingsUpdatesChannelHeader => 'Kanal';

  @override
  String get settingsUpdatesBetaTitle => 'Betakanal';

  @override
  String get settingsUpdatesBetaSubtitle =>
      'Modtag foreløbige betaopdateringer. Fra betyder kun stabile udgivelser.';

  @override
  String get settingsUpdatesAutoHeader => 'Automatiske tjek';

  @override
  String get settingsUpdatesAutoTitle => 'Tjek automatisk';

  @override
  String get settingsUpdatesAutoSubtitle =>
      'Tjek for en nyere version i baggrunden, når appen starter. Fra som standard.';

  @override
  String get settingsUpdatesAutoStoreSubtitle =>
      'Led i baggrunden efter en dato for ophør af support for denne version, når appen starter. Slået fra som standard.';

  @override
  String get settingsUpdatesPrivacyNote =>
      'Opdateringstjekket henter en lille versionsfil over HTTPS og intet andet – der sendes ingen oplysninger om dig, din enhed eller din brug. Intet hentes eller installeres automatisk: du vælger, hvornår du vil hente en opdatering, den verificeres inden den åbnes, og dit systeminstallationsprogram fuldfører installationen.';

  @override
  String get settingsUpdatesDownloadingTitle => 'Henter opdatering';

  @override
  String get settingsUpdatesDownloadingIndeterminate => 'Henter…';

  @override
  String settingsUpdatesDownloadingPercent(int percent) {
    return 'Henter… $percent %';
  }

  @override
  String get settingsUpdatesVerifyingTitle => 'Verificerer download';

  @override
  String get settingsUpdatesVerifyingSubtitle =>
      'Kontrollerer, at downloaden er komplet og uændret…';

  @override
  String get settingsUpdatesHandoffTitle =>
      'Forbereder installationsprogrammet';

  @override
  String get settingsUpdatesHandoffSubtitle =>
      'Sender den verificerede opdatering til dit system…';

  @override
  String get settingsUpdatesCompletedTitle => 'Opdatering hentet';

  @override
  String get settingsUpdatesCompletedSubtitle =>
      'Følg dit systeminstallationsprogram for at fuldføre opdateringen.';

  @override
  String get settingsUpdatesCompletedSubtitleRevealed =>
      'Verificeret og vist i din filhåndtering – kør installationsprogrammet for at fuldføre opdateringen.';

  @override
  String get settingsUpdatesMacosReadyTitle => 'Opdater og genstart';

  @override
  String get settingsUpdatesMacosReadySubtitle =>
      'Din opdatering er klar. Monter diskbilledet, og luk appen, så du kan erstatte den i Programmer.';

  @override
  String get settingsUpdatesStoreTitle =>
      'Opdateringer kommer fra din appbutik';

  @override
  String get settingsUpdatesStoreSubtitle =>
      'Denne kopi blev installeret fra en appbutik, så butikken opdaterer den. Appen leder kun efter en dato for ophør af support, aldrig efter en ny version.';

  @override
  String get settingsUpdatesPortableTitle =>
      'Bærbar kopi: download det nye arkiv';

  @override
  String get settingsUpdatesPortableSubtitle =>
      'Denne kopi kører fra et udpakket arkiv, så appen kan ikke installere opdateringen for dig. Download den nye zip eller tar.gz fra udgivelsen, og pak den ud.';

  @override
  String get settingsUpdatesDownloadTitle => 'Hent og installer opdatering';

  @override
  String get settingsUpdatesDownloadError =>
      'Kunne ikke downloade opdateringen. Prøv igen.';

  @override
  String settingsUpdatesDownloadSubtitle(String version) {
    return 'Hent version $version, verificer den, og åbn derefter dit installationsprogram. Appen overskriver aldrig sig selv.';
  }

  @override
  String get settingsDialectHeader => 'Dialekter';

  @override
  String get settingsDialectFormHelper =>
      'Hver dansetype har sine egne dialekter. Vælg en type for at se og indrette dens dialekter.';

  @override
  String get settingsDialectDanceDetailsHeader => 'Dansedetaljer og kortformer';

  @override
  String get settingsDialectCanonicalFigureTextTitle => 'Kanonisk figurtekst';

  @override
  String get settingsDialectCanonicalFigureTextSubtitle =>
      'Når funktionen er slået til, kan dansedetaljer vise kanoniske rolle- og bevægelsesnavne, og kontakten Kanonisk er tilgængelig for ikke-kanoniske dialekter. Slået fra som standard.';

  @override
  String get settingsDialectCanonicalDiscouragedTermsTitle =>
      'Konvertér automatisk alle frarådede termer';

  @override
  String get settingsDialectCanonicalDiscouragedTermsSubtitle =>
      'Når den er slået til, bruger dansedetaljer, noter og eksporter kanonisk formulering for understøttede frarådede termer. Gemt tekst og indtastningsfelter ændres ikke. Slået til som standard.';

  @override
  String get settingsDialectNewButton => 'Ny dialekt';

  @override
  String get settingsDialectNewDefaultName => 'Min dialekt';

  @override
  String get settingsDialectCreateConfirm => 'Opret';

  @override
  String get settingsDialectDuplicateFrom => 'Dupliker fra…';

  @override
  String get settingsDialectDuplicateFromOtherForm =>
      'Dupliker fra en anden type…';

  @override
  String get settingsDialectDuplicateFromOtherFormEmpty =>
      'Ingen anden dansetype har endnu en dialekt, du selv har lavet.';

  @override
  String get settingsDialectRenameTitle => 'Omdøb dialekt';

  @override
  String get settingsDialectRename => 'Omdøb';

  @override
  String get settingsDialectEditTerms => 'Rediger termer';

  @override
  String get settingsDialectDuplicateToCustomize => 'Dupliker for at tilpasse';

  @override
  String settingsDialectEditConflictSnack(String name) {
    return '„$name“ blev omdøbt eller slettet, mens du redigerede den, så dine ændringer blev ikke gemt.';
  }

  @override
  String get settingsDialectActionsTooltip => 'Dialekthandlinger';

  @override
  String get settingsDialectPresetBadge => 'Forudindstillet';

  @override
  String get settingsDialectNameLabel => 'Navn';

  @override
  String get settingsAppearanceThemeHeader => 'Tema';

  @override
  String get settingsAppearanceCustomThemesHeader => 'Brugerdefinerede temaer';

  @override
  String get appThemeGroupSystem => 'System';

  @override
  String get appThemeGroupDefault => 'Standard';

  @override
  String get appThemeGroupLight => 'Lys';

  @override
  String get appThemeGroupDark => 'Mørk';

  @override
  String get themeScreenSearchHint => 'Søg temaer…';

  @override
  String get themeScreenClearSearchTooltip => 'Ryd søgning';

  @override
  String get themeScreenNoMatches => 'Ingen temaer matcher din søgning.';

  @override
  String themeScreenResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count temaer',
      one: '1 tema',
    );
    return '$_temp0';
  }

  @override
  String get themeScreenNewCustomTheme => 'Brugerdefineret tema';

  @override
  String get themeScreenNewCustomThemeSemantic => 'Nyt brugerdefineret tema';

  @override
  String get appThemeKeywordRed => 'rød, karminrød, skarlagen, koral';

  @override
  String get appThemeKeywordOrange => 'orange, rav, kobber';

  @override
  String get appThemeKeywordYellow => 'gul, guld, sennep';

  @override
  String get appThemeKeywordGreen => 'grøn, salvie, oliven, skov';

  @override
  String get appThemeKeywordTeal => 'blågrøn, cyan, turkis, aqua, mint';

  @override
  String get appThemeKeywordBlue => 'blå, marineblå, azur, himmelblå';

  @override
  String get appThemeKeywordPurple => 'lilla, violet, syren, lavendel';

  @override
  String get appThemeKeywordPink => 'lyserød, pink, magenta, rosa, fuchsia';

  @override
  String get appThemeKeywordBrown => 'brun, beige, sand, creme, sepia';

  @override
  String get appThemeKeywordGrey => 'grå, koksgrå, skifer, sølv';

  @override
  String get appThemeKeywordWarm => 'varm, hyggelig, jordfarvet';

  @override
  String get appThemeKeywordCool => 'kølig, kold, iskold, arktisk, frostklar';

  @override
  String get appThemeKeywordPastel => 'pastel, blød, sart';

  @override
  String get appThemeKeywordVivid => 'levende, mættet, neon, kraftig';

  @override
  String get appThemeKeywordMuted => 'dæmpet, afdæmpet, rolig, mild';

  @override
  String get appThemeKeywordRetro => 'retro, vintage, klassisk';

  @override
  String get appThemeKeywordAccessible =>
      'tilgængelig, læselig, letlæselig, kontrast';

  @override
  String get appThemeKeywordAutomatic => 'automatisk, auto, enhed, følg';

  @override
  String get appThemeLabelSystem => 'System';

  @override
  String get appThemeLabelLight => 'Lys';

  @override
  String get appThemeLabelDark => 'Mørk';

  @override
  String get appThemeLabelSoftDark => 'Blød mørk';

  @override
  String get appThemeLabelHighContrast => 'Høj kontrast';

  @override
  String get appThemeDescriptionSystem =>
      'Følger enhedens indstilling for lys/mørk';

  @override
  String get appThemeDescriptionLight => 'Varm lys palet';

  @override
  String get appThemeDescriptionDark => 'Varm mørk palet';

  @override
  String get appThemeDescriptionSoftDark =>
      'Varm mørk på en blødere, lysere baggrund';

  @override
  String get appThemeDescriptionHighContrast =>
      'Maksimal kontrast til svagt oplyste rum og nedsat syn';

  @override
  String get appThemeDescriptionBlulocoLight =>
      'Knivskarp, kølig-neutral baggrund med levende juveltoner';

  @override
  String get appThemeDescriptionOneDarkPro =>
      'One Dark Pro, det populære editortema';

  @override
  String get appThemeDescriptionMonokai =>
      'One Monokai – Monokai-syntaks på koksgrå';

  @override
  String get appThemeDescriptionNoctis =>
      'Den originale dybe turkisgrønne Noctis-nat';

  @override
  String get appThemeDescriptionGithubLight => 'GitHubs rene, neutrale lys';

  @override
  String get appThemeDescriptionCatppuccinLatte =>
      'Blødt pastellys, fællesskabets favorit';

  @override
  String get appThemeDescriptionGruvboxLight =>
      'Varm retro-creme og jordfarver';

  @override
  String get appThemeDescriptionEverforestLight =>
      'Mildt grønt, skånsomt for øjnene';

  @override
  String get appThemeDescriptionRosePineDawn =>
      'Dæmpet rosa og iris på varmt papir';

  @override
  String get appThemeDescriptionAyuLight =>
      'Lyst, minimalistisk lys med ravgule accenter';

  @override
  String get appThemeDescriptionTokyoNightLight =>
      'Klart indigo dagslys, Tokyo Nights dag';

  @override
  String get appThemeDescriptionNordLight =>
      'Kolde, neutrale arktiske snestormstoner';

  @override
  String get appThemeDescriptionKanagawaLotus =>
      'Varmt sumi-e-papir med blækaccenter';

  @override
  String get appThemeDescriptionDracula =>
      'Den klassiske favorit: lilla på koksgrå';

  @override
  String get appThemeDescriptionNord => 'Kolde arktiske blå toner, afdæmpede';

  @override
  String get appThemeDescriptionTokyoNight =>
      'Neonindigo-palet fra en by om natten';

  @override
  String get appThemeDescriptionGruvboxDark => 'Varm retro-rav på koksgrå';

  @override
  String get appThemeDescriptionCatppuccinMocha =>
      'Hyggeligt pastelmørke, fællesskabets favorit';

  @override
  String get appThemeDescriptionGithubDark => 'GitHubs neutrale mørke';

  @override
  String get appThemeDescriptionEverforestDark =>
      'Blødt skovgrønt, let for øjnene';

  @override
  String get appThemeDescriptionRosePine => 'Dæmpet rosa og iris i mørket';

  @override
  String get appThemeDescriptionAyuMirage => 'Blød skifer med ravgule accenter';

  @override
  String get appThemeDescriptionCutiePro =>
      'Legende mørk pastel, med lyserød i front';

  @override
  String get appThemeDescriptionPinkAsHeck => 'Skamløs knaldpink på bærfarve';

  @override
  String get appThemeDescriptionVitesseLight =>
      'Moderne dæmpet salvie, turkis og rosa';

  @override
  String get appThemeDescriptionZenburn =>
      'Den klassiske varme gråtone med lav kontrast';

  @override
  String get appThemeDescriptionShadesOfPurple => 'Kraftigt guld på dyb indigo';

  @override
  String get appThemeDescriptionCatppuccinFrappe =>
      'Lysere blågrå pastel-Catppuccin';

  @override
  String get appThemeDescriptionSynthwave84 => 'Glødende neon på retrolilla';

  @override
  String get appThemeDescriptionNoctisLilac => 'Blidt lilla dagslys fra Noctis';

  @override
  String get themeEditorGroupPrimary => 'Primær';

  @override
  String get themeEditorGroupSecondary => 'Sekundær';

  @override
  String get themeEditorGroupTertiary => 'Tertiær';

  @override
  String get themeEditorGroupError => 'Fejl';

  @override
  String get themeEditorGroupSurfaceText => 'Overflade og tekst';

  @override
  String get themeEditorGroupSurfaceContainers => 'Overfladebeholdere';

  @override
  String get themeEditorGroupOutlineEffects => 'Kontur og effekter';

  @override
  String get themeEditorRolePrimary => 'Primær';

  @override
  String get themeEditorRoleOnPrimary => 'På primær';

  @override
  String get themeEditorRolePrimaryContainer => 'Primær beholder';

  @override
  String get themeEditorRoleOnPrimaryContainer => 'På primær beholder';

  @override
  String get themeEditorRoleSecondary => 'Sekundær';

  @override
  String get themeEditorRoleOnSecondary => 'På sekundær';

  @override
  String get themeEditorRoleSecondaryContainer => 'Sekundær beholder';

  @override
  String get themeEditorRoleOnSecondaryContainer => 'På sekundær beholder';

  @override
  String get themeEditorRoleTertiary => 'Tertiær';

  @override
  String get themeEditorRoleOnTertiary => 'På tertiær';

  @override
  String get themeEditorRoleTertiaryContainer => 'Tertiær beholder';

  @override
  String get themeEditorRoleOnTertiaryContainer => 'På tertiær beholder';

  @override
  String get themeEditorRoleError => 'Fejl';

  @override
  String get themeEditorRoleOnError => 'På fejl';

  @override
  String get themeEditorRoleErrorContainer => 'Fejlbeholder';

  @override
  String get themeEditorRoleOnErrorContainer => 'På fejlbeholder';

  @override
  String get themeEditorRoleSurface => 'Overflade';

  @override
  String get themeEditorRoleOnSurface => 'På overflade';

  @override
  String get themeEditorRoleOnSurfaceVariant => 'På overfladevariant';

  @override
  String get themeEditorRoleInverseSurface => 'Omvendt overflade';

  @override
  String get themeEditorRoleOnInverseSurface => 'På omvendt overflade';

  @override
  String get themeEditorRoleInversePrimary => 'Omvendt primær';

  @override
  String get themeEditorRoleSurfaceContainerLowest => 'Beholder (lavest)';

  @override
  String get themeEditorRoleSurfaceContainerLow => 'Beholder (lav)';

  @override
  String get themeEditorRoleSurfaceContainer => 'Beholder';

  @override
  String get themeEditorRoleSurfaceContainerHigh => 'Beholder (høj)';

  @override
  String get themeEditorRoleSurfaceContainerHighest => 'Beholder (højest)';

  @override
  String get themeEditorRoleOutline => 'Kontur';

  @override
  String get themeEditorRoleOutlineVariant => 'Konturvariant';

  @override
  String get themeEditorRoleSurfaceTint => 'Overfladetone';

  @override
  String get themeEditorRoleShadow => 'Skygge';

  @override
  String get themeEditorRoleScrim => 'Scrim';

  @override
  String get themeEditorPairOnPrimary => 'Tekst på primær';

  @override
  String get themeEditorPairOnPrimaryContainer => 'Tekst på primær beholder';

  @override
  String get themeEditorPairOnSecondary => 'Tekst på sekundær';

  @override
  String get themeEditorPairOnSecondaryContainer =>
      'Tekst på sekundær beholder';

  @override
  String get themeEditorPairOnTertiary => 'Tekst på tertiær';

  @override
  String get themeEditorPairOnTertiaryContainer => 'Tekst på tertiær beholder';

  @override
  String get themeEditorPairOnError => 'Tekst på fejl';

  @override
  String get themeEditorPairOnErrorContainer => 'Tekst på fejlbeholder';

  @override
  String get themeEditorPairOnSurface => 'Brødtekst på overflade';

  @override
  String get themeEditorPairOnSurfaceVariant => 'Sekundær tekst på overflade';

  @override
  String get themeEditorPairOnInverseSurface => 'Tekst på omvendt overflade';

  @override
  String get themeEditorPairOutline => 'Kontur på overflade';

  @override
  String get settingsAppearanceNavigationHeader => 'Navigation';

  @override
  String get settingsAppearanceHorizontalNavTitle => 'Vandret navigationslinje';

  @override
  String get settingsAppearanceHorizontalNavSubtitle =>
      'Placer hovedafsnittene i en linje øverst i vinduet i stedet for ned ad venstre side. Kun skrivebordsvinduer, der er brede nok til sidebjælken, påvirkes.';

  @override
  String get settingsAppearanceTopNavSizeTitle =>
      'Størrelse på navigationslinjen';

  @override
  String get settingsAppearanceTopNavSizeCompact => 'Kompakt';

  @override
  String get settingsAppearanceTopNavSizeMedium => 'Mellem';

  @override
  String get settingsAppearanceTopNavSizeFull => 'Fuld størrelse';

  @override
  String get settingsAppearanceEasterEggsHeader => 'Påskeæg';

  @override
  String get settingsAppearanceSetListsHeader => 'Sætlister';

  @override
  String get settingsAppearanceFormationColoursHeader => 'Formationsfarver';

  @override
  String get settingsAppearanceColourDanceTitle =>
      'Farvenavngivne danse farver temaet';

  @override
  String get settingsAppearanceColourDanceSubtitle =>
      'En legende overraskelse: når du åbner en dans, hvis titel nævner en farve – som Baby Rose eller Blue Boy – farvetones visningen i den farve. Fra som standard, og den træder til side, når et højkontrasttema er aktivt, så læsbarheden altid vinder.';

  @override
  String get settingsAppearanceSetListColorTitle => 'Farvekod sætlisterækker';

  @override
  String get settingsAppearanceSetListColorSubtitle =>
      'Farveton hver danserække efter dens formationsfamilie (contra, mixer, square, …) – medmindre du har givet den formation sin egen farve, som så gælder. Danse markeret som mixer-danse får altid mixer-farvetonen, uanset formation. Formationen vises altid som tekst, så rækkerne forbliver læsbare uden farver.';

  @override
  String get settingsAppearanceFormationColoursTitle =>
      'Formationsetiketfarver';

  @override
  String get settingsAppearanceFormationColoursSubtitle =>
      'Fremhæv individuelle formationer i dine egne farver – f.eks. Becket (CW) i gult, Becket (CCW) i lyserødt – på dansekort, dansedetaljer, Fremfør-overskriften og sætlisterækker.';

  @override
  String get settingsAppearanceSelectedBadge => 'Valgt';

  @override
  String get settingsAppearancePreviewHeading => 'Aa Forhåndsvisning';

  @override
  String get settingsAppearancePreviewBody => 'Eksempel på brødtekst';

  @override
  String get settingsAppearanceNewThemeDefaultName => 'Mit tema';

  @override
  String settingsAppearanceCustomThemeSemantic(String name) {
    return 'Brugerdefineret tema $name';
  }

  @override
  String get settingsAppearanceThemeActionsTooltip => 'Temahandlinger';

  @override
  String get settingsDefaultsProgramHeader => 'Programstandarder';

  @override
  String get settingsDefaultsCallerLabel => 'Standardcaller';

  @override
  String get settingsDefaultsPrefilledHelper =>
      'Udfyldes i nye programmer; kan redigeres per program.';

  @override
  String get settingsDefaultsStartingProgramTitle => 'Startprogram';

  @override
  String get settingsDefaultsStartingProgramPickerTitle => 'Tilføj en dans';

  @override
  String get settingsDefaultsStartingProgramTextLabel => 'Notetekst';

  @override
  String get settingsDefaultsStartingProgramNoteLabel =>
      'Callernote (valgfrit)';

  @override
  String get settingsDefaultsStartingProgramUnavailableDance =>
      'Denne dans er ikke længere tilgængelig';

  @override
  String get settingsDefaultsDifficultyLevelEmpty =>
      'En sværhedsgrad skal have et navn.';

  @override
  String settingsDefaultsDifficultyLevelDuplicate(String label) {
    return 'Et niveau med navnet „$label“ findes allerede.';
  }

  @override
  String settingsDefaultsDifficultyLevelInUse(String label, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danse bruger $label. Ændr dem først.',
      one: '1 dans bruger $label. Ændr den først.',
    );
    return '$_temp0';
  }

  @override
  String get settingsDefaultsDifficultyLevelActionFailed =>
      'Sværhedsgraderne kunne ikke gemmes. Prøv igen.';

  @override
  String settingsDefaultsDifficultyLevelDeleted(String label) {
    return '„$label“ slettet.';
  }

  @override
  String get settingsDefaultsBandLabel => 'Standardband';

  @override
  String get settingsDefaultsDisplayHeader => 'Visningsstandarder';

  @override
  String get settingsDefaultsSortTitle => 'Samlingens sorteringsrækkefølge';

  @override
  String get settingsDefaultsSortSubtitle =>
      'Hvordan samlingen sorteres, når du åbner den. Du kan stadig ændre sorteringen under gennemsynet.';

  @override
  String get settingsDefaultsSortLastUsed => 'Senest brugt';

  @override
  String get settingsDefaultsProgramSortTitle =>
      'Sorteringsrækkefølge for programmer';

  @override
  String get settingsDefaultsProgramSortSubtitle =>
      'Hvordan programlisten sorteres, når du åbner den. Du kan stadig ændre sorteringen, mens du gennemser.';

  @override
  String get settingsDefaultsSortLastUsedSubtitle =>
      'Åbner med den sortering og retning, du sidst brugte.';

  @override
  String get settingsDefaultsSortAscending => 'Stigende';

  @override
  String get settingsDefaultsSortDescending => 'Faldende';

  @override
  String get settingsDefaultsCanonicalTitle =>
      'Åbn dansedetaljer med kanoniske termer';

  @override
  String get settingsDefaultsCanonicalSubtitle =>
      'Når Kanonisk figurtekst er aktiveret, åbner en dans med kanoniske rolle- og bevægelsesnavne i stedet for din aktive dialekt. Når den er deaktiveret, åbnes detaljer i din aktive dialekt, og denne indstilling bevares.';

  @override
  String get settingsDefaultsCollectionCardHeader => 'Felter på samlingskort';

  @override
  String get settingsDefaultsCollectionCardSubtitle =>
      'Vælg hvilke detaljer der vises på hver danserække. Alle felter vises som standard.';

  @override
  String get settingsCollectionRowExampleLabel =>
      'Kun et eksempel · ikke i din samling';

  @override
  String get settingsCollectionRowExampleSemantics =>
      'Eksempelrække, ikke i din samling. Den viser, hvordan dine indstillinger ændrer en danserække.';

  @override
  String get settingsCollectionRowExampleWarningsNote =>
      'Advarsler om figurer, der ikke kan læses, vises altid.';

  @override
  String get settingsCollectionRowExampleTitle => 'Eksempelreel';

  @override
  String get settingsCollectionRowExampleAuthor => 'A. Eksempel';

  @override
  String get settingsCollectionRowExampleTag => 'Ny';

  @override
  String get settingsCollectionRowExampleCustomField => 'Toneart';

  @override
  String get settingsCollectionRowExampleCustomFieldValue => 'G';

  @override
  String get settingsDefaultsCollectionCardAuthors => 'Forfattere';

  @override
  String get settingsDefaultsCollectionCardCalledCount => 'Antal gange callet';

  @override
  String get settingsDefaultsCollectionCardFormation => 'Formation';

  @override
  String get settingsDefaultsCollectionCardStatus => 'Status';

  @override
  String get settingsDefaultsCollectionCardLevel => 'Niveau';

  @override
  String get settingsDefaultsCollectionCardRating => 'Vurdering';

  @override
  String get settingsDefaultsCollectionCardTags => 'Tags';

  @override
  String get settingsDefaultsCollectionCardCustomFields =>
      'Brugerdefinerede felter';

  @override
  String get settingsDefaultsShareFieldsHeader => 'Delte dansefelter';

  @override
  String get settingsDefaultsShareFieldsSubtitle =>
      'Vælg hvilke oplysninger der vises, når du deler, kopierer eller eksporterer et program eller en dans. Melodier, hook og kilder er skjult, indtil du slår dem til; alt andet vises som standard.';

  @override
  String get settingsDefaultsShareFieldsAuthors => 'Forfattere';

  @override
  String get settingsDefaultsShareFieldsFormation => 'Formation';

  @override
  String get settingsDefaultsShareFieldsLevel => 'Niveau';

  @override
  String get settingsDefaultsShareFieldsMixer => 'Mixer';

  @override
  String get settingsDefaultsShareFieldsStatus => 'Status';

  @override
  String get settingsDefaultsShareFieldsPhraseStructure => 'Frase';

  @override
  String get settingsDefaultsShareFieldsCallingNotes => 'Callingnoter';

  @override
  String get settingsDefaultsShareFieldsWalkthrough => 'Gennemgang';

  @override
  String get settingsDefaultsShareFieldsTunes => 'Melodier';

  @override
  String get settingsDefaultsShareFieldsHook => 'Hook';

  @override
  String get settingsDefaultsShareFieldsSources => 'Kilder';

  @override
  String get settingsDefaultsShareFieldsMusic =>
      'Taktart, toneart, tempo og Barnes';

  @override
  String get settingsDefaultsCollectionFiltersHeader => 'Samlingsfiltre';

  @override
  String get settingsDefaultsCollectionFiltersSubtitle =>
      'Vælg hvilke filtre der vises, når du filtrerer samlingen, og når du vælger danse til et program. Alle filtre vises som standard. Når du skjuler et filter, ryddes dets valg.';

  @override
  String get settingsDefaultsImportHeader => 'Importstandarder';

  @override
  String get settingsDefaultsImportTagsTitle => 'Tags til importerede danse';

  @override
  String get settingsDefaultsImportTagsSubtitle =>
      'Føjes til hver ny dans, en import opretter, også danse fra en fil, nogen har delt med dig. Danse, der oprettes til et programs slots under import af programmet, får ikke tags.';

  @override
  String get settingsDefaultsImportTagsEmpty =>
      'Du har endnu ingen tags. Føj et til en dans i editoren, og vælg det derefter her.';

  @override
  String get settingsDefaultsAuthoringHeader =>
      'Standarder for oprettelse af danse';

  @override
  String get settingsDefaultsFreeTextEntryTitle => 'Fri tekstindtastning';

  @override
  String get settingsDefaultsAggressiveBeatsUpdateTitle =>
      'Genberegn figurernes taktslag aggressivt';

  @override
  String get settingsDefaultsAggressiveBeatsUpdateSubtitle =>
      'Når den er slået til, genberegner en ændring af en figurs bevægelse eller en parameter, der påvirker timing, straks dens antal taktslag – selv hvis det overskriver et antal taktslag, du selv har indtastet. Når den er slået fra (standard), ændres et antal taktslag, du har redigeret, kun automatisk, når du slår en balance-indstilling til eller fra, hvilket tilføjer eller fjerner 4 taktslag.';

  @override
  String get settingsDefaultsFigureShorthandsTitle => 'Figurkortformer';

  @override
  String get settingsDefaultsFigureShorthandsEmptySubtitle =>
      'Knyt korte tokens til en eller flere figurer, du kan indsætte under fri tekstindtastning.';

  @override
  String settingsDefaultsFigureShorthandsCountSubtitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kortformer defineret.',
      one: '1 kortform defineret.',
    );
    return '$_temp0';
  }

  @override
  String get settingsDefaultsFormTitle => 'Type';

  @override
  String get settingsDefaultsFormSubtitle =>
      'Den dansetype, en ny dans starter som. Du kan stadig ændre den for hver enkelt dans.';

  @override
  String get settingsDefaultsFormLastUsed => 'Senest brugt';

  @override
  String get settingsDefaultsFormationTitle => 'Formation';

  @override
  String get settingsDefaultsFormationSubtitle =>
      'Den formation en ny dans starter i. Du kan stadig ændre det per dans.';

  @override
  String get settingsDefaultsProgressionTitle => 'Progression';

  @override
  String get settingsDefaultsProgressionSubtitle =>
      'Den progression en ny dans starter med. Du kan stadig ændre det per dans.';

  @override
  String get settingsDefaultsPhraseLabel => 'Standardfrasestruktur';

  @override
  String get settingsDefaultsPhraseHelper =>
      'Indsættes i nye danse. Tom = standard 4×16 (A1 A2 B1 B2); ellers f.eks. 6*8*2.';

  @override
  String get settingsDefaultsStartingFiguresTitle => 'Startfigurer';

  @override
  String get settingsDefaultsStartingFiguresSubtitle =>
      'De figurer en ny dans starter med. Standard er otte stand still (8 taktslag hver); ryd for en blank ny dans. Kan redigeres per dans.';

  @override
  String get settingsDefaultsMoveDefaultsTitle => 'Bevægelsesstandarder';

  @override
  String get settingsDefaultsUserFiguresTitle => 'Standarder for Egne figurer';

  @override
  String get settingsDefaultsUserFiguresSubtitle =>
      'Hver af dine figurer har sine egne standarder: de værdier, den starter med, og dens taktslag. Vælg en for at ændre dem.';

  @override
  String get settingsDefaultsMoveDefaultsSubtitle =>
      'Foretrukne parameterværdier, der anvendes, når du indsætter en bevægelse, mens du indtaster en dans. Disse tilsidesætter bevægelsens indbyggede standarder; du kan stadig ændre enhver parameter på figuren bagefter. Ikke-angivne bevægelser og parametre bruger de indbyggede standarder.';

  @override
  String get settingsDefaultsAddMoveButton => 'Tilføj bevægelsesstandard';

  @override
  String get settingsDefaultsRemoveMoveTooltip => 'Fjern';

  @override
  String get settingsDefaultsMoveGone =>
      'Denne bevægelse er ikke længere tilgængelig.';

  @override
  String get settingsDefaultsMoveNoParams =>
      'Denne bevægelse har ingen parametre at angive standard for.';

  @override
  String get settingsFormationColoursTitle => 'Formationsfarver';

  @override
  String get settingsFormationColoursIntro =>
      'Giv en formation sin egen farve for at fylde ikonerne for dens danse med farven på rækkerne i danselister, fremhæve dens etiket i dansedetaljer og Fremfør-overskriften og farve dens sætlisterækker (mixer-danse beholder mixer-farven). Mens du vælger flere danse, er ikonerne afkrydsningsfelter, så en lille prik foran formationen viser farven i stedet. Kun de formationer, du tilpasser, fremhæves; de øvrige viser deres etiket som normalt. Formationen vises altid som tekst, så etiketter forbliver læsbare uden farver.';

  @override
  String get settingsFormationColoursListHeader => 'Formationer';

  @override
  String get settingsFormationColoursCustom => 'Brugerdefineret farve';

  @override
  String get settingsFormationColoursNotCustomised => 'Ikke tilpasset';

  @override
  String get settingsFormationColoursNotCustomisedSetLists =>
      'Ikke tilpasset · sætlister bruger familiefarven';

  @override
  String settingsFormationColoursResetTooltip(String label) {
    return 'Fjern farven fra $label';
  }

  @override
  String get settingsAppearanceTagColoursHeader => 'Tagfarver';

  @override
  String get settingsAppearanceTagColoursTitle => 'Tagfarver';

  @override
  String get settingsAppearanceTagColoursSubtitle =>
      'Giv et tag sin egen farve, så det skiller sig ud på dansekort og i dansedetaljer. Taggets navn vises altid også, så tags forbliver læsbare uden farve.';

  @override
  String get settingsTagColoursEmptyTitle => 'Ingen tags endnu';

  @override
  String get settingsTagColoursEmptyBody =>
      'Tilføj et tag til en dans, så vises det her.';

  @override
  String get settingsTagColoursSaveError =>
      'Kunne ikke gemme den farve. Prøv igen.';

  @override
  String get settingsTagColoursLoadError =>
      'Kunne ikke indlæse dine tags. Intet blev ændret. Prøv igen.';

  @override
  String get tagManagerTitle => 'Tags';

  @override
  String get tagManagerSearchHint => 'Søg i tags';

  @override
  String get tagManagerNameLabel => 'Tagnavn';

  @override
  String get tagManagerShowDances => 'Vis danse';

  @override
  String get tagManagerColour => 'Farve…';

  @override
  String get tagManagerRemoveColour => 'Fjern farve';

  @override
  String tagManagerDeletedSnack(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '„$name“ slettet fra $count danse',
      one: '„$name“ slettet fra 1 dans',
      zero: '„$name“ slettet',
    );
    return '$_temp0';
  }

  @override
  String tagManagerRenamedSnack(String from, String to) {
    return '„$from“ omdøbt til „$to“';
  }

  @override
  String tagManagerMergedSnack(String from, String into) {
    return '„$from“ flettet ind i „$into“';
  }

  @override
  String tagManagerMergedSeveralSnack(int count, String into) {
    return 'Samlede $count tags i „$into“';
  }

  @override
  String get authorManagerTitle => 'Forfattere';

  @override
  String get authorManagerSearchHint => 'Søg i forfattere';

  @override
  String get authorManagerNameLabel => 'Forfatternavn';

  @override
  String get authorManagerEmptyTitle => 'Ingen forfattere endnu';

  @override
  String get authorManagerEmptyBody =>
      'Forfattere, du angiver på en dans, vises her.';

  @override
  String get authorManagerLoadError =>
      'Kunne ikke indlæse dine forfattere. Intet blev ændret. Prøv igen.';

  @override
  String authorManagerMergedSeveralSnack(int count, String into) {
    return 'Samlede $count forfattere i „$into“';
  }

  @override
  String get sourceManagerTitle => 'Kilder';

  @override
  String get sourceManagerSearchHint => 'Søg i kilder';

  @override
  String get sourceManagerTitleLabel => 'Kildens titel';

  @override
  String get sourceManagerEmptyTitle => 'Ingen kilder endnu';

  @override
  String get sourceManagerEmptyBody =>
      'Bøger og websteder, du citerer på en dans, vises her.';

  @override
  String get sourceManagerLoadError =>
      'Kunne ikke indlæse dine kilder. Intet blev ændret. Prøv igen.';

  @override
  String get libraryManagerClearSearch => 'Ryd søgning';

  @override
  String get libraryManagerNotUsed => 'Ikke brugt';

  @override
  String get libraryManagerSortTooltip => 'Sortér';

  @override
  String get libraryManagerSortByName => 'Navn';

  @override
  String get libraryManagerSortByDanceCount => 'Antal danse';

  @override
  String get libraryManagerNoMatches => 'Intet matcher din søgning.';

  @override
  String libraryManagerDanceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danse',
      one: '1 dans',
      zero: 'Ikke brugt',
    );
    return '$_temp0';
  }

  @override
  String libraryManagerActionsTooltip(String name) {
    return 'Handlinger for $name';
  }

  @override
  String get libraryManagerRename => 'Omdøb';

  @override
  String libraryManagerRenameTitle(String name) {
    return 'Omdøb „$name“';
  }

  @override
  String get libraryManagerMergeInto => 'Flet ind i…';

  @override
  String libraryManagerMergePickerTitle(String name) {
    return 'Flet „$name“ ind i…';
  }

  @override
  String get libraryManagerMergeOfferTitle => 'Navnet er allerede i brug';

  @override
  String libraryManagerMergeOfferOne(String existing, String from) {
    return '„$existing“ findes allerede. Flet „$from“ ind i den?';
  }

  @override
  String libraryManagerMergeOfferOneRenamed(
    String existing,
    String from,
    String name,
  ) {
    return '„$existing“ findes allerede. Flet „$from“ ind i den og kald den „$name“?';
  }

  @override
  String libraryManagerMergeOfferSeveral(String name, String from) {
    return 'Flere poster hedder allerede „$name“. Vælg den, „$from“ skal flettes ind i; de andre flettes også ind i den.';
  }

  @override
  String get libraryManagerMerge => 'Flet';

  @override
  String libraryManagerUndoConflict(String name) {
    return 'Kunne ikke fortryde: „$name“ bruges nu af en anden post.';
  }

  @override
  String get libraryManagerEditFailed =>
      'Kunne ikke gemme den ændring. Prøv igen.';

  @override
  String get libraryManagerEditDetails => 'Rediger detaljer…';

  @override
  String libraryManagerRenamedSnack(String from, String to) {
    return '„$from“ omdøbt til „$to“';
  }

  @override
  String libraryManagerMergedSnack(String from, String into) {
    return '„$from“ flettet ind i „$into“';
  }

  @override
  String libraryManagerDeletedSnack(String name) {
    return '„$name“ slettet';
  }

  @override
  String libraryManagerMergeConfirmTitle(String from, String into) {
    return 'Flet „$from“ ind i „$into“?';
  }

  @override
  String get libraryManagerMergeDropsHeading =>
      'Disse detaljer er forskellige. Den flettede post beholder sine egne, og disse kasseres:';

  @override
  String libraryManagerMergeDroppedLine(String field, String value) {
    return '$field: $value';
  }

  @override
  String get settingsGeneralLibraryHeader => 'Danse';

  @override
  String get settingsGeneralSortIgnoreArticlesTitle =>
      'Ignorer foranstillede artikler ved sortering';

  @override
  String get settingsGeneralSortIgnoreArticlesSubtitle =>
      'Når den er slået til, alfabetiserer danselisten titler og ignorerer et foranstillet „the“, „a“ eller „an“ – så „The Nice Combination“ sorteres under N. Slå den fra for at sortere efter den bogstavelige titel.';

  @override
  String get settingsGeneralVenuesHeader => 'Spillesteder';

  @override
  String get settingsGeneralVenueEntityModeTitle =>
      'Brug genanvendelige spillestedsposter';

  @override
  String get settingsGeneralVenueEntityModeSubtitle =>
      'Gør spillesteder til genanvendelige poster med adresse, kontakter og tidsplan, som mange programmer kan dele, og som du redigerer ét sted. Når den er slået fra, er et programs spillested et simpelt fritekstfelt. Skiftet er tabsfrit – dit indtastede spillested og eventuel tilknyttet post bevares begge.';

  @override
  String get settingsGeneralManageVenuesTitle => 'Administrer spillesteder';

  @override
  String get settingsGeneralManageVenuesSubtitle =>
      'Gennemse, rediger og slet dine genanvendelige spillestedsposter.';

  @override
  String get settingsGeneralProgramsHeader => 'Programmer';

  @override
  String get settingsSharingHeader => 'Deling';

  @override
  String get settingsSharingTitleTitle =>
      'Medtag programtitel, når en sætliste deles';

  @override
  String get settingsSharingCallerBandTitle =>
      'Medtag caller og band, når en sætliste deles';

  @override
  String get settingsSharingDateVenueTitle =>
      'Medtag dato, tidspunkter og spillested, når en sætliste deles';

  @override
  String get settingsSharingSubtitle =>
      'Disse valg gælder kun sætlisten som kopieret eller delt tekst. Delte programfiler udelader honorar og programmets dialekt til Fremfør.';

  @override
  String get settingsGeneralMatrixExactCollisionTitle =>
      'Markér kun nøjagtigt overlappende taktslag';

  @override
  String get settingsGeneralMatrixExactCollisionSubtitle =>
      'I programmeringsmatrixen markeres en gentaget bevægelse mellem to danse i træk kun, når dens taktslag rent faktisk overlapper – ikke blot når den falder i samme navngivne frase (A1, A2, B1, B2…). Slå fra for at markere enhver gentagelse i samme frase, selv hvis taktslagene ikke overlapper.';

  @override
  String get settingsProgramAutoCommitTitle =>
      'Gem programændringer automatisk';

  @override
  String get settingsProgramAutoCommitSubtitle =>
      'Når funktionen er slået til, gemmes gyldige ændringer, mens du arbejder, så du ikke bliver spurgt, om de skal kasseres, når du forlader editoren. Slå den fra for at gemme programmer eksplicit.';

  @override
  String get settingsProgramShowPayTitle => 'Vis honorar';

  @override
  String get settingsProgramShowPaySubtitle =>
      'Når den er slået fra, skjuler editoren, oversigten og programregnearket honoraret. Honorar, der allerede er indtastet, bevares og vises igen, når du slår den til igen.';

  @override
  String get settingsProgramRepeatedDancesTitle => 'Gentagne danse';

  @override
  String get settingsProgramRepeatedDancesSubtitle =>
      'Hvad programbyggeren gør, når du tilføjer en dans, som programmet allerede har.';

  @override
  String get settingsProgramRepeatedDancesAsk => 'Spørg først';

  @override
  String get settingsProgramRepeatedDancesMark => 'Markér på listen';

  @override
  String get settingsProgramRepeatedDancesAdd => 'Tilføj den bare';

  @override
  String get settingsMatrixColumnsHeader => 'Matrixkolonner';

  @override
  String get settingsMatrixColumnsSubtitle =>
      'Omarranger, omdøb eller fjern kolonnerne i programmeringsmatrixen. Ændringer gælder for alle programmer.';

  @override
  String settingsMatrixColumnsDragToReorder(String label) {
    return 'Træk for at omarrangere kolonnen $label';
  }

  @override
  String get settingsMatrixColumnsRenamedBadge => 'Omdøbt';

  @override
  String get settingsMatrixColumnsRenameTooltip => 'Omdøb kolonne';

  @override
  String get settingsMatrixColumnsRemoveTooltip => 'Fjern kolonne';

  @override
  String get settingsMatrixColumnsRestoreTooltip => 'Gendan kolonne';

  @override
  String get settingsMatrixColumnsRenameTitle => 'Omdøb kolonne';

  @override
  String get settingsMatrixColumnsRenameLabel => 'Kolonneetiket';

  @override
  String get settingsMatrixColumnsResetRemoved => 'Gendan fjernede kolonner';

  @override
  String get settingsMatrixColumnsResetTrue => 'Gendan alle standarder';

  @override
  String get settingsMatrixColumnsResetTrueTitle => 'Gendan alle standarder?';

  @override
  String get settingsMatrixColumnsResetTrueBody =>
      'Dette rydder alle omarrangeringer, omdøbninger og fjernelser af kolonner – inklusive eventuelle brugerdefinerede kolonner – og fører matrixen tilbage til dens standardkolonner. Dette kan ikke fortrydes.';

  @override
  String get settingsMatrixColumnsResetTrueConfirm => 'Gendan standarder';

  @override
  String get settingsMatrixColumnsParameterizedAdd =>
      'Tilføj parameteriseret kolonne';

  @override
  String get settingsMatrixColumnsParameterizedTitle =>
      'Tilføj parameteriseret kolonne';

  @override
  String get settingsMatrixColumnsParameterizedEditTitle =>
      'Rediger parameteriseret kolonne';

  @override
  String get settingsMatrixColumnsParameterizedMove => 'Bevægelse';

  @override
  String get settingsMatrixColumnsParameterizedConstraints =>
      'Præcise parametre at matche';

  @override
  String get settingsMatrixColumnsParameterizedNoParams =>
      'Denne bevægelse har ingen parametre.';

  @override
  String get settingsMatrixColumnsParameterizedLabel => 'Kolonnenavn';

  @override
  String get settingsMatrixColumnsParameterizedEdit => 'Rediger matchdetaljer';

  @override
  String get settingsMatrixColumnsParameterizedDelete =>
      'Slet parameteriseret kolonne';

  @override
  String get settingsMatrixColumnsCompoundAdd => 'Tilføj sammensat kolonne';

  @override
  String get settingsMatrixColumnsCompoundTitle => 'Tilføj sammensat kolonne';

  @override
  String get settingsMatrixColumnsCompoundEditTitle =>
      'Rediger sammensat kolonne';

  @override
  String get settingsMatrixColumnsCompoundSteps => 'Trin';

  @override
  String get settingsMatrixColumnsCompoundMove => 'Bevægelse';

  @override
  String get settingsMatrixColumnsCompoundParameters => 'Eksakte parametre';

  @override
  String get settingsMatrixColumnsCompoundAddStep => 'Tilføj trin';

  @override
  String get settingsMatrixColumnsCompoundRemoveStep => 'Fjern trin';

  @override
  String get settingsMatrixColumnsCompoundMoveUp => 'Flyt trin tidligere';

  @override
  String get settingsMatrixColumnsCompoundMoveDown => 'Flyt trin senere';

  @override
  String get settingsMatrixColumnsCompoundLabel => 'Kolonnenavn';

  @override
  String get settingsMatrixColumnsCompoundEdit => 'Rediger sekvens';

  @override
  String get settingsMatrixColumnsCompoundDelete => 'Slet sammensat kolonne';

  @override
  String get settingsGeneralPerformanceHeader => 'Fremfør';

  @override
  String get settingsGeneralAutoSizePerformTitle =>
      'Tilpas Fremfør-kort automatisk';

  @override
  String get settingsGeneralAutoSizePerformSubtitle =>
      'Skalér hvert kort, så det passer på skærmen, men aldrig mindre end din sædvanlige tekststørrelse: en længere dans eller et længere slot ruller i stedet. Slå den fra for at angive størrelsen selv med A- / A+.';

  @override
  String get settingsShowIndividualPerformTimerTitle =>
      'Vis timer, når du fremfører én dans';

  @override
  String get settingsShowIndividualPerformTimerSubtitle =>
      'Vis den forløbne tid, mens du fremfører en enkelt dans. Timeren starter, når den vises, og kan sættes på pause.';

  @override
  String get settingsConfirmPerformExitTitle =>
      'Bekræft, før du forlader Fremfør';

  @override
  String get settingsConfirmPerformExitSubtitle =>
      'Spørg, før lukkeknappen eller Tilbage tager dig ud af Fremfør. Slå det fra for at forlade med ét tryk; Fremfør for et program husker din plads i begge tilfælde.';

  @override
  String get settingsShowProgramSlotCallerNotesTitle =>
      'Vis callernoter, når du fremfører et program';

  @override
  String get settingsShowProgramSlotCallerNotesSubtitle =>
      'Vis callernoter, der ikke er tomme, for hvert slot over dansens titel, når du fremfører et program.';

  @override
  String get settingsCallingHistoryWhatCountsHeader =>
      'Callinghistorik: hvad der tæller';

  @override
  String get settingsGeneralRequirePerformedForHistoryTitle =>
      'Kræv „markér som fremført“ for callinghistorik';

  @override
  String get settingsGeneralRequirePerformedForHistorySubtitle =>
      'Afgør, hvad der tæller som callet. Når den er slået til, tæller kun slots, der er markeret som fremført, alle de steder, hvor callinghistorik bruges: historiklisten, antal calls (×N), Callet-filteret og sorteringen Sidst callet. Når den er slået fra, tæller et slot, så snart dets program indeholder dansen. Et slot, som dette udelader, forbliver udeladt, uanset hvad indstillingerne for datering og sortering siger.';

  @override
  String get settingsGeneralShowPerformedTogglesTitle =>
      'Vis knapper til markering som fremført';

  @override
  String get settingsGeneralShowPerformedTogglesSubtitle =>
      'Når den er slået til, har hver dans i programvisningen en knap til at markere den som fremført eller ej, uden at åbne editoren. Når den er slået fra, viser rækkerne kun, om en dans er fremført.';

  @override
  String get settingsGeneralMarkAllSetsStatusTitle =>
      'Markér alle som fremført sætter status';

  @override
  String get settingsGeneralMarkAllSetsStatusSubtitle =>
      'Når den er slået til, sætter Markér alle som fremført også programmets status til Fremført, og Fortryd sætter begge tilbage. Når den er slået fra, forbliver status uændret.';

  @override
  String get settingsGeneralRequireEventDateForHistoryTitle =>
      'Kræv en begivenhedsdato for callinghistorik';

  @override
  String get settingsGeneralRequireEventDateForHistorySubtitle =>
      'Afgør, hvad der tæller som callet. Når den er slået til, tæller et program uden begivenhedsdato ingen steder, hvor callinghistorik bruges, før du giver det en. Duplikerede og modtagne programmer kommer uden dato. Når den er slået fra, tæller et program, uanset om det har en dato. Et program, som dette udelader, forbliver udeladt, uanset hvad indstillingerne for datering og sortering siger.';

  @override
  String get settingsCallingHistoryDateSortHeader =>
      'Callinghistorik: datering og sortering';

  @override
  String get settingsCallingHistoryProgramControlsHeader =>
      'Callinghistorik: knapper på et program';

  @override
  String get settingsRecencyRequireEventDateTitle =>
      'Tidsvinduer tæller kun programmer med dato';

  @override
  String get settingsRecencyRequireEventDateSubtitle =>
      'Ændrer kun tidsvinduerne i Callet-filteret, aldrig optællingerne. Når den er slået til, ligger et program uden begivenhedsdato ikke i noget vindue, selvom dets danse stadig tæller som callet. Når den er slået fra, dateres et program uden dato efter, hvornår dets slot blev markeret som fremført, ellers efter hvornår det sidst blev redigeret.';

  @override
  String get settingsRecencyRequirePerformedTitle =>
      'Tidsvinduer tæller kun slots markeret som fremført';

  @override
  String get settingsRecencyRequirePerformedSubtitle =>
      'Ændrer kun tidsvinduerne i Callet-filteret, aldrig optællingerne. Når den er slået til, ligger et slot, der ikke er markeret som fremført, ikke i noget vindue, selvom det stadig tæller som callet. Indtil du selv vælger, følger den indstillingen om krav om fremført ovenfor.';

  @override
  String get settingsHistoryOrderIgnoreUndatedTitle =>
      'Historikrækkefølge og Sidst callet ignorerer programmer uden dato';

  @override
  String get settingsHistoryOrderIgnoreUndatedSubtitle =>
      'Ændrer kun rækkefølgen i en dans\' historik og sorteringen Sidst callet, aldrig optællingerne. Når den er slået til, står et program uden begivenhedsdato efter dem med dato og giver ingen dato for Sidst callet. Når den er slået fra, sorteres det efter, hvornår dets slot blev markeret som fremført, ellers efter hvornår det sidst blev redigeret.';

  @override
  String get settingsHistoryOrderIgnoreUnperformedTitle =>
      'Historikrækkefølge og Sidst callet ignorerer slots, der ikke er markeret som fremført';

  @override
  String get settingsHistoryOrderIgnoreUnperformedSubtitle =>
      'Ændrer kun rækkefølgen i en dans\' historik og sorteringen Sidst callet, aldrig optællingerne. Når den er slået til, står et slot, der ikke er markeret som fremført, efter de øvrige og giver ingen dato for Sidst callet. Når den er slået fra, sorteres det efter sit programs dato.';

  @override
  String get settingsGeneralTrackHistoryForAllCallersTitle =>
      'Spor callinghistorik for alle callere';

  @override
  String get settingsGeneralTrackHistoryForAllCallersSubtitle =>
      'Når den er slået fra, og der er valgt en standardcaller, omfatter callinghistorik og antal programmer ledet af den caller samt programmer uden registreret caller (behandlet som dine egne). Når den er slået til – eller når der ikke er valgt en standardcaller – spores alle programmer, der indeholder dansen.';

  @override
  String get settingsProgramVenueCallCountTitle =>
      'Gentagne spillesteder i callinghistorikken';

  @override
  String get settingsProgramVenueCallCountSubtitle =>
      'Vis de øverste spillesteder, hvor en dans blev callet mere end én gang. Vælg „Vis ikke“ for at skjule denne oversigt.';

  @override
  String settingsProgramVenueCallCountOption(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count spillesteder',
      one: '1 spillested',
      zero: 'Vis ikke',
    );
    return '$_temp0';
  }

  @override
  String get settingsAppearanceDancePagesHeader => 'Dansesider';

  @override
  String get settingsAppearanceDanceSidePanelTitle =>
      'Dansedetaljer ved siden af figurerne';

  @override
  String get settingsAppearanceDanceSidePanelSubtitle =>
      'I et bredt vindue viser en dans\' side figurerne i én kolonne og noter, gennemgang, melodier, links og historik ved siden af, og danseeditoren viser titlen og figurerne i én kolonne og kreditering, formation, musik og noter ved siden af. Smalle vinduer og telefoner er uændrede.';

  @override
  String get settingsFigureCountFormatHeader => 'Figurernes længde';

  @override
  String get settingsFigureCountFormatDescription =>
      'Hvordan hver figurs længde skrives foran den i dansevisningen, figureditoren og Fremfør. Skærmlæsere, eksport og udskrifter angiver stadig længden i ord.';

  @override
  String get settingsFigureCountFormatBeats => 'Taktslag: 8 taktslag';

  @override
  String get settingsFigureCountFormatNumber => 'Tal: 8';

  @override
  String get settingsFigureCountFormatParenthesized => 'I parentes: (8)';

  @override
  String get settingsFigureCountFormatBars => 'Takter: 4 takter';

  @override
  String get settingsFigureCountFormatBarRange => 'Taktnumre: 5–8';

  @override
  String get settingsGeneralCapitalizeFiguresTitle => 'Skriv figurer med stort';

  @override
  String get settingsGeneralCapitalizeFiguresSubtitle =>
      'Når den er slået til, begynder hver figur i dansevisningen, Fremfør og figureditoren med et stort bogstav („Neighbors allemande left“). Når den er slået fra, vises figurer som skrevet; indbyggede figurer begynder med lille bogstav, som i ContraDB. Kun figurernes udseende disse steder ændres; eksport, søgning, synkroniseringssammenligninger og skærmlæserens formulering er upåvirket.';

  @override
  String get settingsGeneralNumberedHeadingsTitle =>
      'Vis nummererede overskrifter ens';

  @override
  String get settingsGeneralNumberedHeadingsSubtitle =>
      'Når den er slået til, vises overskrifter, der nummererer en dans’ dele, f.eks. „Second Figure“ eller „II“, alle som „Part 2“ i dansevisningen, Fremfør og på udskrift. Andre overskrifter beholder deres ordlyd, og det gør alle overskrifter i en dans også, når numrene ikke er 1, 2, 3. Når den er slået fra, vises overskrifter som skrevet. Selve dansen, tekst- og fileksport og synkroniseringssammenligninger er upåvirket.';

  @override
  String get settingsGeneralLibraryTagsTitle => 'Tags';

  @override
  String get settingsGeneralLibraryTagsSubtitle =>
      'Omdøb, flet, farvelæg og slet dine tags.';

  @override
  String get settingsGeneralLibraryAuthorsTitle => 'Forfattere';

  @override
  String get settingsGeneralLibraryAuthorsSubtitle =>
      'Omdøb, flet og slet forfattere, og rediger deres detaljer.';

  @override
  String get settingsGeneralLibrarySourcesTitle => 'Kilder';

  @override
  String get settingsGeneralLibrarySourcesSubtitle =>
      'Omdøb, flet og slet kilder, og rediger deres detaljer.';

  @override
  String get settingsGeneralAccessibilityHeader => 'Tilgængelighed';

  @override
  String get settingsGeneralReduceMotionTitle => 'Reducer bevægelse';

  @override
  String get settingsGeneralReduceMotionSubtitle =>
      'Dæmp eller spring ikke-essentielle animationer over, f.eks. animeret rulning ved flytning mellem søgeresultater eller figurer.';

  @override
  String get settingsGeneralVerboseFiguresTitle =>
      'Vis altid udvidet figurtekst';

  @override
  String get settingsGeneralVerboseFiguresSubtitle =>
      'Vis den fulde talte figurtekst på skærmen i dansevisningen, ikke kun til skærmlæsere. Slå den fra for at få den korte notation.';

  @override
  String get settingsGeneralDecimalTurnsTitle =>
      'Vis drejninger som decimaltal';

  @override
  String get settingsGeneralDecimalTurnsSubtitle =>
      'Vis drejninger og rotationer som decimaltal (0,75) i stedet for brøker (¾). Skærmlæserteksten er upåvirket.';

  @override
  String get settingsGeneralConfirmBeforeDeleteTitle => 'Bekræft før sletning';

  @override
  String get settingsGeneralConfirmBeforeDeleteSubtitle =>
      'Spørg, før gemte elementer, du kan gendanne, slettes. Sværhedsgrader og sletning via swipe springer denne bekræftelse over. Sletninger, der ikke kan fortrydes, kræver altid bekræftelse.';

  @override
  String get settingsGeneralUndoPromptTitle => 'Fortryd-besked';

  @override
  String get settingsGeneralUndoPromptSubtitle =>
      'Hvor længe Fortryd bliver på skærmen, efter du har slettet eller ændret noget. Den bliver også, mens du peger på den eller går til den med tastaturet.';

  @override
  String settingsGeneralUndoPromptSeconds(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds sekunder',
      one: '1 sekund',
    );
    return '$_temp0';
  }

  @override
  String get settingsGeneralUndoPromptUntilClosed => 'Indtil jeg lukker den';

  @override
  String get settingsGeneralDeletedItemsHeader => 'For nylig slettet';

  @override
  String get settingsGeneralSoftDeleteRetentionTitle =>
      'Behold for nylig slettede elementer i';

  @override
  String get settingsGeneralSoftDeleteRetentionSubtitle =>
      'Slettede danse og programmer bevares i denne periode, inden de fjernes permanent ved appopstart. Med Enhedssynkronisering gælder det på alle dine enheder: et delt element ryddes overalt, og kun en lille sletningspost bliver tilbage. „Aldrig“ bevarer dem, indtil du selv sletter dem permanent.';

  @override
  String settingsGeneralSoftDeleteRetentionDays(int days) {
    return '$days dage';
  }

  @override
  String get settingsGeneralSoftDeleteRetentionNever => 'Aldrig';

  @override
  String get syncReviewSettingsTitle => 'Synkroniseringsbeslutninger';

  @override
  String get syncReviewSettingsSubtitle =>
      'Bestem, hvordan konflikter mellem dine enheder skal løses, når synkroniseringen ikke selv kan afgøre dem.';

  @override
  String get syncReviewTitle => 'Synkroniseringsbeslutninger';

  @override
  String get syncReviewLoading => 'Indlæser synkroniseringsbeslutninger';

  @override
  String get syncReviewEmpty =>
      'Der er ingen synkroniseringsbeslutninger, der venter på dig.';

  @override
  String get syncReviewIntro =>
      'Disse poster kræver en beslutning, før en ændring fra en anden enhed kan anvendes.';

  @override
  String get syncReviewLoadFailed =>
      'Kunne ikke indlæse synkroniseringsbeslutningerne. Prøv igen.';

  @override
  String get syncReviewResolved => 'Synkroniseringsbeslutning anvendt.';

  @override
  String get syncReviewActionFailed =>
      'Kunne ikke anvende den synkroniseringsbeslutning. Elementet blev beholdt, så du kan prøve igen.';

  @override
  String get syncReviewKindChoreographer => 'Forfatter';

  @override
  String get syncReviewKindTag => 'Tag';

  @override
  String get syncReviewKindCustomField => 'Brugerdefineret felt';

  @override
  String get syncReviewKindDifficulty => 'Sværhedsgrad';

  @override
  String get syncReviewKindDance => 'Dans';

  @override
  String get syncReviewKindProgram => 'Program';

  @override
  String get syncReviewKindPublishedSource => 'Udgivet kilde';

  @override
  String get syncReviewKindVenue => 'Spillested';

  @override
  String get syncReviewKindSetting => 'Indstilling';

  @override
  String get syncReviewKindGlossaryEntry => 'Din figur';

  @override
  String get syncReviewKindFigureNote => 'Dine noter til en figur';

  @override
  String syncConflictFigureNoteTitle(String figure) {
    return 'Dine noter til $figure';
  }

  @override
  String syncReviewLocalRecord(String id) {
    return 'På denne enhed: $id';
  }

  @override
  String syncReviewPeerRecord(String identity) {
    return 'Fra den anden enhed: $identity';
  }

  @override
  String get syncReviewTombstoneReason =>
      'En anden enhed slettede en tilsvarende post, som denne enhed oprettede.';

  @override
  String get syncReviewDanceAmbiguityReason =>
      'Ikke-slettede danse har samme titel, men forskellig koreografi.';

  @override
  String get syncReviewRenameCollisionReason =>
      'En anden enhed har omdøbt denne post til et navn, som en anden post her allerede bruger.';

  @override
  String get syncReviewMergeDiscardsContactsTitle => 'Flet disse forfattere?';

  @override
  String get syncReviewMergeDiscardsContactsBody =>
      'Kun én post bliver beholdt. E-mailadressen, placeringen og markeringen som afdød på den anden er kun gemt på denne enhed og går tabt. Det kan ikke fortrydes.';

  @override
  String get syncReviewCounterpartDeleted =>
      'Den anden post er slettet, så de to kan ikke flettes sammen. Brug „Behold begge“ for at give den et andet navn.';

  @override
  String get syncReviewUnsupportedReason =>
      'Denne synkroniseringskonflikt er bevaret indtil videre; ingen sikker handling er tilgængelig her.';

  @override
  String get syncReviewUnsupportedAction =>
      'Behold denne post for nu; en senere synkronisering eller appopdatering kan måske håndtere den.';

  @override
  String get syncReviewMergeAction => 'Flet';

  @override
  String get syncReviewKeepBothAction => 'Behold begge';

  @override
  String get syncReviewKeepBothTitle => 'Vælg et nyt lokalt navn';

  @override
  String get syncReviewNewNameLabel => 'Nyt lokalt navn';

  @override
  String get syncReviewNameRequired => 'Indtast et navn.';

  @override
  String get syncReviewNameNotDistinct => 'Vælg et andet navn.';

  @override
  String get syncReviewCandidateInvalid =>
      'Den gemte ændring fra en anden enhed er ugyldig, så den blev bevaret.';

  @override
  String get syncReviewCandidateChanged =>
      'Den gemte ændring fra en anden enhed er ikke længere aktuel, så den blev bevaret.';

  @override
  String get syncReviewTargetMissing =>
      'Den lokale post er ikke længere tilgængelig, så beslutningen blev bevaret.';

  @override
  String get syncReviewCandidateAlreadyPresent =>
      'Posten fra den anden enhed findes allerede her, så beslutningen blev bevaret.';

  @override
  String get settingsGeneralImportHeader => 'Import';

  @override
  String get settingsGeneralImportDancesSubtitle =>
      'Tilføj danse til din samling fra The Caller\'s Box eller ContraDB, et regneark eller en tekstfil, en Caller\'s Compendium-fil eller et Caller\'s Companion- eller Dance Organiser-bibliotek. Du gennemgår hver dans og bekræfter, inden noget tilføjes.';

  @override
  String get settingsGeneralImportEllipsisAction => 'Importér…';

  @override
  String get settingsGeneralReparseCustomFiguresTitle =>
      'Genkontrollér ukendte figurer';

  @override
  String get settingsGeneralReparseCustomFiguresSubtitle =>
      'Tjek importerede danse igen, hvis figurer blev gemt som ukendte figurer, fordi de ikke kunne genkendes ved importen. Hvis appen nu kan genkende dem, opgraderes de på stedet; dine tags, vurderinger og noter bevares. Du får vist en forhåndsvisning og bekræfter, før noget ændres.';

  @override
  String get settingsGeneralReparseCustomFiguresAction => 'Genkontrollér…';

  @override
  String get settingsGeneralBackupRestoreHeader =>
      'Sikkerhedskopiering og gendannelse';

  @override
  String get backupExported => 'Sikkerhedskopi eksporteret.';

  @override
  String get backupExportFailed =>
      'Kunne ikke eksportere en sikkerhedskopi. Dine data er uændrede. Prøv igen.';

  @override
  String get backupRestoreIntegrityFailed =>
      'Denne sikkerhedskopi bestod ikke sikkerhedstjekket, så den kan være beskadiget eller være ændret efter eksporten. Gendannelsen blev annulleret, og dine data er uændrede.';

  @override
  String get backupRestoreIncompatibleVersion =>
      'Denne sikkerhedskopi indeholder elementer, som denne version af appen ikke kan læse (den kan stamme fra en nyere version), så gendannelsen blev annulleret. Dine data er uændrede.';

  @override
  String get backupRestoreMissingAppSection =>
      'Denne sikkerhedskopi indeholder ikke dine appindstillinger, temaer eller dialekter, så den kan ikke erstatte dine nuværende data. Gendannelsen blev annulleret, og dine data er uændrede.';

  @override
  String get backupRestoreInvalidFile =>
      'Kunne ikke gendanne: filen er ikke en gyldig sikkerhedskopi. Dine data er uændrede.';

  @override
  String backupRestoreSkippedProblems(int count) {
    return 'Sikkerhedskopi gendannet med $count problem(er) sprunget over.';
  }

  @override
  String get backupRestored => 'Sikkerhedskopi gendannet.';

  @override
  String backupRestoreRemovedEventRules(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count aftenregler blev slettet, fordi sikkerhedskopien ikke har deres gemte søgninger.',
      one:
          '1 aftenregel blev slettet, fordi sikkerhedskopien ikke har dens gemte søgning.',
    );
    return '$_temp0';
  }

  @override
  String get backupRestoreFailed =>
      'Kunne ikke gendanne sikkerhedskopien. Prøv igen.';

  @override
  String get backupRestoreSettingsFailed =>
      'Dine danse og programmer blev gendannet, men dine gemte indstillinger kunne ikke anvendes. Dit gendannede indhold er sikkert. Du kan prøve at anvende dem igen.';

  @override
  String get backupRestoreSettingsRetryAction => 'Prøv igen';

  @override
  String get backupRestoreSettingsRetried => 'Indstillinger anvendt.';

  @override
  String get backupExportTitle => 'Eksportér en sikkerhedskopi';

  @override
  String get backupExportSubtitle =>
      'Gem hele dit bibliotek i én JSON-fil, som du kan opbevare sikkert eller flytte til en anden enhed. Den indeholder dine danse, programmer, brugerdefinerede felter, dialekter, temaer og indstillinger.';

  @override
  String get backupExportAction => 'Eksportér';

  @override
  String get backupRestoreTitle => 'Gendan fra en sikkerhedskopi';

  @override
  String get backupRestoreSubtitle =>
      'Erstat alt, hvad der er i appen nu, med indholdet af en sikkerhedskopi. Det kan ikke fortrydes.';

  @override
  String get backupRestoreAction => 'Gendan';

  @override
  String get backupReminderTitle => 'Påmindelse om sikkerhedskopi';

  @override
  String get backupLastBackupNever => 'Seneste sikkerhedskopi: aldrig';

  @override
  String backupLastBackupDate(String date) {
    return 'Seneste sikkerhedskopi: $date';
  }

  @override
  String get backupReminderOff => 'Fra';

  @override
  String get backupReminderWeekly => 'Ugentlig';

  @override
  String get backupReminderMonthly => 'Månedlig';

  @override
  String get backupOverdueHint =>
      'Det er et stykke tid siden din seneste sikkerhedskopi – overvej at eksportere en nu.';

  @override
  String get backupReminderBannerText =>
      'Din sikkerhedskopi er forsinket. Eksportér en nu for at holde dit bibliotek sikkert.';

  @override
  String get backupReminderBannerExport => 'Eksportér sikkerhedskopi';

  @override
  String get backupReminderBannerNotNow => 'Ikke nu';

  @override
  String get backupRestoreDialogBody =>
      'Gendannelse erstatter alt, hvad der er i appen nu (din samling, dine programmer, dialekter, temaer og indstillinger), med sikkerhedskopiens indhold. Det kan ikke fortrydes.';

  @override
  String get backupRestoreDialogSyncNote =>
      'Denne enhed er forbundet til Enhedssynkronisering. Alt, hvad Enhedssynkronisering overfører, og som er ændret på en af de enheder, du synkroniserer med, efter at denne sikkerhedskopi blev lavet, kommer tilbage fra den enhed ved næste synkronisering – også ændringer, der er foretaget her og allerede synkroniseret. Alt andet får sikkerhedskopiens version.';

  @override
  String get backupChooseFileAction => 'Vælg fil…';

  @override
  String get backupChooseFileFailed =>
      'Kunne ikke læse den fil. Vælg den igen, eller vælg en anden fil.';

  @override
  String get backupPasteJsonLabel => 'Eller indsæt sikkerhedskopi-JSON';

  @override
  String get backupReplaceAllDataAction => 'Erstat alle data';

  @override
  String backupFileSummary(String date, int dances, int programs, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      dances,
      locale: localeName,
      other: '$dances danse',
      one: '$dances dans',
    );
    String _temp1 = intl.Intl.pluralLogic(
      programs,
      locale: localeName,
      other: '$programs programmer',
      one: '$programs program',
    );
    return 'Sikkerhedskopi fra $date: $_temp0, $_temp1, $size';
  }

  @override
  String backupFileIntegrityFailed(String size) {
    return 'Denne fil kan ikke gendannes: den bestod ikke sikkerhedstjekket, så den kan være beskadiget eller ændret efter eksporten ($size). Vælg en anden fil.';
  }

  @override
  String backupFileUnreadable(String size) {
    return 'Denne fil kan ikke gendannes: det er ikke en sikkerhedskopi, som denne app kan læse ($size). Vælg en anden fil.';
  }

  @override
  String get backupFileClearAction => 'Ryd';

  @override
  String backupFileTooLarge(String sizeMb, String limitMb) {
    return 'Filen er for stor til at være en Caller\'s Compendium-sikkerhedskopi ($sizeMb MB; grænse $limitMb MB). Dine data er uændrede.';
  }

  @override
  String backupExportTooLarge(String sizeMb, String limitMb) {
    return 'Dit bibliotek er for stort til at eksportere som én sikkerhedskopi ($sizeMb MB; grænse $limitMb MB), så intet blev gemt. Dine data er uændrede.';
  }

  @override
  String backupExportDiskFull(String neededMb, String freeMb) {
    return 'Der er ikke nok ledig plads til at erstatte denne sikkerhedskopi ($neededMb MB nødvendig; $freeMb MB ledig), så intet blev gemt. Din tidligere sikkerhedskopi er uændret.';
  }

  @override
  String get backupExportInProgress => 'Forbereder din sikkerhedskopi…';

  @override
  String get backupRestorePreparing => 'Læser sikkerhedskopien…';

  @override
  String backupRestoreProgress(int done, int total) {
    return 'Gendanner $done af $total…';
  }

  @override
  String get diagnosticsNoDiagnosticsToExport =>
      'Ingen diagnostik at eksportere.';

  @override
  String get diagnosticsScrubbedExportUnavailable =>
      'Kunne ikke forberede en sikker (renset) eksport, så intet blev gemt. Prøv igen, eller brug bevidst fulde detaljer.';

  @override
  String get diagnosticsLogExported => 'Diagnostiklog eksporteret.';

  @override
  String get diagnosticsExportCancelled => 'Eksport annulleret.';

  @override
  String get diagnosticsExportFailed =>
      'Kunne ikke eksportere diagnostikloggen. Prøv igen.';

  @override
  String get diagnosticsClearFailed =>
      'Kunne ikke rydde diagnostikloggen. Prøv igen.';

  @override
  String get diagnosticsClearLogTitle => 'Ryd diagnostiklog?';

  @override
  String get diagnosticsClearLogBody =>
      'Dette sletter permanent den lokale nedbrudslog fra denne enhed. Det kan ikke fortrydes.';

  @override
  String get diagnosticsClearAction => 'Ryd';

  @override
  String get diagnosticsLogCleared => 'Diagnostiklog ryddet.';

  @override
  String get diagnosticsHeader => 'Diagnostik';

  @override
  String get diagnosticsIntro =>
      'Når noget går galt, registrerer appen en teknisk note i en lokal log på denne enhed for at hjælpe med at diagnosticere problemet. Den sendes aldrig nogen steder hen – der er ingen telemetri. Du kan eksportere den for at vedhæfte den til en fejlrapport eller rydde den til enhver tid.';

  @override
  String get diagnosticsRecentEntriesHeader => 'Seneste poster';

  @override
  String get diagnosticsReadFailedTitle => 'Kunne ikke læse diagnostikloggen';

  @override
  String get diagnosticsReadFailedSubtitle =>
      'Den lokale log kan være utilgængelig på denne enhed. Du kan stadig prøve at eksportere eller rydde den.';

  @override
  String get diagnosticsEmptyTitle => 'Ingen fejl registreret';

  @override
  String get diagnosticsEmptySubtitle => 'Intet er registreret på denne enhed.';

  @override
  String get diagnosticsExportHeader => 'Eksportér';

  @override
  String get diagnosticsFullDetailTitle =>
      'Inkluder fulde detaljer (kan indeholde dit indhold)';

  @override
  String get diagnosticsFullDetailSubtitle =>
      'Fra som standard. Når den er slået fra, fjerner eksporten dit indhold, filstier, e-mailadresser og telefonnumre.';

  @override
  String get diagnosticsExportShareLogTitle => 'Eksportér / del log';

  @override
  String get diagnosticsExportShareFullSubtitle =>
      'Deler den fulde, ikke-redigerede log.';

  @override
  String get diagnosticsExportShareScrubbedSubtitle =>
      'Deler en renset kopi, som trygt kan vedhæftes en fejlrapport.';

  @override
  String get diagnosticsClearLogRowTitle => 'Ryd log';

  @override
  String get diagnosticsClearLogRowSubtitle =>
      'Slet den lokale fejllog fra denne enhed.';

  @override
  String get crashFallbackTitle => 'Kunne ikke vise denne del af appen';

  @override
  String get crashFallbackBody =>
      'Denne del af appen stødte på en uventet fejl. Detaljerne blev gemt i en lokal diagnostiklog (Indstillinger ▸ Diagnostik), som appen aldrig sender nogen steder hen. Gå tilbage og prøv igen.';

  @override
  String get crashFallbackCopied => 'Kopieret';

  @override
  String get crashFallbackCopyDetails => 'Kopiér detaljer';

  @override
  String get commonCancel => 'Annuller';

  @override
  String get commonDiscardChangesTitle => 'Kassér ændringer?';

  @override
  String get commonDiscardChangesBody => 'Du har ugemte ændringer.';

  @override
  String get commonKeepEditing => 'Fortsæt redigering';

  @override
  String get commonDiscard => 'Kassér';

  @override
  String get commonContinue => 'Fortsæt';

  @override
  String get commonUndo => 'Fortryd';

  @override
  String get commonUndoFailed =>
      'Kunne ikke fortryde det. Tjek resultatet, og prøv igen.';

  @override
  String commonUndoAlsoRestores(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Fortryd tilbagefører også $count tidligere ændringer.',
      one: 'Fortryd tilbagefører også 1 tidligere ændring.',
    );
    return '$_temp0';
  }

  @override
  String get commonDelete => 'Slet';

  @override
  String get commonDuplicate => 'Dupliker';

  @override
  String commonDuplicateTitleSuffix(String title) {
    return '$title (kopi)';
  }

  @override
  String get commonYes => 'Ja';

  @override
  String get commonNo => 'Nej';

  @override
  String get commonOk => 'OK';

  @override
  String get commonApply => 'Anvend';

  @override
  String get commonCouldntOpenLink => 'Kunne ikke åbne linket';

  @override
  String get commonProgression => 'Progression';

  @override
  String get commonDanceFormContra => 'Contra';

  @override
  String get commonDanceFormEcd => 'Engelsk (ECD)';

  @override
  String get commonDanceFormSquare => 'Squaredans';

  @override
  String get commonProgressionNone => 'Ingen progression';

  @override
  String get commonProgressionSingle => 'Enkelt';

  @override
  String get commonProgressionDouble => 'Dobbelt';

  @override
  String get commonProgressionTriple => 'Tredobbelt';

  @override
  String get commonProgressionQuadruple => 'Firedobbelt';

  @override
  String get commonProgressionOther => 'Andet';

  @override
  String get commonDanceStatusActive => 'Aktiv';

  @override
  String get commonDanceStatusDeprecated => 'Forældet';

  @override
  String get commonDanceStatusBroken => 'Ødelagt';

  @override
  String get commonDanceStatusDraft => 'Kladde';

  @override
  String get commonDanceStatusVariation => 'Variation';

  @override
  String get commonDanceLevelBeginner => 'Begynder';

  @override
  String get commonDanceLevelIntermediate => 'Øvet';

  @override
  String get commonDanceLevelAdvanced => 'Avanceret';

  @override
  String get commonFormationDupleImproper => 'Improper';

  @override
  String get commonFormationProgressedImproper =>
      'Improper, allerede progresseret';

  @override
  String get commonFormationReverseProgressionImproper =>
      'Improper med omvendt progression';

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
  String get commonFormationOther => 'Anden';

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
  String get commonFormationCircle => 'Cirkel';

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
      other: '$count par',
      one: '$count par',
    );
    return '$_temp0';
  }

  @override
  String commonFormationSetOfTrios(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count trioer',
      one: '$count trio',
    );
    return '$_temp0';
  }

  @override
  String commonFormationSetOfPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dansere',
      one: '$count danser',
    );
    return '$_temp0';
  }

  @override
  String get commonFormationTrios => 'trioer';

  @override
  String get commonFormationSingleDancers => 'dansere enkeltvis';

  @override
  String get commonFormationAsManyAsWill => 'for så mange, der vil';

  @override
  String commonFormationMinorSets(int count) {
    return 'minor sets på $count';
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
    return '$first og $last';
  }

  @override
  String commonFormationFinishing(String order) {
    return 'slutter $order';
  }

  @override
  String get danceEditorMeterLabel => 'Taktart';

  @override
  String get danceEditorMusicalKeyLabel => 'Toneart';

  @override
  String get danceEditorMeterHint => 'f.eks. 3/2';

  @override
  String get danceEditorMusicalKeyHint => 'f.eks. g-mol';

  @override
  String get danceEditorAlternateTitlesLabel => 'Andre titler';

  @override
  String get danceEditorAlternateTitlesHelper =>
      'Én pr. linje. En titelsøgning finder dansen under dem alle.';

  @override
  String get danceEditorBarnesReferenceLabel => 'Barnes-henvisning';

  @override
  String get danceEditorBarnesReferenceHint => 'f.eks. BIII p. 92 eller NiB';

  @override
  String get danceEditorTempoLabel => 'Tempo';

  @override
  String get danceEditorTempoSuffix => 'BPM';

  @override
  String danceEditorTempoOutOfRange(int min, int max) {
    return 'Angiv et tempo fra $min til $max taktslag pr. minut, eller lad feltet stå tomt';
  }

  @override
  String get danceEditorBeatsPerBarLabel => 'Talt i';

  @override
  String get danceEditorBeatsPerBarSuffix => 'taktslag pr. takt';

  @override
  String danceEditorBeatsPerBarOutOfRange(int min, int max) {
    return 'Angiv et antal taktslag fra $min til $max, eller lad feltet stå tomt for at tælle efter taktarten';
  }

  @override
  String danceAlsoKnownAs(String titles) {
    return 'Også kendt som $titles';
  }

  @override
  String get danceAlsoKnownAsSeparator => '; ';

  @override
  String get danceSectionBarnes => 'Barnes-bøgerne';

  @override
  String danceAuthorsWithYear(String names, String year) {
    return '$names ($year)';
  }

  @override
  String danceComposedYear(String year) {
    return 'Komponeret i $year';
  }

  @override
  String danceInterpretedBy(String names) {
    return 'Fortolket af $names';
  }

  @override
  String danceInterpretedByWithYear(String names, String year) {
    return 'Fortolket af $names ($year)';
  }

  @override
  String danceInterpretedYear(String year) {
    return 'Fortolket i $year';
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
    return 'Talt i $beats';
  }

  @override
  String danceMeterValue(String meter) {
    return 'Taktart: $meter';
  }

  @override
  String danceMusicalKeyValue(String key) {
    return 'Toneart: $key';
  }

  @override
  String get commonMixedLevel => 'Blandet niveau';

  @override
  String get commonMixer => 'Mixer';

  @override
  String commonShowDancesTaggedTooltip(String tagName) {
    return 'Føj „$tagName“ til filtrene i Samling';
  }

  @override
  String commonDeletedSnack(String title) {
    return '„$title“ slettet.';
  }

  @override
  String get commonCantBeUndone => 'Det kan ikke fortrydes.';

  @override
  String get importGapMessage =>
      'Kunne ikke genkende dette call – beholdt præcis som skrevet som en ukendt figur.';

  @override
  String get importGapDialogTitle => 'Ukendt figur';

  @override
  String get importGapSemanticLabel =>
      'Ukendt figur. Beholdt præcis som skrevet.';

  @override
  String get collectionScreenTitle => 'Samling';

  @override
  String get collectionNewDance => 'Ny dans';

  @override
  String get collectionSelectDancesTooltip => 'Vælg danse';

  @override
  String get collectionRowDisplayMenuItem => 'Rækkevisning…';

  @override
  String get collectionManageCustomFieldsTooltip =>
      'Administrer brugerdefinerede felter';

  @override
  String get collectionRecentlyDeletedTooltip => 'For nylig slettet';

  @override
  String collectionSortByTooltip(String sortLabel) {
    return 'Sortér efter ($sortLabel)';
  }

  @override
  String get collectionSortRelevance => 'Bedste match';

  @override
  String get collectionSortTitle => 'Titel';

  @override
  String get collectionSortAuthor => 'Forfatter';

  @override
  String get collectionSortRecentlyAdded => 'For nylig tilføjet';

  @override
  String get collectionSortLastCalled => 'Sidst callet';

  @override
  String get collectionSortAscendingTooltip => 'Stigende (tryk for faldende)';

  @override
  String get collectionSortDescendingTooltip => 'Faldende (tryk for stigende)';

  @override
  String get collectionGroupByCategoryTooltip => 'Gruppér efter kategori';

  @override
  String collectionGroupByCategoryActiveTooltip(String tag) {
    return 'Grupperet efter $tag';
  }

  @override
  String get collectionGroupByNone => 'Ingen gruppering';

  @override
  String get collectionGroupByHeader => 'Kategori';

  @override
  String get collectionGroupOther => 'Andre';

  @override
  String collectionGroupSectionSemantics(String label, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danse',
      one: '1 dans',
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
      other: '$count danse',
      one: '1 dans',
    );
    return '$label, $_temp0, $selected valgt';
  }

  @override
  String get collectionExitSelectionTooltip => 'Afslut valg';

  @override
  String collectionSelectedCount(int count) {
    return '$count valgt';
  }

  @override
  String collectionSelectAllTooltip(int count) {
    return 'Vælg alle $count';
  }

  @override
  String collectionDeselectAllTooltip(int count) {
    return 'Fravælg alle $count';
  }

  @override
  String collectionSelectionNotShown(int selected, int hidden) {
    return '$selected valgt ($hidden ikke vist)';
  }

  @override
  String get collectionDeselectNotShown => 'Fravælg dem, der ikke vises';

  @override
  String get collectionAddTags => 'Tilføj tags';

  @override
  String get collectionRemoveTags => 'Fjern tags';

  @override
  String get collectionSetLevel => 'Angiv niveau';

  @override
  String get collectionSearchFieldLabel => 'Søg danse';

  @override
  String get collectionSearchFieldHint =>
      'Søg titler, forfattere, figurer, noter…';

  @override
  String get collectionSearchScopeLabel => 'Søg i';

  @override
  String get collectionSearchScopeOmni => 'Alle felter';

  @override
  String get collectionSearchScopeTitle => 'Titel';

  @override
  String get collectionSearchScopeAuthor => 'Forfatter';

  @override
  String get collectionSearchScopeFigure => 'Figur';

  @override
  String get collectionClearSearchTooltip =>
      'Ryd tekst, filtre, Efter frase og Avanceret';

  @override
  String get collectionLoadError =>
      'Kunne ikke indlæse samlingen. Intet blev ændret. Prøv igen.';

  @override
  String collectionDuplicatedSnack(String title) {
    return 'Duplikeret som „$title“.';
  }

  @override
  String get collectionEmptyBody =>
      'Tilføj eller importér en dans for at komme i gang – eller slå Onlinesøgning til ovenfor for at importere fra en onlinekilde.';

  @override
  String get collectionEmptyTitle => 'Din samling er tom';

  @override
  String get collectionImportCardTitle => 'Hent dine danse ind';

  @override
  String get collectionImportCardBody =>
      'Importér danse, du allerede har, eller skriv din første. „The Baby Rose“ er med som eksempel, så du kan se dig om.';

  @override
  String get collectionBrowsePublishedCollections =>
      'Gennemse udgivne samlinger';

  @override
  String get collectionFiltersTitle => 'Filtre';

  @override
  String collectionFiltersActive(int count) {
    return 'Filtre ($count aktive)';
  }

  @override
  String get collectionByPhraseTitle => 'Efter frase';

  @override
  String collectionByPhraseActive(int count) {
    return 'Efter frase ($count aktive)';
  }

  @override
  String get collectionAdvancedTitle => 'Avanceret';

  @override
  String get collectionAdvancedActive => 'Avanceret (til)';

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
    return 'Fjern $criterion';
  }

  @override
  String searchCriteriaMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count flere',
    );
    return '$_temp0';
  }

  @override
  String searchCriteriaMoreSemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count flere vises ikke. Vis dem',
      one: '1 mere vises ikke. Vis det',
    );
    return '$_temp0';
  }

  @override
  String get searchCriteriaAdvancedSemantics =>
      'Avanceret søgning er slået til. Rediger den';

  @override
  String get searchCriteriaByPhraseSemantics =>
      'Søgning efter frase er slået til. Rediger den';

  @override
  String get searchCriterionTag => 'Tag';

  @override
  String get searchCriterionTune => 'Melodi';

  @override
  String searchCriterionTempoRange(int min, int max) {
    return '$min–$max BPM';
  }

  @override
  String searchCriterionTempoAtLeast(int min) {
    return '$min BPM eller hurtigere';
  }

  @override
  String searchCriterionTempoAtMost(int max) {
    return '$max BPM eller langsommere';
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
    return '$criterion fjernet';
  }

  @override
  String searchCriterionRatingSpoken(int min) {
    String _temp0 = intl.Intl.pluralLogic(
      min,
      locale: localeName,
      other: 'mindst $min stjerner',
      one: 'mindst 1 stjerne',
    );
    return '$_temp0';
  }

  @override
  String searchCriterionTempoRangeSpoken(int min, int max) {
    return '$min til $max BPM';
  }

  @override
  String searchCriterionNumberRangeSpoken(String lo, String hi) {
    return '$lo til $hi';
  }

  @override
  String searchCriterionLessThan(String value) {
    return 'mindre end $value';
  }

  @override
  String searchCriterionGreaterThan(String value) {
    return 'større end $value';
  }

  @override
  String searchCriterionEqualTo(String value) {
    return 'lig med $value';
  }

  @override
  String collectionDanceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danse',
      one: '1 dans',
    );
    return '$_temp0';
  }

  @override
  String get collectionSearchError =>
      'Kunne ikke køre søgningen. Intet blev ændret. Prøv igen.';

  @override
  String collectionSavedNotInResults(String title) {
    return 'Ikke i disse resultater: $title. Din søgning eller dine filtre udelader den.';
  }

  @override
  String get collectionNoResults => 'Ingen danse matcher din søgning.';

  @override
  String get collectionBatchNoChanges => 'Ingen ændringer';

  @override
  String collectionBatchTagged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tagget $count danse',
      one: 'Tagget 1 dans',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchUntagged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tags fjernet fra $count danse',
      one: 'Tags fjernet fra 1 dans',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchLevelSet(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Angav niveau på $count danse',
      one: 'Angav niveau på 1 dans',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchLevelCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Niveau ryddet på $count danse',
      one: 'Niveau ryddet på 1 dans',
    );
    return '$_temp0';
  }

  @override
  String get collectionBatchMore => 'Flere batchhandlinger';

  @override
  String get collectionSetRating => 'Angiv vurdering';

  @override
  String get collectionSetStatus => 'Angiv status';

  @override
  String get collectionAddTunes => 'Tilføj melodier';

  @override
  String get collectionClearTunes => 'Ryd melodier';

  @override
  String get collectionEditCustomField => 'Rediger brugerdefineret felt';

  @override
  String collectionBatchRatingSet(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Angav vurdering på $count danse',
      one: 'Angav vurdering på 1 dans',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchRatingCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Vurdering ryddet på $count danse',
      one: 'Vurdering ryddet på 1 dans',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchStatusSet(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Angav status på $count danse',
      one: 'Angav status på 1 dans',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchTunesAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Melodier tilføjet til $count danse',
      one: 'Melodier tilføjet til 1 dans',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchTunesCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Melodier ryddet fra $count danse',
      one: 'Melodier ryddet fra 1 dans',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchCustomFieldSet(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Felt opdateret på $count danse',
      one: 'Felt opdateret på 1 dans',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchCustomFieldCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Felt ryddet på $count danse',
      one: 'Felt ryddet på 1 dans',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danse slettet',
      one: '1 dans slettet',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchDeletedAnnouncement(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danse slettet. Gendan dem fra For nylig slettet.',
      one: '1 dans slettet. Gendan den fra For nylig slettet.',
    );
    return '$_temp0';
  }

  @override
  String collectionSelectDanceLabel(String title) {
    return 'Vælg $title';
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
      other: '$count medregnede forekomster',
      one: '$count medregnet forekomst',
    );
    return '$_temp0';
  }

  @override
  String collectionRatingSemantic(int rating) {
    return 'Vurdering: $rating af 5 stjerner';
  }

  @override
  String collectionRowActionsSemantic(String title) {
    return 'Handlinger for $title';
  }

  @override
  String get collectionSplitEmptyTitle => 'Vælg en dans';

  @override
  String get collectionSplitEmptySubtitle =>
      'Vælg en dans fra listen for at se dens detaljer.';

  @override
  String get collectionFacetType => 'Type';

  @override
  String get collectionFacetFormation => 'Formation';

  @override
  String get collectionFacetStatus => 'Status';

  @override
  String get collectionFacetCallStatus => 'Callinghistorik';

  @override
  String get collectionFacetCalled => 'Callet';

  @override
  String get collectionFacetNotCalled => 'Ikke callet';

  @override
  String get collectionFacetHistoryInert =>
      'Gælder sammen med Callet eller Ikke callet';

  @override
  String get collectionFacetVenue => 'På spillested';

  @override
  String get collectionFacetVenueAny => 'Alle spillesteder';

  @override
  String get collectionFacetVenueUnnamed => 'Unavngivet spillested';

  @override
  String get collectionFacetVenueClear => 'Ryd spillested';

  @override
  String get collectionFacetVenueSheetTitle => 'Spillested';

  @override
  String collectionFacetVenuePrograms(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programmer',
      one: '1 program',
    );
    return '$_temp0';
  }

  @override
  String get collectionFacetVenueTyped => 'indtastet';

  @override
  String get collectionFacetWithin => 'Inden for';

  @override
  String get collectionFacetWithinAnyTime => 'Når som helst';

  @override
  String get collectionFacetWithinNever => 'Aldrig callet';

  @override
  String collectionFacetWithinMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count måneder',
      one: '1 måned',
    );
    return '$_temp0';
  }

  @override
  String collectionFacetWithinMonthsSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count måneder, gemt',
      one: '1 måned, gemt',
    );
    return '$_temp0';
  }

  @override
  String get collectionFacetWithinSince => 'Siden en dato…';

  @override
  String collectionFacetWithinSinceDate(String date) {
    return 'Siden $date';
  }

  @override
  String get collectionFacetLevel => 'Niveau';

  @override
  String get collectionFacetMinRating => 'Minimumsvurdering';

  @override
  String collectionFacetMinRatingChip(int min) {
    return '≥$min★';
  }

  @override
  String get collectionFacetTags => 'Tags';

  @override
  String get collectionFacetUntagged => 'Uden tags';

  @override
  String get collectionFacetTagsMatchLabel => 'Krav til tags';

  @override
  String get collectionFacetTagsMatchAll => 'Alle tags';

  @override
  String get collectionFacetTagsMatchAllTooltip =>
      'Vis danse, der har alle de valgte tags';

  @override
  String get collectionFacetTagsMatchAny => 'Mindst ét tag';

  @override
  String get collectionFacetTagsMatchAnyTooltip =>
      'Vis danse, der har mindst ét af de valgte tags';

  @override
  String get collectionFacetMeter => 'Taktart';

  @override
  String get collectionFacetMusicalKey => 'Toneart';

  @override
  String get collectionFacetTempo => 'Tempo';

  @override
  String get collectionFacetSource => 'Kilde';

  @override
  String get collectionFacetAuthor => 'Forfatter';

  @override
  String get collectionFacetNone =>
      'Ingen filtre tilgængelige for denne samling endnu.';

  @override
  String get collectionFacetAllHidden =>
      'Alle filtre er skjult. Du kan vise dem igen under Indstillinger ▸ Samling.';

  @override
  String get collectionFacetMissingValue => 'Ikke i dit bibliotek';

  @override
  String get collectionFacetStaleFields =>
      'Slettede eller ændrede brugerdefinerede felter';

  @override
  String collectionFacetStaleFieldValue(String field, String value) {
    return '$field: $value';
  }

  @override
  String get collectionFacetClear => 'Ryd filtre';

  @override
  String collectionFacetRemoveAuthor(String name) {
    return 'Fjern $name';
  }

  @override
  String get collectionFacetAuthorSearchHint => 'Søg forfattere…';

  @override
  String get collectionFacetTunes => 'Melodier';

  @override
  String get collectionFacetTunesSearchHint =>
      'Søg efter eller tilføj en melodi…';

  @override
  String collectionFacetAddTune(String name) {
    return 'Tilføj „$name“';
  }

  @override
  String collectionFacetRemoveTune(String name) {
    return 'Fjern $name';
  }

  @override
  String get collectionFacetOpContains => 'indeholder';

  @override
  String get collectionFacetOpEquals => 'er lig med';

  @override
  String collectionFacetTextHint(String label) {
    return 'Filtrer efter $label…';
  }

  @override
  String get collectionFacetTextClearTooltip => 'Ryd filter';

  @override
  String get collectionFacetNumOpEq => '=';

  @override
  String get collectionFacetNumOpLt => '<';

  @override
  String get collectionFacetNumOpGt => '>';

  @override
  String get collectionFacetNumOpBetween => 'mellem';

  @override
  String get collectionFacetNumFrom => 'Fra';

  @override
  String get collectionFacetNumValue => 'Værdi';

  @override
  String get collectionFacetNumTo => 'Til';

  @override
  String get collectionByPhraseOrdinalFirst => 'første frase';

  @override
  String get collectionByPhraseOrdinalSecond => 'anden frase';

  @override
  String get collectionByPhraseOrdinalThird => 'tredje frase';

  @override
  String get collectionByPhraseOrdinalFourth => 'fjerde frase';

  @override
  String collectionByPhraseOrdinalN(int number) {
    return 'frase $number';
  }

  @override
  String collectionByPhraseCaption(String ordinal, String label) {
    return '$ordinal (normalt $label)';
  }

  @override
  String get collectionByPhraseContains => 'Indeholder';

  @override
  String get collectionByPhraseMustNotContain => 'Må ikke indeholde';

  @override
  String collectionByPhraseFieldMatch(String caption) {
    return 'Indeholder, $caption';
  }

  @override
  String collectionByPhraseFieldExclude(String caption) {
    return 'Må ikke indeholde, $caption';
  }

  @override
  String collectionByPhraseRemoveMove(String move, String field) {
    return 'Fjern $move fra $field';
  }

  @override
  String get collectionQueryMatchLabel => 'Match';

  @override
  String get collectionQueryGroupAll => 'Alle af';

  @override
  String get collectionQueryGroupAny => 'Nogen af';

  @override
  String get collectionQueryGroupNone => 'Ingen af';

  @override
  String get collectionQueryTheseConditions => 'disse betingelser';

  @override
  String get collectionQueryRemoveGroup => 'Fjern gruppe';

  @override
  String get collectionQueryEmptyGroup =>
      'Ingen betingelser endnu – tilføj en nedenfor.';

  @override
  String get collectionQueryAddCondition => 'Tilføj en betingelse';

  @override
  String get collectionQueryHasFigure => 'Har figur';

  @override
  String get collectionQueryHasTag => 'Har tag';

  @override
  String collectionQueryHasTagUnavailable(String source) {
    return 'Har tag (ikke tilgængelig på $source)';
  }

  @override
  String get collectionQueryAnyFigure => 'Enhver figur';

  @override
  String get collectionQueryTagLabel => 'Tag';

  @override
  String get collectionQueryTagHint => 'Vælg et tag';

  @override
  String get collectionQueryRemoveTag => 'Fjern tag';

  @override
  String get collectionQuerySequenceThen => 'Sekvens (derefter)';

  @override
  String get collectionQueryConditionGroup => 'Betingelsesgruppe';

  @override
  String get collectionQueryAddButton => 'Tilføj';

  @override
  String get collectionQueryRemoveFigure => 'Fjern figur';

  @override
  String get collectionQueryThenFirst => 'Første';

  @override
  String get collectionQueryThenConnector => 'derefter';

  @override
  String get collectionQueryThenNext => 'Derefter';

  @override
  String get collectionQueryRemoveSequence => 'Fjern sekvens';

  @override
  String get collectionQueryGroupFigures => 'Gruppér figurer';

  @override
  String get collectionQueryFigureGroupMatch => 'Match for figurgruppe';

  @override
  String get collectionQueryOfTheseFigures => 'disse figurer';

  @override
  String get collectionQuerySingleFigure => 'Enkelt figur';

  @override
  String get collectionQueryAddFigure => 'Tilføj figur';

  @override
  String get collectionQueryRemoveFigureGroup => 'Fjern figurgruppe';

  @override
  String get collectionQueryMoveLabel => 'Bevægelse';

  @override
  String get collectionQueryMoveHint => 'f.eks. swing';

  @override
  String get collectionQuerySectionLabel => 'Sektion';

  @override
  String get collectionQueryAnySection => 'Enhver sektion';

  @override
  String collectionQueryAnyParam(String param) {
    return 'Vilkårlig $param';
  }

  @override
  String collectionQueryParamNotOffered(String param, String value) {
    return '$param: $value (tilbydes ikke)';
  }

  @override
  String get collectionBatchLevelUnspecified => 'Uspecificeret (ryd)';

  @override
  String get collectionBatchLevelConfirm => 'Angiv';

  @override
  String get collectionBatchTagEmptyAdd =>
      'Ingen tags endnu. Opret et nedenfor.';

  @override
  String get collectionBatchTagEmptyRemove =>
      'De valgte danse har ingen tags at fjerne.';

  @override
  String get collectionCreateTagLabel => 'Opret et tag';

  @override
  String get collectionCreateTagButton => 'Opret tag';

  @override
  String get collectionBatchApplyError =>
      'Kunne ikke anvende batchændringerne. Prøv igen.';

  @override
  String get collectionBatchTagAddConfirm => 'Tilføj';

  @override
  String get collectionBatchTagRemoveConfirm => 'Fjern';

  @override
  String collectionBatchRatingStars(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stjerner',
      one: '1 stjerne',
    );
    return '$_temp0';
  }

  @override
  String get collectionBatchRatingUnrated => 'Ikke vurderet (ryd)';

  @override
  String get collectionBatchRatingConfirm => 'Angiv';

  @override
  String get collectionBatchStatusConfirm => 'Angiv';

  @override
  String get collectionBatchTunesFieldLabel => 'Tilføj en melodi';

  @override
  String get collectionBatchTunesAddButton => 'Tilføj melodi til liste';

  @override
  String get collectionBatchTunesEmpty =>
      'Skriv et melodinavn og tilføj det til listen.';

  @override
  String collectionBatchTunesRemove(String tune) {
    return 'Fjern $tune fra liste';
  }

  @override
  String get collectionBatchTunesConfirm => 'Tilføj';

  @override
  String get collectionBatchClearTunesConfirmTitle => 'Ryd melodier?';

  @override
  String get collectionBatchClearTunesConfirmBody =>
      'Dette fjerner alle melodier fra de valgte danse. Du kan fortryde det bagefter.';

  @override
  String get collectionBatchClearTunesConfirmButton => 'Ryd melodier';

  @override
  String get collectionBatchCustomFieldKeyLabel => 'Felt';

  @override
  String get collectionBatchCustomFieldClearOption => 'Ryd dette felt';

  @override
  String get collectionBatchCustomFieldEmpty =>
      'Ingen brugerdefinerede felter er defineret endnu.';

  @override
  String get collectionBatchCustomFieldNumberInvalid => 'Indtast et tal';

  @override
  String get collectionBatchCustomFieldConfirm => 'Anvend';

  @override
  String get danceFiguresEmpty => 'Ingen figurer endnu.';

  @override
  String danceFigureBeats(int beats) {
    String _temp0 = intl.Intl.pluralLogic(
      beats,
      locale: localeName,
      other: '$beats taktslag',
      one: '1 taktslag',
    );
    return '$_temp0';
  }

  @override
  String danceFigureNotCounted(String count) {
    return '$count, ikke talt med';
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
      other: '$phrases fraser',
      one: '1 frase',
    );
    return '$_temp0 på $bars';
  }

  @override
  String exportBarsOfBeats(String bars, int beats) {
    String _temp0 = intl.Intl.pluralLogic(
      beats,
      locale: localeName,
      other: '$beats taktslag',
      one: '1 taktslag',
    );
    return '$bars à $_temp0';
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
      other: '$bars takter',
      two: '$bars takt',
      one: '$bars takt',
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
    return 'takt $first til $last';
  }

  @override
  String danceFigureBarSemantic(int bar) {
    return 'takt $bar';
  }

  @override
  String get danceEditorBarsLabel => 'Takter';

  @override
  String get danceEditorStepUntimed => 'Ingen egen varighed';

  @override
  String danceEditorBarsRangeError(int max) {
    return 'Angiv hele eller halve takter, op til $max';
  }

  @override
  String danceEditorBarsSpanRangeError(String min, int max) {
    return 'Skriv fra $min til $max takter';
  }

  @override
  String danceEditorHalfBarRefused(int beatsPerBar) {
    return 'Kun hele takter med $beatsPerBar taktslag pr. takt';
  }

  @override
  String danceEditorMeterFigureBarsKept(int beatsPerBar) {
    String _temp0 = intl.Intl.pluralLogic(
      beatsPerBar,
      locale: localeName,
      other: '$beatsPerBar taktslag',
      one: '1 taktslag',
    );
    return 'Figurernes antal taktslag er ændret, så hver figur beholder sine takter, nu med $_temp0 pr. takt.';
  }

  @override
  String danceEditorMeterFigureBarsNotKept(int beatsPerBar) {
    String _temp0 = intl.Intl.pluralLogic(
      beatsPerBar,
      locale: localeName,
      other: '$beatsPerBar taktslag',
      one: '1 taktslag',
    );
    return 'Antallet af taktslag er ikke ændret: ikke alle figurer kunne beholde deres takter præcist, så de læses nu i takter med $_temp0. Tjek dem.';
  }

  @override
  String get danceEditorPhraseFigureBarsKept =>
      'Figurernes antal taktslag er ændret, så hver figur beholder sine takter.';

  @override
  String get danceEditorPhraseFigureBarsNotKept =>
      'Antallet af taktslag er ikke ændret: ikke alle figurer kunne beholde deres takter præcist, så de læses nu i hver frases takter. Tjek dem.';

  @override
  String get danceEditorSequenceSpanLabel => 'Takter i alt';

  @override
  String get danceEditorSequenceSpanEmptyHelp =>
      'Lad feltet være tomt for at lægge trinnenes takter sammen, eller angiv takterne for hele sekvensen, som i „A, B og C i takt 1–4“.';

  @override
  String get danceEditorSequenceSpanHelp =>
      'Trinnene deler disse takter, og hvert trin kan lade sine egne takter være tomme.';

  @override
  String danceEditorSequenceSpanMismatch(String steps, String span) {
    return 'Trinnene varer $steps, men sekvensen varer $span.';
  }

  @override
  String danceEditorSequenceSpanNoRoom(String steps, String span) {
    return 'Trinnene med egne takter varer $steps af sekvensens $span, så der intet er tilbage til resten.';
  }

  @override
  String get danceEditorSequenceSpanBeatsLabel => 'Taktslag i alt';

  @override
  String get danceEditorSequenceSpanBeatsEmptyHelp =>
      'Lad feltet være tomt for at lægge trinnenes taktslag sammen, eller angiv taktslagene for hele sekvensen, som i „forward again and swing (8)“.';

  @override
  String get danceEditorSequenceSpanBeatsHelp =>
      'Trinnene deler disse taktslag, og hvert trin kan lade sine egne taktslag være tomme.';

  @override
  String danceEditorSequenceSpanBeatsNoRoom(String steps, String span) {
    return 'Trinnene med egne taktslag varer $steps af sekvensens $span, så der intet er tilbage til resten.';
  }

  @override
  String danceEditorSequenceOverPhraseTimed(String length, String limit) {
    return 'Denne sekvens varer $length, længere end frasen, den starter i ($limit).';
  }

  @override
  String get danceFigureProgressionSemantic => 'progression';

  @override
  String danceFigureNote(String note) {
    return 'note: $note';
  }

  @override
  String get danceScreenTitle => 'Dans';

  @override
  String get danceNotFound => 'Dans ikke fundet.';

  @override
  String get danceLoadError =>
      'Kunne ikke indlæse denne dans. Intet blev ændret. Prøv igen.';

  @override
  String get danceEditFab => 'Rediger';

  @override
  String get danceDuplicateTooltip => 'Dupliker dans';

  @override
  String get danceDeleteTooltip => 'Slet dans';

  @override
  String get danceMoreActions => 'Flere handlinger';

  @override
  String danceDialectMenuHeading(String danceType) {
    return 'Dialekt for alle danse af typen $danceType';
  }

  @override
  String get danceManageDialects => 'Administrer dialekter…';

  @override
  String get programsMoreActions => 'Flere handlinger';

  @override
  String get programsFormMatchLabel => 'Krav til typer';

  @override
  String get programsFormMatchOnly => 'Kun';

  @override
  String get programsFormMatchOnlyTooltip =>
      'Programmer med kun de valgte typer';

  @override
  String get programsFormMatchIncludes => 'Indeholder';

  @override
  String get programsFormMatchIncludesTooltip =>
      'Programmer, der har den valgte type';

  @override
  String get danceSectionFigures => 'Figurer';

  @override
  String get danceSectionCallingNotes => 'Callingnoter';

  @override
  String get danceSectionWalkthrough => 'Gennemgang';

  @override
  String get danceFiguresUnreadable => 'Disse figurer kan ikke læses.';

  @override
  String get danceTunesUnreadable => 'Disse melodier kan ikke læses.';

  @override
  String get danceUnreadableReassurance =>
      'Intet er blevet slettet. Det, der blev gemt, bevares nøjagtigt som det er, og hvis du redigerer noget andet ved denne dans, bliver det ikke erstattet.';

  @override
  String get danceEditorFiguresUnreadable =>
      'De gemte figurer kan ikke læses, så de vises ikke her. De bevares, som de er, medmindre du selv tilføjer figurer.';

  @override
  String get danceEditorTunesUnreadable =>
      'De gemte melodier kan ikke læses, så de vises ikke her. De bevares, som de er, medmindre du tilføjer dine egne melodier.';

  @override
  String get danceListUnreadableBadge => 'Kan ikke læses';

  @override
  String danceRowMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count flere',
    );
    return '$_temp0';
  }

  @override
  String danceRowMoreSemantics(int count, String title, String hidden) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Vis $count flere for $title: $hidden',
      one: 'Vis 1 mere for $title: $hidden',
    );
    return '$_temp0';
  }

  @override
  String get danceRowShowLess => 'Vis mindre';

  @override
  String danceRowShowLessSemantics(String title) {
    return 'Vis færre detaljer for $title';
  }

  @override
  String get danceSectionTunes => 'Melodier';

  @override
  String get danceSectionLinks => 'Links';

  @override
  String danceSectionLinksFolded(int count) {
    return 'Links ($count)';
  }

  @override
  String get danceMissingRelated => '(manglende dans)';

  @override
  String get danceSectionPublishedSources => 'Udgivne kilder';

  @override
  String get danceSectionCustomFields => 'Brugerdefinerede felter';

  @override
  String get danceSectionCallingHistory => 'Callinghistorik';

  @override
  String callingHistoryEventDate(String date) {
    return 'Begivenhedsdato: $date';
  }

  @override
  String callingHistoryMarkedDate(String date) {
    return 'Markeringsdato: $date';
  }

  @override
  String callingHistoryEditedDate(String date) {
    return 'Program sidst redigeret: $date';
  }

  @override
  String get callingHistoryAbout => 'Om callinghistorik';

  @override
  String get callingHistorySettings => 'Indstillinger for callinghistorik';

  @override
  String get callingHistoryCountMeaning =>
      '×N tæller medregnede slots i programmer, ikke bekræftede fremførelser. Den samme dans kan tælle mere end én gang i ét program.';

  @override
  String get callingHistoryDateMeaning =>
      'Datoen viser først begivenhedsdagen, ellers markeringsdagen og ellers programmets seneste redigering. En manglende markering betyder ikke, at dansen ikke blev fremført.';

  @override
  String get callingHistoryRequireMarksHelp =>
      'For kun at tælle markerede slots skal du slå Kræv „markér som fremført“ for callinghistorik til. Det ændrer, hvad der medregnes; det tilføjer eller fjerner ikke markeringer.';

  @override
  String get callingHistoryRequireMarksOnHelp =>
      'Kræv „markér som fremført“ for callinghistorik er slået til, så kun markerede slots tæller. Det ændrer, hvad der medregnes; det tilføjer eller fjerner ikke markeringer.';

  @override
  String get callingHistoryPrimaryRule =>
      'Primære slots tæller uden en fremført-markering; alternativer tæller kun, når de er markeret.';

  @override
  String get callingHistoryMarkedRule =>
      'Kun slots markeret som fremført tæller.';

  @override
  String get callingHistoryEventRequired => 'En begivenhedsdato er påkrævet.';

  @override
  String get callingHistoryEventOptional =>
      'En begivenhedsdato er ikke påkrævet.';

  @override
  String get callingHistoryAllCallers => 'Caller-afgrænsning: alle callere.';

  @override
  String callingHistoryNamedCaller(String caller) {
    return 'Caller-afgrænsning: $caller og programmer uden angivet caller.';
  }

  @override
  String get callingHistoryConfiguredCaller =>
      'Caller-afgrænsningen følger indstillingerne for callinghistorik.';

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
    return '$countLabel. $policy Se Om callinghistorik i dansens detaljevisning.';
  }

  @override
  String get danceCallingHistoryEmpty =>
      'Endnu ikke inkluderet i noget program.';

  @override
  String danceCallingHistoryNoneCounts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'I $count programmer, men ingen af dem tæller med dine indstillinger for callinghistorik.',
      one:
          'I 1 program, men det tæller ikke med dine indstillinger for callinghistorik.',
    );
    return '$_temp0 Om callinghistorik forklarer hvorfor.';
  }

  @override
  String get danceCallingHistoryError =>
      'Kunne ikke indlæse callinghistorikken. Intet blev ændret. Prøv igen.';

  @override
  String danceVenueCallCount(int count, String venue) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Callet $count gange på $venue',
      one: 'Callet 1 gang på $venue',
    );
    return '$_temp0';
  }

  @override
  String get danceShowCanonicalTerms => 'Vis kanoniske termer';

  @override
  String get danceCanonicalToggleLabel => 'Kanonisk';

  @override
  String get danceRoleTermsOverrideNote =>
      'Vist med larks og robins: forfatteren har bedt om, at denne dans udelukkende calles med disse rolletermer, så din dialekts rolletermer bruges ikke her.';

  @override
  String danceProvenanceVia(String source) {
    return 'via $source';
  }

  @override
  String get danceProvenanceSourceManual => 'manuel indtastning';

  @override
  String get danceProvenanceFromManual => 'manuel indtastning';

  @override
  String get danceProvenanceViaPublishedCollection => 'en udgiven samling';

  @override
  String get danceProvenanceSourceJson => 'JSON-import';

  @override
  String get danceLinkKindVideo => 'video';

  @override
  String get danceLinkKindSource => 'kildelink';

  @override
  String get danceLinkKindLink => 'link';

  @override
  String danceOpenLinkSemantic(String kind, String display) {
    return 'Åbn $kind: $display';
  }

  @override
  String danceOpenProgramSemantic(String title, String details) {
    return 'Åbn program: $title, $details';
  }

  @override
  String danceHalfStatsFirstHalf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Callet $count gange i første halvdel',
      one: 'Callet 1 gang i første halvdel',
    );
    return '$_temp0';
  }

  @override
  String danceHalfStatsSecondHalf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gange i anden halvdel',
      one: '1 gang i anden halvdel',
    );
    return '$_temp0';
  }

  @override
  String danceHalfStatsOpened(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'åbnede første halvdel $count gange',
      one: 'åbnede første halvdel 1 gang',
    );
    return '$_temp0';
  }

  @override
  String danceHalfStatsClosed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'afsluttede aftenen (sidste dans i anden halvdel) $count gange',
      one: 'afsluttede aftenen (sidste dans i anden halvdel) 1 gang',
    );
    return '$_temp0';
  }

  @override
  String danceHalfStatsSemanticLabel(String description) {
    return 'Halvdelsopdeling: $description';
  }

  @override
  String get danceSourceUnknown => '(ukendt kilde)';

  @override
  String danceSourcePage(String page) {
    return 's. $page';
  }

  @override
  String danceSourceNumber(String number) {
    return 'nr. $number';
  }

  @override
  String danceOpenSourceLinkSemantic(String title) {
    return 'Åbn kildelink: $title';
  }

  @override
  String danceSourceSemanticPrefix(String title) {
    return 'Kilde: $title';
  }

  @override
  String danceOpenDanceCrossRefSemantic(String title) {
    return 'Åbn dans: $title';
  }

  @override
  String get commonAddToProgram => 'Tilføj til program';

  @override
  String get programsEmptyTitle => 'Ingen programmer endnu';

  @override
  String get programsAddToProgramEmptyBody =>
      'Opret et program for at begynde at bygge en sætliste.';

  @override
  String get programsCreateWithDance => 'Opret et nyt program med denne dans';

  @override
  String programsAddDanceToProgramSemantic(
    String danceTitle,
    String programTitle,
    String details,
  ) {
    return 'Tilføj „$danceTitle“ til $programTitle, $details';
  }

  @override
  String get programsDanceInThisProgram => 'I dette program';

  @override
  String programsDanceInThisProgramCount(int count) {
    return 'I dette program ×$count';
  }

  @override
  String get programsAddAgainTitle => 'Allerede i dette program';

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
          '„$danceTitle“ er allerede i „$programTitle“ $count gange. Tilføj den igen?',
      one: '„$danceTitle“ er allerede i „$programTitle“. Tilføj den igen?',
    );
    return '$_temp0';
  }

  @override
  String programsSlotRepeated(int count, String slots) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Også i slot $slots',
      one: 'Også i slot $slots',
    );
    return '$_temp0';
  }

  @override
  String get programsSlotRepeatedElsewhere =>
      'Også et andet sted i dette program';

  @override
  String get programsAddAgain => 'Tilføj igen';

  @override
  String get programsAddToProgramSearchHint => 'Søg i programmer';

  @override
  String get programsAddToProgramSearchClear => 'Ryd søgning';

  @override
  String get programsAddToProgramNoMatches =>
      'Ingen programmer matcher din søgning.';

  @override
  String programsAddToProgramPerformedGroup(int count) {
    return 'Fremført ($count)';
  }

  @override
  String programsAddedToProgramSnack(String danceTitle, String programTitle) {
    return '„$danceTitle“ tilføjet til $programTitle.';
  }

  @override
  String get programsNewProgram => 'Nyt program';

  @override
  String programsCreatedProgramSnack(String programTitle, String danceTitle) {
    return '„$programTitle“ oprettet med „$danceTitle“.';
  }

  @override
  String get dancePerformTooltip => 'Fremfør denne dans';

  @override
  String get performDialectScope => 'Kun denne fremførelse';

  @override
  String performDialectSwitchTooltip(String dialect, String form) {
    return 'Skift dialekt: $dialect. $form. Kun denne fremførelse.';
  }

  @override
  String get commonSwitchDialectTooltip => 'Skift dialekt';

  @override
  String get programsStatusDraft => 'Kladde';

  @override
  String get programsStatusFinalized => 'Afsluttet';

  @override
  String get programsStatusPerformed => 'Fremført';

  @override
  String get programsNoLongerExists => 'Dette program eksisterer ikke længere.';

  @override
  String get programsUntitledDanceFallback => 'dans';

  @override
  String programsAddedDanceSnack(String title) {
    return '„$title“ tilføjet.';
  }

  @override
  String programsAddedDanceAnnounce(String title) {
    return '$title tilføjet til programmet.';
  }

  @override
  String get programsAddedNoteAnnounce => 'Note tilføjet til programmet.';

  @override
  String get programsAddedBreakAnnounce => 'Pause tilføjet til programmet.';

  @override
  String get programsMarkedAllPerformed => 'Alle danse markeret som fremført.';

  @override
  String get programsMarkedAllPerformedExceptAlternates =>
      'Alle danse undtagen alternativer markeret som fremført. Markér selv et alternativ, hvis du callede det.';

  @override
  String get programsMarkedAllPerformedSetStatus =>
      'Alle danse markeret som fremført, og status sat til Fremført.';

  @override
  String get programsMarkedAllPerformedExceptAlternatesSetStatus =>
      'Alle danse undtagen alternativer markeret som fremført, og status sat til Fremført. Markér selv et alternativ, hvis du callede det.';

  @override
  String programsSavedSnack(String title) {
    return '„$title“ gemt.';
  }

  @override
  String get programsSaveError =>
      'Kunne ikke gemme programmet. Dine ændringer er der stadig. Prøv igen.';

  @override
  String get programsUndoPerformedError =>
      'Kunne ikke fortryde det. Fremført-markeringerne er stadig gemt.';

  @override
  String get programsUndoRefreshError =>
      'Fortrydelsen blev gemt, men editoren kunne ikke opdatere. Åbn programmet igen for at se den.';

  @override
  String programsDuplicatedSnack(String title) {
    return 'Duplikeret som „$title“.';
  }

  @override
  String programsDeletedSnack(String title) {
    return '„$title“ slettet.';
  }

  @override
  String get programsArchive => 'Arkivér';

  @override
  String get programsUnarchive => 'Fjern fra arkiv';

  @override
  String programsArchivedSnack(String title) {
    return '„$title“ arkiveret.';
  }

  @override
  String programsUnarchivedSnack(String title) {
    return '„$title“ fjernet fra arkivet.';
  }

  @override
  String get programsArchivedLabel => 'Arkiveret';

  @override
  String get programsShowArchived => 'Vis arkiverede';

  @override
  String get programsHideArchived => 'Skjul arkiverede';

  @override
  String get programsAllArchivedTitle => 'Ingen programmer at vise';

  @override
  String get programsAllArchivedBody => 'Alle dine programmer er arkiveret.';

  @override
  String get programsDiscardTitle => 'Kassér ændringer?';

  @override
  String get programsDiscardBody => 'Du har ugemte ændringer i dette program.';

  @override
  String get programsKeepEditing => 'Fortsæt redigering';

  @override
  String get programsDiscard => 'Kassér';

  @override
  String get programsDraftTitle => 'Ugemt kladde';

  @override
  String get programsDraftBody =>
      'Du har en ugemt kladde til dette program. Vil du gendanne den?';

  @override
  String programsDraftAnotherNewProgramBody(String title) {
    return 'Du har en ugemt kladde til et andet nyt program, „$title“. Vil du gendanne den i stedet for at starte et nyt?';
  }

  @override
  String get programsDraftAnotherNewProgramUntitledBody =>
      'Du har en ugemt kladde til et andet nyt program, der endnu ikke har en titel. Vil du gendanne den i stedet for at starte et nyt?';

  @override
  String get programsDraftRestore => 'Gendan';

  @override
  String get programsDraftDiscard => 'Kassér';

  @override
  String get programsBuildProgram => 'Byg program';

  @override
  String get programsBuildTab => 'Byg';

  @override
  String get programsMatrixTab => 'Matrix';

  @override
  String get programsPerformTooltip => 'Fremfør dette program';

  @override
  String get programsMarkAllPerformedTooltip => 'Markér alle som fremført';

  @override
  String get commonSave => 'Gem';

  @override
  String get programsLoading => 'Indlæser program';

  @override
  String get programsLoadError =>
      'Kunne ikke indlæse programmet. Intet blev ændret. Prøv igen.';

  @override
  String get programsUndoRecoveryFailed =>
      'Programmet kunne ikke genindlæses efter fortrydelsen. Gå tilbage og åbn det igen for at se dets aktuelle tilstand.';

  @override
  String get programsDeletedDanceFallback => '(slettet dans)';

  @override
  String get programsRestoreDeletedDance => 'Gendan fra For nylig slettet';

  @override
  String programsRestoreDeletedDanceError(String title) {
    return 'Kunne ikke gendanne „$title“. Den ligger stadig i For nylig slettet.';
  }

  @override
  String get programsBlankedDanceTitle => 'Slettet dans';

  @override
  String get programsSlotsLabel => 'Slots';

  @override
  String get programsSlotsHelper =>
      'Hvert slot er ét sted i din sætliste: en dans, en note eller en pause.';

  @override
  String get programsAddDanceButton => 'Tilføj dans';

  @override
  String get programsAddNoteBreakButton => 'Tilføj note';

  @override
  String get programsInsertBreakButton => 'Indsæt pause';

  @override
  String get programsBreakSlotLabel => 'Pause';

  @override
  String get programsAddADanceSheetTitle => 'Tilføj en dans';

  @override
  String get commonClose => 'Luk';

  @override
  String get viewDetails => 'Vis detaljer';

  @override
  String get programsNoDateSet => 'Ingen dato angivet';

  @override
  String get programsTitleLabel => 'Titel';

  @override
  String get programsTitleHint => 'f.eks. Contra fredag aften';

  @override
  String get programsTitleRequired => 'En titel er påkrævet.';

  @override
  String get programsEventDateLabel => 'Begivenhedsdato';

  @override
  String get programsSetDate => 'Angiv dato';

  @override
  String get programsChangeDate => 'Skift';

  @override
  String get programsClearEventDate => 'Ryd begivenhedsdato';

  @override
  String get programsStartTimeLabel => 'Starttid';

  @override
  String get programsEndTimeLabel => 'Sluttid';

  @override
  String get programsLessonTimeLabel => 'Begynderundervisning';

  @override
  String get programsArrivalTimeLabel => 'Ankomst senest';

  @override
  String get programsNoTimeSet => 'Ikke angivet';

  @override
  String get programsSetTime => 'Angiv';

  @override
  String get programsChangeTime => 'Skift';

  @override
  String programsSetTimeFor(String field) {
    return 'Angiv $field';
  }

  @override
  String programsChangeTimeFor(String field) {
    return 'Skift $field';
  }

  @override
  String programsClearTime(String field) {
    return 'Ryd $field';
  }

  @override
  String get programsTimeNextDay => 'Slutter dagen efter';

  @override
  String programsVenueUsualTimeHint(String time) {
    return 'Spillestedets sædvanlige tid: $time';
  }

  @override
  String programsSummaryLessonTime(String time) {
    return 'Undervisning $time';
  }

  @override
  String programsSummaryDanceTime(String times) {
    return 'Dans $times';
  }

  @override
  String programsSummaryArriveBy(String time) {
    return 'Ankomst senest $time';
  }

  @override
  String get programsVenueLabel => 'Spillested';

  @override
  String get programsVenueHint => 'f.eks. Forsamlingshuset';

  @override
  String programsVenueLinkedHint(String venueName) {
    return 'Også knyttet til gemt spillested: $venueName. Slå genanvendelige spillesteder til i Indstillinger for at se eller ændre det.';
  }

  @override
  String get programsVenueLinkedHintNoName =>
      'Også knyttet til et gemt spillested. Slå genanvendelige spillesteder til i Indstillinger for at se eller ændre det.';

  @override
  String get programsVenueLinkedHintFallbackName => 'et gemt spillested';

  @override
  String programsVenueLegacyTextHint(String venueText) {
    return 'Tidligere indtastet spillested: „$venueText“. Knyt et gemt spillested nedenfor for at bruge genanvendelige detaljer – dit indtastede spillested bevares.';
  }

  @override
  String get programsBandLabel => 'Band';

  @override
  String get programsBandHint => 'f.eks. The Fiddleheads';

  @override
  String get programsCallerLabel => 'Caller';

  @override
  String get programsCallerHint => 'Værtscaller for begivenheden';

  @override
  String get programsDancerLevelLabel => 'Danserniveau';

  @override
  String get programsDancerLevelHint => 'f.eks. Alle velkomne, Erfarne';

  @override
  String get programsNotesLabel => 'Noter';

  @override
  String get programsPayLabel => 'Honorar';

  @override
  String get programsPayHint => 'f.eks. 250,00';

  @override
  String get programsPayCurrencyLabel => 'Valuta';

  @override
  String get programsPayInvalid =>
      'Angiv et beløb som 250 eller 250,50 i denne valuta.';

  @override
  String get programsAutoSavePausedNoTitle =>
      'Automatisk lagring er sat på pause: giv programmet en titel.';

  @override
  String get programsAutoSavePausedPay =>
      'Automatisk lagring er sat på pause: ret honorarbeløbet.';

  @override
  String get programsAutoSavePausedInvalid =>
      'Automatisk lagring er sat på pause: ændringerne kan ikke gemmes endnu.';

  @override
  String get programsStatusFieldLabel => 'Status';

  @override
  String get programsStatusHelper =>
      'Når du gemmer en ændring til Fremført, markeres alle umarkerede danse som fremført, undtagen alternativer. Ændrer du status tilbage, beholdes markeringerne.';

  @override
  String get programsStatusHelperMarkAllSetsStatus =>
      'Når du gemmer en ændring til Fremført, markeres alle umarkerede danse som fremført, undtagen alternativer, og Markér alle som fremført sætter denne status. Ændrer du status tilbage, beholdes markeringerne.';

  @override
  String get programsHideAlternatesTitle => 'Skjul alternativer i sætliste';

  @override
  String get programsHideAlternatesSubtitle =>
      'Udelader ALT-slots fra PDF og eksporteret sætliste, og fra oversigten, medmindre de er markeret som fremført. Byggeren viser stadig alt.';

  @override
  String get programsDialectFieldLabel => 'Dialekt til Fremfør';

  @override
  String get programsDialectUseApp => 'Brug appens dialekt';

  @override
  String programsDialectUnavailable(String name) {
    return '$name (ikke tilgængelig)';
  }

  @override
  String get programsDialectHelper =>
      'Bruges kun i dette programs Fremfør. Editor, oversigt og eksport bruger stadig appens dialekt.';

  @override
  String programsWarningCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count advarsler',
      one: '1 advarsel',
    );
    return '$_temp0';
  }

  @override
  String get programsAddNoteBreakDialogTitle => 'Tilføj note';

  @override
  String get programsFreeTextLabel => 'Tekst';

  @override
  String get programsFreeTextHint => 'f.eks. Vals, meddelelse';

  @override
  String get commonAdd => 'Tilføj';

  @override
  String get programsTitle => 'Programmer';

  @override
  String get programsSearchTooltip => 'Søg programmer';

  @override
  String get programsSearchHint => 'Søg programmer…';

  @override
  String get programsSortTitle => 'Titel';

  @override
  String get programsSortRecentlyUpdated => 'For nylig opdateret';

  @override
  String get programsSortEventDate => 'Begivenhedsdato';

  @override
  String programsSortByTooltip(String label) {
    return 'Sortér efter ($label)';
  }

  @override
  String get programsListLoadError =>
      'Kunne ikke indlæse dine programmer. Intet blev ændret. Prøv igen.';

  @override
  String get programsListEmptyBody =>
      'Byg sætlister til dine begivenheder her. Opret dit første program for at komme i gang.';

  @override
  String programsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programmer',
      one: '1 program',
    );
    return '$_temp0';
  }

  @override
  String get programsSummaryTitle => 'Program';

  @override
  String get programsEditProgram => 'Rediger program';

  @override
  String get programsSummaryUnavailable =>
      'Dette program er ikke længere tilgængeligt.';

  @override
  String get programsPerformDisabledTooltip =>
      'Tilføj mindst ét slot for at fremføre dette program';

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
    return 'Niveau: $level';
  }

  @override
  String programsSummaryPay(String amount) {
    return 'Honorar: $amount';
  }

  @override
  String programsSetListHeader(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danse',
      one: '1 dans',
    );
    return 'Sætliste ($_temp0)';
  }

  @override
  String programsSetListHeaderWithNotes(int dances, int notes) {
    String _temp0 = intl.Intl.pluralLogic(
      dances,
      locale: localeName,
      other: '$dances danse',
      one: '1 dans',
    );
    String _temp1 = intl.Intl.pluralLogic(
      notes,
      locale: localeName,
      other: '$notes noter',
      one: '1 note',
    );
    return 'Sætliste ($_temp0 · $_temp1)';
  }

  @override
  String get programsSummaryEmptySetList =>
      'Ingen slots endnu – åbn byggeren for at tilføje danse.';

  @override
  String programsSummaryGuest(String caller) {
    return 'Gæst: $caller';
  }

  @override
  String programsPlannedMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get programsAltBadge => 'Alt';

  @override
  String get programsDanceUnavailable => 'Dans ikke tilgængelig';

  @override
  String get programsSummaryNoCues => 'Ingen figurer, noter eller gennemgang';

  @override
  String programsSummaryNote(String note) {
    return 'Note: $note';
  }

  @override
  String programsSummaryAlternateSemantic(String title) {
    return 'Alternativ: $title';
  }

  @override
  String get programsPerformed => 'Fremført';

  @override
  String programsDanceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danse',
      one: '1 dans',
    );
    return '$_temp0';
  }

  @override
  String programsDanceAndNoteCount(int dances, int notes) {
    String _temp0 = intl.Intl.pluralLogic(
      dances,
      locale: localeName,
      other: '$dances danse',
      one: '1 dans',
    );
    String _temp1 = intl.Intl.pluralLogic(
      notes,
      locale: localeName,
      other: '$notes noter',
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
          '$count pladser har nu både den planlagte dans og dens alternativ markeret.',
      one:
          '1 plads har nu både den planlagte dans og dens alternativ markeret.',
    );
    return '$_temp0';
  }

  @override
  String get programsMarkAllBothMarkedReview => 'Gennemgå';

  @override
  String programsMarkAllBothMarkedRevealed(String dance) {
    return '$dance og dens alternativ er begge markeret som fremført.';
  }

  @override
  String get programsSlotNoteFallback => 'Note';

  @override
  String get programsSlotEditorEmptyTitle => 'Ingen slots endnu';

  @override
  String get programsSlotEditorEmptyBody =>
      'Tilføj en dans eller en note for at komme i gang.';

  @override
  String get programsSlotMovedUp => 'Slot flyttet op.';

  @override
  String get programsSlotMovedDown => 'Slot flyttet ned.';

  @override
  String get programsMarkedPrimary => 'Markeret som primær.';

  @override
  String get programsMarkedAlternate => 'Markeret som alternativ.';

  @override
  String get programsMarkedPerformed => 'Markeret som fremført.';

  @override
  String programsSummaryPerformedToggleOn(String title) {
    return '$title: fremført';
  }

  @override
  String programsSummaryPerformedToggleOff(String title) {
    return '$title: ikke fremført';
  }

  @override
  String programsSummaryMarkPerformedTooltip(String title) {
    return 'Markér $title som fremført';
  }

  @override
  String programsSummaryClearPerformedTooltip(String title) {
    return 'Ryd fremført-markeringen på $title';
  }

  @override
  String programsSummaryMarkedPerformedSnack(String title) {
    return '$title markeret som fremført.';
  }

  @override
  String programsSummaryClearedPerformedSnack(String title) {
    return 'Fremført-markeringen på $title er ryddet.';
  }

  @override
  String get programsSummaryPerformedToggleError =>
      'Kunne ikke opdatere Fremført-markeringen. Prøv igen.';

  @override
  String get programsSummaryUndoPerformedToggleError =>
      'Kunne ikke fortryde ændringen af Fremført-markeringen. Prøv igen.';

  @override
  String get programsPerformedCleared => 'Fremført-markering ryddet.';

  @override
  String programsRemovedSlot(String name) {
    return '$name fjernet.';
  }

  @override
  String programsAlternatePromoted(String name) {
    return '$name træder i stedet.';
  }

  @override
  String programsAltMoveOutTitle(String name) {
    return 'Hvor skal $name placeres?';
  }

  @override
  String programsAltMoveOutBody(String name, String target) {
    return '$name er et alternativ og er flyttet væk fra sin primære dans. Skal den være primær her eller et alternativ til $target?';
  }

  @override
  String programsAltMoveOutBodyPrimaryOnly(String name) {
    return '$name er et alternativ og er flyttet væk fra sin primære dans. Skal den være primær her?';
  }

  @override
  String get programsAltMoveOutMakePrimary => 'Gør primær';

  @override
  String programsAltMoveOutMakeAlternate(String target) {
    return 'Gør til alternativ til $target';
  }

  @override
  String programsAltMovedOutPrimary(String name) {
    return '$name er nu primær.';
  }

  @override
  String programsAltMovedOutAlternate(String name, String target) {
    return '$name er nu et alternativ til $target.';
  }

  @override
  String get programsAltOrdinal => 'ALT';

  @override
  String programsDragToReorder(String title) {
    return 'Træk for at omarrangere $title';
  }

  @override
  String programsMoveSlotUp(String title) {
    return 'Flyt $title op';
  }

  @override
  String programsMoveSlotDown(String title) {
    return 'Flyt $title ned';
  }

  @override
  String programsCutSlot(String title) {
    return 'Klip $title';
  }

  @override
  String programsMoreActionsForSlot(String title) {
    return 'Flere handlinger for $title';
  }

  @override
  String get programsAddDanceBeforeMenu => 'Tilføj en dans før';

  @override
  String get programsAddDanceAfterMenu => 'Tilføj en dans efter';

  @override
  String programsAddBeforeSheetTitle(String title) {
    return 'Tilføj før $title';
  }

  @override
  String programsAddAfterSheetTitle(String title) {
    return 'Tilføj efter $title';
  }

  @override
  String programsAddingBeforeBanner(String title) {
    return 'Tilføjer før $title';
  }

  @override
  String programsAddingAfterBanner(String title) {
    return 'Tilføjer efter $title';
  }

  @override
  String programsAddedDanceBeforeAnnounce(String title, String target) {
    return '$title tilføjet før $target.';
  }

  @override
  String programsAddedDanceAfterAnnounce(String title, String target) {
    return '$title tilføjet efter $target.';
  }

  @override
  String get programsInsertionCancelledAnnounce =>
      'Annulleret. Nye danse tilføjes til sidst.';

  @override
  String get programsEditSlotMenu => 'Rediger slot';

  @override
  String get programsMakePrimaryMenu => 'Gør primær';

  @override
  String get programsSwapWithPrimaryMenu => 'Byt med primær';

  @override
  String get programsMarkAlternateMenu => 'Markér som alternativ';

  @override
  String get programsClearPerformedMenu => 'Ryd fremført';

  @override
  String get programsMarkPerformedMenu => 'Markér som fremført';

  @override
  String get programsCreateDanceFromNoteMenu => 'Opret en dans ud fra dette';

  @override
  String programsCreatedDanceFromNoteAnnounce(String title) {
    return '$title oprettet, og dette slot knyttet til den.';
  }

  @override
  String get programsSlotTextRequiredError =>
      'Indtast noget tekst til dette slot.';

  @override
  String get programsWholeNumberError => 'Indtast et heltal ≥ 0.';

  @override
  String get programsEditDanceSlotTitle => 'Rediger dans-slot';

  @override
  String get programsCurrentDanceLabel => 'Dans';

  @override
  String get programsReplaceDanceButton => 'Erstat…';

  @override
  String get programsReplaceDanceSheetTitle => 'Erstat dans';

  @override
  String programsReplacedDanceAnnounce(String title) {
    return 'Erstattet med $title.';
  }

  @override
  String get programsEditNoteTitle => 'Rediger note';

  @override
  String get programsCallerNoteLabel => 'Callernote (valgfrit)';

  @override
  String get programsCallerNoteHint => 'f.eks. undervis i hey\'et først';

  @override
  String get programsGuestCallerLabel => 'Gæstecaller (valgfrit)';

  @override
  String get programsPlannedTimingHeader => 'Planlagt tid';

  @override
  String get programsWalkthroughMinutesLabel =>
      'Gennemgangsminutter (valgfrit)';

  @override
  String get programsDanceMinutesLabel => 'Danseminutter (valgfrit)';

  @override
  String get programsAlternateDanceTitle => 'Alternativ dans';

  @override
  String get programsAlternateDanceSubtitle =>
      'Gør til alternativ til rækken ovenfor';

  @override
  String get commonDone => 'Færdig';

  @override
  String programsMatrixSemanticLabel(int danceCount, int moveCount) {
    String _temp0 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount danse',
      one: '1 dans',
    );
    String _temp1 = intl.Intl.pluralLogic(
      moveCount,
      locale: localeName,
      other: '$moveCount bevægelser',
      one: '1 bevægelse',
    );
    return 'Programmeringsmatrix: $_temp0 med $_temp1';
  }

  @override
  String programsMatrixOmittedCaption(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fritekst-slots',
      one: '1 fritekst-slot',
    );
    return '$_temp0 (pauser, noter) udeladt – matrixen viser kun danse.';
  }

  @override
  String programsMatrixMoveHeaderSemantic(String label) {
    return 'Bevægelse: $label';
  }

  @override
  String programsMatrixHideColumnSemantic(String label) {
    return 'Skjul kolonnen $label';
  }

  @override
  String get programsMatrixShowAllColumnsSemantic => 'Vis alle kolonner';

  @override
  String programsMatrixHiddenColumns(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kolonner er kun skjult i denne visning.',
      one: '$count kolonne er kun skjult i denne visning.',
    );
    return '$_temp0';
  }

  @override
  String get programsMatrixChangeColumns =>
      'Rediger kolonner for alle programmer';

  @override
  String get programsMatrixHideAlternatesSemantic => 'Skjul alternative rækker';

  @override
  String get programsMatrixShowAlternatesSemantic => 'Vis alternative rækker';

  @override
  String get programsMatrixShowPhrasesSemantic => 'Vis frasebetegnelser';

  @override
  String get programsMatrixHidePhrasesSemantic => 'Vis tilstedeværelsesglyffer';

  @override
  String programsMatrixSectionShort(String sectionKey, String sectionNumber) {
    String _temp0 = intl.Intl.selectLogic(sectionKey, {
      's1': '1.',
      's2': '2.',
      's3': '3.',
      's4': '4.',
      's5': '5.',
      's6': '6.',
      's7': '7.',
      's8': '8.',
      's9': '9.',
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
      'none': 'Alternativ dans: $title',
      'other': 'Alternativ dans: $title, sektion $section',
    });
    String _temp1 = intl.Intl.selectLogic(section, {
      'none': 'Dans: $title',
      'other': 'Dans: $title, sektion $section',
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
      'none': '$title (alternativ dans)',
      'other': '$title (alternativ dans, sektion $section)',
    });
    String _temp1 = intl.Intl.selectLogic(section, {
      'none': '$title',
      'other': '$title (sektion $section)',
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
      'phrase': ', gentages i samme frase som en tilstødende dans',
      'beats': ', deler taktslag med en tilstødende dans',
      'other': '',
    });
    String _temp1 = intl.Intl.selectLogic(debut, {
      'yes': ', introduceret her',
      'other': '',
    });
    String _temp2 = intl.Intl.selectLogic(first, {
      'yes': ', dansens første figur',
      'other': '',
    });
    String _temp3 = intl.Intl.selectLogic(present, {
      'no': 'ikke til stede',
      'other': 'til stede$_temp0$_temp1$_temp2',
    });
    String _temp4 = intl.Intl.selectLogic(phrases, {
      'none': '',
      'other': ', frase(r): $phrases',
    });
    return '$dance, $move: $_temp3$_temp4';
  }

  @override
  String programsMatrixMoveUsedInSemantic(String label, int count, int total) {
    return 'Bevægelse: $label, brugt i $count af $total danse';
  }

  @override
  String programsMatrixNOfTotal(int count, int total) {
    return '$count af $total';
  }

  @override
  String get programsMatrixNoComparableMoves =>
      'Ingen af disse danse har strukturerede figurer endnu, så der er ingen bevægelser at sammenligne.';

  @override
  String get programsMatrixRepeatedMovesHeader => 'Gentagne bevægelser';

  @override
  String get programsMatrixRepeatedMovesSubtitle =>
      'Bevægelser delt på tværs af to eller flere danse, de mest gentagne først.';

  @override
  String get programsMatrixNoRepeatsNote =>
      'Ingen bevægelser gentages på tværs af disse danse – hver bevægelse nedenfor bruges af én enkelt dans.';

  @override
  String get programsMatrixUsedOnceHeader => 'Brugt én gang';

  @override
  String get programsMatrixLegendIntroduced => 'Introduceret her';

  @override
  String get programsMatrixLegendFirstFigure => 'Dansens første figur';

  @override
  String get programsMatrixLegendNoFigures => 'Ingen strukturerede figurer';

  @override
  String programsMatrixRowNoFigures(String row) {
    return '$row, ingen strukturerede figurer';
  }

  @override
  String programsMatrixCellNoFiguresSemantic(String dance, String move) {
    return '$dance, $move: ingen strukturerede figurer';
  }

  @override
  String get programsMatrixLegendPresent => 'Til stede';

  @override
  String get programsMatrixLegendCollision => 'Samme frase som nabodans';

  @override
  String get programsMatrixLegendCollisionBeats =>
      'Deler taktslag med nabodans';

  @override
  String get programsMatrixEmptyTitle => 'Ingen strukturerede figurer endnu';

  @override
  String get programsMatrixEmptyBody =>
      'Matrixen udfyldes automatisk, efterhånden som programmets danse får strukturerede figurer.';

  @override
  String get performTitle => 'Fremfør';

  @override
  String get performExitTooltip => 'Afslut Fremfør';

  @override
  String get performExitTitle => 'Afslut Fremfør?';

  @override
  String get performExitBody =>
      'Forlad Fremfør? Din placering og det kørende ur bevares, så du kan fortsætte, hvor du slap.';

  @override
  String get performDanceExitBody =>
      'Forlad Fremfør? Når du fremfører en enkelt dans, gemmes din placering ikke, så næste gang starter forfra.';

  @override
  String get performExitCancel => 'Fortsæt fremførelse';

  @override
  String get performExitConfirm => 'Afslut';

  @override
  String get performTapTempo => 'Tryk tempo';

  @override
  String performBpmReadout(int bpm) {
    return '$bpm BPM';
  }

  @override
  String get performTapToSetTempo => 'Tryk for at angive tempo';

  @override
  String performBpmSemantic(int bpm) {
    return '$bpm taktslag pr. minut';
  }

  @override
  String get performNoTempoSemantic =>
      'Intet tempo angivet endnu. Tryk på målet for at angive et tempo.';

  @override
  String get performRecordBeatHint => 'registrér et taktslag';

  @override
  String get performTapRefineHint =>
      'Bliv ved med at trykke for at forfine · Nulstil for at starte forfra';

  @override
  String get performTapTwiceHint => 'Tryk mindst to gange i takt med musikken';

  @override
  String get performResetTempo => 'Nulstil';

  @override
  String get performUntitledSlot => 'Unavngivet slot';

  @override
  String performMarkedPerformedAnnounce(String label) {
    return '$label markeret som fremført';
  }

  @override
  String get performClearedPerformedAnnounce => 'Fremført-markering ryddet';

  @override
  String performMovedToPosition(String label, int position) {
    return '$label flyttet til position $position';
  }

  @override
  String get performDanceFallback => 'dans';

  @override
  String performInsertedAnnounce(String title) {
    return '$title indsat';
  }

  @override
  String get performAddedNoteAnnounce => 'Note tilføjet';

  @override
  String get performInsertADance => 'Indsæt en dans';

  @override
  String get performAdjustProgram => 'Juster program';

  @override
  String get performAdjustKeepsCaption =>
      'Lukning beholder ændringerne · fortryd samlet';

  @override
  String get performCurrentSlotSection => 'Nuværende slot';

  @override
  String get performPerformedTapToClear => 'Fremført – tryk for at rydde';

  @override
  String get performReorderSection => 'Omarranger resterende slots';

  @override
  String get performNoLaterSlots => 'Ingen senere slots at omarrangere.';

  @override
  String get performInsertDanceFromSearch => 'Indsæt dans fra søgning';

  @override
  String get performAdHocNoteLabel => 'Ad-hoc-note / pause';

  @override
  String get performAdHocNoteHint => 'f.eks. Vals, meddelelser';

  @override
  String get performAddNote => 'Tilføj note';

  @override
  String performAlternatesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count alternativer',
      one: '1 alternativ',
    );
    return '$_temp0';
  }

  @override
  String performJumpOpensAlternate(
    int alternate,
    int alternates,
    String label,
  ) {
    return 'Åbner alternativ $alternate af $alternates: $label';
  }

  @override
  String performMoveLabelUp(String label) {
    return 'Flyt „$label“ op';
  }

  @override
  String performMoveLabelDown(String label) {
    return 'Flyt „$label“ ned';
  }

  @override
  String performSlotPosition(int current, int total) {
    return 'Slot $current af $total';
  }

  @override
  String performSlotPositionAlternate(
    int current,
    int total,
    int alternate,
    int alternates,
  ) {
    return 'Slot $current af $total · alternativ $alternate af $alternates';
  }

  @override
  String performResumeDanceChanged(int slot) {
    return 'Dansen i slot $slot er ændret, siden du gik, så dens timer er startet forfra. Programuret bevares.';
  }

  @override
  String performResumeSlotChanged(int slot) {
    return 'Slot $slot er ændret, siden du gik, så dets timer er startet forfra. Programuret bevares.';
  }

  @override
  String performResumeSlotRemoved(int slot) {
    return 'Kortet, du viste, er ikke længere i programmet, så dette er slot $slot, med timeren startet forfra. Programuret bevares.';
  }

  @override
  String get performProgramClockLabel => 'Program';

  @override
  String get performSlotClockLabel => 'Slot';

  @override
  String performShowingSlot(String label) {
    return 'Viser $label';
  }

  @override
  String get performAdjustmentUndone => 'Justering fortrudt';

  @override
  String get performUndoNoLongerAvailable =>
      'Kan ikke fortrydes: programmet er ændret siden.';

  @override
  String get performProgramChangedElsewhere =>
      'Dette program blev ændret et andet sted, siden Fremfør blev åbnet. Fremfør viser nu den seneste version med din ændring.';

  @override
  String get performProgramAdjustedSnack => 'Program justeret.';

  @override
  String get performProgramAdjustedAnnounce => 'Program justeret';

  @override
  String get performNoSlots => 'Dette program har ingen slots.';

  @override
  String get performJumpToSlot => 'Hop til slot';

  @override
  String get performShowAlternate => 'Vis alternativ';

  @override
  String get performPreviousSlot => 'Forrige slot';

  @override
  String get performNextSlot => 'Næste slot';

  @override
  String get performResumeTimers => 'Genoptag timere';

  @override
  String get performPauseTimers => 'Sæt timere på pause';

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
      other: '$planned minutter',
      one: '1 minut',
    );
    String _temp1 = intl.Intl.selectLogic(hasPlanned, {
      'yes':
          ', planlagt $_temp0: $walkthrough til gennemgang og $dance til dans',
      'other': '',
    });
    String _temp2 = intl.Intl.selectLogic(direction, {
      'over': ', $delta over planen',
      'under': ', $delta under planen',
      'other': ', som planlagt',
    });
    String _temp3 = intl.Intl.selectLogic(manual, {
      'yes': ', gennemgang sluttede ved $actual$_temp2',
      'other': '',
    });
    String _temp4 = intl.Intl.selectLogic(walkthroughComplete, {
      'yes': ', gennemgang fuldført',
      'other': '',
    });
    String _temp5 = intl.Intl.selectLogic(over, {
      'yes': ', over planlagt tid',
      'other': '',
    });
    String _temp6 = intl.Intl.selectLogic(paused, {
      'yes': ', sat på pause',
      'other': '',
    });
    return 'Programtid $programTime, slottid $slotTime$_temp1$_temp3$_temp4$_temp5$_temp6';
  }

  @override
  String performIndividualTimingSemantic(String elapsedTime, String paused) {
    String _temp0 = intl.Intl.selectLogic(paused, {
      'yes': ', sat på pause',
      'other': '',
    });
    return 'Forløbet tid $elapsedTime$_temp0';
  }

  @override
  String performPlannedSplit(int planned, int walkthrough, int dance) {
    return 'planlagt $planned min. ($walkthrough + $dance)';
  }

  @override
  String get performDanceStartUnused => 'Gennemgang færdig – start dansen';

  @override
  String get performDanceStartUsed => 'Dans startet – tryk for at fortryde';

  @override
  String get performDanceStartCaption => 'Kun timing';

  @override
  String performWalkthroughActual(
    String actual,
    String direction,
    String delta,
  ) {
    String _temp0 = intl.Intl.selectLogic(direction, {
      'over': ' (+$delta)',
      'under': ' (−$delta)',
      'other': ' (som planlagt)',
    });
    return 'gennemgang $actual$_temp0';
  }

  @override
  String get performWalkthroughCompleteSuffix => ' gennemgang fuldført';

  @override
  String get performOverSuffix => ' over';

  @override
  String get performSlotCallerNote => 'Callernote';

  @override
  String get performCallingNotes => 'Callingnoter';

  @override
  String get performWalkthrough => 'Gennemgang';

  @override
  String get performShowWalkthrough => 'Vis gennemgang';

  @override
  String get performFullScreen => 'Fuld skærm';

  @override
  String get performWalkthroughEmpty => 'Ingen gennemgang for denne dans.';

  @override
  String get performNoFigures => 'Ingen figurer endnu.';

  @override
  String get performNoFiguresWalkthrough =>
      'Ingen figurer endnu. Denne dans har en gennemgang.';

  @override
  String get performDecreaseTextSize => 'Formindsk tekststørrelse';

  @override
  String get performIncreaseTextSize => 'Forstør tekststørrelse';

  @override
  String get performShowCanonicalTerms => 'Vis kanoniske termer';

  @override
  String get performMoreActions => 'Flere handlinger';

  @override
  String get performAutoSizeMenuLabel => 'Tilpas tekst til skærmen automatisk';

  @override
  String get performAutoSizeOnTooltip =>
      'Auto-størrelse til – tryk for manuel tekststørrelse';

  @override
  String get performAutoSizeOffTooltip =>
      'Auto-størrelse fra – tryk for at tilpasse tekst til skærm';

  @override
  String get performStageThemeOnTooltip =>
      'Scenetema til – tryk for at bruge apptema';

  @override
  String get performStageThemeOffTooltip =>
      'Scenetema fra – tryk for mørk scene';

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
  String get programsSelectTitle => 'Programoversigt';

  @override
  String get programsSelectBody =>
      'Når du åbner et program fra listen, vises oversigten her.';

  @override
  String get commonEdit => 'Rediger';

  @override
  String get commonChange => 'Skift';

  @override
  String get commonTryAgain => 'Prøv igen';

  @override
  String get exportTooltip => 'Eksportér';

  @override
  String get exportShareDanceText => 'Del dans (tekst)';

  @override
  String get exportShareDanceBundle => 'Del dansefil';

  @override
  String get exportSaveDanceBundle => 'Gem dansefil…';

  @override
  String get exportShowCode => 'Vis kode';

  @override
  String get exportShowCodeError =>
      'Kunne ikke vise koden. Din dans er uændret. Prøv igen.';

  @override
  String get danceCodeScreenTitle => 'Dansekode';

  @override
  String danceCodeSemanticLabel(String title) {
    return 'QR-kode for $title';
  }

  @override
  String get danceCodeTooLong =>
      'Denne dans er for lang til at dele som kode. Del den som fil i stedet.';

  @override
  String get exportCopyDance => 'Kopiér dans';

  @override
  String get exportShareDanceJson => 'Eksportér dans som JSON';

  @override
  String get exportPrintPdf => 'Eksportér / udskriv PDF';

  @override
  String get exportDanceCopied => 'Dans kopieret til udklipsholder.';

  @override
  String get exportShareDanceError =>
      'Kunne ikke dele denne dans. Din dans er uændret. Prøv igen.';

  @override
  String get exportDanceError =>
      'Kunne ikke eksportere denne dans. Din dans er uændret. Prøv igen.';

  @override
  String get exportShareSetListText => 'Del sætliste (tekst)';

  @override
  String get exportShareProgramBundle => 'Del program og danse';

  @override
  String get exportSaveProgramBundle => 'Gem programfil…';

  @override
  String get exportCopySetList => 'Kopiér sætliste';

  @override
  String get exportSetListCopied => 'Sætliste kopieret til udklipsholder.';

  @override
  String get exportShareProgramJson => 'Eksportér som JSON-fil';

  @override
  String get exportJsonDialogTitle => 'Eksportér JSON';

  @override
  String get exportJsonDialogMessage =>
      'Vælg, hvordan denne JSON-fil skal leveres.';

  @override
  String get exportJsonSave => 'Gem';

  @override
  String get exportJsonCopy => 'Kopiér rå JSON';

  @override
  String get exportJsonShare => 'Del';

  @override
  String get exportSaveEllipsis => 'Gem…';

  @override
  String get exportJsonCancel => 'Annuller';

  @override
  String get exportJsonCopied => 'JSON kopieret til udklipsholderen.';

  @override
  String exportJsonSaved(String fileName) {
    return '„$fileName“ gemt.';
  }

  @override
  String get exportJsonSavedGeneric => 'JSON-fil gemt.';

  @override
  String exportJsonSavedTo(String fileName, String destination) {
    return '„$fileName“ gemt i $destination.';
  }

  @override
  String get exportJsonSaveError =>
      'Kunne ikke gemme denne JSON-fil. Prøv igen.';

  @override
  String get exportJsonCopyError => 'Kunne ikke kopiere denne JSON. Prøv igen.';

  @override
  String get exportJsonShareError =>
      'Kunne ikke dele denne JSON-fil. Prøv igen.';

  @override
  String get exportShareSetListError =>
      'Kunne ikke dele denne sætliste. Prøv igen.';

  @override
  String get exportShareProgramError =>
      'Kunne ikke dele dette program. Dit program er uændret. Prøv igen.';

  @override
  String get exportSetListError =>
      'Kunne ikke eksportere denne sætliste. Prøv igen.';

  @override
  String get exportIncludeFiguresTitle => 'Inkluder figurer?';

  @override
  String get exportIncludeFiguresSetListOnly => 'Kun sætliste';

  @override
  String get exportIncludeFiguresSetListAndFigures => 'Sætliste og figurer';

  @override
  String get exportIncludeFiguresAlternate => 'Alternativ';

  @override
  String get exportMatrixPdfTooltip => 'Eksportér eller udskriv matrix som PDF';

  @override
  String get exportMatrixPdfFilename => 'Programmeringsmatrix';

  @override
  String get exportLabelFormation => 'Formation';

  @override
  String get exportLabelLevel => 'Niveau';

  @override
  String get exportLabelMixer => 'Mixer';

  @override
  String get exportLabelStatus => 'Status';

  @override
  String get exportLabelPhrase => 'Frase';

  @override
  String get exportLabelFigures => 'Figurer';

  @override
  String get exportLabelCallingNotes => 'Callingnoter';

  @override
  String get exportLabelWalkthrough => 'Gennemgang';

  @override
  String get exportLabelTunes => 'Melodier';

  @override
  String get exportLabelHook => 'Hook';

  @override
  String get exportLabelSources => 'Kilder';

  @override
  String exportSlotAuthorSuffix(String names) {
    return 'af $names';
  }

  @override
  String exportBeatsLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count slag',
      one: '1 slag',
    );
    return '$_temp0';
  }

  @override
  String get exportLevelMixedOnly => 'Blandet';

  @override
  String exportLevelWithMixed(String level) {
    return '$level (blandet)';
  }

  @override
  String get exportLabelBand => 'Band';

  @override
  String get exportLabelCaller => 'Caller';

  @override
  String get exportLabelNotes => 'Noter';

  @override
  String get exportLabelAlt => 'ALT';

  @override
  String get exportLabelGuest => 'gæst';

  @override
  String get exportUnknownDanceLabel => 'Unavngiven dans';

  @override
  String exportMinutesLabel(int count) {
    return '$count min';
  }

  @override
  String exportPageOfPages(int page, int pages) {
    return 'Side $page af $pages';
  }

  @override
  String exportContinuedTitle(String title) {
    return '$title (fortsat)';
  }

  @override
  String exportContinuedPhrase(String phrase) {
    return '$phrase (fortsat)';
  }

  @override
  String get exportLabelLesson => 'Undervisning';

  @override
  String exportTimeRange(String start, String end) {
    return '$start–$end';
  }

  @override
  String exportEndsAt(String end) {
    return 'til $end';
  }

  @override
  String exportNextDay(String times) {
    return '$times (dagen efter)';
  }

  @override
  String get exportLabelVenue => 'Spillested';

  @override
  String get exportLabelTime => 'Tidspunkt';

  @override
  String get exportLabelSchedule => 'Tidsplan';

  @override
  String get exportLabelPrice => 'Pris';

  @override
  String get exportLabelSponsor => 'Sponsor';

  @override
  String get exportMatrixDefaultTitle => 'Programmeringsmatrix';

  @override
  String get exportMatrixDanceColumn => 'Dans';

  @override
  String get exportMatrixFormationColumn => 'Formation';

  @override
  String get exportMatrixEmptyState =>
      'Ingen strukturerede figurer endnu – matrixen udfyldes automatisk, efterhånden som programmets danse får strukturerede figurer.';

  @override
  String get exportMatrixLegendDebut => 'Introduceret her';

  @override
  String get exportMatrixLegendFirst => 'Dansens første figur';

  @override
  String get exportMatrixLegendPresent => 'Til stede';

  @override
  String get exportMatrixLegendCollision => 'Samme frase som nabodans';

  @override
  String get exportMatrixLegendCollisionBeats => 'Deler taktslag med nabodans';

  @override
  String exportMatrixOmittedCaption(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fritekst-slots',
      one: '1 fritekst-slot',
    );
    return '$_temp0 (pauser, noter) udeladt – matrixen viser kun danse.';
  }

  @override
  String get exportMatrixShortenedInTable => 'Forkortet i tabellen';

  @override
  String get exportVenueContactTitle =>
      'Inkluder spillestedets kontaktoplysninger i denne eksport?';

  @override
  String get exportVenueContactBody =>
      'Dette er personlige kontaktoplysninger for spillestedet. De udelades fra denne eksport, medmindre du vælger at tage dem med.';

  @override
  String get exportVenueContact1Name => 'Kontaktperson 1 navn';

  @override
  String get exportVenueContact1Phone => 'Kontaktperson 1 telefon';

  @override
  String get exportVenueContact1Email => 'Kontaktperson 1 e-mail';

  @override
  String get exportVenueContact2Name => 'Kontaktperson 2 navn';

  @override
  String get exportVenueContact2Phone => 'Kontaktperson 2 telefon';

  @override
  String get exportVenueContact2Email => 'Kontaktperson 2 e-mail';

  @override
  String get onlineSearchToggleTitle => 'Onlinesøgning';

  @override
  String get onlineSearchToggleSubtitle =>
      'Søg online og importér danse direkte (kræver internet). Lokale filtre gælder ikke.';

  @override
  String onlineSearchFieldLabel(String source) {
    return 'Søg i $source';
  }

  @override
  String get collectionOnlineSearchFieldHint =>
      'Søg online efter danse efter titel, forfatter eller figur…';

  @override
  String onlineResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count online-resultater',
      one: '1 online-resultat',
    );
    return '$_temp0';
  }

  @override
  String onlineResultCountCapped(int count) {
    return 'Viser $count online-resultater. Der kan være flere: rul ned for at indlæse dem.';
  }

  @override
  String onlineResultCountOfTotal(int count, int total) {
    return 'Viser $count af $total online-resultater. Rul ned for at indlæse flere.';
  }

  @override
  String onlineResultCountOfTotalStopped(int count, int total) {
    return 'Viser $count af $total online-resultater.';
  }

  @override
  String onlineResultCountMaybeMore(int count) {
    return 'Viser $count online-resultater. Der kan være flere.';
  }

  @override
  String get onlineAdvancedPartlyApplied =>
      'Nogle avancerede betingelser findes ikke i ContraDB og er udeladt.';

  @override
  String onlineSearchHintByPhrase(String source) {
    return 'Skriv en titel eller forfatter, eller tilføj figurer efter frase for at søge i $source.';
  }

  @override
  String onlineSearchHintTitle(String source) {
    return 'Skriv en titel eller forfatter for at søge i $source.';
  }

  @override
  String collectionOnlineSearchHintByPhrase(String source) {
    return 'Skriv en titel, forfatter eller figur, eller tilføj figurer efter frase for at søge i $source.';
  }

  @override
  String collectionOnlineSearchHintTitle(String source) {
    return 'Skriv en titel, forfatter eller figur for at søge i $source.';
  }

  @override
  String onlineNoResults(String source) {
    return 'Ingen danse på $source matcher din søgning.';
  }

  @override
  String onlineLoadError(String source) {
    return 'Kunne ikke indlæse den dans fra $source. Prøv igen.';
  }

  @override
  String get onlineImportError => 'Kunne ikke importere den dans. Prøv igen.';

  @override
  String onlineSearchFailed(String source) {
    return 'Kunne ikke søge i $source. Prøv igen.';
  }

  @override
  String onlineImportCreated(String title) {
    return '„$title“ importeret.';
  }

  @override
  String onlineImportUpdated(String title) {
    return '„$title“ opdateret med onlineversionen.';
  }

  @override
  String onlineImportUndoKeptChanged(String title) {
    return '„$title“ er ændret, siden du importerede den, så Fortryd lod den være som den er.';
  }

  @override
  String onlineImportAlreadyInCollection(String title) {
    return '„$title“ er allerede i din samling.';
  }

  @override
  String onlineImportVariationDialogBody(String existingTitle) {
    return 'Titlen og forfatteren på denne dans matcher „$existingTitle“, men dens figurer er anderledes. Hvordan vil du importere den?';
  }

  @override
  String get onlineImportVariationDialogActionVariation =>
      'Importér som en variation';

  @override
  String get onlineImportVariationDialogActionLink =>
      'Samme dans (opdater eksisterende)';

  @override
  String onlineImportVariationDialogLinkWarning(String existingTitle) {
    return 'Din version af „$existingTitle“ erstattes af onlineposten – inklusive dens titel, figurer, noter og tags. Den beholder din vurdering, dine brugerdefinerede felter, sin plads i dine programmer og sin callinghistorik.';
  }

  @override
  String get onlineImportCrossSourceDuplicateDialogTitle =>
      'Du har allerede denne dans';

  @override
  String onlineImportChosenDanceDetails(String details) {
    return 'Den dans, du valgte: $details';
  }

  @override
  String onlineImportCrossSourceDuplicateDialogBody(String existingTitle) {
    return 'Din samling har allerede „$existingTitle“. Begge versioner har den samme rækkefølge af bevægelser.';
  }

  @override
  String get onlineImportCrossSourceDuplicateDialogActionDuplicate =>
      'Importér endnu en kopi';

  @override
  String get onlineImportPossibleMatchDialogTitle =>
      'Er det en dans, du allerede har?';

  @override
  String onlineImportPossibleMatchDialogBody(String incomingTitle) {
    return '„$incomingTitle“ er måske en dans, du allerede har under en anden titel. Vælg den dans, der skal erstattes med denne version, eller importér denne som en ny dans.';
  }

  @override
  String get onlineImportPossibleMatchDialogLinkWarning =>
      'Den dans, du vælger, erstattes af onlineposten – inklusive dens titel, figurer, noter og tags. Den beholder din vurdering, dine brugerdefinerede felter, sin plads i dine programmer og sin callinghistorik.';

  @override
  String get importFigurelessCannotReplace =>
      'Denne post har ingen figurer, så den kan ikke erstatte en af dine danse. Den kan stadig importeres som en ny dans.';

  @override
  String get onlineImportPossibleMatchDialogActionNew =>
      'Importér som en ny dans';

  @override
  String get onlineImportConfidentMatchDialogTitle =>
      'Hvilken af dine danse er det?';

  @override
  String onlineImportConfidentMatchDialogBody(String incomingTitle) {
    return 'Mere end én dans i din samling har titlen og forfatteren fra „$incomingTitle“. Vælg den, den skal sammenlignes med, eller importér den som en ny dans.';
  }

  @override
  String onlineImportConfidentMatchNoneOffered(String incomingTitle) {
    return 'Mere end én dans i din samling har titlen og forfatteren fra „$incomingTitle“, og de ligner hinanden fuldstændigt, så ingen af dem kan vælges her. Du kan importere denne som en ny dans.';
  }

  @override
  String get onlineImportConfidentMatchWithheld =>
      'Nogle af dem ligner hinanden fuldstændigt, så de tilbydes ikke her. Du kan stadig importere denne som en ny dans.';

  @override
  String get onlineAttributionCallersBox => 'Fra The Caller\'s Box (online)';

  @override
  String get onlineAttributionContraDb => 'Fra ContraDB (online)';

  @override
  String get importDances => 'Importér danse';

  @override
  String get importAction => 'Importér';

  @override
  String get importProgramTooltip => 'Importér program';

  @override
  String get importFromTitleList => 'Fra titelliste';

  @override
  String get importProgramFromTitleList => 'Importér fra titelliste';

  @override
  String get importFromContraDb => 'Fra ContraDB';

  @override
  String get importProgramFromContraDb => 'Importér fra ContraDB';

  @override
  String get importProgramTitleLabel => 'Programtitel';

  @override
  String get importProgramCreateError =>
      'Kunne ikke gemme det importerede program. Prøv igen.';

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
      other: '$notes noter',
      one: '1 note',
    );
    return '„$title“ importeret – $_temp0 ($linked tilknyttet, $_temp1).';
  }

  @override
  String get importContraDbTitle => 'Importér fra ContraDB';

  @override
  String get importContraDbPasteUrl => 'Indsæt URL';

  @override
  String get importContraDbSearchByName => 'Søg efter navn';

  @override
  String get importContraDbUrlLabel => 'ContraDB-program-URL';

  @override
  String get importContraDbUrlHint => 'f.eks. https://contradb.com/programs/33';

  @override
  String get importContraDbFetching => 'Henter…';

  @override
  String get importContraDbFetch => 'Hent program';

  @override
  String get importContraDbSearchLabel => 'Søg i ContraDB-programmer';

  @override
  String get importContraDbSearchHint => 'Skriv en del af et programnavn';

  @override
  String get importContraDbListError =>
      'Kunne ikke indlæse programlisten fra ContraDB. Intet blev importeret. Prøv igen.';

  @override
  String get importContraDbSearchPrompt =>
      'Skriv en del af et programnavn for at søge i ContraDB.';

  @override
  String get importContraDbNoMatches => 'Ingen matchende programmer.';

  @override
  String get importContraDbMarkerImported => 'Importeret';

  @override
  String importContraDbMarkerImportedTooltip(String date) {
    return 'Importeret den $date';
  }

  @override
  String get importContraDbMarkerImportedTooltipNoDate =>
      'Allerede importeret fra ContraDB';

  @override
  String get importContraDbMarkerPossible => 'Muligvis importeret';

  @override
  String get importContraDbMarkerPossibleTooltip =>
      'Der findes allerede et program med denne titel';

  @override
  String importContraDbFetchError(String error) {
    return 'Kunne ikke hente det program.\n$error';
  }

  @override
  String get importContraDbFetchGenericError =>
      'Kunne ikke hente det program. Prøv igen.';

  @override
  String get importContraDbPastePrompt =>
      'Indsæt en ContraDB-program-URL ovenfor, og tryk på „Hent program“.';

  @override
  String get importContraDbEmptyProgram =>
      'Ingen danse eller noter fundet på den programside.';

  @override
  String get importContraDbResolveError =>
      'Kunne ikke importere ContraDB-programmet. Prøv igen.';

  @override
  String importContraDbProgramProgress(int done, int total) {
    return 'Importerer dans $done af $total…';
  }

  @override
  String get importContraDbProgramConnectionFailed =>
      'Kunne ikke nå onlinearkiverne, så intet blev importeret. Prøv igen, når du er online.';

  @override
  String get importContraDbProgramCancelled =>
      'Import annulleret – intet blev tilføjet.';

  @override
  String importContraDbActivityCount(int activities, int dances, int notes) {
    String _temp0 = intl.Intl.pluralLogic(
      activities,
      locale: localeName,
      other: '$activities aktiviteter',
      one: '1 aktivitet',
    );
    String _temp1 = intl.Intl.pluralLogic(
      dances,
      locale: localeName,
      other: '$dances danse',
      one: '1 dans',
    );
    String _temp2 = intl.Intl.pluralLogic(
      notes,
      locale: localeName,
      other: '$notes noter',
      one: '1 note',
    );
    return '$_temp0 ($_temp1, $_temp2)';
  }

  @override
  String get importContraDbDanceFallback => 'ContraDB-dans';

  @override
  String get importEventDateNone => 'Ingen dato angivet';

  @override
  String get importEventDateLabel => 'Begivenhedsdato';

  @override
  String get importEventDateSet => 'Angiv dato';

  @override
  String get importEventDateClear => 'Ryd begivenhedsdato';

  @override
  String get importEventDateDetected =>
      'Dato registreret fra titel – kontrollér den inden import.';

  @override
  String get importTitleListTitle => 'Importér fra titelliste';

  @override
  String get importCollectionLoadError =>
      'Kunne ikke indlæse din samling. Intet blev ændret. Prøv igen.';

  @override
  String get importTitleListDancesLabel => 'Dansetitler (én pr. linje)';

  @override
  String get importTitleListDancesHint =>
      'Indsæt én dansetitel pr. linje.\nUigenkendte linjer gemmes som noter.';

  @override
  String get importTitleListEmptyHint =>
      'Indsæt en liste med dansetitler ovenfor for at forhåndsvise programmet.';

  @override
  String get importResolving => 'Søger…';

  @override
  String get importResolveOnline => 'Slå umatchede op online';

  @override
  String get importPlaintextImportedOnline => 'Importeret online';

  @override
  String get importPlaintextLinked => 'Knyttet til dans';

  @override
  String get importPlaintextAmbiguous => 'Flere matches – tilføjet som note';

  @override
  String get importPlaintextUnmatched => 'Intet match – tilføjet som note';

  @override
  String get importPlaintextSearchError => 'Kunne ikke søge online. Prøv igen.';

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
      other: '$remaining titler gemt som noter',
      one: '$remaining titel gemt som note',
    );
    return 'Ingen sikre onlinematch fundet – $_temp0.';
  }

  @override
  String importPlaintextResolvedLinked(int linked, int remaining) {
    String _temp0 = intl.Intl.pluralLogic(
      linked,
      locale: localeName,
      other: '$linked titler',
      one: '$linked titel',
    );
    String _temp1 = intl.Intl.pluralLogic(
      remaining,
      locale: localeName,
      other: '; $remaining stadig noter.',
      one: '; $remaining stadig en note.',
      zero: '.',
    );
    return '$_temp0 knyttet online$_temp1';
  }

  @override
  String importPlaintextResolveConnectionFailed(int linked) {
    String _temp0 = intl.Intl.pluralLogic(
      linked,
      locale: localeName,
      other: ' – $linked titler knyttet online.',
      one: ' – $linked titel knyttet online.',
      zero: '.',
    );
    return 'Opslaget af titler blev stoppet efter en forbindelsesfejl$_temp0 Prøv resten igen, når du er online.';
  }

  @override
  String importPlaintextResolveCancelled(int linked) {
    String _temp0 = intl.Intl.pluralLogic(
      linked,
      locale: localeName,
      other: ' – $linked titler knyttet online.',
      one: ' – $linked titel knyttet online.',
      zero: '.',
    );
    return 'Opslaget af titler blev stoppet$_temp0';
  }

  @override
  String get importReviewClose => 'Luk import';

  @override
  String get importReviewDiscardTitle => 'Kassér denne import?';

  @override
  String get importReviewDiscardBody =>
      'Hvis du forlader siden nu, kasseres den liste, du gennemgår, og de valg, du har truffet på den.';

  @override
  String importReviewDiscardBodyImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'De $count danse, du allerede har importeret, bliver i din samling.',
      one: 'Den 1 dans, du allerede har importeret, bliver i din samling.',
    );
    return 'Hvis du forlader siden nu, kasseres den liste, du gennemgår, og de valg, du har truffet på den. $_temp0';
  }

  @override
  String importReviewAlreadyImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count allerede importeret · de fjernes ikke, hvis du går',
      one: '1 allerede importeret · den fjernes ikke, hvis du går',
    );
    return '$_temp0';
  }

  @override
  String importReviewSelectedOnly(int count) {
    return 'Gennemgå valgte ($count)';
  }

  @override
  String importReviewShowingSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Viser $count valgte danse',
      one: 'Viser 1 valgt dans',
    );
    return '$_temp0';
  }

  @override
  String get importReviewShowAll => 'Vis alle';

  @override
  String get importReviewKeepReviewing => 'Fortsæt gennemgang';

  @override
  String get importReviewSourceLabel => 'Kilde';

  @override
  String importReviewFromSource(String source) {
    return 'Importér fra $source.';
  }

  @override
  String importReviewDancesFromSource(String source) {
    return 'Importér danse fra $source.';
  }

  @override
  String get importSourceLabelGenericJson => 'en Caller\'s Compendium JSON-fil';

  @override
  String get fileDialogTypeBackupJson => 'Sikkerhedskopi (JSON)';

  @override
  String get fileDialogTypeCompendiumShare => 'Compendium-delefil';

  @override
  String get fileDialogTypeCompanionUsr => 'Caller\'s Companion .USR';

  @override
  String get fileDialogTypeDanceOrganiser => 'Dance Organiser-database';

  @override
  String get fileDialogTypeDiagnosticsLog => 'Diagnostiklog';

  @override
  String get fileDialogTypeMacosUpdate => 'Caller\'s Compendium-opdatering';

  @override
  String get fileDialogTypeImages => 'Billeder';

  @override
  String get importSourceLabelCallersBox => 'The Caller\'s Box';

  @override
  String get importSourceLabelContraDb => 'ContraDB';

  @override
  String get importSourceLabelCallersCompanionUsr =>
      'en Caller\'s Companion .USR-fil';

  @override
  String get importSourceLabelDanceOrganiser => 'en Dance Organiser-database';

  @override
  String get importSourceLabelTitleList => 'en liste med titler';

  @override
  String get importReviewTitleListSubtitle =>
      'Indsæt én dansetitel pr. linje. Alle titler vises til gennemsyn – dem du allerede har, vises, men importeres aldrig igen, og intet føjes til din samling, før du bekræfter.';

  @override
  String get importReviewPasteTitles => 'Danstitler, én pr. linje';

  @override
  String importReviewTitleListCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count titler',
      one: '1 titel',
      zero: 'Ingen titler endnu',
    );
    return '$_temp0';
  }

  @override
  String importReviewTitleListDuplicates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gentagne titler ignoreret',
      one: '1 gentaget titel ignoreret',
    );
    return '$_temp0';
  }

  @override
  String importTitleListTooManyTitles(int count, int max) {
    return 'Det er $count titler. Importér op til $max ad gangen.';
  }

  @override
  String get importTitleListTextTooLong =>
      'Den indsatte tekst er for lang til at kunne læses som en liste med titler. Prøv at indsætte en kortere liste.';

  @override
  String importReviewTitleListProgress(int done, int total) {
    return 'Søger $done af $total…';
  }

  @override
  String importReviewCommitProgress(int done, int total) {
    return '$done / $total';
  }

  @override
  String get importReviewCommitFinishing => 'Afslutter importen…';

  @override
  String importReviewTitleListPasted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count indsatte titler',
      one: '1 indsat titel',
    );
    return '$_temp0';
  }

  @override
  String importReviewProgramAmbiguousLine(String title) {
    return '„$title“ – vælg én, eller behold som note';
  }

  @override
  String importReviewAmbiguousGroup(String title) {
    return '„$title“ – vælg én, eller lad den være sprunget over';
  }

  @override
  String importReviewMetadataAuthor(String author) {
    return 'Af $author';
  }

  @override
  String importReviewMetadataFormation(String formation) {
    return '$formation';
  }

  @override
  String importReviewMetadataSource(String source) {
    return 'Fra $source';
  }

  @override
  String importReviewTitleListToImport(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count at importere',
      one: '1 at importere',
    );
    return '$_temp0';
  }

  @override
  String importReviewTitleListAmbiguous(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kræver et valg',
      one: '1 kræver et valg',
    );
    return '$_temp0';
  }

  @override
  String importReviewTitleListOwned(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count allerede i din samling',
      one: '1 allerede i din samling',
    );
    return '$_temp0';
  }

  @override
  String importReviewTitleListNotFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ikke fundet',
      one: '1 ikke fundet',
    );
    return '$_temp0';
  }

  @override
  String importReviewTitleListOwnedBy(String authors) {
    return 'Du har allerede denne, af $authors.';
  }

  @override
  String get importReviewTitleListOwnedUnknownAuthor =>
      'Du har allerede denne dans.';

  @override
  String importReviewTitleListOwnedMany(int count) {
    return 'Du har $count danse med denne titel.';
  }

  @override
  String get importTitleListReasonNoResults =>
      'The Caller\'s Box har ingen dans med dette navn.';

  @override
  String get importTitleListReasonNoExactMatch =>
      'Kun lignende match – intet med præcis denne titel.';

  @override
  String get importTitleListReasonMultipleExactMatches =>
      'Flere danse har præcis denne titel, så det er uklart, hvilken du mente.';

  @override
  String get importTitleListReasonFetchError =>
      'Kunne ikke nå The Caller\'s Box for denne titel.';

  @override
  String get importTitleListReasonConnectionFailed =>
      'Kunne ikke nå The Caller\'s Box – tjek din forbindelse.';

  @override
  String get importTitleListConnectionBanner =>
      'Opslaget af titler blev stoppet efter en forbindelsesfejl. De titler, der allerede er i din samling, vises; prøv resten, når du er online igen.';

  @override
  String get importTitleListReasonLineTooLong =>
      'For lang til at være en dansetitel, så der blev ikke søgt.';

  @override
  String get importReviewTitleListNothingToImport =>
      'Der er intet at importere her – alle titler er enten allerede i din samling eller kunne ikke findes.';

  @override
  String importReviewSummaryAlreadyOwned(int count) {
    return 'Allerede i din samling: $count';
  }

  @override
  String importReviewSummaryNotFound(int count) {
    return 'Ikke fundet: $count';
  }

  @override
  String importErrorFileTooLarge(int megabytes) {
    return 'Filen er større end grænsen på $megabytes MB. Vælg en mindre fil, og prøv igen.';
  }

  @override
  String get archiveIntakeRejectedTooLarge =>
      'Den fil er for stor til at importere.';

  @override
  String get archiveIntakeRejectedUnreadable =>
      'Kunne ikke læse den delte fil. Prøv igen, eller bed afsenderen dele den igen.';

  @override
  String get archiveIntakeRejectedEmpty => 'Den fil er tom.';

  @override
  String get danceLinkRefusedNewerVersion =>
      'Denne dansekode er lavet af en nyere version af Caller\'s Compendium. Opdater appen for at åbne den.';

  @override
  String get danceLinkRefusedDamaged =>
      'Denne dansekode er beskadiget eller ufuldstændig og kan ikke åbnes.';

  @override
  String get danceLinkRefusedNotADance =>
      'Denne kode er ikke en dansekode fra Caller\'s Compendium.';

  @override
  String get danceLinkRefusedNoContent =>
      'Denne dansekode indeholder ingen danse eller programmer.';

  @override
  String get importScanDanceCode => 'Scan en dansekode';

  @override
  String get importScanNoCode =>
      'Der blev ikke fundet nogen dansekode i billedet. Sørg for, at hele koden er med og skarp.';

  @override
  String get importScanUnreadable => 'Billedet kunne ikke læses.';

  @override
  String get importDanceCodePicture => 'Dansekode fra et billede…';

  @override
  String get importPhotoText => 'Fra et foto af tekst…';

  @override
  String get importPhotoTextTitle => 'Importér fra et foto af tekst';

  @override
  String get importPhotoTextHelp =>
      'Læs en skrevet eller trykt dans fra et billede, og ret derefter teksten her. Skriv titlen på første linje, så detaljer som „Formation: Improper“ og derefter én figur pr. linje, der hver starter med en frase eller et antal taktslag, f.eks. „A1 (8) neighbor swing“. Teksten fra endnu et billede tilføjes til sidst. Brug kun tomme linjer før titlen på en ny dans. Intet tilføjes, før du har gennemgået og bekræftet.';

  @override
  String get importPhotoTextFieldLabel => 'Dansens tekst';

  @override
  String get importPhotoTextChosen => 'Tekst fra et foto';

  @override
  String importScanTooLarge(int limit) {
    return 'Dette billede er større end $limit MB, så det blev ikke læst. Vælg et mindre.';
  }

  @override
  String get importScanNoCamera =>
      'Denne enhed har ingen kameraapp til at tage billedet. Vælg i stedet „Dansekode fra et billede…“.';

  @override
  String get importScanCameraOff =>
      'Kameraadgang er slået fra for Caller\'s Compendium. Slå den til i appen Indstillinger for at scanne en kode.';

  @override
  String get archiveIntakeRejectedNotArchive =>
      'Den fil er ikke en delefil fra Caller\'s Compendium.';

  @override
  String get archiveIntakeRejectedNoContent =>
      'Den fil indeholdt ingen danse eller programmer.';

  @override
  String get archiveIntakeRejectedBackup =>
      'Den fil er en sikkerhedskopi, ikke en delefil. For at hente den ind på denne enhed skal du gå til Indstillinger ▸ Generelt og vælge Gendan fra en sikkerhedskopi.';

  @override
  String get importErrorInsecureScheme =>
      'Import kræver en sikker https://-URL.';

  @override
  String get importErrorBlockedHost =>
      'Den URL peger på en netværksplacering, appen ikke kan importere fra. Tjek URL\'en, og prøv igen.';

  @override
  String get importErrorInvalidUrl => 'Det ligner ikke en gyldig http(s)-URL.';

  @override
  String get importErrorUnsupportedSharedLink =>
      'Det link understøttes ikke til import.';

  @override
  String get importErrorTooManyRedirects =>
      'Den URL blev omdirigeret for mange gange. Åbn den i en browser for at finde den endelige adresse, og brug den i stedet.';

  @override
  String get importErrorResponseTooLarge =>
      'Det svar var for stort til at importere.';

  @override
  String get importErrorEmptyUrl => 'Indtast en URL at importere fra.';

  @override
  String importErrorTimeout(int seconds) {
    return 'Anmodningen fik timeout efter ${seconds}s. Kontrollér URL\'en og din forbindelse, og prøv igen.';
  }

  @override
  String get importErrorUnreachable =>
      'Kunne ikke nå den URL. Kontrollér URL\'en og din forbindelse, og prøv igen.';

  @override
  String importErrorHttpStatus(int status) {
    return 'Serveren sendte et uventet svar (kode $status). Kontrollér URL\'en, og prøv igen.';
  }

  @override
  String get importErrorHttpNotFound =>
      'Der blev ikke fundet noget på den adresse. Kontrollér URL\'en, og prøv igen.';

  @override
  String get importErrorHttpBusy =>
      'Serveren har travlt eller har problemer. Prøv igen om et øjeblik.';

  @override
  String get importErrorEmptyResponse =>
      'URL\'en returnerede et tomt svar. Kontrollér, at linket peger på de data, du vil importere, og prøv igen.';

  @override
  String get importErrorCallersBoxEmptyInput =>
      'Indtast en Caller\'s Box-dans-URL eller et id, der skal importeres fra.';

  @override
  String get importErrorCallersBoxInvalidUrl =>
      'Det ligner ikke en Caller\'s Box-dans-URL eller et numerisk id.';

  @override
  String get importErrorCallersBoxMissingId =>
      'Den Caller\'s Box-URL mangler et dans-id (…dance.php?id=N).';

  @override
  String get importErrorCallersBoxUnsupportedHost =>
      'Det link er ikke et understøttet Caller\'s Box-link. Indsæt et link fra ibiblio.org eller www.ibiblio.org under /contradance/thecallersbox/, eller indtast dansens numeriske id.';

  @override
  String get importErrorCallersBoxEmptySearch =>
      'Indtast en titel eller figurer efter frase for at søge i The Caller\'s Box.';

  @override
  String importErrorSearchTimeout(int seconds) {
    return 'Søgningen fik timeout efter ${seconds}s. Kontrollér din forbindelse, og prøv igen.';
  }

  @override
  String get importErrorCallersBoxUnreachable =>
      'Kunne ikke nå The Caller\'s Box. Kontrollér din forbindelse, og prøv igen.';

  @override
  String importErrorCallersBoxTimeout(int seconds) {
    return 'The Caller\'s Box svarede ikke inden for ${seconds}s. Kontrollér din forbindelse, og prøv igen.';
  }

  @override
  String importErrorCallersBoxHttpStatus(int status) {
    return 'The Caller\'s Box sendte et uventet svar (kode $status). Prøv igen om et øjeblik.';
  }

  @override
  String get importErrorCallersBoxHttpNotFound =>
      'The Caller\'s Box har ingen dans med det id. Kontrollér nummeret eller linket, og prøv igen.';

  @override
  String get importErrorCallersBoxHttpBusy =>
      'The Caller\'s Box har travlt lige nu. Prøv igen om et øjeblik.';

  @override
  String get importErrorCallersBoxEmptyPage =>
      'The Caller\'s Box returnerede en tom side. Prøv igen om et øjeblik.';

  @override
  String get importErrorCallersBoxNoDance =>
      'The Caller\'s Box returnerede ingen dans, der kan importeres. Kontrollér id\'et eller linket, og prøv igen.';

  @override
  String get importErrorCallersBoxImportFailed =>
      'The Caller\'s Box-dansen kunne ikke importeres.';

  @override
  String get importErrorContraDbEmptyTitle =>
      'Angiv en titel eller forfatter for at søge i ContraDB.';

  @override
  String get importErrorContraDbUnsupportedFigure =>
      'ContraDB-figursøgninger bruger et komplet bevægelsesnavn, f.eks. „box circulate“.';

  @override
  String get importErrorContraDbUnsupportedAdvanced =>
      'ContraDB kan kun køre avancerede søgninger, der består af grupperne „Alle af“, „Nogen af“ og „Ingen af“ med „Har figur“- og „Sekvens (derefter)“-betingelser. Fjern tags, figursektioner, bevægelser uden præcis modsvarighed i ContraDB og andre betingelser for at søge i ContraDB.';

  @override
  String get importErrorContraDbEmptyDanceInput =>
      'Indtast en ContraDB-dans-URL eller et id, der skal importeres fra.';

  @override
  String get importErrorContraDbInvalidDanceUrl =>
      'Det ligner ikke en ContraDB-dans-URL eller et numerisk id.';

  @override
  String get importErrorContraDbMissingDanceId =>
      'Den ContraDB-URL mangler et dans-id (…/dances/N).';

  @override
  String get importErrorContraDbEmptyProgramInput =>
      'Indtast en ContraDB-program-URL eller et id, der skal importeres fra.';

  @override
  String get importErrorContraDbInvalidProgramUrl =>
      'Det ligner ikke en ContraDB-program-URL eller et numerisk id.';

  @override
  String get importErrorContraDbMissingProgramId =>
      'Den ContraDB-URL mangler et program-id (…/programs/N).';

  @override
  String get importErrorContraDbInvalidProgramLink =>
      'Det ligner ikke et ContraDB-programlink.';

  @override
  String get importErrorContraDbUnsupportedHost =>
      'Det link er ikke fra en understøttet ContraDB-vært. Indsæt et link fra contradb.com eller www.contradb.com, eller indtast dansens eller programmets numeriske id.';

  @override
  String get importErrorContraDbUnreachable =>
      'Kunne ikke nå ContraDB. Kontrollér din forbindelse, og prøv igen.';

  @override
  String importErrorContraDbTimeout(int seconds) {
    return 'ContraDB svarede ikke inden for ${seconds}s. Kontrollér din forbindelse, og prøv igen.';
  }

  @override
  String importErrorContraDbHttpStatus(int status) {
    return 'ContraDB sendte et uventet svar (kode $status). Prøv igen om et øjeblik.';
  }

  @override
  String get importErrorContraDbHttpNotFound =>
      'ContraDB har ingen dans med det id. Kontrollér nummeret eller linket, og prøv igen.';

  @override
  String get importErrorContraDbHttpBusy =>
      'ContraDB har travlt lige nu. Prøv igen om et øjeblik.';

  @override
  String get importErrorContraDbEmptyResponse =>
      'ContraDB returnerede et tomt svar. Prøv igen om et øjeblik.';

  @override
  String get importErrorContraDbNoDance =>
      'ContraDB returnerede ingen dans, der kan importeres. Kontrollér id\'et eller linket, og prøv igen.';

  @override
  String get importErrorContraDbImportFailed =>
      'ContraDB-dansen kunne ikke importeres.';

  @override
  String get importIssueGeneric => 'Dette element blev importeret med en note.';

  @override
  String get importIssueProgramEmptySlot =>
      'Et tomt slot i et program blev sprunget over.';

  @override
  String get importIssueProgramDeletedDance =>
      'Et program henviste til en dans, der er slettet i Caller\'s Companion; slottet blev udeladt.';

  @override
  String get importIssueProgramUnresolvedDance =>
      'Et program henviste til en dans, der ikke blev importeret; slottet blev bevaret som en tekstpladsholder.';

  @override
  String get importIssueProgramUnresolvedVenue =>
      'Et program henviste til et spillested, der ikke blev importeret; programmet blev bevaret uden spillestedstilknytning.';

  @override
  String get importIssueArchiveReadError =>
      'En post i den delte fil kunne ikke læses og blev sprunget over.';

  @override
  String get importIssueArchiveReadWarning =>
      'Den delte fil rapporterede en advarsel under afkodning.';

  @override
  String get importIssueArchiveNewerSchema =>
      'Dette er lavet med en nyere version af Caller\'s Compendium. Opdater appen, før du importerer, ellers kan nogle detaljer mangle.';

  @override
  String importIssueArchiveEntriesUnreadable(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count poster kunne ikke læses og bliver ikke importeret.',
      one: '1 post kunne ikke læses og bliver ikke importeret.',
    );
    return '$_temp0';
  }

  @override
  String importIssueArchiveCustomFieldKeyConflict(String label, String key) {
    return 'Dit brugerdefinerede felt „$label“ har en anden type eller andre valgmuligheder i denne fil, så filens værdier for det lægges i stedet i feltet med nøglen „$key“, som tilføjes, hvis du ikke har det endnu. Dit felt er uændret.';
  }

  @override
  String get importIssueArchiveCustomFieldKeyConflictGeneric =>
      'Et brugerdefineret felt i denne fil kunne ikke bruge sin nøgle, som allerede er i brug, så dets værdier lægges i et felt med en nummereret nøgle i stedet.';

  @override
  String get importIssueUsrFileTruncated =>
      'Denne fil ser ufuldstændig ud – kun en del af den kunne læses. Kopiér den igen fra originalen, og importér den på ny.';

  @override
  String get importIssueUsrFiguresFromDanceRows =>
      'Figurerne kunne ikke læses fra denne fil, så danse kan komme uden figurer. Tjek originalfilen, eller eksportér den igen fra Caller\'s Companion.';

  @override
  String get importIssueUsrPhraseGroupsOrphaned =>
      'Nogle figurer kunne ikke knyttes til en dans og blev udeladt. Tjek, at dine danse kom helt med, eller kopiér filen igen fra originalen.';

  @override
  String get importIssueUsrLinesDropped =>
      'Nogle meget lange figurlinjer blev udeladt. Resten af hver dans blev importeret.';

  @override
  String get importIssueUsrSetsSkipped =>
      'Programmer kunne ikke læses helt fra denne fil, så nogle mangler måske eller kommer uden deres danse. Tjek dem efter importen.';

  @override
  String get importIssueUsrRelatedRowsSkipped =>
      'Nogle links til relaterede danse i denne fil var ugyldige og blev sprunget over.';

  @override
  String get importIssueUsrTermsSkipped =>
      'Nogle af filens ordlistetermer var for lange til at blive gemt eller kunne ikke læses og blev udeladt.';

  @override
  String get importIssueDirectionUnmapped =>
      'En Becket-retning blev ikke genkendt; standard er med uret.';

  @override
  String get importIssueBecketAssumedClockwise =>
      'En Becket-formation nævnte ikke drejeretningen; læst som med uret (CW).';

  @override
  String get importIssueCsvValueKeptInNotes =>
      'En værdi passede ikke i sit felt; den blev beholdt i Callingnoter.';

  @override
  String importIssueCsvValueKeptInNotesColumn(int column) {
    return 'Værdien i kolonne $column passede ikke i sit felt; den blev beholdt i Callingnoter.';
  }

  @override
  String get importIssueFormationUnclassified =>
      'En formation kunne ikke genkendes; bevaret som detalje på „Anden“.';

  @override
  String get importIssuePhraseStructureUnreadable =>
      'En frasestruktur kunne ikke læses; en standardstruktur blev brugt.';

  @override
  String get importIssueProgressionUnmapped =>
      'En progression blev ikke genkendt; registreret som „Andet“.';

  @override
  String get importIssueMetadataOnlyStub =>
      'Kun dansens oplysninger var tilgængelige (ingen figurer), så den blev importeret uden figurer.';

  @override
  String importIssueDateAssumedMdy(String field) {
    return 'En tvetydig dato ($field) blev læst som måned/dag (US-rækkefølge); tjek den, hvis kilden brugte dag-først-rækkefølge.';
  }

  @override
  String importIssueDateReducedPrecision(int year, String field) {
    return 'Kun året $year kunne læses fra datoen ($field); der var ingen måned eller dag.';
  }

  @override
  String get importIssueMissingTitle =>
      'Dansen havde ingen titel; en pladsholdertitel blev brugt. Rediger den, før du gemmer.';

  @override
  String get importIssueProgramUnparsedDate =>
      'En begivenhedsdato kunne ikke læses; ikke angivet.';

  @override
  String get importIssueRatingOutOfRange =>
      'En vurdering lå uden for skalaen 1–5; ikke vurderet.';

  @override
  String get importIssueUnmappedFormation =>
      'En formation blev ikke genkendt; bevaret som fritekstdetalje.';

  @override
  String get importIssueUnmappedLevel =>
      'Et niveau blev ikke genkendt; ikke angivet.';

  @override
  String importIssueNewLevel(String level) {
    return 'Niveauet „$level“ føjes til dine sværhedsgrader.';
  }

  @override
  String get importIssueUnmappedProgression =>
      'En progression blev ikke genkendt; sat til enkelt som standard.';

  @override
  String get importIssueBarsMeterUnstated =>
      'Dansen tæller i takter, men angiver ingen taktart, så hver takt blev talt som 2 taktslag. Tjek dens tællinger.';

  @override
  String get importIssueBarsMeterMixed =>
      'Dansen tæller i takter, men nævner taktarter med forskellig taktlængde, så hver takt blev talt som 2 taktslag. Tjek dens tællinger.';

  @override
  String get importIssueUnmappedType =>
      'En dansetype blev ikke genkendt; importeret som en contra og bevaret i noterne.';

  @override
  String get importIssueDanceOrganiserFormUndecided =>
      'Stilen siger ikke, om det er en contra, en engelsk dans eller en square. Den importeres som contra med stil og format i noterne; skift typen, når du redigerer den.';

  @override
  String get importIssueDanceOrganiserInstructionsIncomplete =>
      'Instruktionerne kunne ikke læses helt; det, der blev læst, er bevaret.';

  @override
  String get importIssueDanceOrganiserProgrammeIncomplete =>
      'Nogle begivenheders programmer var for lange til at blive læst helt; det, der blev læst, er bevaret.';

  @override
  String get importIssueDanceOrganiserEventsSkipped =>
      'Filen har flere begivenheder, end der kan importeres på én gang; resten blev udeladt.';

  @override
  String get importIssueDanceOrganiserEventsUnreadable =>
      'Begivenhederne i filen kunne ikke læses, så kun dens danse kan importeres.';

  @override
  String importIssueUnparsedDate(String field) {
    return 'Datoen ($field) kunne ikke læses; ikke angivet.';
  }

  @override
  String get importIssueCcUserFieldKeyAdjusted =>
      'Nøglen til et Caller\'s Companion-felt blev justeret, så den er gyldig og unik; feltets navn er bevaret.';

  @override
  String get importIssueCcUserFieldLabelMissing =>
      'Et Caller\'s Companion-felt havde intet navn, så det fik et generisk navn.';

  @override
  String get importIssueUnparsedRating =>
      'En vurdering kunne ikke læses; ikke vurderet.';

  @override
  String get importIssueFiguresUnreadable =>
      'Figurerne kunne ikke læses; ingen figurer blev importeret.';

  @override
  String get importIssueBeatsUnreadable =>
      'Et antal taktslag kunne ikke læses; brugte 0.';

  @override
  String get importIssueNoFiguresTable =>
      'Siden havde ingen figurer, så dansen blev importeret uden figurer.';

  @override
  String get importIssueMoveFallback =>
      'En figur kunne ikke matches til en kendt bevægelse; importeret som ukendt figur.';

  @override
  String importIssueMoveFallbackAt(int position) {
    return 'Figur $position kunne ikke matches til en kendt bevægelse; importeret som ukendt figur.';
  }

  @override
  String get importIssueParamUnmapped =>
      'En af en figurs indstillinger kunne ikke tilknyttes, så standardværdien blev brugt.';

  @override
  String importIssueParamValueUnmapped(String param) {
    return 'Indstillingen $param kunne ikke konverteres, så standardværdien blev brugt.';
  }

  @override
  String importIssueParamCountUnmapped(int provided, int mapped) {
    return 'En figur havde $provided indstillinger, men kun $mapped kunne tilknyttes; de overskydende blev ignoreret.';
  }

  @override
  String get importIssueRelatedDanceUnresolved =>
      'Et link til en relateret dans pegede på en dans, der ikke blev importeret; linket blev sprunget over.';

  @override
  String get importIssueDuplicateExternalIdInBatch =>
      'Kilden angav denne dans to gange i én import; den gentagne kopi blev udeladt.';

  @override
  String get importDateFieldComposed => 'komponeret';

  @override
  String get importDateFieldRevised => 'revideret';

  @override
  String get importRecordErrorDiscover => 'Denne post kunne ikke findes.';

  @override
  String get importRecordErrorEmptyFile =>
      'Denne fil eller tekst er tom. Vælg en fil med indhold, eller indsæt teksten igen.';

  @override
  String get importRecordErrorNotJson =>
      'Det er ikke gyldig JSON. Vælg den .json-fil, som kilden har eksporteret, eller indsæt dens JSON igen.';

  @override
  String get importRecordErrorNotCompendiumArchive =>
      'Det er ikke en delefil. Vælg en .json- eller .ccshare-fil, der er eksporteret fra denne app.';

  @override
  String get importRecordErrorNotCallersBoxDance =>
      'Det er ikke en Caller\'s Box-dans. Kontrollér, at du har kopieret en dans fra The Caller\'s Box, og prøv igen.';

  @override
  String get importRecordErrorNotContraDbDance =>
      'Det er ikke en ContraDB-dans. Kontrollér, at du har kopieret en danseside fra ContraDB, og prøv igen.';

  @override
  String get importRecordErrorNotUsrDatabase =>
      'Det er ikke en Caller\'s Companion-datafil (.USR). Find .USR-filen i Caller\'s Companions datamappe.';

  @override
  String get importRecordErrorNotAccessDatabase =>
      'Det er ikke en Dance Organiser-database. Vælg DanceOrg.mdb i Dance Organisers mappe.';

  @override
  String get importRecordErrorEncryptedDatabase =>
      'Databasen er krypteret, og Caller\'s Compendium kan ikke læse en krypteret database.';

  @override
  String get importRecordErrorNotDanceOrganiserDatabase =>
      'Databasen indeholder ingen Dance Organiser-danse. Vælg DanceOrg.mdb i Dance Organisers mappe.';

  @override
  String get importRecordErrorFileTooLarge =>
      'Filen er for stor til at blive importeret. Vælg en mindre fil, eller del den op i dele.';

  @override
  String get importRecordErrorNoDanceAtId =>
      'Der blev ikke fundet nogen dans der. Kontrollér id\'et eller linket til Caller\'s Box-dansen, og prøv igen.';

  @override
  String get importRecordErrorFetch => 'Denne post kunne ikke hentes.';

  @override
  String get importRecordErrorParse => 'Denne post kunne ikke læses.';

  @override
  String get importRecordErrorDedupe => 'Denne post kunne ikke behandles.';

  @override
  String get importRecordErrorCommit => 'Denne post kunne ikke gemmes.';

  @override
  String get importReviewUsrSubtitle =>
      'Vælg Caller\'s Companion .USR-filen for at migrere dens danse og programhistorik. Intet tilføjes til dit bibliotek, før du har gennemgået og bekræftet.';

  @override
  String get importReviewChooseUsr => 'Vælg .USR-fil…';

  @override
  String get importDanceOrganiserHint =>
      'Vælg din Dance Organiser-database, DanceOrg.mdb, for at hente dens danse og begivenheder. Den indeholder Colin Humes repertoire ud over dit eget. Ingen danse er valgt fra start. Vælg de danse, der skal importeres, under gennemgangen. Begivenheder er valgt, hvis der er nogen; fjern markeringen, hvis du har importeret dem før. Intet tilføjes dit bibliotek, før du bekræfter.';

  @override
  String get importDanceOrganiserPickFile => 'Vælg DanceOrg.mdb…';

  @override
  String get importDanceOrganiserFiltersTitle => 'Vælg danse';

  @override
  String get importDanceOrganiserFiltersHint =>
      'Intet er valgt endnu. Indstil et af disse filtre og vælg de danse, der passer, eller vælg danse én ad gangen nedenfor.';

  @override
  String get importDanceOrganiserFilterHasInstructions =>
      'Kun danse med instruktioner';

  @override
  String get importDanceOrganiserFilterMinCalled => 'Callet mindst';

  @override
  String get importDanceOrganiserFilterMinCalledHelp =>
      'Antal gange callet, som Dance Organiser tæller dem';

  @override
  String get importDanceOrganiserFilterFormat => 'Format';

  @override
  String get importDanceOrganiserFilterStyle => 'Stil';

  @override
  String get importDanceOrganiserFilterAny => 'Alle';

  @override
  String get importDanceOrganiserSelectMatching => 'Vælg passende danse';

  @override
  String get importDanceOrganiserSelectNone => 'Vælg ingen';

  @override
  String importDanceOrganiserSelectedCount(int selected, int total) {
    return '$selected af $total valgt';
  }

  @override
  String get importDanceOrganiserEventsTitle => 'Begivenheder';

  @override
  String importDanceOrganiserEventsImport(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Hent dens $count begivenheder som programmer',
      one: 'Hent dens 1 begivenhed som program',
    );
    return '$_temp0';
  }

  @override
  String importDanceOrganiserEventsSummary(int performed, int drafts) {
    return 'Allerede afholdt, markeret som fremført: $performed. Endnu ikke afholdt, som kladder: $drafts.';
  }

  @override
  String importDanceOrganiserVenuesNew(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nye spillesteder: $names',
      one: 'Nyt spillested: $names',
    );
    return '$_temp0';
  }

  @override
  String importDanceOrganiserVenuesMatched(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count spillesteder, du allerede har: $names',
      one: 'Spillested, du allerede har: $names',
    );
    return '$_temp0';
  }

  @override
  String get importDanceOrganiserVenuesAsText =>
      'Spillestedsposter er slået fra, så hvert program beholder sit spillested som tekst, og spillestedernes kontakter hentes ikke.';

  @override
  String get importDanceOrganiserEventsNotes =>
      'Noter om disse begivenheder og tids- eller honorartekst, der ikke kan læses som sådan, bliver programnoter, som synkroniseres til dine enheder og kan stå i sætlister og filer, du deler.';

  @override
  String get importDanceOrganiserEventTimeLabel => 'Tid';

  @override
  String get importDanceOrganiserEventFeeLabel => 'Honorar';

  @override
  String get importDanceOrganiserEventUntitled => 'Dance Organiser-begivenhed';

  @override
  String importReviewChosenFileKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'share': 'Caller\'s Compendium-delefil',
      'json': 'JSON-fil',
      'usr': 'Caller\'s Companion-fil',
      'mdb': 'Dance Organiser-database',
      'csv': 'Regneark (CSV)',
      'text': 'Tekst- eller Markdown-fil',
      'other': 'Fil',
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
      other: '$dances danse',
      one: '1 dans',
    );
    return '$_temp0';
  }

  @override
  String importReviewChosenFileDancesAndPrograms(int dances, int programs) {
    String _temp0 = intl.Intl.pluralLogic(
      dances,
      locale: localeName,
      other: '$dances danse',
      one: '1 dans',
    );
    String _temp1 = intl.Intl.pluralLogic(
      programs,
      locale: localeName,
      other: '$programs programmer',
      one: '1 program',
    );
    return '$_temp0, $_temp1';
  }

  @override
  String get importReviewChosenFileClear => 'Ryd';

  @override
  String get importReviewGenericSubtitle =>
      'Vælg en fil, indsæt dens indhold, eller hent den fra en URL. Intet tilføjes til din samling, før du bekræfter.';

  @override
  String get importReviewChooseFile => 'Vælg fil…';

  @override
  String get importReviewUrlLabel => 'Dans-URL eller id';

  @override
  String get importReviewUrlLabelGeneric => 'Importér fra URL';

  @override
  String get importReviewUrlHint =>
      'https://www.ibiblio.org/contradance/thecallersbox/dance.php?id=1  · eller · 1';

  @override
  String get importReviewUrlHintGeneric => 'https://…';

  @override
  String get importReviewFetch => 'Hent';

  @override
  String get importReviewPasteJson => 'Eller indsæt JSON';

  @override
  String get importReviewReviewButton => 'Gennemse import';

  @override
  String importReviewWillImport(int importable, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      importable,
      locale: localeName,
      other: '$importable danse',
      one: '1 dans',
    );
    return 'Importeres: $_temp0 (af $total)';
  }

  @override
  String importReviewWillImportPrograms(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programmer',
      one: '1 program',
    );
    return 'Programmer til import: $_temp0';
  }

  @override
  String get importReviewCouldNotRead => 'Kunne ikke læse importen';

  @override
  String get importReviewPlanFailedBody =>
      'Kunne ikke læse denne import. Intet blev tilføjet. Prøv igen; hvis det bliver ved, kan filen være beskadiget.';

  @override
  String get importReviewNoDancesTitle => 'Ingen danse fundet';

  @override
  String get importReviewNoDancesBody =>
      'Filen indeholdt ingen danse at importere.';

  @override
  String get importReviewTryAnother => 'Prøv en anden fil';

  @override
  String get importReviewImported => 'Importeret';

  @override
  String get importReviewImportAndEdit => 'Importér og rediger';

  @override
  String importReviewStructured(int structured, int total) {
    return '$structured/$total struktureret';
  }

  @override
  String get importReviewCustom => 'Ukendt';

  @override
  String get importReviewNoFigures => 'Ingen figurer';

  @override
  String get importReviewOptionNewDance => 'Ny dans';

  @override
  String get importReviewBulkSetAllLabel => 'Sæt alle matchede danse til:';

  @override
  String get importReviewBulkReimport => 'Reimportér';

  @override
  String get importReviewBulkSkip => 'Spring over';

  @override
  String get importReviewBulkSkipAmbiguous => 'Spring alle mulige match over';

  @override
  String get importReviewOptionSkip => 'Spring over';

  @override
  String importReviewOptionReimport(String title) {
    return 'Reimportér på „$title“';
  }

  @override
  String get importReviewReimportTitleAndCredit =>
      'Opdater også titel og forfatter';

  @override
  String importReviewReimportTitleAndCreditHint(String title) {
    return 'Overtager filens titel og forfatterangivelse for „$title“. Din vurdering, dine tags, noter og links forbliver, som de er.';
  }

  @override
  String importReviewLeaveOutPassage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'disse $count figurer',
      one: 'denne figur',
    );
    return 'Tæl ikke $_temp0 med';
  }

  @override
  String importReviewLeaveOutPassageHint(String heading, String label) {
    return '„$heading“ bruger $label igen. Sæt flueben, hvis det danses i stedet for figurer ovenfor, f.eks. en anden slutning. Lad det være, hvis det er mere af dansen.';
  }

  @override
  String importReviewPassagesNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count danse har figurer, som måske ikke skal tælles med. De tælles med, medmindre du sætter flueben ved hver dans.',
      one:
          '1 dans har figurer, som måske ikke skal tælles med. De tælles med, medmindre du sætter flueben ved dansen.',
    );
    return '$_temp0';
  }

  @override
  String get importReviewOptionDuplicate => 'Importér som ny dans (dublet)';

  @override
  String get importReviewPossibleMatch =>
      'Muligt match – vælg hvordan den importeres:';

  @override
  String get importReviewPossibleTitleMatch =>
      'Måske en dans, du allerede har, under en anden titel – vælg hvordan den importeres:';

  @override
  String get importReviewUncheckedTitle => 'Kunne ikke tjekke for dubletter';

  @override
  String importReviewCandidateFigures(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figurer',
      one: '1 figur',
    );
    return '$_temp0';
  }

  @override
  String get importReviewCompareChoose =>
      'Vælg en af dine danse nedenfor for at sammenligne den med denne.';

  @override
  String get importReviewCandidatesIndistinguishable =>
      'Nogle danse i din samling ligner hinanden fuldstændigt, så ingen af dem tilbydes her til at erstatte eller linke til. Du kan stadig importere denne som en ny dans eller springe den over.';

  @override
  String importReviewOptionPossibleTitle(String title) {
    return 'Samme dans under en anden titel – erstat „$title“ med denne version';
  }

  @override
  String importReviewOptionLink(String title, int percent) {
    return 'Samme dans – erstat „$title“ med denne version ($percent % match)';
  }

  @override
  String importReviewOverwriteWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count eksisterende danse overskrives',
      one: '1 eksisterende dans overskrives',
    );
    return '$_temp0';
  }

  @override
  String importReviewReimportWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Reimport erstatter figurer, formation og progression for $count eksisterende danse og kan ændre deres danseform. Deres vurderinger, tags og noter bevares.',
      one:
          'Reimport erstatter figurer, formation og progression for 1 eksisterende dans og kan ændre dens danseform. Dens vurdering, tags og noter bevares.',
    );
    return '$_temp0';
  }

  @override
  String importReviewReimportTitleWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count af dem overtager også filens titel og forfatter.',
      one: '1 af dem overtager også filens titel og forfatter.',
    );
    return '$_temp0';
  }

  @override
  String importReviewReimportRemovesWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count af dem får en anden danseform og mister deres Barnes-henvisning, markering Starter improper, deres tempo eller deres taktslag pr. takt, som deres rækker viser.',
      one:
          '1 af dem får en anden danseform og mister sin Barnes-henvisning, markering Starter improper, sit tempo eller sine taktslag pr. takt, som dens række viser.',
    );
    return '$_temp0';
  }

  @override
  String importReviewWarningPrefix(String message) {
    return 'Advarsel: $message';
  }

  @override
  String get importReviewComplete => 'Import fuldført';

  @override
  String sharedImportSoftCapWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Denne import indeholder $count elementer – mere end forventet for en normal deling.',
      one:
          'Denne import indeholder 1 element – mere end forventet for en normal deling.',
    );
    return '$_temp0';
  }

  @override
  String sharedImportFileContents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementer',
      one: '1 element',
    );
    return 'I denne fil · $_temp0';
  }

  @override
  String sharedImportChoreographerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count forfattere',
      one: '1 forfatter',
    );
    return '$_temp0';
  }

  @override
  String sharedImportDeletedTagCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count slettede tags',
      one: '1 slettet tag',
    );
    return '$_temp0';
  }

  @override
  String importReviewSkippedDances(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danse sprunget over',
      one: '1 dans sprunget over',
    );
    return '$_temp0';
  }

  @override
  String get sharedImportSaving => 'Gemmer den delte samling…';

  @override
  String sharedImportProgramsOnly(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Denne deling indeholder $count programmer og ingen danse.',
      one: 'Denne deling indeholder 1 program og ingen danse.',
    );
    return '$_temp0';
  }

  @override
  String importReviewSummaryCreated(int count) {
    return 'Oprettet: $count';
  }

  @override
  String importReviewSummaryReimported(int count) {
    return 'Reimporteret: $count';
  }

  @override
  String importReviewSummaryLinked(int count) {
    return 'Knyttet: $count';
  }

  @override
  String importReviewSummaryDuplicated(int count) {
    return 'Duplikeret: $count';
  }

  @override
  String importReviewSummaryVariation(int count) {
    return 'Importeret som variation: $count';
  }

  @override
  String importReviewSummarySkipped(int count) {
    return 'Sprunget over: $count';
  }

  @override
  String importReviewSummaryUnreadable(int count) {
    return 'Kunne ikke læses: $count';
  }

  @override
  String importReviewSummaryPrograms(int count) {
    return 'Programmer: $count';
  }

  @override
  String importReviewSummaryFigures(int count) {
    return 'Figurer tilføjet til eller opdateret i din ordliste: $count';
  }

  @override
  String importReviewProgramsUpdated(int count) {
    return '$count opdateret (reimporteret)';
  }

  @override
  String importReviewProgramNotes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programnoter:',
      one: '$count programnote:',
    );
    return '$_temp0';
  }

  @override
  String importReviewNotes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bemærkninger:',
      one: '1 bemærkning:',
    );
    return '$_temp0';
  }

  @override
  String importReviewRecordsFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count poster kunne ikke importeres:',
      one: '$count post kunne ikke importeres:',
    );
    return '$_temp0';
  }

  @override
  String importReviewDancesUnreadableProgramsRemain(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count danse kunne ikke læses; programmerne kan stadig importeres:',
      one: '$count dans kunne ikke læses; programmerne kan stadig importeres:',
    );
    return '$_temp0';
  }

  @override
  String importReviewUsrProgramsOnly(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Denne fil indeholder $count programmer og ingen danse at importere.',
      one: 'Denne fil indeholder 1 program og ingen danse at importere.',
    );
    return '$_temp0';
  }

  @override
  String importReviewBatchErrors(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count poster kunne ikke læses (resten kan stadig importeres):',
      one: '$count post kunne ikke læses (resten kan stadig importeres):',
    );
    return '$_temp0';
  }

  @override
  String get importReviewUntitledProgram => 'Unavngivet program';

  @override
  String get importReviewUndoWithPrograms =>
      'Fortryd (fjerner de importerede danse og programmer)';

  @override
  String get importReviewUndone => 'Import fortrudt.';

  @override
  String get importReviewEditError =>
      'Kunne ikke importere den dans til redigering. Prøv igen.';

  @override
  String get importUsrEnglishTitle => 'Er det engelske country dances?';

  @override
  String get importUsrEnglishBody =>
      'Caller\'s Companion angiver ofte engelske country dances som Contra. Hvis filen indeholder engelske danse, læses de med engelske figurer, formationer og taktantal, og en dans angivet som Square bliver en engelsk dans i et squaresæt.';

  @override
  String get importUsrEnglishNo => 'Nej, læs deres typer';

  @override
  String get importUsrEnglishYes => 'Ja, engelske danse';

  @override
  String get importReviewEditOverwriteTitle =>
      'Erstat den eksisterende dans nu?';

  @override
  String importReviewEditOverwriteBody(String title) {
    return 'Import til redigering erstatter „$title“ i din samling med det samme. Fortryd for hele importen gendanner den ikke.';
  }

  @override
  String get importReviewEditOverwriteConfirm => 'Erstat';

  @override
  String get importReviewEditReimportTitle =>
      'Reimportér på den eksisterende dans nu?';

  @override
  String importReviewEditReimportBody(String title) {
    return 'Import til redigering erstatter figurer, formation og progression for „$title“ i din samling med det samme og kan ændre dens danseform. Fortryd for hele importen gendanner dem ikke.';
  }

  @override
  String importReviewEditReimportTitleAndCreditBody(String title) {
    return 'Import til redigering erstatter figurer, formation, progression, titel og forfatter for „$title“ i din samling med det samme og kan ændre dens danseform. Fortryd for hele importen gendanner dem ikke.';
  }

  @override
  String get importReviewImportError =>
      'Kunne ikke gennemføre importen. Prøv igen.';

  @override
  String get importFileNotText =>
      'Kunne ikke læse den fil: den er ikke en delefil eller tekst, som appen kan læse. Hvis en anden app har gemt den som tekst, så gem den igen som UTF-8 og prøv igen.';

  @override
  String get importFileUnreadable =>
      'Kunne ikke åbne den fil. En anden app bruger den måske, eller den ligger på et drev, der ikke er tilsluttet.';

  @override
  String importReviewVariationTitle(String title) {
    return 'Variation af „$title“?';
  }

  @override
  String importReviewVariationBody(String title) {
    return 'Denne dans\' titel og forfatter matcher „$title“, men figurerne er forskellige. Se, hvordan de adskiller sig, og vælg derefter, hvordan den skal importeres.';
  }

  @override
  String importReviewOptionVariation(String title) {
    return 'Importér som en variation af „$title“';
  }

  @override
  String importReviewOptionSameDance(String title) {
    return 'Samme dans – erstat „$title“ med denne version';
  }

  @override
  String importReviewOptionLinkBack(String title) {
    return 'Link også tilbage til „$title“ som en relateret dans';
  }

  @override
  String get importReviewVariationAdded => 'Tilføjet';

  @override
  String get importReviewVariationRemoved => 'Fjernet';

  @override
  String get importReviewVariationShowNote => 'Vis note';

  @override
  String get importReviewVariationHideNote => 'Skjul note';

  @override
  String importReviewVariationNote(String note) {
    return 'Note: $note';
  }

  @override
  String importReviewVariationMoreDifferences(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count forskelle mere vises ikke',
      one: '1 forskel mere vises ikke',
    );
    return '$_temp0';
  }

  @override
  String get danceEditorDetailsSection => 'Detaljer';

  @override
  String get danceEditorTitleRequiredLabel => 'Titel';

  @override
  String get danceEditorTitleRequired => 'Titel er påkrævet';

  @override
  String get danceEditorAuthorsLabel => 'Forfattere';

  @override
  String get danceEditorFormLabel => 'Type';

  @override
  String get danceEditorFormationLabel => 'Formation';

  @override
  String get danceEditorFormationDetailLabel => 'Formationsdetalje (valgfrit)';

  @override
  String get danceEditorPhraseStructureLabel => 'Frasestruktur';

  @override
  String get danceEditorPhraseStructureHint =>
      'Tom = standard A1 A2 B1 B2; ellers f.eks. 6*8*2';

  @override
  String get danceEditorPhrasesNameThem => 'Navngiv fraserne';

  @override
  String get danceEditorPhrasesTitle => 'Fraser';

  @override
  String get danceEditorPhrasesHelp =>
      'Navngiv hver del af melodien A, B eller C, angiv dens takter og taktslagene i hver takt, og vælg om den spilles én eller to gange. En frase, der spilles to gange, får betegnelserne A1 og A2.';

  @override
  String get danceEditorPhrasesAdd => 'Tilføj frase';

  @override
  String danceEditorPhrasesInvalid(int maxBars, int maxBeats) {
    return 'Giv hver frase fra 1 til $maxBars takter og fra 1 til $maxBeats taktslag i takten. Indtil da beholder dansen sine sidste gyldige fraser, og Gem gemmer dem.';
  }

  @override
  String danceEditorPhraseBarsLabel(String name) {
    return 'Takter i $name';
  }

  @override
  String danceEditorPhraseBarsRange(int max) {
    return '1 til $max';
  }

  @override
  String danceEditorPhraseBeatsPerBarLabel(String name) {
    return 'Taktslag pr. takt i $name';
  }

  @override
  String danceEditorPhraseBeatsPerBarRange(int max) {
    return '1 til $max';
  }

  @override
  String get danceEditorPhraseNameLabel => 'Frasens navn';

  @override
  String danceEditorPhrasePlaysLabel(String name) {
    return 'Hvor tit $name spilles';
  }

  @override
  String get danceEditorPhrasePlaysOnce => 'Én gang';

  @override
  String get danceEditorPhrasePlaysTwice => 'To gange';

  @override
  String danceEditorPhraseRemove(String name) {
    return 'Fjern frase $name';
  }

  @override
  String get danceEditorPhraseRowsHelp =>
      'Hver række er en serie ens fraser: hvor mange der er, takterne i hver og taktslagene i en takt. Frasestrukturen nedenfor ændres sammen med rækkerne.';

  @override
  String get danceEditorPhraseRowsPhrasesLabel => 'Fraser';

  @override
  String get danceEditorPhraseRowsBarsLabel => 'Takter pr. frase';

  @override
  String get danceEditorPhraseRowsBeatsLabel => 'Taktslag pr. takt';

  @override
  String danceEditorPhraseRowsRange(int max) {
    return '1 til $max';
  }

  @override
  String get danceEditorPhraseRowsAdd => 'Tilføj række';

  @override
  String danceEditorPhraseRowsRemove(int number) {
    return 'Fjern række $number';
  }

  @override
  String danceEditorPhraseRowsRow(int number) {
    return 'Række $number';
  }

  @override
  String danceEditorPhraseRowsInvalid(int max) {
    return 'Angiv et helt tal fra 1 til $max i hvert felt, i en struktur der ikke er for lang. Indtil da bevares den sidste gyldige frasestruktur.';
  }

  @override
  String danceEditorPhraseRowsSummary(String labels, int beats) {
    String _temp0 = intl.Intl.pluralLogic(
      beats,
      locale: localeName,
      other: '$beats taktslag',
      one: '1 taktslag',
    );
    return '$labels · $_temp0';
  }

  @override
  String get danceEditorPhraseRowsDisabledNote =>
      'Rækkerne viser den sidste gyldige frasestruktur. Ret frasestrukturen nedenfor for at redigere dem igen.';

  @override
  String get danceEditorFiguresSection => 'Figurer';

  @override
  String get danceEditorFiguresHelp =>
      'Skriv en bevægelse, og vælg den blandt forslagene, eller skriv en hel linje (f.eks. „neighbor balance & swing“), og tryk på Enter. En linje skrevet i en eksisterende figurs bevægelse erstatter figuren. Tekst, som appen ikke kan læse, bliver en ukendt figur.';

  @override
  String get danceEditorNotesSection => 'Noter';

  @override
  String get danceEditorCallingNotesLabel => 'Callingnoter';

  @override
  String get danceEditorHookLabel => 'Hook';

  @override
  String get danceEditorHookHint => 'Én linje „hvorfor calle denne dans“';

  @override
  String get danceEditorHookHelper =>
      'Hvorfor du ville calle denne dans, på én linje. Den kan stå på callingkort og i det, du deler.';

  @override
  String get danceEditorWalkthroughLabel => 'Gennemgang';

  @override
  String get danceEditorWalkthroughHelper =>
      'Trin-for-trin-beskrivelse af dansen og dens overgange';

  @override
  String get danceEditorAddWalkthroughStep => 'Tilføj gennemgangstrin';

  @override
  String get danceEditorWalkthroughStepLabel => 'Gennemgangstrin (valgfrit)';

  @override
  String danceEditorWalkthroughStepHelper(String managerPath) {
    return 'Skriv et trin, og forlad feltet for at gemme en genanvendelig standard til tilsvarende figurer, også uden at gemme dansen. Administrer standarder i $managerPath.';
  }

  @override
  String danceEditorWalkthroughStepDefaultHelper(String managerPath) {
    return 'Tilsvarende figurer bruger din genanvendelige standard. Hvis du ændrer den, bliver du spurgt, når du forlader feltet, om standarden skal opdateres, eller ændringen kun skal gælde denne dans. Administrer standarder i $managerPath.';
  }

  @override
  String danceEditorWalkthroughStepOverrideHelper(String managerPath) {
    return 'Denne tekst afviger fra din genanvendelige standard. Når du forlader feltet, bliver du spurgt, om standarden skal opdateres, eller ændringen kun skal gælde denne dans. Lukker du dialogen, forbliver ændringen lokal. Administrer standarder i $managerPath.';
  }

  @override
  String get danceEditorWalkthroughStepLocalHelper =>
      'Dette trin hører kun til denne dans; når du forlader feltet, gemmes ingen genanvendelig standard.';

  @override
  String get danceEditorAddWordingOverride =>
      'Tilpas formuleringen for denne dans';

  @override
  String get danceEditorGroupTitleLabel => 'Gruppetitel (valgfri)';

  @override
  String get danceEditorGroupTitleHelper =>
      'Et navn for hele gruppen, f.eks. Flutterwheel. Det vises foran gruppens figurer, efterfulgt af en tankestreg.';

  @override
  String get danceEditorWordingOverrideLabel =>
      'Figurformulering for denne dans';

  @override
  String get danceEditorWordingOverrideHelper =>
      'Erstatter den viste linje for denne figur i denne dans. Den kanoniske figur forbliver søgbar.';

  @override
  String get danceEditorResetWordingOverride => 'Brug standardformulering';

  @override
  String danceEditorWordingOverridePreview(Object text) {
    return 'Forhåndsvisning: $text';
  }

  @override
  String get danceEditorSnippetDivergenceTitle => 'Opdater dit gemte uddrag?';

  @override
  String get danceEditorSnippetDivergenceBody =>
      'Dette adskiller sig fra det gennemgangsuddrag, du har gemt for denne figur. Brug den nye tekst overalt, eller kun i denne dans?';

  @override
  String get danceEditorSnippetUseEverywhere => 'Brug overalt';

  @override
  String get danceEditorSnippetJustThisDance => 'Kun denne dans';

  @override
  String get danceEditorFillWalkthroughFromSnippets => 'Udfyld fra uddrag';

  @override
  String get danceEditorFillWalkthroughReplaceTitle => 'Erstat gennemgang?';

  @override
  String get danceEditorFillWalkthroughReplaceBody =>
      'Dette erstatter den nuværende gennemgang med tekst samlet fra dine figuruddrag.';

  @override
  String get danceEditorFillWalkthroughReplaceConfirm => 'Erstat';

  @override
  String get danceEditorFillWalkthroughEmpty =>
      'Ingen af disse figurer har endnu et gemt gennemgangsuddrag.';

  @override
  String get settingsWalkthroughSnippetsTitle => 'Gennemgangsuddrag';

  @override
  String get settingsWalkthroughSnippetsSubtitle =>
      'Dine gemte trinbeskrivelser pr. figur';

  @override
  String get settingsWalkthroughSnippetsHeader => 'Gemte gennemgangsuddrag';

  @override
  String get settingsWalkthroughSnippetsDescription =>
      'Disse trinbeskrivelser pr. figur forudfylder gennemgange, når du redigerer en dans. At redigere en her opdaterer den standard, der bruges overalt.';

  @override
  String get settingsWalkthroughSnippetsEmptyTitle =>
      'Ingen gemte uddrag endnu';

  @override
  String get settingsWalkthroughSnippetsEmptyBody =>
      'Tilføj beskrivelser af gennemgangstrin, mens du redigerer en dans\' figurer.';

  @override
  String settingsWalkthroughSnippetsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count uddrag',
      one: '1 uddrag',
    );
    return '$_temp0';
  }

  @override
  String get settingsWalkthroughSnippetEditTitle => 'Rediger uddrag';

  @override
  String get danceEditorSetupTitle => 'Forfattere, formation og musik';

  @override
  String get danceEditorMoreDetailsTitle => 'Flere detaljer';

  @override
  String get danceEditorStatusLabel => 'Status';

  @override
  String get danceEditorMixedLevelSubtitle => 'Spænder over sværhedsskalaen';

  @override
  String get danceEditorMixerSubtitle =>
      'Danserne skifter partner for hver omgang';

  @override
  String danceDetailSquareField(String field, String value) {
    return '$field: $value';
  }

  @override
  String get danceEditorSquareKindLabel => 'Slags square';

  @override
  String get squareKindMain => 'Hoveddel';

  @override
  String get squareKindBreak => 'Break';

  @override
  String get squareKindPatter => 'Patter';

  @override
  String get danceEditorRepeatOrderLabel => 'Gentagelsesrækkefølge';

  @override
  String get squareRepeatOrderUnstated => 'Ikke angivet';

  @override
  String get squareRepeatOrderHeadsHeadsSidesSides =>
      'Heads to gange, så sides to gange';

  @override
  String get squareRepeatOrderHeadsSidesHeadsSides => 'Heads og sides på skift';

  @override
  String get squareRepeatOrderAllFour => 'Fire gange, alle aktive';

  @override
  String get squareRepeatOrderOther => 'Anden';

  @override
  String get danceEditorRepeatOrderOtherLabel =>
      'Gentagelsesrækkefølge med dine ord';

  @override
  String get danceEditorNewPartnerLabel => 'Ny partner';

  @override
  String get squareNewPartnerUnstated => 'Ikke angivet';

  @override
  String get squareNewPartnerNone => 'Partnerne forbliver de samme';

  @override
  String get squareNewPartnerCorner => 'Corner';

  @override
  String squareNewPartnerRightHand(String role) {
    return '$role til højre';
  }

  @override
  String get squareNewPartnerOpposite => 'Opposite';

  @override
  String get squareNewPartnerOther => 'Anden';

  @override
  String get danceEditorNewPartnerOtherLabel => 'Ny partner med dine ord';

  @override
  String get danceEditorSingingLabel => 'Singing call';

  @override
  String get danceEditorSingingSubtitle => 'Sangen skrives under Melodier';

  @override
  String get danceEditorFreeFormLabel => 'Fri form';

  @override
  String get danceEditorFreeFormSubtitle =>
      'Følger ingen frasering: ingen frasebetegnelser og intet frasetjek';

  @override
  String get danceEditorImproperLabel => 'Starter improper';

  @override
  String get danceEditorImproperSubtitle =>
      'Lad den være slået fra for en dans, der starter proper.';

  @override
  String get danceEditorSetTitle => 'Mere om sættet';

  @override
  String get danceEditorSetNotStated => 'Ikke angivet';

  @override
  String get danceEditorSetSize => 'Sættets størrelse';

  @override
  String get danceEditorSetSizeMany => 'Så mange, der vil';

  @override
  String get danceEditorSetUnit => 'Danses i';

  @override
  String get danceEditorSetUnitCouples => 'Par';

  @override
  String get danceEditorSetUnitTrios => 'Trioer';

  @override
  String get danceEditorSetUnitPeople => 'Dansere enkeltvis';

  @override
  String get danceEditorMinorSet => 'Par i et minor set';

  @override
  String get danceEditorMinorSetNone => 'Ingen minor sets';

  @override
  String get danceEditorBecket => 'Becket';

  @override
  String get danceEditorBecketNone => 'Ikke Becket';

  @override
  String get danceEditorBecketClockwise => 'Med uret';

  @override
  String get danceEditorBecketCounterclockwise => 'Mod uret';

  @override
  String get danceEditorBecketDirectionNotStated => 'Retning ikke angivet';

  @override
  String get danceEditorImproperCouples => 'Par, der starter improper';

  @override
  String get danceEditorImproperCouplesNotStated =>
      'Dansen starter improper, men det er ikke angivet, hvilke par der gør det.';

  @override
  String danceEditorCouplesBeyondSet(int count, String couples) {
    return 'Findes ikke i et sæt på $count: $couples.';
  }

  @override
  String get danceEditorFinishingOrder => 'Slutrækkefølge';

  @override
  String get danceEditorFinishingOrderHelper =>
      'Parrenes numre fra toppen af sættet efter én gang igennem.';

  @override
  String get danceEditorFinishingOrderInvalid =>
      'Brug hvert pars nummer én gang, fra 1 og op, f.eks. 3142.';

  @override
  String get danceEditorComposedLabel => 'Komponeret';

  @override
  String get danceEditorComposedHelper =>
      'Hvornår dansen blev komponeret (år, eller tilføj måned/dag)';

  @override
  String get danceEditorInterpretedByLabel => 'Fortolket af';

  @override
  String get danceEditorInterpretedOnLabel => 'Fortolket';

  @override
  String get danceEditorInterpretedOnHelper =>
      'Hvornår dansen blev fortolket (år, eller tilføj måned/dag)';

  @override
  String get danceEditorRevisedLabel => 'Revideret';

  @override
  String get danceEditorRevisedHelper =>
      'Hvornår dansen sidst blev revideret af sin forfatter';

  @override
  String get danceEditorTagsLabel => 'Tags';

  @override
  String get danceEditorTunesLabel => 'Melodier';

  @override
  String get danceEditorLinksLabel => 'Links';

  @override
  String get danceEditorPublishedSourcesLabel => 'Udgivne kilder';

  @override
  String get danceEditorRelatedDancesLabel => 'Relaterede danse';

  @override
  String get danceEditorCustomFieldsLabel => 'Brugerdefinerede felter';

  @override
  String get danceEditorRatingLabel => 'Vurdering';

  @override
  String get danceEditorRatingUnrated => 'ikke vurderet';

  @override
  String danceEditorRatingValue(int rating, int max) {
    return '$rating af $max stjerner';
  }

  @override
  String danceEditorSetRatingTooltip(int rating, int max) {
    return 'Angiv vurdering til $rating af $max stjerner';
  }

  @override
  String get danceEditorClearRating => 'Ryd vurdering';

  @override
  String get danceEditorLevelLabel => 'Niveau';

  @override
  String get danceEditorLevelUnspecified => 'Uspecificeret';

  @override
  String get danceEditorYearLabel => 'År';

  @override
  String get danceEditorYearHint => 'f.eks. 1989';

  @override
  String get danceEditorYearRangeError => '1–9999';

  @override
  String get danceEditorMonthLabel => 'Måned';

  @override
  String get danceEditorDayLabel => 'Dag';

  @override
  String get danceEditorMonthJan => 'Jan';

  @override
  String get danceEditorMonthFeb => 'Feb';

  @override
  String get danceEditorMonthMar => 'Mar';

  @override
  String get danceEditorMonthApr => 'Apr';

  @override
  String get danceEditorMonthMay => 'Maj';

  @override
  String get danceEditorMonthJun => 'Jun';

  @override
  String get danceEditorMonthJul => 'Jul';

  @override
  String get danceEditorMonthAug => 'Aug';

  @override
  String get danceEditorMonthSep => 'Sep';

  @override
  String get danceEditorMonthOct => 'Okt';

  @override
  String get danceEditorMonthNov => 'Nov';

  @override
  String get danceEditorMonthDec => 'Dec';

  @override
  String get monthFullJanuary => 'Januar';

  @override
  String get monthFullFebruary => 'Februar';

  @override
  String get monthFullMarch => 'Marts';

  @override
  String get monthFullApril => 'April';

  @override
  String get monthFullMay => 'Maj';

  @override
  String get monthFullJune => 'Juni';

  @override
  String get monthFullJuly => 'Juli';

  @override
  String get monthFullAugust => 'August';

  @override
  String get monthFullSeptember => 'September';

  @override
  String get monthFullOctober => 'Oktober';

  @override
  String get monthFullNovember => 'November';

  @override
  String get monthFullDecember => 'December';

  @override
  String get danceEditorAddTuneHint => 'Tilføj en foreslået melodi…';

  @override
  String get danceEditorAddTuneTooltip => 'Tilføj melodi';

  @override
  String get danceEditorWarningsTitle => 'Advarsler';

  @override
  String validationPhraseBeatMismatch(int actual, int expected) {
    return 'Figurerne tæller i alt $actual taktslag; frasestrukturen forventer $expected.';
  }

  @override
  String validationSequenceExceedsPhrase(int position, int actual, int limit) {
    return 'En sekvens i figur $position er $actual taktslag, længere end frasen, den starter i ($limit taktslag).';
  }

  @override
  String validationSequenceSpanMismatch(
    int position,
    int actual,
    int expected,
  ) {
    return 'Trinnene i sekvensen i figur $position varer $actual taktslag; sekvensen varer $expected.';
  }

  @override
  String validationPhraseCountMismatch(String actual, String expected) {
    return 'Figurerne varer i alt $actual; frasestrukturen forventer $expected.';
  }

  @override
  String validationSequenceExceedsPhraseCount(
    int position,
    String actual,
    String limit,
  ) {
    return 'En sekvens i figur $position varer $actual, længere end frasen, den starter i ($limit).';
  }

  @override
  String validationSequenceSpanNoRoomCount(
    int position,
    String actual,
    String expected,
  ) {
    return 'De tidsangivne trin i sekvensen i figur $position varer $actual, så der intet er tilbage af dens $expected til resten.';
  }

  @override
  String validationSequenceSpanMismatchCount(
    int position,
    String actual,
    String expected,
  ) {
    return 'Trinnene i sekvensen i figur $position varer $actual; sekvensen varer $expected.';
  }

  @override
  String validationSequenceSpanNoRoom(int position, int actual, int expected) {
    return 'De tidsangivne trin i sekvensen i figur $position varer $actual taktslag, så der intet er tilbage af dens $expected til resten.';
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
      other: '$count figurer er',
      one: '1 figur er',
    );
    return 'Denne dans er $danceForm, men $_temp0 fra $figureForm, og $danceForm har en egen figur for hver. De beholdes, som de er.';
  }

  @override
  String validationFigureCrossesPhrase(int position, String label) {
    return 'Figur $position går ud over slutningen af $label. I en squaredans bør callene i hver frase fylde den helt ud.';
  }

  @override
  String validationIncompleteFigure(int position) {
    return 'Figur $position er ikke færdig, så Gem udelader den.';
  }

  @override
  String get validationPhraseInvalid => 'Den frasestruktur er ugyldig.';

  @override
  String get validationPhraseNamedEnglishOnly =>
      'Frasenavne (A:, B:, C:) er kun til engelske danse.';

  @override
  String validationOrphanedAlt(int position) {
    return 'Alternativet på position $position har intet forudgående primært slot.';
  }

  @override
  String validationOrphanedAltNamed(int position, String text) {
    return 'Alternativet på position $position („$text“) har intet forudgående primært slot.';
  }

  @override
  String validationEmptySubstitution(String term) {
    return 'Erstatningen for „$term“ er tom.';
  }

  @override
  String validationDialectCollision(
    String source,
    String existing,
    String substitution,
  ) {
    return '„$source“ og „$existing“ peger begge på „$substitution“ – en omvendelse ville være tvetydig.';
  }

  @override
  String get validationGeneric => 'Dette element har et valideringsproblem.';

  @override
  String danceEditorDiscouragedTermSemantic(String term) {
    return 'Frarådet term: $term';
  }

  @override
  String danceEditorDiscouragedTermText(String term) {
    return 'Frarådet: $term';
  }

  @override
  String get danceEditorLinkKindSource => 'Kilde';

  @override
  String get danceEditorLinkKindVideo => 'Video';

  @override
  String get danceEditorLinkKindOther => 'Andet';

  @override
  String get danceEditorUrlLabel => 'URL';

  @override
  String get danceEditorLabelOptional => 'Etiket (valgfrit)';

  @override
  String get danceEditorRemoveLinkTooltip => 'Fjern link';

  @override
  String get danceEditorAddLink => 'Tilføj link';

  @override
  String get danceEditorMissingDance => '(manglende dans)';

  @override
  String get danceEditorNoteOptionalLabel => 'Note (valgfrit)';

  @override
  String get danceEditorRemoveRelatedDanceTooltip => 'Fjern relateret dans';

  @override
  String get danceEditorAddRelatedDance => 'Tilføj relateret dans';

  @override
  String get danceEditorRelatedDanceLabel => 'Relateret dans';

  @override
  String get danceEditorRelatedDanceUnresolved =>
      'Vælg en dans på listen, eller fjern rækken';

  @override
  String get danceEditorRelatedDanceUnresolvedBanner =>
      'Relaterede danse: en række har ingen valgt dans. Vælg en på listen, eller fjern rækken.';

  @override
  String danceEditorCustomNumberInvalidNamed(String field) {
    return '$field: indtast et tal';
  }

  @override
  String get danceEditorTypeToSearchHint => 'Skriv for at søge…';

  @override
  String get danceEditorTransitiveGroup =>
      'Inkludér i gruppen af relaterede danse';

  @override
  String get danceEditorTransitiveGroupHint =>
      'Alle danse i denne gruppe bliver forbundet med hinanden.';

  @override
  String danceEditorEditItemTooltip(String item) {
    return 'Rediger $item';
  }

  @override
  String get danceEditorTypeToAddOrCreateHint =>
      'Skriv for at tilføje eller oprette…';

  @override
  String get danceEditorChooseHint => 'Vælg…';

  @override
  String danceEditorCreateQuotedName(String name) {
    return 'Opret „$name“';
  }

  @override
  String get danceEditorUnknownSource => '(ukendt kilde)';

  @override
  String get danceEditorPageOptionalLabel => 'Side (valgfrit)';

  @override
  String get danceEditorNumberOptionalLabel => 'Nummer (valgfrit)';

  @override
  String get danceEditorCiteSourceHint =>
      'Anfør en kilde: skriv for at tilføje eller oprette…';

  @override
  String get danceEditorSaveError =>
      'Kunne ikke gemme dansen. Dine ændringer er der stadig. Prøv igen.';

  @override
  String danceEditorChoreographerDuplicate(String name) {
    return 'En forfatter ved navn „$name“ findes allerede. Navnet blev ikke ændret.';
  }

  @override
  String danceEditorChoreographerCreateDuplicate(String name) {
    return 'En forfatter ved navn „$name“ findes allerede. Den nye forfatter blev ikke oprettet – vælg den eksisterende i stedet.';
  }

  @override
  String get danceEditorFallbackDanceTitle => 'Dans';

  @override
  String get danceEditorUnsavedDraftTitle => 'Ugemt kladde';

  @override
  String get danceEditorUnsavedDraftMessage =>
      'Du har en ugemt kladde til denne dans. Vil du gendanne den?';

  @override
  String danceEditorUnsavedNewDanceDraftMessage(String title) {
    return 'Du har en ugemt kladde til en anden ny dans, „$title“. Vil du gendanne den i stedet for at starte en ny?';
  }

  @override
  String get danceEditorUnsavedNewDanceDraftUntitledMessage =>
      'Du har en ugemt kladde til en anden ny dans, der endnu ikke har en titel. Vil du gendanne den i stedet for at starte en ny?';

  @override
  String danceEditorUnsavedDraftSavedAt(String when) {
    return 'Kladden blev gemt $when.';
  }

  @override
  String get danceEditorUnsavedDraftChangedSince =>
      'Dansen er blevet ændret, siden kladden blev gemt. Hvis du gendanner kladden, erstattes disse ændringer.';

  @override
  String get danceEditorDiscard => 'Kassér';

  @override
  String get danceEditorDraftRollAwayMessage =>
      'Denne kladde blev gemt, før roll away-figurer registrerede deres betydning pålideligt. Vælg den tilsigtede bevægelse for hver figur, før du gendanner. Annuller beholder kladden til senere.';

  @override
  String danceEditorDraftRollAwayFigure(String path) {
    return 'Roll away ved figur $path';
  }

  @override
  String get danceEditorRestore => 'Gendan';

  @override
  String get danceEditorDiscardChangesTitle => 'Kassér ændringer?';

  @override
  String get danceEditorDiscardChangesMessage =>
      'Du har ugemte ændringer i denne dans.';

  @override
  String get danceEditorKeepEditing => 'Fortsæt redigering';

  @override
  String get danceEditorNewDanceTitle => 'Ny dans';

  @override
  String get danceEditorEditDanceTitle => 'Rediger dans';

  @override
  String get danceEditorRedoLabel => 'Annuller fortryd';

  @override
  String get editorDraftNotSaved =>
      'Kladde ikke gemt – dine seneste ændringer bliver ikke bevaret endnu';

  @override
  String danceEditorUndoShortcutTooltip(String platform) {
    String _temp0 = intl.Intl.selectLogic(platform, {
      'apple': 'Fortryd (⌘Z)',
      'other': 'Fortryd (Ctrl+Z)',
    });
    return '$_temp0';
  }

  @override
  String danceEditorRedoShortcutTooltip(String platform) {
    String _temp0 = intl.Intl.selectLogic(platform, {
      'apple': 'Annuller fortryd (⇧⌘Z)',
      'other': 'Annuller fortryd (Ctrl+Shift+Z)',
    });
    return '$_temp0';
  }

  @override
  String get danceEditorDeleteDanceTooltip => 'Slet dans';

  @override
  String get danceEditorLoadError =>
      'Kunne ikke indlæse dansen. Intet blev ændret. Prøv igen.';

  @override
  String get danceEditorChoreographerDetailsTitle => 'Forfatterdetaljer';

  @override
  String get danceEditorChoreographerDetailsIntro =>
      'Disse detaljer deles på tværs af alle danse krediteret til denne forfatter. E-mail, sted og markeringen som afdød er private: de indgår ikke i noget, du deler, eller i Enhedssynkronisering. Din egen sikkerhedskopi indeholder dem.';

  @override
  String get danceEditorNameRequiredLabel => 'Navn';

  @override
  String get danceEditorNameRequired => 'Navn er påkrævet';

  @override
  String get danceEditorWebsiteLabel => 'Hjemmeside';

  @override
  String get danceEditorEmailPrivateLabel => 'E-mail (privat)';

  @override
  String get danceEditorLocationPrivateLabel => 'Sted (privat)';

  @override
  String get danceEditorNotesLabel => 'Noter';

  @override
  String get danceEditorDeceasedLabel => 'Afdød';

  @override
  String get danceEditorSourceDetailsTitle => 'Kildedetaljer';

  @override
  String get danceEditorSourceDetailsIntro =>
      'Disse detaljer deles på tværs af alle danse, der citerer denne kilde. Redigering af dem her opdaterer dem overalt.';

  @override
  String get danceEditorSourceAuthorEditorLabel => 'Forfatter / redaktør';

  @override
  String get danceEditorEnterWholeNumber => 'Indtast et heltal';

  @override
  String get danceEditorEnterPositiveYear => 'Indtast et positivt år';

  @override
  String danceEditorAddedFigureChooseMove(int count) {
    return 'Figur $count tilføjet. Vælg en bevægelse.';
  }

  @override
  String danceEditorFigurePastedAnnouncement(int position) {
    return 'Figur indsat ved position $position.';
  }

  @override
  String danceEditorFigureMovedAnnouncement(int position, int total) {
    return 'Flyttet til position $position af $total.';
  }

  @override
  String danceEditorEditingFigureAnnouncement(int position, String name) {
    return 'Redigerer figur $position, $name.';
  }

  @override
  String danceEditorCollapsedFigureAnnouncement(int position) {
    return 'Figur $position foldet sammen.';
  }

  @override
  String danceEditorFreeTextFinishedAnnouncement(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figurer tilføjet.',
      one: '1 figur tilføjet.',
    );
    return '$_temp0';
  }

  @override
  String danceEditorFreeTextRowReplacedAnnouncement(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Figuren er erstattet med $count figurer.',
      one: 'Figuren er erstattet.',
    );
    return '$_temp0';
  }

  @override
  String danceEditorDeletedFigureAnnouncement(int position) {
    return 'Figur $position slettet. Fortryd er tilgængeligt.';
  }

  @override
  String danceEditorDuplicatedFigureAnnouncement(int position) {
    return 'Figur $position duplikeret.';
  }

  @override
  String get danceEditorAddFirstFigure => 'Tilføj første figur';

  @override
  String danceEditorCutBanner(String figure) {
    return '„$figure“ er klippet – tryk på Indsæt for at placere den.';
  }

  @override
  String get danceEditorPasteBeforeFirstFigure => 'Indsæt før første figur';

  @override
  String danceEditorPasteAfterFigure(String figure) {
    return 'Indsæt efter $figure';
  }

  @override
  String get danceEditorAddFigure => 'Tilføj figur';

  @override
  String get danceEditorAddMeanwhile => 'Tilføj meanwhile';

  @override
  String get danceEditorAddModifier => 'Tilføj modifikator';

  @override
  String get danceEditorAddSequence => 'Tilføj sekvens';

  @override
  String get danceEditorAddFiguresFromText => 'Tilføj figurer fra tekst…';

  @override
  String get figureTextSheetTitle => 'Tilføj figurer fra tekst';

  @override
  String get figureTextSheetHelp =>
      'Skriv eller indsæt én figur pr. linje, f.eks. „(8) neighbor balance & swing“. Linjer, som appen ikke kan genkende, beholdes, som du skrev dem. Intet gemmes, før du gemmer dansen.';

  @override
  String get figureTextSheetHelpDropsLabels =>
      'Skriv eller indsæt én figur pr. linje, f.eks. „A1 (8) neighbor balance & swing“. En frasebetegnelse som A1 i starten af en linje udelades. Linjer, som appen ikke kan genkende, beholdes, som du skrev dem. Intet gemmes, før du gemmer dansen.';

  @override
  String get figureTextSheetFieldLabel => 'Figurer, én pr. linje';

  @override
  String figureTextSheetSummary(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString figurer at tilføje',
      one: '1 figur at tilføje',
      zero: 'Ingen figurer at tilføje endnu',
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
      other: '$countString overskrifter, kommentarer og diagrammer at tilføje',
      one: '1 overskrift, kommentar eller diagram at tilføje',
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
          '$countString linjer genkendes ikke. De tilføjes som ukendte figurer med deres tekst, så du kan rette dem.',
      one:
          '1 linje genkendes ikke. Den tilføjes som en ukendt figur med sin tekst, så du kan rette den.',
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
      other: '$countString figurer',
      one: '1 figur',
      zero: 'Ingen figur',
    );
    return '$_temp0';
  }

  @override
  String get figureTextSheetLineUnrecognized =>
      'Ikke genkendt: tilføjes som en ukendt figur';

  @override
  String get figureTextSheetLineJoinsAbove => 'Føjes til figuren ovenfor';

  @override
  String figureTextSheetTooLong(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Det er mere end $maxString tegn, mere end der kan læses på én gang. Intet tilføjes. Tilføj det i dele.';
  }

  @override
  String figureTextSheetTooManyLines(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Det er mere end $maxString linjer, mere end der kan læses på én gang. Intet tilføjes. Tilføj det i dele.';
  }

  @override
  String figureTextSheetLineTooLong(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'En linje er længere end $maxString tegn, mere end der kan læses som én figurlinje. Intet tilføjes. Del den op i flere linjer.';
  }

  @override
  String get figureTextSheetAdd => 'Tilføj figurer';

  @override
  String get figureTextSheetFromImage => 'Fra et billede…';

  @override
  String get figureTextSheetTakePhoto => 'Tag et billede';

  @override
  String get figureTextSheetCameraOff =>
      'Kameraadgang er slået fra for Caller\'s Compendium. Slå den til i appen Indstillinger for at tage et billede.';

  @override
  String get figureTextSheetReadingImage => 'Læser billedet…';

  @override
  String get figureTextSheetImageUnavailable =>
      'Denne enhed kan ikke læse tekst i billeder på appens sprog eller på engelsk.';

  @override
  String get figureTextSheetImageEnglishOnly =>
      'Denne enhed læser billeder på engelsk, ikke på appens sprog.';

  @override
  String figureTextSheetImageTooLarge(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'Billedet er større end $limitString MB, så det blev ikke læst. Vælg et mindre.';
  }

  @override
  String get figureTextSheetImageTooManyPixels =>
      'Billedet har for mange pixels til at blive læst. Vælg et mindre, eller beskær det.';

  @override
  String get figureTextSheetImageUnreadable =>
      'Filen er ikke et billede, som denne enhed kan åbne.';

  @override
  String get figureTextSheetImageNoText =>
      'Der blev ikke fundet nogen tekst i billedet.';

  @override
  String get figureTextSheetImageFailed => 'Billedets tekst kunne ikke læses.';

  @override
  String get danceEditorPasteAtEndOfFigureList =>
      'Indsæt i slutningen af figurlisten';

  @override
  String get danceEditorPasteHere => 'Indsæt her';

  @override
  String get danceEditorEmptyFigureName => 'Tom figur';

  @override
  String get danceEditorCustomFigureName => 'Ukendt figur';

  @override
  String danceFigureDiagram(String words) {
    return 'diagram: $words';
  }

  @override
  String danceLineNamed(String kind, String words) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Overskrift: $words',
      'comment': 'Kommentar: $words',
      'other': 'Diagram: $words',
    });
    return '$_temp0';
  }

  @override
  String danceLineKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Overskrift',
      'comment': 'Kommentar',
      'other': 'Diagram',
    });
    return '$_temp0';
  }

  @override
  String get danceEditorAddHeading => 'Tilføj overskrift';

  @override
  String get danceEditorAddComment => 'Tilføj kommentar';

  @override
  String get danceEditorAddDiagram => 'Tilføj diagram';

  @override
  String get danceEditorMakeHeading => 'Gør til overskrift';

  @override
  String get danceEditorMakeComment => 'Gør til kommentar';

  @override
  String get danceEditorLeaveOutFigure => 'Tæl ikke denne figur med';

  @override
  String get danceEditorCountFigure => 'Tæl denne figur med igen';

  @override
  String get danceEditorLeaveOutPassage => 'Tæl ikke figurerne nedenfor med';

  @override
  String get danceEditorCountPassage => 'Tæl figurerne nedenfor med igen';

  @override
  String danceEditorLeftOutAnnouncement(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figurer tælles ikke med.',
      one: '1 figur tælles ikke med.',
    );
    return '$_temp0';
  }

  @override
  String danceEditorCountedAnnouncement(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figurer tælles med igen.',
      one: '1 figur tælles med igen.',
    );
    return '$_temp0';
  }

  @override
  String get danceEditorNotCounted => 'ikke talt med';

  @override
  String get danceEditorNotCountedSemantic => 'Ikke talt med.';

  @override
  String get danceEditorPhraseLabelField => 'Frasebetegnelse';

  @override
  String get danceEditorPhraseLabelHelper =>
      'Kun til en betegnelse, som appen ikke selv finder frem til, f.eks. A3 eller Tag. Ellers skal feltet være tomt.';

  @override
  String danceEditorMadeLineAnnouncement(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'comment': 'Gjort til kommentar.',
      'other': 'Gjort til overskrift.',
    });
    return '$_temp0';
  }

  @override
  String danceEditorEmptyLine(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': '(tom overskrift)',
      'comment': '(tom kommentar)',
      'other': '(tomt diagram)',
    });
    return '$_temp0';
  }

  @override
  String danceEditorLineHelper(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading':
          'Navngiver en del af dansen, f.eks. „Part 2“. Den tager ingen tid.',
      'other': 'En bemærkning på sin egen linje. Den tager ingen tid.',
    });
    return '$_temp0';
  }

  @override
  String get danceEditorDiagramCaptionLabel => 'Billedtekst (valgfrit)';

  @override
  String get danceEditorDiagramPictureLabel => 'Tegning';

  @override
  String get danceEditorDiagramPictureHelper =>
      'Alle tegn er lige brede, så du kan stille danserne på linje med mellemrum.';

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
      'heading': 'Overskrift: $words',
      'comment': 'Kommentar: $words',
      'other': 'Diagram: $words',
    });
    String _temp1 = intl.Intl.selectLogic(hasNote, {
      'yes': ', note: $note',
      'other': '',
    });
    return '$_temp0$_temp1. Række $position af $total.';
  }

  @override
  String danceEditorAddedLineAnnouncement(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Overskrift tilføjet.',
      'comment': 'Kommentar tilføjet.',
      'other': 'Diagram tilføjet.',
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
      other: '$countString overskrifter, kommentarer og diagrammer tilføjet.',
      one: '1 overskrift, kommentar eller diagram tilføjet.',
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
      'heading': 'Redigerer overskrift',
      'comment': 'Redigerer kommentar',
      'other': 'Redigerer diagram',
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
      'heading': 'Overskrift foldet sammen.',
      'comment': 'Kommentar foldet sammen.',
      'other': 'Diagram foldet sammen.',
    });
    return '$_temp0';
  }

  @override
  String danceEditorDeletedLineAnnouncement(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Overskrift slettet. Fortryd er tilgængeligt.',
      'comment': 'Kommentar slettet. Fortryd er tilgængeligt.',
      'other': 'Diagram slettet. Fortryd er tilgængeligt.',
    });
    return '$_temp0';
  }

  @override
  String danceEditorDuplicatedLineAnnouncement(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Overskrift duplikeret.',
      'comment': 'Kommentar duplikeret.',
      'other': 'Diagram duplikeret.',
    });
    return '$_temp0';
  }

  @override
  String get danceEditorEmptyFigureSummary => '(tom – vælg en bevægelse)';

  @override
  String get danceEditorEmptyFigureSemantic => 'tom figur, vælg en bevægelse';

  @override
  String danceEditorCompoundSummary(String name, String values) {
    return '$name: $values';
  }

  @override
  String danceEditorCompoundSemantic(String summary, String unavailable) {
    String _temp0 = intl.Intl.selectLogic(unavailable, {
      'yes': ', kan ikke udvides',
      'other': '',
    });
    return '$summary, din figur$_temp0';
  }

  @override
  String danceEditorCompoundExpandsTo(int count, String timing) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figurer',
      one: '1 figur',
    );
    return 'Bliver til $_temp0 ($timing), når dansen gemmes.';
  }

  @override
  String get danceEditorCompoundUnavailable =>
      'Din figur kan ikke udvides: Den er slettet eller ændret, eller den accepterer ikke disse værdier. Ved gemning bevares kun dens navn, taktslag, note og progressionsmarkering.';

  @override
  String get danceEditorIncompleteFigure => 'Ikke færdig, så Gem udelader den.';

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
    return '$main$_temp0$_temp1$_temp2$_temp3. Figur $position af $total.';
  }

  @override
  String get danceEditorActivateToEditHint => 'Aktiver for at redigere';

  @override
  String danceEditorDragToReorderFigure(String figure) {
    return 'Træk for at omarrangere $figure';
  }

  @override
  String danceEditorFigureActionsTooltip(String figure) {
    return 'Handlinger for $figure';
  }

  @override
  String get danceEditorMoveUp => 'Flyt op';

  @override
  String get danceEditorMoveDown => 'Flyt ned';

  @override
  String commonMoveItemUp(String name) {
    return 'Flyt $name op';
  }

  @override
  String commonMoveItemDown(String name) {
    return 'Flyt $name ned';
  }

  @override
  String commonMovedItemPosition(String name, int position, int count) {
    return '$name flyttet til position $position af $count';
  }

  @override
  String get danceEditorFigureCutState => 'Klippet';

  @override
  String get danceEditorCut => 'Klip';

  @override
  String get danceEditorClearProgression => 'Ryd progression';

  @override
  String get danceEditorMarkProgression => 'Markér progression';

  @override
  String get danceEditorGroupWithNext => 'Gruppér med næste som samtidig';

  @override
  String get danceEditorGroupWithNextAsModifier =>
      'Gruppér med næste som modifikator';

  @override
  String get danceEditorGroupWithNextAsSequence =>
      'Gruppér med næste som sekvens';

  @override
  String get danceEditorConvertToMeanwhile => 'Konvertér til meanwhile';

  @override
  String get danceEditorConvertToModifier => 'Konvertér til modifikator';

  @override
  String get danceEditorConvertToSequence => 'Konvertér til sekvens';

  @override
  String get danceEditorUngroupMeanwhile => 'Ophæv meanwhile-gruppering';

  @override
  String get danceEditorUngroupModifier => 'Ophæv modifikatorgruppering';

  @override
  String get danceEditorUngroupSequence => 'Ophæv sekvensgruppering';

  @override
  String get danceEditorSequenceOptionLabel => 'sekvens';

  @override
  String danceEditorSequenceGroupLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sekvens ($count figurer)',
    );
    return '$_temp0';
  }

  @override
  String danceEditorSequenceGroupSemantic(int count, String timing) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figurer',
      one: '1 figur',
    );
    return 'Sekvensgruppe, $_temp0 i rækkefølge, $timing i alt.';
  }

  @override
  String danceEditorSequenceTotalBeats(int beats) {
    String _temp0 = intl.Intl.pluralLogic(
      beats,
      locale: localeName,
      other: '$beats taktslag i alt',
      one: '1 taktslag i alt',
    );
    return '$_temp0';
  }

  @override
  String danceEditorSequenceOverPhrase(int beats, int limit) {
    return 'Denne sekvens er $beats taktslag, længere end frasen, den starter i ($limit taktslag).';
  }

  @override
  String danceEditorSequencePhraseFull(int limit) {
    return 'Disse figurer fylder frasen, de starter i ($limit taktslag).';
  }

  @override
  String danceEditorSequenceStepsCapReached(int max) {
    return 'Maksimalt $max figurer i en sekvens.';
  }

  @override
  String danceEditorSequenceStepLabel(int number) {
    return 'Figur $number';
  }

  @override
  String danceEditorSequenceStepSemantic(int number, int total) {
    return 'Figur $number af $total i sekvensen.';
  }

  @override
  String get danceEditorAddSequenceStep => 'Tilføj næste figur';

  @override
  String get danceEditorRemoveSequenceStep => 'Fjern denne figur';

  @override
  String danceEditorModifierGroupLabel(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Modifikator ($count figurer)',
    );
    return '$_temp0';
  }

  @override
  String danceEditorModifierGroupSemantic(String timing, num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figurer',
      one: '1 figur',
    );
    return 'Modifikatorgruppe, $_temp0, $timing.';
  }

  @override
  String get danceEditorAddModifierChild => 'Tilføj modifikator';

  @override
  String get danceEditorModifierCoreLabel => 'Kerne';

  @override
  String get danceEditorModifierChildLabel => 'Modifikator';

  @override
  String get danceEditorModifierCoreSemantic =>
      'Kernefigur i modifikatorgruppe.';

  @override
  String danceEditorModifierChildSemantic(int number, int total) {
    return 'Modifikatorfigur $number af $total.';
  }

  @override
  String get danceEditorRemoveModifierCore => 'Fjern kernefigur';

  @override
  String get danceEditorRemoveModifierChild => 'Fjern modifikatorfigur';

  @override
  String danceEditorMeanwhileGroupLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Samtidig ($count sider)',
    );
    return '$_temp0';
  }

  @override
  String danceEditorMeanwhileGroupSemantic(int count, String timing) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count samtidige figurer',
      one: '1 samtidig figur',
    );
    return 'Samtidig gruppe, $_temp0, deler $timing.';
  }

  @override
  String danceEditorMeanwhileSideLabel(int number) {
    return 'Side $number';
  }

  @override
  String danceEditorMeanwhileSideSemantic(int number, int total) {
    return 'Side $number af $total.';
  }

  @override
  String get danceEditorAddMeanwhileSide => 'Tilføj side';

  @override
  String get danceEditorRemoveMeanwhileSide => 'Fjern denne side';

  @override
  String danceEditorMeanwhileSidesCapReached(int max) {
    return 'Maksimalt $max samtidige figurer.';
  }

  @override
  String danceEditorModifierChildrenCapReached(int max) {
    return 'Maksimalt $max ordnede modifikatorfigurer.';
  }

  @override
  String danceEditorUnrecognizedMoveReadOnly(String move) {
    return 'Ukendt bevægelse „$move“: Denne version af appen kender den ikke. Den vises skrivebeskyttet, så dens data bevares, og den kan redigeres normalt igen, hvis bevægelsen bliver kendt. Du kan stadig flytte eller slette den.';
  }

  @override
  String get danceEditorFewerOptions => 'Færre muligheder';

  @override
  String danceEditorMoreOptions(int count) {
    return 'Flere muligheder ($count)';
  }

  @override
  String get danceEditorAddNote => 'Tilføj note';

  @override
  String get danceEditorBoldTooltip => 'Fed (*tekst*)';

  @override
  String get danceEditorUnderlineTooltip => 'Understreget (_tekst_)';

  @override
  String get danceEditorCustomFigureTextLabel => 'Tekst til ukendt figur';

  @override
  String get danceEditorLingoStylingHelper =>
      'Bevægelsesnavne får en prikket understregning, rolletermer en understregning, og frarådede termer en gennemstregning';

  @override
  String danceCountTimesThrough(String structure, String count, int times) {
    final intl.NumberFormat timesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String timesString = timesNumberFormat.format(times);

    String _temp0 = intl.Intl.pluralLogic(
      times,
      locale: localeName,
      other: '$timesString gange',
      two: 'to gange',
      one: 'én gang',
    );
    String _temp1 = intl.Intl.selectLogic(structure, {
      'tune': 'melodien',
      'other': 'frasestrukturen',
    });
    return '$count, $_temp0 gennem $_temp1';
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
      other: '$timesString gange',
      two: 'to gange',
      one: 'én gang',
    );
    String _temp1 = intl.Intl.selectLogic(structure, {
      'tune': 'melodien',
      'other': 'frasestrukturen',
    });
    return '$count, $extra mere end $_temp0 gennem $_temp1';
  }

  @override
  String danceCountUnderOnce(String structure, String count, String missing) {
    String _temp0 = intl.Intl.selectLogic(structure, {
      'tune': 'melodien',
      'other': 'frasestrukturen',
    });
    return '$count, $missing mindre end én gang gennem $_temp0';
  }

  @override
  String danceCountLeftOut(String total, String count) {
    return '$total; $count ikke talt med';
  }

  @override
  String danceEditorBeatTotalFreeForm(int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'Total: $total taktslag',
      one: 'Total: 1 taktslag',
    );
    return '$_temp0';
  }

  @override
  String danceEditorBeatTotal(int total, int expected) {
    return 'Total: $total / $expected taktslag';
  }

  @override
  String danceEditorOverByBeats(int beats) {
    return 'Over med $beats taktslag';
  }

  @override
  String danceEditorUnderByBeats(int beats) {
    return 'Under med $beats taktslag';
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
      other: 'takter',
      two: 'takt',
      one: 'takt',
    );
    return 'Total: $total / $expected $_temp0';
  }

  @override
  String danceEditorOverByBars(String count) {
    return 'Over med $count';
  }

  @override
  String danceEditorUnderByBars(String count) {
    return 'Under med $count';
  }

  @override
  String get danceEditorLessTooltip => 'Færre';

  @override
  String get danceEditorParamNotStated => 'ikke angivet';

  @override
  String get figureParamFacingStarBackingUp => 'bakker baglæns';

  @override
  String get figureParamHeyShoulderToStart => 'skulder at starte med';

  @override
  String get figureParamHeyFirstPass => 'første passage';

  @override
  String get figureParamHeySecondPass => 'anden passage';

  @override
  String get figureParamHeyUntilMeeting => 'indtil man mødes';

  @override
  String get figureParamHeyEndsFacing => 'slutter vendt mod';

  @override
  String figureParamHeyRicochetFirstTime(String dancers) {
    return '$dancers ricochet, 1. gang';
  }

  @override
  String figureParamHeyRicochetSecondTime(String dancers) {
    return '$dancers ricochet, 2. gang';
  }

  @override
  String get figureParamHeyRicochetFirstPairFirstTime =>
      'første par af dansere ricochet, 1. gang';

  @override
  String get figureParamHeyRicochetFirstPairSecondTime =>
      'første par af dansere ricochet, 2. gang';

  @override
  String get figureParamHeyRicochetSecondPairFirstTime =>
      'andet par af dansere ricochet, 1. gang';

  @override
  String get figureParamHeyRicochetSecondPairSecondTime =>
      'andet par af dansere ricochet, 2. gang';

  @override
  String get figureParamHeyStarts => 'starter';

  @override
  String get figureParamHeyDolphin => 'delfin';

  @override
  String get figureParamHeyPassedFirst => 'passeres først';

  @override
  String get figureParamSetAndRight => 'og til højre';

  @override
  String get figureParamSetAndLeft => 'og til venstre';

  @override
  String get figureParamSetBothSides => 'begge sider';

  @override
  String get figureParamFormationText => 'formation eller dansere';

  @override
  String get danceEditorParamChooseValue => 'vælg en værdi';

  @override
  String get danceEditorParamClearTooltip => 'Ryd (ikke angivet)';

  @override
  String danceEditorIntParamRangeError(int min, int max) {
    return 'Indtast et helt tal fra $min til $max';
  }

  @override
  String get danceEditorMoreTooltip => 'Flere';

  @override
  String danceEditorTurnCount(num count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted drejninger',
      one: '$formatted drejning',
    );
    return '$_temp0';
  }

  @override
  String danceEditorFractionAmountValue(String amount) {
    return '$amount×';
  }

  @override
  String get figureParamFractionOther => 'anden mængde';

  @override
  String get figureParamFractionOtherPick => 'anden mængde…';

  @override
  String get commonBack => 'Tilbage';

  @override
  String get commonRemove => 'Fjern';

  @override
  String updateBannerDownloading(String appName, String version) {
    return 'Henter $appName $version…';
  }

  @override
  String updateBannerDownloadingPct(String appName, String version, int pct) {
    return 'Henter $appName $version… $pct %';
  }

  @override
  String updateBannerVerifying(String appName, String version) {
    return 'Verificerer $appName $version…';
  }

  @override
  String get updateBannerPreparingInstaller =>
      'Forbereder installationsprogrammet…';

  @override
  String updateBannerCompletedRevealed(String appName, String version) {
    return '$appName $version hentet og verificeret – vi viste installationsprogrammet i din filhåndtering. Kør det for at fuldføre opdateringen.';
  }

  @override
  String updateBannerCompletedManual(String appName, String version) {
    return '$appName $version hentet – følg installationsprogrammet for at fuldføre opdateringen.';
  }

  @override
  String updateBannerMacosReady(String appName, String version) {
    return '$appName $version er klar til installation.';
  }

  @override
  String get updateBannerDownloadFailed =>
      'Kunne ikke downloade opdateringen. Prøv igen.';

  @override
  String get updateDownloadFailureDestination =>
      'Kunne ikke vælge et sted at downloade opdateringen til. Prøv igen, eller brug „Se udgivelse“.';

  @override
  String get updateDownloadFailureDestinationOccupied =>
      'Der ligger allerede noget på den placering. Vælg et andet navn eller en anden mappe, eller brug „Se udgivelse“.';

  @override
  String get updateDownloadFailureIncomplete =>
      'Kunne ikke gennemføre downloadet, og den ufuldstændige fil blev slettet. Prøv igen, eller brug „Se udgivelse“.';

  @override
  String get updateDownloadFailureRefusedHost =>
      'Hentningen af opdateringen blev afvist, fordi den pegede på en uventet placering. Brug „Se udgivelse“ for at hente den manuelt.';

  @override
  String get updateDownloadFailureUnreachable =>
      'Kunne ikke downloade opdateringen. Tjek din forbindelse, og prøv igen, eller brug „Se udgivelse“.';

  @override
  String get updateDownloadFailureServerError =>
      'Opdateringsserveren kunne ikke levere filen. Prøv igen senere, eller brug „Se udgivelse“.';

  @override
  String get updateDownloadFailureDiskFull =>
      'Der er ikke nok ledig diskplads til at gemme opdateringen. Frigør noget plads, og prøv igen, eller brug „Se udgivelse“.';

  @override
  String get updateDownloadFailureUnwritable =>
      'Kunne ikke gemme opdateringen, fordi downloadplaceringen ikke kan skrives til. Tjek dens tilladelser, og prøv igen, eller brug „Se udgivelse“.';

  @override
  String get updateDownloadFailureChecksumMismatch =>
      'Den hentede opdatering bestod ikke sikkerhedstjekket og blev slettet. Prøv igen, eller brug „Se udgivelse“ for at hente den manuelt.';

  @override
  String get updateDownloadFailureHandoffFailed =>
      'Opdateringen blev downloadet og verificeret, men kunne ikke åbnes automatisk. Brug „Se udgivelse“ for at gennemføre installationen.';

  @override
  String get updateDownloadFailureInstallFailed =>
      'Kunne ikke installere opdateringen. Prøv igen, eller brug „Se udgivelse“ for at downloade den manuelt.';

  @override
  String get startupIntegrityCheckIncomplete =>
      'Kunne ikke færdiggøre tjekket af dine data denne gang, så de kunne ikke verificeres. Hvis problemerne fortsætter, så overvej at gendanne fra en sikkerhedskopi. Tekniske detaljer blev gemt under Indstillinger ▸ Diagnostik.';

  @override
  String get startupIntegrityCheckFailed =>
      'Dine data bestod ikke sikkerhedstjekket og kan være beskadiget. Overvej at gendanne fra en sikkerhedskopi.';

  @override
  String get appClosingMessage => 'Lukker…';

  @override
  String updateBannerAvailable(String appName, String version) {
    return 'En nyere version af $appName ($version) er tilgængelig.';
  }

  @override
  String updateBannerPortable(String appName, String version) {
    return 'En nyere version af $appName ($version) er tilgængelig. Dette er en bærbar kopi, så download den nye zip eller tar.gz fra udgivelsen.';
  }

  @override
  String retirementNoticeUpcoming(String appName, String version, String date) {
    return 'Supporten for denne version af $appName ($version) ophører den $date. Opdater til en nyere version inden da.';
  }

  @override
  String retirementNoticePast(String appName, String version, String date) {
    return 'Supporten for denne version af $appName ($version) ophørte den $date. Opdater til en nyere version nu.';
  }

  @override
  String get retirementBannerGetUpdate => 'Hent opdatering';

  @override
  String get retirementBannerLater => 'Afvis';

  @override
  String installLocationBannerMessage(String appName) {
    return '$appName er muligvis ikke installeret. Det kører fra det downloadede diskbillede eller arkiv eller fra en midlertidig skrivebeskyttet placering, som macOS har oprettet til det. Afslut det, træk eller kopiér det til mappen Programmer i Finder, og åbn det derfra. Hvis det allerede ligger i mappen Programmer, kan du afvise denne meddelelse.';
  }

  @override
  String get installLocationBannerDismiss => 'Afvis';

  @override
  String get settingsUpdatesRetirementTitle => 'Ophør af support';

  @override
  String get updateBannerViewRelease => 'Se udgivelse';

  @override
  String get updateBannerDismiss => 'Afvis';

  @override
  String get updateBannerDownloadInstall => 'Hent og installer';

  @override
  String get updateBannerUpdateRestart => 'Opdater og genstart';

  @override
  String get updateMacosReadyTitle => 'Klar til at opdatere?';

  @override
  String get updateMacosReadyBody =>
      'Opdateringen er verificeret. Opdater nu åbner diskbilledet og lukker Caller\'s Compendium, så du kan erstatte den i Programmer.';

  @override
  String get updateMacosNotNow => 'Ikke nu';

  @override
  String get updateMacosUpdateNow => 'Opdater nu';

  @override
  String get commandPaletteBarrierLabel => 'Global søgning';

  @override
  String get commandPaletteSearchHint => 'Søg danse og programmer…';

  @override
  String get commandPaletteProgramSubtitle => 'Program';

  @override
  String get commandPaletteEmptyInitial => 'Intet at søge i endnu.';

  @override
  String get commandPaletteNoMatches => 'Ingen matches for den søgning.';

  @override
  String commandPaletteDanceFigureCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figurer',
      one: '1 figur',
      zero: 'Ingen figurer',
    );
    return '$_temp0';
  }

  @override
  String get commandPaletteGroupDances => 'Danse';

  @override
  String get commandPaletteGroupPrograms => 'Programmer';

  @override
  String commandPaletteHighlightedResult(String name, int index, int count) {
    return '$name, $index af $count';
  }

  @override
  String commandPaletteResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count resultater',
      one: '1 resultat',
    );
    return '$_temp0';
  }

  @override
  String commandPaletteResultCountCapped(int shown, int total) {
    return 'Viser $shown af $total resultater';
  }

  @override
  String get collectionPickerSearchLabel => 'Find en dans';

  @override
  String collectionPickerFilters(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Filtre ($count aktive)',
      zero: 'Filtre',
    );
    return '$_temp0';
  }

  @override
  String collectionPickerByPhrase(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Efter frase ($count aktive)',
      zero: 'Efter frase',
    );
    return '$_temp0';
  }

  @override
  String get collectionPickerAdvanced => 'Avanceret';

  @override
  String collectionPickerAddSemantic(String title) {
    return 'Tilføj $title til program';
  }

  @override
  String collectionPickerAddTooltip(String title) {
    return 'Tilføj $title';
  }

  @override
  String collectionPickerAddedTooltip(String title) {
    return '$title tilføjet';
  }

  @override
  String collectionPickerReplaceSemantic(String title) {
    return 'Erstat med $title';
  }

  @override
  String collectionPickerReplaceTooltip(String title) {
    return 'Erstat med $title';
  }

  @override
  String collectionPickerInProgramSemantic(String title) {
    return '$title er allerede i programmet';
  }

  @override
  String collectionPickerInProgramCountSemantic(String title, int count) {
    return '$title er i programmet $count gange';
  }

  @override
  String get userGuideTitle => 'Brugervejledning';

  @override
  String userGuideMissing(String label) {
    return 'Vejledningen „$label“ er ikke tilgængelig endnu.';
  }

  @override
  String get userGuideLoadError =>
      'Kunne ikke indlæse brugervejledningen. Prøv igen.';

  @override
  String get userGuideOpenOnline => 'Åbn vejledningen online';

  @override
  String get userGuideEnglishOnly => 'Brugervejledningen er på engelsk.';

  @override
  String get userGuideFind => 'Find i denne vejledning';

  @override
  String get userGuideFindClose => 'Luk Find';

  @override
  String get userGuideFindHintThisGuide => 'Find i denne vejledning';

  @override
  String get userGuideFindHintAllGuides => 'Find en overskrift';

  @override
  String get userGuideFindClear => 'Ryd søgning';

  @override
  String get userGuideFindThisGuide => 'Denne vejledning';

  @override
  String get userGuideFindAllGuides => 'Alle vejledninger';

  @override
  String userGuideFindMatches(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count match',
      one: '1 match',
    );
    return '$_temp0';
  }

  @override
  String userGuideFindSections(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count afsnit',
      one: '1 afsnit',
    );
    return '$_temp0';
  }

  @override
  String userGuideFindMatchCount(String matches, String sections) {
    return '$matches i $sections';
  }

  @override
  String get userGuideFindNoMatches => 'Ingen match i denne vejledning';

  @override
  String userGuideFindHeadingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count overskrifter matcher',
      one: '1 overskrift matcher',
    );
    return '$_temp0';
  }

  @override
  String get userGuideFindNoHeadings => 'Ingen overskrifter matcher';

  @override
  String get userGuideFindSearchText => 'Søg i teksten i denne vejledning';

  @override
  String userGuideFindOpened(String heading, String guide) {
    return '$heading, $guide';
  }

  @override
  String get shorthandMappingsTitle => 'Figurkortformer';

  @override
  String get shorthandMappingsIntro =>
      'Kortformer lader dig skrive et kort token under fri tekstindtastning og få det udvidet til en eller flere figurer, som du har sat op her.';

  @override
  String get shorthandMappingsNew => 'Ny kortform';

  @override
  String get shorthandMappingsEmptyTitle => 'Ingen kortformer endnu';

  @override
  String get shorthandMappingsEmptyBody =>
      'Vælg Ny kortform for at tilføje en.';

  @override
  String shorthandMappingsLimitReached(int max) {
    return 'Du har nået grænsen på $max kortformer. Slet en for at tilføje en ny.';
  }

  @override
  String get shorthandMappingsActionsTooltip => 'Kortformhandlinger';

  @override
  String get shorthandsCompoundTitle => 'Kortformer for dine egne figurer';

  @override
  String get shorthandsUserFigureSyncLabel => 'Kortformer for nye figurer';

  @override
  String get syncSavedSearchLabel => 'Gemt søgning';

  @override
  String get syncWordingLessonLabel => 'Lært figur';

  @override
  String get wordingLessonLine => 'Figurtekst';

  @override
  String get wordingLessonOnlyThisLine => 'Kun ved præcis denne linje';

  @override
  String get explainLineTitle => 'Opret en regel';

  @override
  String get explainLineEditTitle => 'Rediger regel';

  @override
  String get explainLineHelp =>
      'Angiv den eller de figurer, som linjen beskriver.';

  @override
  String get explainLineGuessHelp =>
      'Et foreslået match er udfyldt. Ret det, der skal rettes, og gem.';

  @override
  String explainLineLeftOpen(String options) {
    return 'Fremgår ikke af linjen: $options. Tjek dette, før du gemmer.';
  }

  @override
  String get explainLineNoteOption => 'note';

  @override
  String get explainLineErrorNoFigures => 'Tilføj mindst én figur.';

  @override
  String get explainLineErrorIncomplete =>
      'Mindst én figur mangler nødvendige oplysninger. Gør alle figurer færdige, og gem.';

  @override
  String get explainLineErrorSide =>
      'Linjen er én side af figurer, der danses samtidig. Vælg én figur eller flere uden en gruppe.';

  @override
  String get explainLineOnlyThisLineHelp =>
      'Linjer med lignende ordlyd bliver ikke knyttet til figuren.';

  @override
  String get explainLineLearnsLine =>
      'Når du gemmer, læser appen linjen som vist ovenfor.';

  @override
  String explainLineLearnsPattern(String words) {
    return 'Når du gemmer, læser appen linjen som vist ovenfor, og andre, der ligner. Disse ord kan være anderledes: $words.';
  }

  @override
  String explainLineWord(String words) {
    return '„$words“';
  }

  @override
  String get unreadLineNotice => 'Linjen blev ikke genkendt.';

  @override
  String get unreadLineGuessNotice => 'Der er et muligt match til linjen.';

  @override
  String unreadSideNotice(String line) {
    return '„$line“ blev ikke genkendt.';
  }

  @override
  String unreadSideGuessNotice(String line) {
    return 'Der er et muligt match til „$line“.';
  }

  @override
  String get unreadLineChoose => 'Opret en regel';

  @override
  String get unreadLineCheckGuess => 'Gennemgå match';

  @override
  String get unreadLineSkip => 'Behold som tekst';

  @override
  String explainLineRemembered(String line) {
    return 'Gemt. „$line“ genkendes fra nu af.';
  }

  @override
  String get explainLineNotRemembered =>
      'Figuren blev tilføjet, men linjen kunne ikke gemmes til senere brug.';

  @override
  String explainLineLimitReached(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Figuren blev tilføjet, men linjen kunne ikke gemmes: Du har nået grænsen på $countString lærte figurer. Slet nogle under Lærte figurer i Indstillinger for at få plads.';
  }

  @override
  String explainLineRuleLimitReached(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Reglen kunne ikke gemmes: Du har nået grænsen på $countString lærte figurer. Slet nogle under Lærte figurer i Indstillinger for at få plads.';
  }

  @override
  String explainLineTotalLimitReached(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Figuren blev tilføjet, men linjen kunne ikke gemmes: Du har nået grænsen på $countString linjer. Slet nogle under Lærte figurer i Indstillinger for at få plads.';
  }

  @override
  String explainLineRuleTotalLimitReached(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Reglen kunne ikke gemmes: Du har nået grænsen på $countString linjer. Slet nogle under Lærte figurer i Indstillinger for at få plads.';
  }

  @override
  String get explainLineKeepRemarks =>
      'Behold altid ord i parentes som en note';

  @override
  String get explainLineKeepRemarksHelp =>
      'Appen spørger ikke om dem igen, når de står sidst på en linje, heller ikke hvis de ændrer figuren, som \"(no balance)\" gør. Du kan slå det fra under Lærte figurer i Indstillinger.';

  @override
  String get keepRemarksTitle => 'Behold ord i parentes som en note';

  @override
  String get keepRemarksHelp =>
      'Når en linje slutter med ord i parentes, som i \"hey for four (to a new neighbor)\", læser appen resten og beholder ordene som figurens note uden at spørge, også hvis de ændrer figuren, som \"(no balance)\" gør.';

  @override
  String get explainLineOwnFigures =>
      'Dine egne figurer er ikke tilgængelige her. Tilføj en kortform i Indstillinger for at kunne skrive en af dem.';

  @override
  String explainLineCountDiffers(int count, int beats) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count taktslag',
      one: '1 taktslag',
    );
    return 'Linjen siger $_temp0, men figurerne giver $beats i alt.';
  }

  @override
  String unreadLinesAlsoRead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count andre linjer blev også genkendt.',
      one: '1 anden linje blev også genkendt.',
    );
    return '$_temp0';
  }

  @override
  String get importLinesReadAgainFailed =>
      'Dine valg blev gemt, men de importerede danse kunne ikke opdateres.';

  @override
  String unreadLinesAskTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count linjer blev ikke genkendt',
      one: '1 linje blev ikke genkendt',
    );
    return '$_temp0';
  }

  @override
  String unreadLinesAskBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Vælg figurer til dem nu, eller behold dem som tekst.',
      one: 'Vælg en figur til den nu, eller behold den som tekst.',
    );
    return '$_temp0';
  }

  @override
  String get unreadLinesAskNotNow => 'Ikke nu';

  @override
  String get unreadLinesAskReview => 'Gennemgå linjer';

  @override
  String get unreadLinesTitle => 'Ukendte figurer';

  @override
  String get unreadLinesIntro =>
      'Vælg en linje for at vælge dens figur. De hyppigste linjer står først. Linjer, du ikke vælger en figur til, beholdes som tekst.';

  @override
  String unreadLinesTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Forekommer $count gange',
      one: 'Forekommer 1 gang',
    );
    return '$_temp0';
  }

  @override
  String get explainLineCorrectHelp =>
      'Sådan blev linjen læst. Ret det, der skal rettes, og gem.';

  @override
  String get lineReadingTitle => 'Hvorfor denne figur blev valgt';

  @override
  String lineReadingBuiltIn(String line) {
    return '„$line“ passer til appens indbyggede regler. Ingen af dine lærte figurer blev brugt.';
  }

  @override
  String lineReadingExact(String line) {
    return '„$line“ passede til en regel, du har gemt tidligere.';
  }

  @override
  String lineReadingPattern(String line, String lessons) {
    return '„$line“ passede til en regel, du tidligere har gemt for $lessons.';
  }

  @override
  String lineReadingWords(String line, String lessons) {
    return '„$line“ passede til appens indbyggede regler ved hjælp af ord, du har forklaret i $lessons.';
  }

  @override
  String lineReadingParts(String line, String lessons) {
    return '„$line“ indeholder flere figurer, som hver blev læst for sig. Brugte lærte figurer: $lessons.';
  }

  @override
  String get lineReadingChanged => 'Du har ændret figuren siden.';

  @override
  String get lineReadingReadAs => 'Resultat';

  @override
  String lineReadingOption(String option, String value) {
    return '$option: $value';
  }

  @override
  String get lineReadingName => 'figurens navn';

  @override
  String get lineReadingNote => 'føjet til figurens note';

  @override
  String get lineReadingUnused => 'intet match fundet';

  @override
  String get lineReadingCorrect => 'Ret…';

  @override
  String get explainLineLessonHelp =>
      'Dette er den gemte regel for denne figur. Ret det, du vil, og gem.';

  @override
  String get explainedLinesTitle => 'Lærte figurer';

  @override
  String get explainedLinesSettingsEmpty =>
      'Figurer, du har lært appen at forstå';

  @override
  String explainedLinesSettingsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lærte figurer',
      one: '1 lært figur',
    );
    return '$_temp0';
  }

  @override
  String get explainedLinesIntro =>
      'Disse linjer, og linjer der ligner, genkendes som de figurer, du har valgt.';

  @override
  String get explainedLinesEmptyTitle => 'Ingen lærte figurer';

  @override
  String get explainedLinesEmptyBody =>
      'Når du skriver en figur, som appen ikke genkender, kan du lære appen at forstå den fremover. Så står reglen her.';

  @override
  String get explainedLinesActionsTooltip => 'Flere muligheder';

  @override
  String explainedLinesUnreadable(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Denne version af appen kan ikke læse $count definerede figurer eller regler. En nyere version kan måske.',
      one:
          'Denne version af appen kan ikke læse 1 defineret figur eller regel. En nyere version kan måske.',
    );
    return '$_temp0';
  }

  @override
  String get explainedLinesWordsTitle => 'Lærte forkortelser';

  @override
  String get explainedLinesWordsHelp =>
      'Disse forkortelser er fundet automatisk ud fra reglerne ovenfor. Ret en af dem ved at redigere den regel, den kommer fra.';

  @override
  String explainedLinesWordsFrom(String lessons) {
    return 'Kilde: $lessons';
  }

  @override
  String explainedLinesWord(String word, String meaning) {
    return '„$word“: $meaning';
  }

  @override
  String explainedLinesWordsFromMore(String lessons, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Kilde: $lessons og $count linjer til',
      one: 'Kilde: $lessons og 1 linje til',
    );
    return '$_temp0';
  }

  @override
  String get explainedLinesNotChanged =>
      'Dine ændringer kunne ikke gemmes. Prøv igen.';

  @override
  String explainedLinesAdded(String words) {
    return '+ $words';
  }

  @override
  String explainedLinesDeleteReadAs(String figures) {
    return 'Appen læser derefter linjen som: $figures.';
  }

  @override
  String explainedLinesDeleteRules(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Reglerne for $lines vil gælde for andre linjer end nu.',
      one: 'Reglen for $lines vil gælde for andre linjer end nu.',
    );
    return '$_temp0';
  }

  @override
  String explainedLinesDeleteWord(String word, String meaning) {
    return '„$word“ vil ikke længere betyde „$meaning“.';
  }

  @override
  String explainedLinesDeleteLineReadAs(String line, String figures) {
    return 'Appen læser derefter $line som: $figures.';
  }

  @override
  String explainedLinesNearlyFull(int count, int max) {
    return 'Du har $count af højst $max lærte figurer.';
  }

  @override
  String explainedLinesNearlyFullOfLines(int count, int max) {
    return 'Dine lærte figurer har $count af højst $max linjer.';
  }

  @override
  String explainedLinesUnused(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count er ikke brugt for nylig.',
      one: '1 er ikke brugt for nylig.',
    );
    return '$_temp0';
  }

  @override
  String explainedLinesUnusedLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count linjer er ikke brugt for nylig.',
      one: '1 linje er ikke brugt for nylig.',
    );
    return '$_temp0';
  }

  @override
  String get explainedLinesReviewUnused => 'Gennemgå ubrugte';

  @override
  String get unusedLinesTitle => 'Ubrugte lærte figurer';

  @override
  String get unusedLinesIntro =>
      'Ingen linje har brugt disse, siden du lærte appen dem, eller i over et år. De, der har været ubrugt længst, står først. Vælg dem, du vil slette.';

  @override
  String get unusedLinesNone => 'Alle dine lærte figurer er brugt for nylig.';

  @override
  String unusedLinesNeverUsed(String date) {
    return 'Lært $date, ikke brugt siden';
  }

  @override
  String unusedLinesLastUsed(String date) {
    return 'Sidst brugt $date';
  }

  @override
  String get unusedLinesFigureInUse =>
      'En anden linje for denne figur er i brug';

  @override
  String get unusedLinesSelectAll => 'Vælg alle';

  @override
  String get unusedLinesSelectNone => 'Ryd valg';

  @override
  String unusedLinesDelete(int count) {
    return 'Slet ($count)';
  }

  @override
  String unusedLinesDeleteBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lærte figurer bliver slettet. Du kan fortryde.',
      one: '1 lært figur bliver slettet. Du kan fortryde.',
    );
    return '$_temp0';
  }

  @override
  String unusedLinesDeleteLinesBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count linjer bliver slettet. Du kan fortryde.',
      one: '1 linje bliver slettet. Du kan fortryde.',
    );
    return '$_temp0';
  }

  @override
  String unusedLinesDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lærte figurer slettet.',
      one: '1 lært figur slettet.',
    );
    return '$_temp0';
  }

  @override
  String unusedLinesDeletedLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count linjer slettet.',
      one: '1 linje slettet.',
    );
    return '$_temp0';
  }

  @override
  String get unusedLinesFailed =>
      'De lærte figurer kunne ikke slettes. Prøv igen.';

  @override
  String get shorthandsCompoundIntro =>
      'Skriver du en af disse kortformer som en hel linje, mens du redigerer en dans, tilføjes en af dine egne figurer med de værdier, der er valgt her.';

  @override
  String get shorthandsCompoundNew => 'Ny kortform for en af dine figurer';

  @override
  String get shorthandsCompoundEmpty =>
      'Ingen kortformer for dine egne figurer endnu.';

  @override
  String get shorthandsCompoundUnavailable =>
      'Kan ikke bruges: dens figur er slettet eller ændret, eller den accepterer ikke disse værdier. Når den skrives, læses den som en almindelig linje.';

  @override
  String get shorthandsCompoundShadowed =>
      'Bruges ikke: en figurkortform har samme tekst.';

  @override
  String get shorthandsUserFigureShadowedByCompound =>
      'Bruges ikke: En kortform for en kombination har samme tekst.';

  @override
  String get compoundShorthandEditorFigureLabel => 'Din figur';

  @override
  String get compoundShorthandEditorNoFigure => 'Vælg en af dine figurer.';

  @override
  String get compoundShorthandEditorNoCompounds =>
      'Du har ingen egne figurer endnu. Tilføj først en i Ordlisten.';

  @override
  String get compoundShorthandEditorInvalidValues =>
      'Disse værdier passer ikke til figuren. Vælg andre.';

  @override
  String get shorthandEditorTitleNew => 'Ny kortform';

  @override
  String get shorthandEditorTitleEdit => 'Rediger kortform';

  @override
  String get shorthandEditorTokenLabel => 'Kortform';

  @override
  String get shorthandEditorTokenHelper =>
      'Skriv denne nøjagtige linje under fri tekstindtastning for at indsætte figurerne nedenfor. Der skelnes ikke mellem store og små bogstaver.';

  @override
  String shorthandEditorTokenShadowsFigure(String token) {
    return 'Når du skriver „$token“, indsættes der allerede en figur. Hvis du gemmer denne kortform, indsætter den i stedet det, du har angivet her. Du kan stadig gemme den.';
  }

  @override
  String get shorthandEditorExpandsTo => 'Udvides til';

  @override
  String get shorthandEditorExpandsToHelp =>
      'Den/de figur(er) denne kortform indsætter, i rækkefølge. Bygget nøjagtigt som en normal figur, så parametre og validering er de samme.';

  @override
  String get shorthandEditorErrorEmpty => 'Indtast et kortform-token.';

  @override
  String shorthandEditorErrorTooLong(int max) {
    return 'Kortformen er for lang (maks. $max tegn).';
  }

  @override
  String shorthandEditorErrorDuplicate(String token) {
    return 'En anden kortform bruger allerede „$token“ (der skelnes ikke mellem store og små bogstaver i kortformer).';
  }

  @override
  String shorthandEditorErrorDuplicateHidden(String token) {
    return '„$token“ er allerede en kortform for en af dine egne figurer. De vises her, når Egne figurer er slået til.';
  }

  @override
  String get shorthandEditorErrorNoFigures =>
      'Tilføj mindst én figur, som denne kortform skal udvides til.';

  @override
  String get importShorthandSeedTitle => 'Opret figurkortformer';

  @override
  String get importShorthandSeedIntro =>
      'Call-knapperne i din Caller\'s Companion-fil kan blive til figurkortformer. Vælg dem, du vil have; hver enkelt udvides til de viste figurer. Intet tilføjes, før du bekræfter, og dine eksisterende kortformer overskrives aldrig.';

  @override
  String get importShorthandSeedAvailableHeader => 'Fra dine call-knapper';

  @override
  String get importShorthandSeedUsePrimary => 'Primær';

  @override
  String get importShorthandSeedUseAlt => 'Alternativ';

  @override
  String get importShorthandSeedConflictHeader =>
      'Allerede defineret – sprunget over';

  @override
  String importShorthandSeedConflictNote(String token) {
    return 'En kortform ved navn „$token“ findes allerede, så denne knap blev efterladt, som den var.';
  }

  @override
  String get importShorthandSeedSkip => 'Spring over';

  @override
  String importShorthandSeedConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Opret $count kortformer',
      one: 'Opret 1 kortform',
      zero: 'Opret kortformer',
    );
    return '$_temp0';
  }

  @override
  String get importUserFiguresTitle => 'Figurer i denne fil';

  @override
  String get importUserFiguresIntro =>
      'De danse, du importerede, bruger figurer, som afsenderen har lavet. Vælg, hvad der skal føjes til din ordliste. En dans, hvis figur du ikke tilføjer, viser den linje, den blev delt med.';

  @override
  String get importUserFiguresNewHeader => 'Nye for dig';

  @override
  String get importUserFiguresDiffersHeader => 'Anderledes end dine';

  @override
  String get importUserFiguresCopyHeader => 'Tilføjes som en kopi';

  @override
  String get importUserFiguresCopyNote =>
      'Denne enhed har brugt dens id før, så den tilføjes under et nyt. De danse, du importerede, bruger kopien.';

  @override
  String get importUserFiguresSameHeader => 'Allerede i din ordliste';

  @override
  String get importUserFiguresNameTaken =>
      'Dens navn er allerede i brug her, så din ordliste markerer den med Skal omdøbes.';

  @override
  String get importUserFiguresKeepMine => 'Behold min';

  @override
  String get importUserFiguresUseTheirs => 'Brug deres';

  @override
  String get importUserFiguresSkip => 'Spring over';

  @override
  String importUserFiguresConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Anvend $count ændringer',
      one: 'Anvend 1 ændring',
      zero: 'Færdig',
    );
    return '$_temp0';
  }

  @override
  String importUserFiguresFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Kunne ikke gemme $count figurer i din Ordliste.',
      one: 'Kunne ikke gemme 1 figur i din Ordliste.',
    );
    return '$_temp0';
  }

  @override
  String importShorthandSeedComplete(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kortformer oprettet',
      one: '1 kortform oprettet',
    );
    return '$_temp0';
  }

  @override
  String importShorthandSeedUnreadableNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count call-knapper blev udeladt, fordi deres tekst ikke kan læses som figurer.',
      one:
          '1 call-knap blev udeladt, fordi dens tekst ikke kan læses som figurer.',
    );
    return '$_temp0';
  }

  @override
  String importShorthandSeedRoomHint(int free, int max) {
    String _temp0 = intl.Intl.pluralLogic(
      free,
      locale: localeName,
      other:
          'Der er plads til $free kortformer mere (grænse $max). Kun de første $free, du lader være markeret, tilføjes.',
      one:
          'Der er plads til 1 kortform mere (grænse $max). Kun den første, du lader være markeret, tilføjes.',
      zero: 'Din liste over kortformer er fuld ($max), så intet kan tilføjes.',
    );
    return '$_temp0';
  }

  @override
  String importShorthandSeedLimitSkipped(int skipped, int max) {
    String _temp0 = intl.Intl.pluralLogic(
      skipped,
      locale: localeName,
      other:
          '$skipped kortformer blev ikke tilføjet, fordi listen er fuld (grænse $max). Slet en for at tilføje en ny.',
      one:
          '1 kortform blev ikke tilføjet, fordi listen er fuld (grænse $max). Slet en for at tilføje en ny.',
    );
    return '$_temp0';
  }

  @override
  String get themeEditorTitle => 'Rediger tema';

  @override
  String get themeEditorNameLabel => 'Temanavn';

  @override
  String get themeEditorContrastAllPass =>
      'Alle kontrollerede par består WCAG AA-kontrast.';

  @override
  String themeEditorContrastFailing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count kontrastpar under WCAG AA. Du kan stadig gemme, men noget tekst kan være svær at læse.',
      one:
          '1 kontrastpar under WCAG AA. Du kan stadig gemme, men noget tekst kan være svær at læse.',
    );
    return '$_temp0';
  }

  @override
  String themeEditorRatioPass(String ratio) {
    return '$ratio:1 AA';
  }

  @override
  String themeEditorRatioFail(String ratio) {
    return '$ratio:1 fejl';
  }

  @override
  String get themeEditorPreviewHeading => 'Aa forhåndsvisning';

  @override
  String get themeEditorBodySample => 'Eksempel på brødtekst';

  @override
  String get themeEditorSwatchPrimary => 'Primær';

  @override
  String get themeEditorSwatchSecondary => 'Sekundær';

  @override
  String get themeEditorSwatchTertiary => 'Tertiær';

  @override
  String get themeEditorSwatchError => 'Fejl';

  @override
  String get reparseConfirmTitle => 'Opgradér ukendte figurer?';

  @override
  String reparseConfirmBody(int figureCount, int danceCount) {
    String _temp0 = intl.Intl.pluralLogic(
      figureCount,
      locale: localeName,
      other: '$figureCount figurer',
      one: '1 figur',
    );
    String _temp1 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount danse',
      one: '1 dans',
    );
    return 'Dette tjekker $_temp0 i $_temp1 igen. Dine tags, vurderinger, noter og alt andet på hver dans bevares nøjagtigt som de er. Dette erstatter kun figurer, der nu genkender en kendt bevægelse.';
  }

  @override
  String get reparseConfirmUpgrade => 'Opgradér';

  @override
  String get reparseFailed => 'Kunne ikke opgradere figurerne. Prøv igen.';

  @override
  String get reparseNothingUpgradedSnack => 'Intet at opgradere.';

  @override
  String reparseUpgradedSnack(int danceCount) {
    String _temp0 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount danse',
      one: '1 dans',
    );
    return 'Opgraderede ukendte figurer i $_temp0.';
  }

  @override
  String get reparseScreenTitle => 'Genkontrollér ukendte figurer';

  @override
  String reparseIntro(int figureCount, int danceCount) {
    String _temp0 = intl.Intl.pluralLogic(
      figureCount,
      locale: localeName,
      other: '$figureCount figurer',
      one: '1 figur',
    );
    String _temp1 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount danse',
      one: '1 dans',
    );
    return '$_temp0 i $_temp1 kan nu genkendes. Gennemse nedenfor, og bekræft derefter – intet ændres før du gør det, og alle dine tags, vurderinger og noter bevares.';
  }

  @override
  String reparsePreviewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figurer',
      one: '1 figur',
    );
    return '$_temp0 at opgradere';
  }

  @override
  String reparseUpgradeButton(int danceCount) {
    String _temp0 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount danse',
      one: '1 dans',
    );
    return 'Opgradér $_temp0';
  }

  @override
  String get reparseHeadingsTitle => 'Linjer, der ligner overskrifter';

  @override
  String get reparseHeadingsBody =>
      'Hver markeret linje bliver til en overskrift i sin dans. Så tager den ingen tid, og en ny kontrol lader den være. Fjern markeringen ved linjer, der skal danses. En linje med et antal taktslag er ikke markeret fra start, for det har en overskrift ikke.';

  @override
  String get reparseMakeChanges => 'Foretag ændringer';

  @override
  String get reparseConfirmChangesTitle => 'Vil du foretage disse ændringer?';

  @override
  String reparseConfirmHeadings(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString linjer bliver til overskrifter.',
      one: '1 linje bliver til en overskrift.',
    );
    return '$_temp0';
  }

  @override
  String get reparseHeadingsCheckAll => 'Markér alle';

  @override
  String get reparseHeadingsUncheckAll => 'Fjern alle markeringer';

  @override
  String reparseConfirmUpgrades(int figureCount, int danceCount) {
    String _temp0 = intl.Intl.pluralLogic(
      figureCount,
      locale: localeName,
      other: '$figureCount figurer',
      one: '1 figur',
    );
    String _temp1 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount danse',
      one: '1 dans',
    );
    return '$_temp0 i $_temp1 bliver opgraderet.';
  }

  @override
  String get reparseConfirmRest =>
      'Alt andet i dine danse forbliver, som det er.';

  @override
  String get reparseNothingChangedSnack => 'Intet blev ændret.';

  @override
  String reparseHeadingsSnack(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString linjer blev til overskrifter.',
      one: '1 linje blev til en overskrift.',
    );
    return '$_temp0';
  }

  @override
  String get reparseChangesFailed =>
      'Kunne ikke foretage ændringerne. Prøv igen.';

  @override
  String get reparseEmptyTitle => 'Intet at opgradere';

  @override
  String get reparseEmptyBody =>
      'Ingen af dine ukendte figurer fra importer kan genkendes som en kendt bevægelse lige nu. Tjek igen efter en opdatering af appen, eller når du har tilføjet en regel for en lignende linje.';

  @override
  String get reparseErrorTitle => 'Kunne ikke tjekke dine figurer';

  @override
  String get reparseErrorBody =>
      'Kunne ikke gennemsøge din samling. Intet blev ændret. Prøv igen.';

  @override
  String customFieldsDeleteInUse(String label, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danse',
      one: '1 dans',
    );
    return 'Kan ikke slette „$label“: bruges stadig af $_temp0. Fjern værdien fra alle danse først.';
  }

  @override
  String customFieldsDeleteFailed(String label) {
    return 'Kunne ikke slette „$label“. Prøv igen.';
  }

  @override
  String customFieldsKeyDuplicate(String key) {
    return 'Et felt med nøglen „$key“ findes allerede. Nøglen blev ikke ændret.';
  }

  @override
  String customFieldsKeyDuplicateNew(String key) {
    return 'Et felt med nøglen „$key“ findes allerede. Det nye felt blev ikke oprettet.';
  }

  @override
  String get customFieldsTitle => 'Brugerdefinerede felter';

  @override
  String get customFieldsNewField => 'Nyt felt';

  @override
  String get customFieldsLoadError =>
      'Kunne ikke indlæse brugerdefinerede felter. Intet blev ændret. Prøv igen.';

  @override
  String get customFieldsEmptyTitle => 'Ingen brugerdefinerede felter endnu';

  @override
  String get customFieldsEmptyBody => 'Vælg Nyt felt for at tilføje et.';

  @override
  String get customFieldsFlagInList => 'I liste';

  @override
  String get customFieldsSearchable => 'Søgbar';

  @override
  String get customFieldsTypeText => 'Tekst';

  @override
  String get customFieldsTypeNumber => 'Tal';

  @override
  String get customFieldsTypeBoolean => 'Ja/nej';

  @override
  String get customFieldsTypeChoice => 'Valg';

  @override
  String get customFieldsValidatorMinChoice => 'Tilføj mindst ét valg';

  @override
  String customFieldsRemoveValueError(String value) {
    return 'Kan ikke fjerne „$value“: det er angivet på mindst én dans.';
  }

  @override
  String get customFieldsEditorNewTitle => 'Nyt brugerdefineret felt';

  @override
  String get customFieldsEditorEditTitle => 'Rediger brugerdefineret felt';

  @override
  String get customFieldsLabelLabel => 'Etiket';

  @override
  String get customFieldsLabelRequired => 'Etiket er påkrævet';

  @override
  String get customFieldsKeyLabel => 'Nøgle';

  @override
  String get customFieldsKeyHelper =>
      'Et kort ID til dette felt. Kun bogstaver, cifre og understregningstegn; skal starte med et bogstav eller et understregningstegn. Kan ikke ændres, når feltet bruges på danse.';

  @override
  String get customFieldsKeyLocked => 'Nøglen er låst – feltet bruges på danse';

  @override
  String get customFieldsKeyRequired => 'Nøgle er påkrævet';

  @override
  String get customFieldsKeyInvalid =>
      'Nøglen skal starte med et bogstav eller et understregningstegn og kun indeholde bogstaver, cifre og understregningstegn';

  @override
  String get customFieldsSaveFailed =>
      'Kunne ikke gemme feltet. Tjek dets nøgle og valgmuligheder, og prøv igen.';

  @override
  String get customFieldsTypeFieldLabel => 'Type';

  @override
  String get customFieldsTypeLocked =>
      'Typen er låst – feltet har værdier på danse';

  @override
  String get customFieldsShowInList => 'Vis i liste';

  @override
  String get customFieldsShowInListSubtitle =>
      'Vis dette felts værdi i danselisten';

  @override
  String get customFieldsSearchableSubtitle =>
      'Vis dette felt i panelet Filtre, og lad søgefeltet finde dets værdier';

  @override
  String get customFieldsSearchableSubtitleYesNo =>
      'Vis dette felt i panelet Filtre';

  @override
  String get customFieldsChoicesLabel => 'Valgmuligheder';

  @override
  String get customFieldsChoiceInUseTooltip => 'I brug – kan ikke fjernes';

  @override
  String get customFieldsNewChoiceHint => 'Nyt valg…';

  @override
  String get customFieldsAddChoiceTooltip => 'Tilføj valg';

  @override
  String get customFieldsChoiceDuplicate => 'Den mulighed findes allerede.';

  @override
  String get customFieldsChoiceEmpty => 'Indtast en mulighed.';

  @override
  String customFieldsAddOptionTooltip(String label) {
    return 'Tilføj en mulighed til $label';
  }

  @override
  String customFieldsAddOptionTitle(String label) {
    return 'Tilføj en mulighed til $label';
  }

  @override
  String get customFieldsShareable => 'Inkludér ved deling';

  @override
  String get customFieldsShareableSubtitle =>
      'Dette felts værdier følger med din samling, når du deler den; sikkerhedskopier indeholder dem altid';

  @override
  String get customFieldsSharingNoticeTitle =>
      'Brugerdefinerede felter følger med din samling';

  @override
  String get customFieldsSharingNoticeBody =>
      'Indholdet af alle brugerdefinerede felter, du opretter, inkluderes i dine sikkerhedskopier. Når du deler din samling, skal du slå „Inkludér ved deling“ fra i feltets indstillinger for at holde feltet privat.';

  @override
  String get customFieldsSharingNoticeOk => 'Forstået';

  @override
  String dialectEditorTitle(String name) {
    return 'Rediger $name';
  }

  @override
  String get dialectEditorSectionRoleTerms => 'Rolletermer';

  @override
  String get dialectEditorSectionMoveSubs => 'Bevægelseserstatninger';

  @override
  String get dialectEditorSectionDancerSubs => 'Danser-erstatninger';

  @override
  String get dialectEditorSectionDiscouraged => 'Frarådede termer';

  @override
  String get dialectEditorSectionPreview => 'Forhåndsvisning';

  @override
  String get dialectEditorRole1 => 'Rolle 1';

  @override
  String get dialectEditorRole2 => 'Rolle 2';

  @override
  String get dialectEditorRolesHelp =>
      'Lad en rolle stå tom for at bruge den kanoniske term. Flertal udledes, når det er udeladt.';

  @override
  String get dialectEditorSingular => 'Ental';

  @override
  String get dialectEditorPlural => 'Flertal';

  @override
  String get dialectEditorMoveSubHint => 'erstatning (brug %S til håndretning)';

  @override
  String get dialectEditorAddMove => 'Tilføj en bevægelse…';

  @override
  String get dialectEditorDancerSubHint => 'erstatning';

  @override
  String get dialectEditorAddDancerTerm => 'Tilføj en danserterm…';

  @override
  String get dialectEditorDiscouragedHelp =>
      'Termer, som danseeditoren markerer (gennemstreget) – blokeres aldrig.';

  @override
  String get dialectEditorDiscouragedEmpty => 'Ingen frarådede termer.';

  @override
  String get dialectEditorAddTermLabel => 'Tilføj en term';

  @override
  String get dialectEditorAddTermTooltip => 'Tilføj term';

  @override
  String get dialectEditorRestoreDefaults => 'Gendan standarder';

  @override
  String get dialectEditorDiscouragedResetTitle =>
      'Gendan de frarådede standardtermer?';

  @override
  String get dialectEditorDiscouragedResetBody =>
      'Dette erstatter dine nuværende frarådede termer med standarderne.';

  @override
  String get dialectEditorExitTitle => 'Gem ændringer?';

  @override
  String get dialectEditorExitBody =>
      'Du har ændringer i denne dialekt, der ikke er gemt.';

  @override
  String get dialectEditorSaveAndExit => 'Gem og afslut';

  @override
  String get dialectEditorExitWithoutSaving => 'Afslut uden at gemme';

  @override
  String get dialectEditorPreviewHelp =>
      'Eksempelfigurer renderet med denne dialekt. Opdateres, når du redigerer.';

  @override
  String get recentlyDeletedTitle => 'For nylig slettet';

  @override
  String get recentlyDeletedLoadError =>
      'Dine for nylig slettede elementer kunne ikke indlæses. Intet er blevet fjernet. Prøv igen.';

  @override
  String get recentlyDeletedDeleteTitle => 'Slet permanent?';

  @override
  String recentlyDeletedDeleteBody(String title) {
    return '„$title“ slettes nu.';
  }

  @override
  String get recentlyDeletedDeleteConfirm => 'Slet permanent';

  @override
  String recentlyDeletedDeletedSnack(String title) {
    return '„$title“ slettet permanent.';
  }

  @override
  String recentlyDeletedDeletedSyncedSnack(String title) {
    return '„$title“ slettet permanent. En lille sletningspost gemmes, så dine andre enheder også sletter det.';
  }

  @override
  String get recentlyDeletedRestore => 'Gendan';

  @override
  String get recentlyDeletedPurgeKept => 'Bevares, indtil du sletter det';

  @override
  String recentlyDeletedPurgeCountdown(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days dage',
      one: '1 dag',
    );
    return 'Slettes automatisk om $_temp0';
  }

  @override
  String get recentlyDeletedPurgeScheduled => 'Planlagt til sletning';

  @override
  String get recentlyDeletedLoadingDances =>
      'Indlæser for nylig slettede danse';

  @override
  String get recentlyDeletedLoadingPrograms =>
      'Indlæser for nylig slettede programmer';

  @override
  String get recentlyDeletedEmptyDancesKept =>
      'Ingen danse er slettet for nylig. Slettede danse bevares her, indtil du fjerner dem.';

  @override
  String recentlyDeletedKeptDays(int days) {
    return 'Bevares i $days dage';
  }

  @override
  String recentlyDeletedKeptDaysAllDevices(int days) {
    return 'Bevares i $days dage på alle dine enheder';
  }

  @override
  String get recentlyDeletedKeptUntilRemoved =>
      'Bevares, indtil du fjerner dem';

  @override
  String get recentlyDeletedChangeRetention => 'Rediger varigheden';

  @override
  String get recentlyDeletedEmptyTitle => 'Intet slettet';

  @override
  String recentlyDeletedEmptyDancesRetention(int days) {
    return 'Ingen danse er slettet for nylig. Slettede danse vises her i $days dage, inden de fjernes.';
  }

  @override
  String get recentlyDeletedEmptyProgramsKept =>
      'Ingen programmer er slettet for nylig. Slettede programmer bevares her, indtil du fjerner dem.';

  @override
  String recentlyDeletedEmptyProgramsRetention(int days) {
    return 'Ingen programmer er slettet for nylig. Slettede programmer vises her i $days dage, inden de fjernes.';
  }

  @override
  String recentlyDeletedRestoredDance(String title) {
    return '„$title“ gendannet til din samling.';
  }

  @override
  String recentlyDeletedRestoredProgram(String title) {
    return '„$title“ gendannet.';
  }

  @override
  String get venueNew => 'Nyt spillested';

  @override
  String get venueLoadError =>
      'Kunne ikke indlæse spillesteder. Intet blev ændret. Prøv igen.';

  @override
  String get venueManagerTitle => 'Spillesteder';

  @override
  String get venueManagerSearchHint => 'Søg spillesteder…';

  @override
  String get venueManagerClearSearchTooltip => 'Ryd søgning';

  @override
  String get venueManagerEmptyBody =>
      'Tilføj et her, eller fra et program når genanvendelige spillesteder er aktiveret.';

  @override
  String get venueManagerEmptyTitle => 'Ingen spillesteder endnu';

  @override
  String get venueManagerNoMatches => 'Ingen spillesteder matcher din søgning.';

  @override
  String get venueLinkOfferTitle => 'Knyt tidligere programmer?';

  @override
  String get venueLinkOfferBody =>
      'Nogle programmer har et spillested skrevet som tekst, der matcher en spillestedspost. Når du knytter dem, tæller callinghistorikken dem som ét spillested. Den skrevne tekst bevares.';

  @override
  String venueLinkOfferRow(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programmer',
      one: '1 program',
    );
    return '„$name“: $_temp0';
  }

  @override
  String get venueLinkOfferConfirm => 'Knyt';

  @override
  String get venueLinkOfferDecline => 'Ikke nu';

  @override
  String venueLinkOfferDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programmer knyttet.',
      one: '1 program knyttet.',
    );
    return '$_temp0';
  }

  @override
  String venueManagerDeleteBlocked(String name) {
    return 'Kan ikke slette „$name“, mens det stadig er knyttet til et program. Skift eller fjern spillestedet på disse programmer først.';
  }

  @override
  String venueManagerDeleteTooltip(String name) {
    return 'Slet $name';
  }

  @override
  String get venueEditTitle => 'Rediger spillested';

  @override
  String get venueEditorSaveError =>
      'Kunne ikke gemme spillestedet. Dine ændringer er der stadig. Prøv igen.';

  @override
  String get venueEditorSharedNote =>
      'Et spillested deles på tværs af alle programmer afholdt her, så redigering af dets adresse, kontakter eller tidsplan opdaterer alle disse programmer på én gang.';

  @override
  String get venueEditorPartialSyncHint =>
      'Dette spillesteds adresse- og kontaktfelter nedenfor bliver på denne enhed – Enhedssynkronisering overfører dem ikke til dine andre enheder, så de kan være tomme der. Feltet Noter synkroniseres, så undgå at skrive kontaktoplysninger der, hvis du hellere vil holde dem private for denne enhed.';

  @override
  String get venueEditorNameLabel => 'Navn';

  @override
  String get venueEditorNameRequired => 'Navn er påkrævet';

  @override
  String get venueEditorWebsiteLabel => 'Hjemmeside';

  @override
  String get venueEditorSponsorLabel => 'Sponsor / værtsorganisation';

  @override
  String get venueEditorAddressSection => 'Adresse';

  @override
  String get venueEditorAddress1Label => 'Adresselinje 1';

  @override
  String get venueEditorAddress2Label => 'Adresselinje 2';

  @override
  String get venueEditorCityLabel => 'By';

  @override
  String get venueEditorStateLabel => 'Stat / provins';

  @override
  String get venueEditorCountryLabel => 'Land';

  @override
  String get venueEditorPostalLabel => 'Postnummer';

  @override
  String get venueEditorPlus4Label => 'ZIP+4';

  @override
  String get venueEditorScheduleSection => 'Tidsplan';

  @override
  String get venueEditorEventNameLabel => 'Begivenhedsnavn';

  @override
  String get venueEditorTimeLabel => 'Tidspunkt';

  @override
  String get venueEditorScheduleLabel => 'Tidsplan (f.eks. „2. lørdage“)';

  @override
  String get venueEditorPriceLabel => 'Pris';

  @override
  String get venueEditorContactsSection => 'Kontakter';

  @override
  String get venueEditorContact1NameLabel => 'Kontaktperson 1 navn';

  @override
  String get venueEditorContact1PhoneLabel => 'Kontaktperson 1 telefon';

  @override
  String get venueEditorContact1EmailLabel => 'Kontaktperson 1 e-mail';

  @override
  String get venueEditorContact2NameLabel => 'Kontaktperson 2 navn';

  @override
  String get venueEditorContact2PhoneLabel => 'Kontaktperson 2 telefon';

  @override
  String get venueEditorContact2EmailLabel => 'Kontaktperson 2 e-mail';

  @override
  String get venueEditorNotesSection => 'Noter';

  @override
  String get venuePickerLoading => 'Indlæser spillesteder…';

  @override
  String get venuePickerUnlinkTooltip => 'Frigør spillested';

  @override
  String get venuePickerUnresolvedTitle => 'Tilknyttet spillested ikke fundet';

  @override
  String get venuePickerUnresolvedSubtitle => 'Det kan være blevet slettet.';

  @override
  String get venuePickerClearLinkTooltip => 'Ryd tilknytning';

  @override
  String get venuePickerSearchHint => 'Søg eller tilføj et spillested…';

  @override
  String get venuePickerChangeHint => 'Skift spillested…';

  @override
  String venuePickerCreateOption(String name) {
    return 'Tilføj nyt spillested „$name“';
  }

  @override
  String get danceReimport => 'Genimportér koreografi';

  @override
  String get danceReimportJson => 'Caller\'s Compendium JSON';

  @override
  String get danceReimportLinkOrId => 'Link eller id';

  @override
  String get danceReimportNoResults =>
      'Ingen matchende danse blev fundet. Prøv et link eller id, vælg en anden kilde, eller prøv igen senere.';

  @override
  String get danceReimportFiguresUnavailable =>
      'Kilden leverede ikke denne dans\' figurer, så den kan ikke opdatere din koreografi. Din dans blev ikke ændret.';

  @override
  String get danceReimportChooseResult =>
      'Vælg den dans, der skal genimporteres';

  @override
  String get danceReimportProgramArchive =>
      'Denne fil indeholder et program og kan ikke bruges til at genimportere én dans.';

  @override
  String get danceReimportInvalidJson =>
      'Vælg en gyldig fil, der indeholder præcis én dans.';

  @override
  String get danceReimportSourceFailed =>
      'Kunne ikke indlæse en dans fra den kilde. Din dans blev ikke ændret. Prøv igen.';

  @override
  String get danceReimportApplyFailed =>
      'Dansen kunne ikke opdateres fra den kilde. Din dans blev ikke ændret. Prøv igen.';

  @override
  String get danceReimported => 'Koreografien blev opdateret.';

  @override
  String get danceReimportTargetMissing =>
      'Denne dans blev slettet, før den kunne opdateres.';

  @override
  String get danceReimportTargetChanged =>
      'Denne dans blev ændret, før den kunne opdateres. Gennemgå den, og prøv igen.';

  @override
  String danceReimportFormChangeNotice(String dropped, String form) {
    String _temp0 = intl.Intl.selectLogic(dropped, {
      'both':
          'Import ændrer dansens danseform til $form, så dens Barnes-henvisning og dens markering Starter improper fjernes.',
      'barnes':
          'Import ændrer dansens danseform til $form, så dens Barnes-henvisning fjernes.',
      'improper':
          'Import ændrer dansens danseform til $form, så dens markering Starter improper fjernes.',
      'other': 'Import ændrer dansens danseform til $form.',
    });
    return '$_temp0';
  }

  @override
  String get danceReimportFormChangeTempoNotice => 'Dens tempo fjernes.';

  @override
  String get danceReimportFormChangeBeatsPerBarNotice =>
      'Antallet af taktslag pr. takt, den tælles i, fjernes.';

  @override
  String get publishedCollectionsTitle => 'Udgivne samlinger';

  @override
  String get importSourceLabelPublishedCollection => 'en udgiven samling';

  @override
  String get publishedCollectionsDescription =>
      'Importér signerede, uforanderlige dansesamlinger fra Compendium Analect.';

  @override
  String get publishedCollectionsLoading => 'Indlæser udgivne samlinger…';

  @override
  String get publishedCollectionsUnavailable =>
      'Udgivne samlinger er midlertidigt utilgængelige.';

  @override
  String get publishedCollectionsUnverified =>
      'Kunne ikke verificere de udgivne samlinger, så intet blev indlæst. Opdater appen, hvis det bliver ved.';

  @override
  String get publishedCollectionsOffline =>
      'Kunne ikke nå de udgivne samlinger. Tjek din forbindelse, og prøv igen.';

  @override
  String get publishedCollectionsNeedsNewerApp =>
      'Disse udgivne samlinger kræver en nyere appversion. Opdater appen for at se dem.';

  @override
  String get publishedCollectionImport => 'Importér samling';

  @override
  String get publishedCollectionUnsupported =>
      'Denne samling kræver en nyere appversion.';

  @override
  String get publishedCollectionNoCoveredFields => 'ingen';

  @override
  String publishedCollectionSummary(int count, String version) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danse',
      one: '$count dans',
    );
    return '$_temp0 · version $version';
  }

  @override
  String publishedCollectionRightsLine(String label, String value) {
    return '$label: $value';
  }

  @override
  String get publishedCollectionLicenseLabel => 'Licens';

  @override
  String get licenseNone => 'Ingen licens';

  @override
  String get publishedCollectionGrantorLabel => 'Tilladelse fra';

  @override
  String get publishedCollectionHolderLabel => 'Givet til';

  @override
  String get publishedCollectionBasisLabel => 'Grundlag';

  @override
  String get publishedCollectionCoversLabel => 'Omfatter';

  @override
  String get publishedCollectionNotImported => 'Endnu ikke i dit bibliotek';

  @override
  String publishedCollectionInLibrary(int held, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$held af $total danse i dit bibliotek',
      one: '$held af $total dans i dit bibliotek',
    );
    return '$_temp0';
  }

  @override
  String publishedCollectionUpdateAvailable(String version) {
    return 'Opdatering tilgængelig: Du har version $version';
  }

  @override
  String publishedCollectionNewerImported(String version) {
    return 'Du har allerede en nyere version ($version), så denne kan ikke importeres';
  }

  @override
  String get dialectEditorSectionMoveWordings =>
      'Skabeloner til bevægelsesformulering';

  @override
  String get dialectEditorMoveWordingsHelp =>
      'Valgfrie skabeloner kun til visning erstatter en bevægelses normale sætning. Kanonisk tekst og søgning ændres ikke.';

  @override
  String get dialectEditorMoveWordingsConditionalHelp =>
      'Betingede bevægelsesskabeloner vælges ud fra figurens parametre. Udfyld alle viste pladsholdere; ufærdige betingede skabeloner ignoreres.';

  @override
  String dialectEditorMoveWordingsForceHelp(String example) {
    return 'Nogle pladsholdere udelades, når de ikke tilføjer noget, f.eks. hånden i en chain, når rollen allerede angiver den. Sæt et ! foran en pladsholder, som $example, for altid at vise den.';
  }

  @override
  String dialectEditorMoveWordingsConditionalLabel(String move) {
    return '$move (betinget)';
  }

  @override
  String get dialectEditorMoveWordingBranchInOnly => 'Kun ind';

  @override
  String get dialectEditorMoveWordingBranchOutOnly => 'Kun ud';

  @override
  String get dialectEditorMoveWordingBranchInAndOut => 'Ind og ud';

  @override
  String get dialectEditorMoveWordingBranchNeither => 'Ingen af delene';

  @override
  String get dialectEditorMoveWordingBranchOrdinary => 'Almindelig';

  @override
  String get dialectEditorMoveWordingBranchSingleFile => 'Enkelt række';

  @override
  String get dialectEditorAddMoveWording =>
      'Tilføj en skabelon til bevægelsesformulering…';

  @override
  String get dialectEditorMoveWordingLabel => 'Visningsskabelon';

  @override
  String dialectEditorMoveWordingSlots(String slots) {
    return 'Tilgængelige pladsholdere: $slots';
  }

  @override
  String get dialectEditorMoveWordingInvalid =>
      'Denne skabelon er ugyldig, så den normale formulering bruges.';

  @override
  String dialectEditorMoveWordingSaveError(String figures) {
    return 'Ret ugyldige skabeloner for bevægelsesformuleringer, før du gemmer: $figures';
  }

  @override
  String dialectEditorMoveWordingUnknownSlots(String slots) {
    return 'Ukendte pladsholdere er tomme: $slots';
  }

  @override
  String dialectEditorMoveWordingMissingSlots(String slots) {
    return 'Denne skabelon udelader tilgængelige pladsholdere: $slots';
  }

  @override
  String get dialectEditorUserFigureGone =>
      'En af dine figurer, ikke på denne enhed';

  @override
  String get dialectEditorUserFigureNameHint =>
      'Det, denne dialekt kalder din figur';

  @override
  String get dialectEditorUserFigureNameSide =>
      'Din figur har ingen side, som %S kan udfylde, så den beholder sit eget navn.';

  @override
  String dialectEditorUserFigureWordingUnknownSlots(String slots) {
    return 'Din figur har ingen $slots, så den læses med sin egen formulering, indtil du fjerner dem.';
  }

  @override
  String dialectEditorMoveWordingOptionalSlots(String slots) {
    return 'Denne skabelon udelader valgfrie pladsholdere: $slots';
  }

  @override
  String dialectEditorMoveWordingPreview(String preview) {
    return 'Forhåndsvisning: $preview';
  }

  @override
  String get gerundWordingHelp =>
      '“Efter en anden figur” er sådan en figur læses, når den fortæller, hvordan en anden danses, for eksempel “ones lead up, neighbor turning single”.';

  @override
  String gerundWordingLine(String line) {
    return 'Efter en anden figur: $line';
  }

  @override
  String get gerundWordingOpen => 'Formulér den selv';

  @override
  String get gerundWordingLabel => 'Efter en anden figur';

  @override
  String get gerundWordingRemove => 'Brug appens formulering';

  @override
  String gerundWordingOf(String move) {
    return '$move, efter en anden figur';
  }

  @override
  String get dialectEditorMoveWordingsReset =>
      'Nulstil skabeloner til bevægelsesformulering';

  @override
  String get dialectEditorMoveWordingsResetTitle =>
      'Nulstil skabeloner til bevægelsesformulering?';

  @override
  String get dialectEditorMoveWordingsResetBody =>
      'Dette fjerner alle dine tilpassede skabeloner til bevægelsesformuleringer.';

  @override
  String get dialectEditorMoveWordingConfirmTitle =>
      'Gem ufuldstændige formuleringsskabeloner?';

  @override
  String dialectEditorMoveWordingConfirmBody(String figures) {
    return 'Disse skabeloner udelader tilgængelige pladsholdere og kan skjule figurdetaljer:\n$figures\n\nGem alligevel?';
  }

  @override
  String get settingsExperimentalShowCustomFiguresTitle => 'Egne figurer';

  @override
  String get settingsExperimentalShowCustomFiguresSubtitle =>
      'Lader dig tilføje og redigere dine egne figurer, og tilbyder dem, når du redigerer en dans. Ordlisten er ikke nødvendig. Slår du det fra, skjules de, men de slettes ikke.';

  @override
  String get settingsExperimentalCustomFiguresManageTitle => 'Egne figurer';

  @override
  String get settingsExperimentalCustomFiguresManageSubtitle =>
      'Tilføj, rediger og slet dine egne figurer.';

  @override
  String get customFiguresTitle => 'Egne figurer';

  @override
  String get customFiguresEmpty =>
      'Du har ikke lavet nogen egne figurer endnu. Vælg + for at tilføje en.';

  @override
  String get customFiguresEmptyTitle => 'Ingen egne figurer endnu';

  @override
  String get glossaryAddCustomFigure => 'Tilføj din figur';

  @override
  String get customFiguresNewFigure => 'Tilføj din figur';

  @override
  String get glossaryCustomMarker => 'Egen';

  @override
  String get glossaryCustomNeedsRepair => 'Skal repareres';

  @override
  String get glossaryCustomNeedsRepairBody =>
      'Denne figur kan ikke bruges, som den er: en af dens figurer eller parametre er ikke længere gyldig. Rediger den for at reparere den.';

  @override
  String get glossaryCustomRenameNeeded => 'Skal omdøbes';

  @override
  String get glossaryCustomRenameNeededBody =>
      'En anden figur eller kortform har allerede dette navn. Omdøb denne, så de to kan skelnes fra hinanden.';

  @override
  String get glossaryCustomUnsupported => 'Nyere version';

  @override
  String get glossaryCustomUnsupportedBody =>
      'Denne post blev oprettet med en nyere version af appen. Opdater appen på denne enhed for at redigere eller bruge den.';

  @override
  String glossaryCustomExpandsTo(int beats) {
    return 'Udvides til ($beats taktslag)';
  }

  @override
  String get glossaryCustomGone => 'Denne figur er blevet slettet.';

  @override
  String glossaryCustomDeleteTitle(String name) {
    return 'Slet „$name“?';
  }

  @override
  String get glossaryCustomDeleteBody =>
      'Den fjernes fra din ordliste. Danse, du allerede har gemt med den, beholder deres figurer.';

  @override
  String get glossaryNotes => 'Dine noter';

  @override
  String get glossaryNotesEmpty => 'Ingen noter endnu.';

  @override
  String get glossaryNotesAdd => 'Tilføj noter';

  @override
  String get glossaryNotesEdit => 'Rediger noter';

  @override
  String get glossaryNotesEditTitle => 'Dine noter';

  @override
  String get glossaryNotesHint =>
      'Hvordan du caller den, hvad du skal holde øje med…';

  @override
  String get glossaryNotesTooLong =>
      'Dine noter er for lange til at blive gemt. Gør dem kortere, og prøv igen.';

  @override
  String get glossaryOverBudget =>
      'Din ordliste har nået sin størrelsesgrænse, så det kunne ikke gemmes. Skab plads ved at slette eller forkorte andre figurer eller noter, og prøv igen.';

  @override
  String get compoundEditorTitleNew => 'Tilføj din figur';

  @override
  String get compoundEditorTitleEdit => 'Rediger figur';

  @override
  String get compoundEditorName => 'Navn';

  @override
  String get compoundEditorDefinition => 'Definition';

  @override
  String get compoundEditorDefinitionHelper =>
      'Én sætning, der vises i ordlisten.';

  @override
  String get compoundEditorDescription => 'Flere detaljer';

  @override
  String get compoundEditorKeywords => 'Andre navne';

  @override
  String get compoundEditorKeywordsHelper =>
      'Valgfrit. Adskil dem med kommaer.';

  @override
  String get compoundEditorNotes => 'Noter';

  @override
  String get compoundEditorOptional => 'Valgfrit.';

  @override
  String get compoundEditorFieldRequired => 'Påkrævet';

  @override
  String get compoundEditorRequired => 'Giv figuren et navn og en definition.';

  @override
  String get compoundEditorParams => 'Parametre';

  @override
  String get compoundEditorParamsHelp =>
      'Det, du vælger, hver gang du bruger figuren, f.eks. hvem og hvilken hånd.';

  @override
  String get compoundEditorParamName => 'Parameternavn';

  @override
  String get compoundEditorParamKind => 'Type';

  @override
  String get compoundEditorAddParam => 'Tilføj parameter';

  @override
  String get compoundEditorRemoveParam => 'Fjern parameter';

  @override
  String get compoundEditorParamNames =>
      'Giv hver parameter et forskelligt navn.';

  @override
  String get compoundEditorFigures => 'Figurer';

  @override
  String get compoundEditorFiguresHelp =>
      'De figurer, den bliver til, når du gemmer en dans, i rækkefølge.';

  @override
  String get compoundEditorBindings => 'Udfyldes af parametre';

  @override
  String get compoundEditorBindingsHelp =>
      'Vælg for hver figur, hvilke indstillinger der kommer fra en parameter. De øvrige forbliver, som du har sat dem.';

  @override
  String compoundEditorFigureN(int number, String figure) {
    return 'Figur $number: $figure';
  }

  @override
  String get compoundBindingFixed => 'Som angivet i figuren';

  @override
  String compoundBindingOpposite(String param) {
    return 'Det modsatte af $param';
  }

  @override
  String compoundBindingUnavailable(String option, String reason) {
    return '$option (ikke tilgængelig: $reason)';
  }

  @override
  String get compoundBindingNoName => 'den har endnu ikke et navn';

  @override
  String compoundBindingWrongKind(String paramKind, String slotKind) {
    return 'den er af typen $paramKind; denne indstilling er af typen $slotKind';
  }

  @override
  String get compoundBindingNoOpposite => 'denne type har ikke noget modsat';

  @override
  String get compoundBindingNoSharedValues =>
      'ingen værdi passer til alle de indstillinger, den udfylder';

  @override
  String compoundEditorNameTaken(String name) {
    return '„$name“ er allerede navnet på en figur eller kortform. Vælg et andet navn.';
  }

  @override
  String compoundEditorNameTakenHidden(String name) {
    return '„$name“ er allerede navnet på en af dine egne figurer. De vises i ordlisten, mens Egne figurer er slået til. Vælg et andet navn.';
  }

  @override
  String compoundEditorNameTakenHiddenTerm(String name) {
    return '„$name“ er allerede navnet på et af dine egne begreber. De vises i ordlisten, mens Vis ordliste er slået til. Vælg et andet navn.';
  }

  @override
  String get compoundEditorNoFigures => 'Tilføj mindst én figur.';

  @override
  String compoundEditorEmptyDomain(String param) {
    return 'Ingen værdi af $param passer til alle de indstillinger, den udfylder.';
  }

  @override
  String get compoundEditorTooLarge =>
      'Denne figur har flere figurer eller parametre, end den kan rumme.';

  @override
  String get compoundEditorBindingInvalid =>
      'En figurs indstilling udfyldes af en parameter, som ikke længere passer til den. Tjek „Udfyldes af parametre“.';

  @override
  String get compoundEditorInvalidFigures =>
      'En af figurerne er endnu ikke fuldstændig eller gyldig.';

  @override
  String compoundEditorOtherFormFigures(
    int count,
    String figureForm,
    String entryForm,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count figurer er',
      one: '1 figur er',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'dem',
      one: 'den',
    );
    return '$_temp0 fra $figureForm, ikke $entryForm. Skift dansetypen tilbage, eller fjern $_temp1.';
  }

  @override
  String get compoundEditorTooLong => 'Et af felterne er for langt.';

  @override
  String get compoundEditorUnusedTitle => 'Nogle parametre bruges ikke';

  @override
  String compoundEditorUnusedBody(String params) {
    return '$params udfylder ingen af figurernes indstillinger, så et valg ændrer ingenting.';
  }

  @override
  String get compoundEditorUnusedBack => 'Tilbage til editoren';

  @override
  String get compoundEditorUnusedSave => 'Gem alligevel';

  @override
  String get glossaryEntryKindHeading => 'Hvad det er';

  @override
  String get glossaryEntryKindHelp =>
      'En kombination bliver til indbyggede figurer, når en dans gemmes. En ny figur forbliver én figur med din egen formulering. Et begreb er et ord, du selv definerer, uden figur; du kan give det en senere.';

  @override
  String get glossaryEntryKindHelpFiguresOnly =>
      'En kombination bliver til indbyggede figurer, når en dans gemmes. En ny figur forbliver én figur med din egen formulering.';

  @override
  String get glossaryEntryKindCombination => 'Kombination';

  @override
  String get glossaryEntryKindNewFigure => 'Ny figur';

  @override
  String get glossaryEntryKindTerm => 'Begreb';

  @override
  String get glossaryAddTerm => 'Tilføj et begreb';

  @override
  String get glossaryTermTitleNew => 'Nyt begreb';

  @override
  String get glossaryTermMakeFigure => 'Gør det til en figur';

  @override
  String get glossaryTermMakeFigureTitle => 'Gør det til en figur';

  @override
  String get glossaryEntryFormLabel => 'Danseform';

  @override
  String get glossaryEntryFormHelper => 'Den slags dans, den er beregnet til.';

  @override
  String get userFigureEditorParamNames =>
      'Start hvert parameternavn med et bogstav, brug kun bogstaver, tal og _, og giv hver et forskelligt navn. Et navn kan ikke være move, beats, text, en rolle, en anden parameters modsætning, f.eks. otherHand, eller et ord, som betingelser bygges af: if, then, else, not, and, or, is.';

  @override
  String userFigureEditorChoiceLabel(int number) {
    return 'Valgmulighed $number';
  }

  @override
  String get userFigureEditorAddChoice => 'Tilføj valgmulighed';

  @override
  String get userFigureEditorRemoveChoice => 'Fjern valgmulighed';

  @override
  String get userFigureEditorDefault => 'Standard';

  @override
  String get userFigureEditorNoDefault => 'Ingen standard';

  @override
  String get userFigureEditorFlagOff => 'Fra';

  @override
  String get userFigureEditorFlagLabel => 'Formulering, når slået til';

  @override
  String get userFigureEditorFlagLabelHelper =>
      'Vises i formuleringen, når dette er slået til, f.eks. „med et flourish“.';

  @override
  String get userFigureEditorWording => 'Formulering';

  @override
  String userFigureEditorWordingHelp(String example) {
    return 'Sådan lyder figuren i en dans. Sæt en parameter i krøllede parenteser, som $example; en del i firkantede parenteser udelades, når dens parametre er tomme.';
  }

  @override
  String userFigureEditorWordingSlots(String slots) {
    return 'Du kan bruge: $slots';
  }

  @override
  String get userFigureEditorDefaultBeats => 'Standardtaktslag';

  @override
  String get userFigureEditorDefaultBeatsHelper =>
      'En dans kan ændre dem, hver gang den bruger figuren.';

  @override
  String userFigureEditorPreview(String text) {
    return 'Lyder: $text';
  }

  @override
  String get userFigureEditorPreviewUnavailable =>
      'Gør formuleringen færdig for at se, hvordan den lyder.';

  @override
  String get userFigureEditorBadWording =>
      'Formuleringen er ikke færdig: tjek dens krøllede og firkantede parenteser.';

  @override
  String userFigureEditorUnknownSlot(String slot) {
    return 'Formuleringen bruger $slot, som ikke er en af figurens parametre.';
  }

  @override
  String userFigureEditorBadChoices(String param) {
    return 'Giv $param mindst én valgmulighed, hver med et forskelligt navn.';
  }

  @override
  String get userFigureEditorBadBeats =>
      'Standardtaktslag skal være fra 0 til 64.';

  @override
  String userFigureEditorUnusedBody(String params) {
    return 'Ikke i formuleringen, så et valg ændrer ingenting: $params.';
  }

  @override
  String get glossaryCustomWording => 'Formulering';

  @override
  String get glossaryCustomExample => 'Eksempel';

  @override
  String glossaryCustomDeleteTrash(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count danse under „For nylig slettet“ bruger den og beholder de linjer, de sidst gemte.',
      one:
          '1 dans under „For nylig slettet“ bruger den og beholder den linje, den sidst gemte.',
    );
    return '$_temp0';
  }

  @override
  String get glossaryCustomDeleteDefaults =>
      'Dine standardfigurer i Indstillinger bruger den og beholder dens nuværende formulering som almindelig tekst.';

  @override
  String glossaryCustomDeleteShorthands(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Dine $count kortformer for den bliver, og når du skriver dem, læses de som almindelige linjer.',
      one:
          'Din kortform for den bliver, og når du skriver den, læses den som en almindelig linje.',
    );
    return '$_temp0';
  }

  @override
  String glossaryCustomDeleteUses(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count danse bruger den. Den fjernes fra din ordliste, og dansene beholder deres nuværende formulering som almindelig tekst.',
      one:
          '1 dans bruger den. Den fjernes fra din ordliste, og dansen beholder sin nuværende formulering som almindelig tekst.',
      zero:
          'Ingen dans i din samling bruger den. Den fjernes fra din ordliste.',
    );
    return '$_temp0';
  }

  @override
  String get danceEditorUserFigureUnavailable =>
      'Din figur er ikke tilgængelig, så denne række beholder den formulering, den har.';

  @override
  String get compoundEditorDiscardBody =>
      'Du har ugemte ændringer i denne figur.';

  @override
  String compoundParamWithKind(String param, String kind) {
    return '$param ($kind)';
  }

  @override
  String get compoundParamKindDancers => 'dansere';

  @override
  String get compoundParamKindDancerList => 'liste over dansere';

  @override
  String get compoundParamKindDancerPair => 'par af dansere';

  @override
  String get compoundParamKindHand => 'hånd';

  @override
  String get compoundParamKindShoulder => 'skulder';

  @override
  String get compoundParamKindSpin => 'drejeretning';

  @override
  String get compoundParamKindDirection => 'retning';

  @override
  String get compoundParamKindFraction => 'brøkdel';

  @override
  String get compoundParamKindRotation => 'drejningsomfang';

  @override
  String get compoundParamKindPlaces => 'pladser';

  @override
  String get compoundParamKindNumber => 'tal';

  @override
  String get compoundParamKindBeats => 'taktslag';

  @override
  String get compoundParamKindFlag => 'til/fra';

  @override
  String get compoundParamKindChoice => 'valgmulighed';

  @override
  String get compoundParamKindText => 'tekst';

  @override
  String wordingConditionsHelp(String example) {
    return 'Brug firkantede parenteser med if, then og else for at formulere det anderledes i nogle tilfælde, som $example';
  }

  @override
  String wordingConditionsNames(String names) {
    return 'En betingelse kan teste: $names';
  }

  @override
  String wordingIssueUnclosedGroup(String context) {
    return 'En „[“ er ikke lukket: „$context“. Tilføj „]“, hvor den del slutter.';
  }

  @override
  String wordingIssueStrayCloseBracket(String context) {
    return 'Der er en „]“ uden „[“ foran, ved „$context“. Fjern den, eller tilføj „[“, hvor den del begynder.';
  }

  @override
  String wordingIssueUnclosedSlot(
    String brace,
    String closeBrace,
    String context,
    String example,
  ) {
    return '„$brace“ i „$context“ er ikke lukket. Tilføj „$closeBrace“ efter navnet, som $example.';
  }

  @override
  String wordingIssueStrayCloseBrace(
    String brace,
    String closeBrace,
    String context,
  ) {
    return 'Der er en „$closeBrace“ uden „$brace“ foran, ved „$context“. Fjern den, eller tilføj „$brace“ før navnet.';
  }

  @override
  String wordingIssueBadSlot(String found, String fix) {
    return '„$found“ er ikke en pladsholder: sæt kun ét navn i krøllede parenteser, som $fix.';
  }

  @override
  String wordingIssueConditionInBraces(String found, String fix) {
    return 'Krøllede parenteser rummer ét navn, ikke en betingelse: „$found“. Brug firkantede parenteser for kun at vise en formulering i nogle tilfælde: $fix';
  }

  @override
  String wordingIssueTooLongStored(String max) {
    return 'Denne formulering er for lang til at blive gemt: gemt er den over $max tegn (en betingelse kan fylde lidt mere gemt end skrevet). Gør den kortere, eller brug færre betingelser.';
  }

  @override
  String wordingIssueMissingCondition(String word, String example) {
    return 'Efter „$word“ skal du skrive, hvad der skal testes, for eksempel „$example“.';
  }

  @override
  String wordingIssueMissingThen(String condition) {
    return 'Efter betingelsen „$condition“ skal du skrive „then“ og den formulering, der skal vises i det tilfælde.';
  }

  @override
  String wordingIssueColonForThen(String condition) {
    return 'Skriv „then“ i stedet for „:“ efter „$condition“.';
  }

  @override
  String wordingIssueUnknownName(String found, String names) {
    return '„$found“ er ikke noget, denne formulering kan teste. Du kan teste: $names.';
  }

  @override
  String wordingIssueUnknownNameSuggest(
    String found,
    String suggestion,
    String names,
  ) {
    return '„$found“ er ikke noget, denne formulering kan teste. Mente du „$suggestion“? Du kan teste: $names.';
  }

  @override
  String wordingIssueUnknownNameAfterIf(String found, String names) {
    return 'Firkantede parenteser, der begynder med „if“, rummer en betingelse, og „$found“ er ikke noget, denne formulering kan teste. Du kan teste: $names.';
  }

  @override
  String wordingIssueUnknownNameAfterIfSuggest(
    String found,
    String suggestion,
    String names,
  ) {
    return 'Firkantede parenteser, der begynder med „if“, rummer en betingelse, og „$found“ er ikke noget, denne formulering kan teste. Mente du „$suggestion“? Du kan teste: $names.';
  }

  @override
  String wordingIssueNameInBraces(String name, String found) {
    return 'Skriv navnet uden krøllede parenteser i en betingelse: „$name“, ikke „$found“.';
  }

  @override
  String wordingIssueIsntForIsNot(String found, String fix) {
    return 'Skriv „is not“ i stedet for „$found“: „$fix“.';
  }

  @override
  String wordingIssueSymbolForWord(String word, String found, String fix) {
    return 'Skriv „$word“ i stedet for „$found“: „$fix“.';
  }

  @override
  String wordingIssueQuotedValue(String fix) {
    return 'Udelad anførselstegnene: „$fix“.';
  }

  @override
  String wordingIssueUnknownValue(String found, String name, String values) {
    return '„$found“ er ikke en af de værdier, $name kan have. $name kan være: $values.';
  }

  @override
  String wordingIssueUnknownValueSuggest(
    String found,
    String name,
    String suggestion,
    String values,
  ) {
    return '„$found“ er ikke en af de værdier, $name kan have. Mente du „$suggestion“? $name kan være: $values.';
  }

  @override
  String wordingIssueExpectedValue(
    String before,
    String name,
    String example,
    String values,
  ) {
    return 'Efter „$before“ skal du skrive en værdi, $name kan have, som „$example“. $name kan være: $values.';
  }

  @override
  String wordingIssueListNeedsParens(String fix) {
    return 'Sæt værdierne efter „is in“ i parentes: „$fix“.';
  }

  @override
  String wordingIssueOneOfForIsIn(String word, String found, String fix) {
    return 'Skriv „$word“ i stedet for „$found“: „$fix“.';
  }

  @override
  String wordingIssueEmptyList(String example) {
    return 'Parentesen efter „is in“ er tom. Angiv mindst én værdi, som „$example“.';
  }

  @override
  String wordingIssueUnclosedParen(String context, String before) {
    return 'En „(“ er ikke lukket: „$context“. Tilføj „)“ efter „$before“.';
  }

  @override
  String wordingIssueStrayCloseParen(String context) {
    return 'Der er en „)“ uden „(“ foran, ved „$context“. Fjern den, eller tilføj „(“, hvor den begynder.';
  }

  @override
  String get wordingIssueEmptyParens =>
      'Der er intet mellem „(“ og „)“. Sæt en betingelse ind, eller fjern dem.';

  @override
  String wordingIssueExpectedConnective(String before, String found) {
    return 'Efter „$before“ skal du skrive „and“, „or“ eller „then“: „$found“ kan ikke stå der.';
  }

  @override
  String wordingIssueExpectedConnectiveInParens(String before, String found) {
    return 'Efter „$before“ skal du skrive „and“, „or“ eller „)“: „$found“ kan ikke stå der.';
  }

  @override
  String wordingIssueExpectedConnectiveList(String before, String fix) {
    return 'Efter „$before“ skal du skrive „and“, „or“ eller „then“. List værdierne for at teste for mere end én: „$fix“.';
  }

  @override
  String wordingIssueExpectedListSeparator(String before, String found) {
    return 'Sæt et komma før „$found“ i listen „$before“, eller afslut listen med „)“.';
  }

  @override
  String wordingIssueMixedAndOr(String found, String fixA, String fixB) {
    return '„$found“ blander „and“ og „or“, så det er uklart, hvad der kommer først. Tilføj parenteser: „$fixA“ eller „$fixB“.';
  }

  @override
  String wordingIssueFlagCompare(String name) {
    return '$name er enten til eller fra, så den sammenlignes ikke med en værdi. Skriv „if $name“ for til eller „if not $name“ for fra.';
  }

  @override
  String wordingIssuePresenceOnly(String name) {
    return '$name kan kun testes for, om den er udfyldt. Skriv „$name is empty“, „$name is not empty“ eller bare „$name“.';
  }

  @override
  String wordingIssueNotANumber(String name, String op) {
    return '$name er ikke et tal, så den kan ikke være „$op“ noget. Brug „$name is …“ eller „$name is in (…)“.';
  }

  @override
  String wordingIssueExpectedNumber(String op, String example, String found) {
    return 'Skriv et tal efter „$op“, som $example: „$found“ er ikke et tal.';
  }

  @override
  String wordingIssueNumberOutOfRange(
    String name,
    String min,
    String max,
    String found,
  ) {
    return '$name går fra $min til $max, så $found er uden for området.';
  }

  @override
  String wordingIssueNumberNotWhole(String name, String found) {
    return '$name tæller i hele tal, så $found kan ikke være en af dens værdier.';
  }

  @override
  String wordingIssueNumberNotQuarter(String name, String found) {
    return '$name går i kvarte omgange, som 0.25, 0.5, ¾ eller 1½, så $found kan ikke være en af dens værdier.';
  }

  @override
  String wordingIssueNegatedComparison(String fix, String found) {
    return 'Skriv „$fix“ i stedet for „$found“.';
  }

  @override
  String wordingIssueAmbiguous(String found, String readingA, String readingB) {
    return '„$found“ kan læses på to måder: „$readingA“ eller „$readingB“. Skriv den, du mener.';
  }

  @override
  String get wordingIssueSecondElse =>
      'Denne del har allerede et „else“, så et til kan ikke følge efter. Hvis „else“ her er en del af formuleringen, så sæt de ord i deres egne firkantede parenteser, som „[everyone else]“.';

  @override
  String wordingIssueElseAfterWord(String phrase) {
    return '„else“ begynder her formuleringen for alle andre tilfælde. Hvis du mente ordene „$phrase“, så sæt dem i deres egne firkantede parenteser: „[$phrase]“.';
  }

  @override
  String wordingIssueOtherwiseWord(String found) {
    return '„$found“ vises her som formulering. Skriv „else“ for at give en formulering for alle andre tilfælde.';
  }

  @override
  String wordingIssueEmptyMeansNoValue(String name, String fix) {
    return '„$name is empty“ tester, om $name ikke har nogen værdi, ikke for valgmuligheden „empty“. Skriv „$fix“ for at teste for den valgmulighed.';
  }

  @override
  String wordingIssueValueAfterConnective(
    String found,
    String word,
    String fixA,
    String fixB,
  ) {
    return '„$found“ efter „$word“ er en værdi, ikke noget, der testes. Gentag, hvad du tester, „$fixA“, eller list værdierne: „$fixB“.';
  }

  @override
  String get wordingIssueNothingToTest =>
      'Denne formulering kan ikke teste noget her: den figur, den hører til, er ikke på denne enhed, eller denne version af appen kender den ikke, så dens betingelser kan ikke kontrolleres. Ret den på en enhed, der har figuren, eller fjern betingelsen.';

  @override
  String wordingIssueTooLongTyped(String max) {
    return 'Denne formulering er for lang til at blive læst: som skrevet er den over $max tegn. Gør den kortere.';
  }

  @override
  String wordingIssueTooDeep(String max) {
    return 'Denne formulering sætter for mange firkantede parenteser eller parenteser inden i hinanden: højst $max kan indlejres. Fjern nogle.';
  }

  @override
  String wordingIssueTooManyNots(String max) {
    return 'Denne betingelse sætter for mange „not“ inden i hinanden: højst $max. Fjern nogle: to „not“ i træk ophæver hinanden.';
  }

  @override
  String get settingsCallingCardsHeader => 'Callingkort';

  @override
  String get settingsCallingCardsEnableTitle => 'Udskriv callingkort';

  @override
  String get settingsCallingCardsEnableSubtitle =>
      'Tilføjer Udskriv callingkort til en dans\' eksportmenu og Udskriv callingkort til et programs: ét lille kort pr. dans, sat op, som du vælger nedenfor.';

  @override
  String get settingsCallingCardsSizeTitle => 'Kortstørrelse';

  @override
  String settingsCallingCardsSizeIndexCard(String size) {
    return 'Kartotekskort, $size';
  }

  @override
  String settingsCallingCardsSizeIsoA(String name, String size) {
    return '$name ($size)';
  }

  @override
  String settingsCallingCardsSizeInches(String width, String height) {
    return '$width × $height tommer';
  }

  @override
  String settingsCallingCardsSizeMillimetres(String width, String height) {
    return '$width × $height mm';
  }

  @override
  String get settingsCallingCardsSizeCustom => 'Egen størrelse';

  @override
  String get settingsCallingCardsWidthLabel => 'Bredde';

  @override
  String get settingsCallingCardsHeightLabel => 'Højde';

  @override
  String get settingsCallingCardsUnitLabel => 'Enhed';

  @override
  String get settingsCallingCardsUnitInches => 'Tommer';

  @override
  String get settingsCallingCardsUnitMillimetres => 'Millimeter';

  @override
  String get settingsCallingCardsSizeInvalid =>
      'Hver side skal være fra 1 til 14 tommer (26 til 355 mm).';

  @override
  String get settingsCallingCardsLandscapeTitle => 'Liggende';

  @override
  String get settingsCallingCardsLandscapeSubtitle =>
      'Udskriv med den lange side øverst.';

  @override
  String get settingsCallingCardsLayoutTitle => 'Kortlayout';

  @override
  String get settingsCallingCardsLayoutSubtitle =>
      'Vælg, hvad der skal stå på hvert kort, og hvor.';

  @override
  String get callingCardEditorTitle => 'Layout for callingkort';

  @override
  String get callingCardEditorFieldLabel => 'Layout';

  @override
  String get callingCardEditorAutosaveHint =>
      'Ændringer gemmes, mens du skriver.';

  @override
  String get callingCardEditorReset => 'Nulstil til standard';

  @override
  String get callingCardEditorResetConfirmTitle => 'Nulstil layoutet?';

  @override
  String get callingCardEditorResetConfirmBody =>
      'Dit layout erstattes af standardlayoutet.';

  @override
  String get callingCardEditorReplaced => 'Layout erstattet.';

  @override
  String get callingCardEditorPreviewTitle => 'Forhåndsvisning';

  @override
  String callingCardEditorPreviewCaption(String size) {
    return 'En eksempeldans på et kort på $size.';
  }

  @override
  String get callingCardEditorPreviewError =>
      'Kunne ikke tegne forhåndsvisningen. Prøv igen.';

  @override
  String callingCardEditorPreviewShrunk(int percent) {
    return 'Teksten formindskes til $percent % for at passe på dette kort.';
  }

  @override
  String get callingCardEditorPreviewOverflow =>
      'Dette kort passer ikke engang i halv størrelse, så bunden er skåret af. Fjern en blok, eller tilføj lines= til en lang en.';

  @override
  String get callingCardEditorIssuesTitle => 'Linjer, der ikke kunne læses';

  @override
  String callingCardIssueUnknownBlock(int line, String name) {
    return 'Linje $line: „$name“ er ikke en blok. Blokkene står under Sådan skriver du et layout.';
  }

  @override
  String callingCardIssueUnknownOption(int line, String name) {
    return 'Linje $line: denne blok har ingen „$name“-indstilling.';
  }

  @override
  String callingCardIssueBadValue(int line, String option, String value) {
    return 'Linje $line: „$value“ virker ikke til $option.';
  }

  @override
  String callingCardIssueUnclosedQuote(int line) {
    return 'Linje $line: et anførselstegn lukkes aldrig, så hele linjen springes over.';
  }

  @override
  String callingCardIssueMissingText(int line) {
    return 'Linje $line: text skal have ord i anførselstegn, f.eks. text \"Called by me\".';
  }

  @override
  String callingCardIssueCardNotAlone(int line) {
    return 'Linje $line: card indstiller hele kortet og skal derfor have en linje for sig selv.';
  }

  @override
  String callingCardIssueEmptyBlock(int line) {
    return 'Linje $line: der står intet på den ene side af en |.';
  }

  @override
  String get callingCardHelpTitle => 'Sådan skriver du et layout';

  @override
  String get callingCardHelpIntro =>
      'Hver linje er én række på kortet, oppefra og ned. Begynd linjen med navnet på en blok, og tilføj så eventuelle indstillinger. Sæt | mellem blokke for at placere dem side om side. En linje, der begynder med #, er en note til dig selv og udskrives ikke.';

  @override
  String get callingCardHelpFields =>
      'En blok udskriver kun det, dansen har, og kun felter, der er slået til under Indstillinger ▸ Samling ▸ Delte dansefelter. En række uden noget at udskrive tager ingen plads. Når et kort er for fyldt, skrumper alt på det jævnt, så det passer, ned til halv størrelse.';

  @override
  String get callingCardHelpTapToInsert =>
      'Tryk på et navn for at føje det til dit layout.';

  @override
  String get callingCardHelpBlocksTitle => 'Blokke';

  @override
  String get callingCardHelpOptionsTitle => 'Indstillinger';

  @override
  String get callingCardHelpExamplesTitle => 'Eksempler';

  @override
  String get callingCardHelpExampleUse => 'Brug dette layout';

  @override
  String get callingCardHelpBlockTitle => 'Dansens titel.';

  @override
  String get callingCardHelpBlockAuthors =>
      'Hvem der har skrevet dansen og hvornår, derefter hvem der har fortolket den og hvornår.';

  @override
  String get callingCardHelpBlockFormation =>
      'Formationen, f.eks. Improper eller Becket.';

  @override
  String get callingCardHelpBlockLevel => 'Dansens niveau.';

  @override
  String get callingCardHelpBlockMeta =>
      'Formation, niveau, mixer, status og frase på én linje, hver med sin etiket.';

  @override
  String get callingCardHelpBlockMusic =>
      'Melodiens taktart og toneart samt Barnes-henvisningen på én linje.';

  @override
  String get callingCardHelpBlockFigures =>
      'Figurerne, grupperet efter frase (A1, A2, B1, B2), med deres længde: taktslag, eller takter for en engelsk dans.';

  @override
  String get callingCardHelpBlockNotes => 'Dine callingnoter.';

  @override
  String get callingCardHelpBlockWalkthrough => 'Gennemgangen.';

  @override
  String get callingCardHelpBlockHook => 'Dansens hook.';

  @override
  String get callingCardHelpBlockTunes => 'Foreslåede melodier.';

  @override
  String get callingCardHelpBlockSources => 'Udgivne kilder.';

  @override
  String get callingCardHelpBlockProgram =>
      'Programmets titel, når du udskriver et program.';

  @override
  String get callingCardHelpBlockNumber =>
      'Dansens plads i programmet (1, 2, 3 eller Alternativ), når du udskriver et program.';

  @override
  String get callingCardHelpBlockText => 'Dine egne ord, i anførselstegn.';

  @override
  String get callingCardHelpBlockRule => 'En streg tværs over kortet.';

  @override
  String get callingCardHelpBlockSpace =>
      'Et mellemrum, i punkter (72 pr. tomme).';

  @override
  String get callingCardHelpBlockCard =>
      'Indstillinger for hele kortet: margin er afstanden til kanten, i punkter.';

  @override
  String get callingCardHelpOptionSize => 'Tekststørrelse, i punkter.';

  @override
  String get callingCardHelpOptionStyle => 'Fed eller skrå tekst.';

  @override
  String get callingCardHelpOptionAlign => 'Hvor teksten står på sin plads.';

  @override
  String get callingCardHelpOptionColor =>
      'Tekst- eller stregfarve, som hexkode.';

  @override
  String get callingCardHelpOptionLines =>
      'Udskriv højst så mange linjer af en lang blok.';

  @override
  String get callingCardHelpOptionLabel =>
      'Ord foran teksten. label=\"\" udskriver ingen.';

  @override
  String get callingCardHelpOptionWidth =>
      'I en række fylder en blok med width=2 dobbelt så meget som en med width=1.';

  @override
  String get callingCardHelpOptionFigures =>
      'For figures: udelad længderne, figurernes egne noter, frasenavnene eller stregerne mellem fraserne.';

  @override
  String get callingCardHelpOptionThickness =>
      'Hvor tyk en streg er, i punkter.';

  @override
  String get callingCardExampleClassic => 'Klassisk';

  @override
  String get callingCardExampleBigPrint => 'Stor skrift';

  @override
  String get callingCardExampleProgram => 'Programaften';

  @override
  String get callingCardExampleTeaching => 'Undervisningskort';

  @override
  String get callingCardSampleTitle => 'Eksempel-contra';

  @override
  String get callingCardSampleAuthor => 'A. Caller';

  @override
  String get callingCardSampleNotes =>
      'Glid til venstre langs rækken for at rykke videre.';

  @override
  String get callingCardSampleFigureNote => 'Hold fast hele omdrejningen.';

  @override
  String get callingCardSampleProgram => 'Fredagsbal';

  @override
  String get exportPrintCallingCard => 'Udskriv callingkort';

  @override
  String get exportPrintCallingCards => 'Udskriv callingkort';

  @override
  String exportCallingCardsCutOff(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kort passede ikke og er skåret af forneden.',
      one: '1 kort passede ikke og er skåret af forneden.',
    );
    return '$_temp0';
  }

  @override
  String get callingCardHelpOptionHighlight =>
      'For figures: bevægelserne med fed mørkerød skrift, danserne med fed og mængder som ½ eller 3 places i blågrå.';

  @override
  String get settingsCallingCardsSheetsTitle => 'Flere kort pr. side';

  @override
  String get settingsCallingCardsSheetsSubtitle =>
      'Udskriv på almindeligt papir, så mange kort pr. side som der er plads til, med mærker at skære efter. Papiret er det, du vælger, når du udskriver. En enkelt dans udskrives sådan; for et program eller valgte danse vælger du hver gang, med dette som udgangspunkt.';

  @override
  String get exportCallingCardsBiggerThanPaper =>
      'Disse kort er større end papiret, så hvert kort blev udskrevet mindre, ét pr. side.';

  @override
  String get callingCardsPrintPromptTitle => 'Udskriv callingkort';

  @override
  String get callingCardsPrintPromptSheets => 'Flere kort pr. side';

  @override
  String get callingCardsPrintPromptSheetsDetail =>
      'På almindeligt papir, med mærker at skære efter';

  @override
  String get callingCardsPrintPromptOnePerPage => 'Ét kort pr. side';

  @override
  String get callingCardsPrintPromptOnePerPageDetail =>
      'Hver side har kortets egen størrelse, til karton';

  @override
  String get callingCardsPrintPromptConfirm => 'Udskriv';

  @override
  String get collectionPrintCallingCards => 'Udskriv callingkort';

  @override
  String get callingCardsPrintJobName => 'Callingkort';

  @override
  String get collectionPrintCallingCardsNoneLeft =>
      'Ingen af disse danse er i din samling længere, så der er intet at udskrive.';

  @override
  String get collectionPrintCallingCardsError =>
      'Kunne ikke udskrive disse callingkort. Dine danse er uændrede. Prøv igen.';

  @override
  String get settingsProgramTemplatesTitle => 'Programskabeloner';

  @override
  String settingsProgramTemplatesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count skabeloner',
      one: '1 skabelon',
      zero: 'Ingen skabeloner endnu',
    );
    return '$_temp0';
  }

  @override
  String get settingsProgramTemplateDefaultTitle => 'Standardskabelon';

  @override
  String get settingsProgramTemplateDefaultSubtitle =>
      'Det, et nyt program starter fra, når du ikke bliver spurgt.';

  @override
  String get settingsProgramTemplatesMigratedName => 'Startprogram';

  @override
  String get programTemplateBlankProgram => 'Tomt program';

  @override
  String get programTemplateDefaultBadge => 'Standard';

  @override
  String get programTemplateChooserTitle => 'Start fra en skabelon';

  @override
  String get programTemplateNew => 'Ny skabelon';

  @override
  String get programTemplatesEmptyTitle => 'Ingen skabeloner endnu';

  @override
  String get programTemplatesEmptyBody =>
      'En skabelon er en startliste med danse, noter og pauser til én slags aften. Har du to eller flere, spørger Nyt program, hvilken du vil starte fra.';

  @override
  String get programTemplateNameLabel => 'Skabelonens navn';

  @override
  String get programTemplateRename => 'Omdøb';

  @override
  String get programTemplateRenameTitle => 'Omdøb skabelon';

  @override
  String programTemplateCopyName(String name) {
    return '$name (kopi)';
  }

  @override
  String get programTemplateUntitled => 'Unavngiven skabelon';

  @override
  String programTemplateSlotCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count slots',
      one: '1 slot',
      zero: 'Tom',
    );
    return '$_temp0';
  }

  @override
  String programTemplateDefaultWithSlots(String slots) {
    return 'Standard · $slots';
  }

  @override
  String programTemplateActionsTooltip(String name) {
    return 'Handlinger for $name';
  }

  @override
  String get programTemplateEditorTitle => 'Rediger skabelon';

  @override
  String get programTemplateSlotsHeader => 'Slots';

  @override
  String get programTemplateSlotsSubtitle =>
      'Danse, noter og pauser, som et program lavet ud fra denne skabelon starter med.';

  @override
  String get programTemplatesLoadError =>
      'Dine programskabeloner kunne ikke indlæses.';

  @override
  String get programTemplateSaveError =>
      'Ændringen af dine skabeloner kunne ikke gemmes. Prøv igen.';

  @override
  String get settingsSuggestionsHeader => 'Forslag';

  @override
  String get settingsSuggestionsEnabledTitle => 'Foreslå den næste dans';

  @override
  String get settingsSuggestionsEnabledSubtitle =>
      'Tilføjer Foreslået til menuen Sortér i programbyggerens danselister. Den ordner dansene efter, hvor den nye dans skal stå, og fortæller hvorfor.';

  @override
  String get settingsSuggestionsInPerformSwapTitle =>
      'Brug i Byt denne dans i Fremfør';

  @override
  String get settingsSuggestionsInPerformSwapSubtitle =>
      'Når du bytter en dans i Fremfør, vises dansene under Dine alternativer i den rækkefølge, der passer bedst til pladsen i programmet, og der står hvorfor. Intet udelades.';

  @override
  String get settingsSuggestionsEditorTitle => 'Hvad forslag tager hensyn til';

  @override
  String get settingsSuggestionsEditorSubtitle =>
      'Vælg, hvor meget hver ting tæller, når der foreslås danse.';

  @override
  String get suggestionFactorMatrixVarietyTitle => 'Variation i matrixen';

  @override
  String get suggestionFactorMatrixVarietyHelp =>
      'Foretræk danse med bevægelser, programmet ikke har brugt endnu. Undgå bevægelser på de samme taktslag som dansen før.';

  @override
  String get suggestionFactorFormationBalanceTitle => 'Balance i formationer';

  @override
  String get suggestionFactorFormationBalanceHelp =>
      'Hold en contra-aften tæt på den sædvanlige blanding: omkring to tredjedele improper, en tredjedel Becket og enhver anden formation højst en eller to gange.';

  @override
  String get suggestionFactorDifficultyCurveTitle => 'Sværhedskurve';

  @override
  String get suggestionFactorDifficultyCurveHelp =>
      'Lad aftenens sværhedsgrad følge en form.';

  @override
  String get suggestionFactorVenueRecencyTitle =>
      'Nylige danse på dette spillested';

  @override
  String get suggestionFactorVenueRecencyHelp =>
      'Undgå danse, der for nylig er callet på programmets spillested. Et program uden spillested springer dette over.';

  @override
  String get suggestionWeightOff => 'Fra';

  @override
  String get suggestionWeightALittle => 'Lidt';

  @override
  String get suggestionWeightALot => 'Meget';

  @override
  String suggestionWeightSemantic(String factor) {
    return 'Hvor meget $factor tæller';
  }

  @override
  String get suggestionCurveShapeLabel => 'Form';

  @override
  String get suggestionCurveBuildThenEase => 'Byg op, og tag så af';

  @override
  String get suggestionCurveEven => 'Jævn';

  @override
  String get suggestionsResetDefaults => 'Nulstil til standard';

  @override
  String get suggestionsResetDone =>
      'Forslag tager igen hensyn til standardvalgene.';

  @override
  String get suggestionsNewerVersion =>
      'Disse valg blev gemt af en nyere version af appen og kan ikke ændres her. Opdater appen for at ændre dem.';

  @override
  String get collectionSortSuggested => 'Foreslået';

  @override
  String suggestionReasonNewMoves(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nye bevægelser i aften',
      one: 'En ny bevægelse i aften',
    );
    return '$_temp0';
  }

  @override
  String suggestionReasonBeatOverlapPrevious(String move) {
    return 'Samme taktslag til $move som i dansen før';
  }

  @override
  String suggestionReasonBeatOverlapNext(String move) {
    return 'Samme taktslag til $move som i dansen efter';
  }

  @override
  String suggestionReasonSameFormationPrevious(String formation) {
    return '$formation ligesom dansen før';
  }

  @override
  String suggestionReasonSameFormationNext(String formation) {
    return '$formation ligesom dansen efter';
  }

  @override
  String suggestionReasonFormationCommon(int count, String formation) {
    return 'Allerede $count danse i $formation i aften';
  }

  @override
  String suggestionReasonFirstFormation(String formation) {
    return '$formation: den første i aften';
  }

  @override
  String suggestionReasonFormationBelowShare(String formation) {
    return 'Færre danse i $formation end normalt i aften';
  }

  @override
  String suggestionReasonUncommonFormations(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Allerede $count danse i mindre almindelige formationer i aften',
      one: 'Allerede én dans i en mindre almindelig formation i aften',
    );
    return '$_temp0';
  }

  @override
  String suggestionReasonFormationRun(int count, String formation) {
    return 'Ville give $count danse i $formation i træk';
  }

  @override
  String get suggestionReasonFitsCurve => 'Passer til sværhedskurven her';

  @override
  String get suggestionReasonHarderThanCurve =>
      'Sværere end sværhedskurven vil have her';

  @override
  String get suggestionReasonEasierThanCurve =>
      'Lettere end sværhedskurven vil have her';

  @override
  String suggestionReasonCalledHereRecently(String venue, String date) {
    return 'Callet på $venue den $date';
  }

  @override
  String suggestionReasonNotCalledHereSince(String venue, String date) {
    return 'Ikke callet på $venue siden $date';
  }

  @override
  String suggestionReasonNeverCalledHere(String venue) {
    return 'Aldrig callet på $venue';
  }

  @override
  String get suggestionReasonVenueSkipped =>
      'Nylige danse på dette spillested: sprunget over, fordi programmet ikke har et spillested';

  @override
  String get suggestionReasonNoFactor =>
      'Intet af det, forslag tager hensyn til, flyttede denne dans';

  @override
  String get suggestionReasonEnglishNotCovered =>
      'Forslag dækker endnu ikke engelske danse';

  @override
  String suggestionReasonPhraseOverlapPrevious(String move) {
    return '$move i samme frase som i dansen før';
  }

  @override
  String suggestionReasonPhraseOverlapNext(String move) {
    return '$move i samme frase som i dansen efter';
  }

  @override
  String suggestionReasonBeatOverlapAfterDance(String move, String dance) {
    return 'Samme taktslag til $move som i $dance lige før';
  }

  @override
  String suggestionReasonBeatOverlapBeforeDance(String move, String dance) {
    return 'Samme taktslag til $move som i $dance lige efter';
  }

  @override
  String suggestionReasonPhraseOverlapAfterDance(String move, String dance) {
    return '$move i samme frase som i $dance lige før';
  }

  @override
  String suggestionReasonPhraseOverlapBeforeDance(String move, String dance) {
    return '$move i samme frase som i $dance lige efter';
  }

  @override
  String suggestionReasonSameFormationAfterDance(
    String formation,
    String dance,
  ) {
    return '$formation ligesom $dance lige før';
  }

  @override
  String suggestionReasonSameFormationBeforeDance(
    String formation,
    String dance,
  ) {
    return '$formation ligesom $dance lige efter';
  }

  @override
  String get suggestionReasonAlreadyInProgram => 'Allerede i dette program';

  @override
  String get suggestionRankingFailed =>
      'Dansene kunne ikke rangeres, så de står i deres sædvanlige rækkefølge.';

  @override
  String suggestionWhyTooltip(String title) {
    return 'Hvorfor $title foreslås her';
  }

  @override
  String suggestionWhyTitle(String title) {
    return 'Hvorfor $title';
  }

  @override
  String suggestionWhyRaises(String reason) {
    return 'Rykker den op: $reason';
  }

  @override
  String suggestionWhyLowers(String reason) {
    return 'Rykker den ned: $reason';
  }

  @override
  String suggestionWouldBreak(int count, String rules) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ville bryde $count regler: $rules',
      one: 'Ville bryde: $rules',
    );
    return '$_temp0';
  }

  @override
  String suggestionWouldBreakSemantic(int count, String rules) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ville bryde $count aftenregler: $rules',
      one: 'Ville bryde aftenreglen: $rules',
    );
    return '$_temp0';
  }

  @override
  String get figureParamSearchDancersHint => 'Søg i dansere';

  @override
  String get exportAddToCalendar => 'Føj til kalender (.ics)';

  @override
  String get programsExportCalendar => 'Eksportér kalender (.ics)';

  @override
  String get exportCalendarPickTitle => 'Eksportér kalender';

  @override
  String get exportCalendarPickBody =>
      'Vælg de programmer, der skal med i kalenderfilen.';

  @override
  String get exportCalendarShowPast => 'Vis tidligere programmer';

  @override
  String get exportCalendarNoUpcoming =>
      'Ingen kommende programmer at vise. Arkiverede programmer vises ikke her. Slå Vis tidligere programmer til for at vælge et tidligere.';

  @override
  String get exportCalendarNoDated =>
      'Intet program har en begivenhedsdato endnu. Giv et program en dato for at føje det til en kalender.';

  @override
  String get exportCalendarPickConfirm => 'Eksportér';

  @override
  String get exportCalendarAddressTitle => 'Inkluder spillestedets adresse?';

  @override
  String get exportCalendarAddressBody =>
      'Kalenderfilen nævner spillestedet. Dets adresse udelades, medmindre du inkluderer den. Kalendere bliver ofte synkroniseret eller delt med andre.';

  @override
  String get exportCalendarAddressInclude => 'Inkluder spillestedets adresse';

  @override
  String get exportCalendarDialogTitle => 'Eksportér kalenderfil';

  @override
  String get exportCalendarDialogMessage =>
      'Vælg, hvordan kalenderfilen skal leveres.';

  @override
  String get exportCalendarSavedGeneric => 'Kalenderfil gemt.';

  @override
  String get exportCalendarSaveError =>
      'Kunne ikke gemme denne kalenderfil. Prøv igen.';

  @override
  String get exportCalendarShareError =>
      'Kunne ikke dele denne kalenderfil. Prøv igen.';

  @override
  String get importErrorNotACalendar =>
      'Den adresse returnerede ikke en kalender. Brug den adresse i iCal-format, som en Google Kalender har (Indstillinger og deling ▸ Integrer kalender), ikke det almindelige link.';

  @override
  String get importFromCalendar => 'Fra kalender';

  @override
  String get importProgramFromCalendar => 'Importér fra kalender';

  @override
  String get calendarImportTitle => 'Importér fra kalender';

  @override
  String get calendarImportImport => 'Importér';

  @override
  String get calendarAddressLabel => 'Kalenderadresse';

  @override
  String get calendarAddressHelper =>
      'Kalenderens iCal-adresse, der starter med https:// eller webcal://. En privat kalenders hemmelige adresse virker også; hold den for dig selv.';

  @override
  String get calendarImportFetch => 'Hent begivenheder';

  @override
  String get calendarImportFailed =>
      'Kunne ikke importere fra kalenderen. Prøv igen.';

  @override
  String get calendarImportUntitled => 'Begivenhed uden titel';

  @override
  String calendarImportCommitted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programkladder tilføjet fra din kalender.',
      one: '1 programkladde tilføjet fra din kalender.',
    );
    return '$_temp0';
  }

  @override
  String get calendarImportNothingFound => 'Ingen begivenheder i perioden.';

  @override
  String calendarImportSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nye begivenheder.',
      one: '1 ny begivenhed.',
      zero: 'Ingen nye begivenheder.',
    );
    return '$_temp0';
  }

  @override
  String get calendarImportNewHeader => 'Nyt i din kalender';

  @override
  String get calendarImportDeletedHeader => 'Programmer, du har slettet';

  @override
  String get calendarImportDeletedNote =>
      'Du har slettet programmet, der blev lavet ud fra denne begivenhed. Sæt flueben for at importere det igen.';

  @override
  String get calendarImportAlreadyHeader => 'Allerede importeret';

  @override
  String get calendarImportFromThisAppHeader => 'Fra denne app';

  @override
  String get calendarImportUnreadableHeader =>
      'Gentagne begivenheder, appen ikke kan læse';

  @override
  String get calendarImportUnreadableBody =>
      'De gentages på en måde, appen ikke forstår, så de importeres ikke.';

  @override
  String calendarImportSkippedNoUid(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count begivenheder har intet id og blev sprunget over.',
      one: '1 begivenhed har intet id og blev sprunget over.',
    );
    return '$_temp0';
  }

  @override
  String calendarImportTruncated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Kalenderen har mere end $count kommende eller gentagne begivenheder. Kun de første $count blev læst.',
    );
    return '$_temp0';
  }

  @override
  String get calendarImportDeviceTimeZoneNote =>
      'Tidspunkter, som din kalender gemmer i UTC, vises i denne enheds tidszone. Importerer du, mens du er i en anden tidszone, beholder disse begivenheder den tidszones tidspunkter.';

  @override
  String get calendarSettingsHeader => 'Kalender';

  @override
  String get calendarSettingsSaveError =>
      'Kunne ikke gemme indstillingen. Prøv igen.';

  @override
  String get calendarAddressSet => 'Angivet. Tryk for at ændre den.';

  @override
  String get calendarAddressNotSet => 'Ikke angivet';

  @override
  String get calendarWindowTitle => 'Hvilke begivenheder';

  @override
  String get calendarWindowSubtitle =>
      'Begivenheder fra i dag og så langt frem. Gentagne begivenheder læses kun 30 dage frem.';

  @override
  String calendarWindowOption(int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: '$months måneder',
      one: '1 måned',
    );
    return '$_temp0';
  }

  @override
  String get calendarTitleFilterTitle =>
      'Kun begivenheder, hvis titel indeholder';

  @override
  String get calendarTitleFilterHelper =>
      'Til en kalender, der også rummer andre begivenheder. Lad feltet være tomt for alle begivenheder.';

  @override
  String get calendarTitleFilterNone => 'Alle begivenheder';

  @override
  String calendarTitleFilterValue(String filter) {
    return '„$filter“';
  }

  @override
  String get calendarPullNowTitle => 'Hent nu';

  @override
  String get calendarPullNowSubtitle =>
      'Læs kalenderen, og vælg begivenheder, der skal tilføjes som programkladder.';

  @override
  String get collectionExportCsv => 'Eksportér som CSV';

  @override
  String get settingsExportDancesCsvTitle => 'Eksportér danse som regneark';

  @override
  String get settingsExportDancesCsvSubtitle =>
      'Alle dansene i din samling som en CSV-fil til Excel, Numbers eller Google Sheets. Reglerne for deling gælder, og dine stjernevurderinger kommer med. Det er ikke en sikkerhedskopi og kan ikke gendannes.';

  @override
  String get settingsExportDancesCsvAction => 'Eksportér';

  @override
  String get exportCsvDialogTitle => 'Eksportér et regneark (CSV)';

  @override
  String get exportCsvDialogMessage =>
      'Vælg, hvordan denne regnearksfil skal leveres. Den kan åbnes i Excel, Numbers, LibreOffice eller Google Sheets.';

  @override
  String get exportCsvSavedGeneric => 'Regneark gemt.';

  @override
  String get exportCsvSaveError =>
      'Kunne ikke gemme dette regneark. Prøv igen.';

  @override
  String get exportCsvShareError =>
      'Kunne ikke dele dette regneark. Prøv igen.';

  @override
  String get exportCsvError => 'Kunne ikke lave dette regneark. Prøv igen.';

  @override
  String get exportCsvInProgress => 'Forbereder regnearket…';

  @override
  String get csvDancesFileStem => 'danse';

  @override
  String get csvColumnTitle => 'Titel';

  @override
  String get csvColumnAuthors => 'Forfattere';

  @override
  String get csvColumnInterpreters => 'Fortolket af';

  @override
  String get csvColumnForm => 'Type';

  @override
  String get csvColumnFormation => 'Formation';

  @override
  String get csvColumnProgression => 'Progression';

  @override
  String get csvColumnLevel => 'Niveau';

  @override
  String get csvColumnMixedLevel => 'Blandet niveau';

  @override
  String get csvColumnMixer => 'Mixer';

  @override
  String get csvColumnStatus => 'Status';

  @override
  String get csvColumnRating => 'Vurdering';

  @override
  String get csvColumnTags => 'Tags';

  @override
  String get csvColumnTunes => 'Melodier';

  @override
  String get csvColumnMeter => 'Taktart';

  @override
  String get csvColumnKey => 'Toneart';

  @override
  String get csvColumnSources => 'Udgivne kilder';

  @override
  String get csvColumnHook => 'Hook';

  @override
  String get csvColumnCallingNotes => 'Callingnoter';

  @override
  String get csvColumnWalkthrough => 'Gennemgang';

  @override
  String get csvColumnFigures => 'Figurer';

  @override
  String get csvColumnComposed => 'Komponeret';

  @override
  String get csvColumnInterpreted => 'Fortolket';

  @override
  String get csvColumnBarnes => 'Barnes-henvisning';

  @override
  String get csvColumnTempo => 'Tempo';

  @override
  String get csvColumnBeatsPerBar => 'Slag pr. takt';

  @override
  String get programsExportCsv => 'Eksportér programmer som CSV';

  @override
  String get csvProgramsFileStem => 'programmer';

  @override
  String get csvColumnEventDate => 'Begivenhedsdato';

  @override
  String get csvColumnVenue => 'Spillested';

  @override
  String get csvColumnCaller => 'Caller';

  @override
  String get csvColumnBand => 'Band';

  @override
  String get csvColumnDancerLevel => 'Danserniveau';

  @override
  String get csvColumnPayAmount => 'Honorar';

  @override
  String get csvColumnPayCurrency => 'Valuta';

  @override
  String get csvColumnNotes => 'Noter';

  @override
  String get csvColumnDanceCount => 'Antal danse';

  @override
  String get csvColumnDances => 'Danse';

  @override
  String get exportCsvPayHiddenNotice =>
      'Honoraret er skjult i Indstillinger, så det er udeladt. Slå „Vis honorar“ til under Indstillinger ▸ Program for at tage det med.';

  @override
  String exportProgramsCsvSummaryPrograms(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Filen har $count programmer i listens rækkefølge.',
      one: 'Filen har 1 program.',
      zero: 'Filen har ingen programmer.',
    );
    return '$_temp0';
  }

  @override
  String exportProgramsCsvSummaryArchived(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count af dem er arkiveret.',
      one: '1 af dem er arkiveret.',
      zero: 'Ingen af dem er arkiveret.',
    );
    return '$_temp0';
  }

  @override
  String get exportProgramsCsvSummaryNotes =>
      'Den indeholder hvert programs noter.';

  @override
  String get exportProgramsCsvIncludePay => 'Tag honorar med i denne fil';

  @override
  String exportProgramsCsvPayRecorded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programmer har et honorar registreret.',
      one: '1 program har et honorar registreret.',
      zero: 'Intet program i filen har et honorar registreret.',
    );
    return '$_temp0';
  }

  @override
  String get performSwapThisDance => 'Byt denne dans';

  @override
  String performSwapDanceNamed(String title) {
    return 'Byt $title';
  }

  @override
  String performSwappedAnnounce(String title) {
    return 'Byttet til $title';
  }

  @override
  String get performSwapKeepHeader => 'Behold';

  @override
  String performSwapKeepFormation(String formation) {
    return 'Samme formation: $formation';
  }

  @override
  String performSwapKeepLevel(String level) {
    return 'Samme niveau eller lettere: $level';
  }

  @override
  String performSwapKeepType(String type) {
    return 'Samme type: $type';
  }

  @override
  String get performSwapKeepNotInProgram => 'Ikke allerede i aftenens program';

  @override
  String get performSwapKeepTypeShort => 'Samme type';

  @override
  String get performSwapKeepLevelShort => 'Samme niveau eller lettere';

  @override
  String get performSwapKeepFormationShort => 'Samme formation';

  @override
  String get performSwapKeepNoRepeats => 'Ingen gentagelser';

  @override
  String get performSwapKeepNoRepeatsSemantic =>
      'Ingen gentagelser: ikke allerede i aftenens program';

  @override
  String get performSwapFiguresHeader => 'Figurer at beholde';

  @override
  String performSwapFigureInPhrase(String figure, String phrase) {
    return '$figure i $phrase';
  }

  @override
  String performSwapKeepFigureSemantic(String figure) {
    return 'Behold $figure';
  }

  @override
  String performSwapSamePhrase(String phrase) {
    return 'I samme frase ($phrase)';
  }

  @override
  String performSwapSamePhraseSemantic(String figure, String phrase) {
    return 'Behold $figure i samme frase, $phrase';
  }

  @override
  String performSwapWithBefore(String figure) {
    return 'Med det, der kommer før ($figure)';
  }

  @override
  String performSwapWithBeforeSemantic(String figure, String before) {
    return 'Behold $figure lige efter $before';
  }

  @override
  String get performSwapMoreFilters => 'Flere filtre';

  @override
  String get performSwapKeepInPanels =>
      'De øvrige Behold-valg ligger nu under Filtre og Avanceret.';

  @override
  String get performSwapEnglishNote =>
      'For engelske danse tilbydes samme formation og figurernes præciseringer endnu ikke.';

  @override
  String get performSwapAlternatesHeading => 'Dine alternativer';

  @override
  String get performSwapResultsHeading => 'Danse der passer';

  @override
  String get performSwapRefused =>
      'Programmet blev ændret på en anden enhed, så en af dine ændringer blev ikke gemt. Tjek programmet, og lav ændringen igen, hvis du stadig vil have den.';

  @override
  String get settingsPerformSwapTitle => 'Byt en dans';

  @override
  String get settingsPerformSwapSubtitle =>
      'Vælg, hvilke Behold-valg der er slået til, når du bytter en dans i Fremfør.';

  @override
  String get settingsPerformSwapTypeSubtitle =>
      'Tilbydes kun i et program, der blander typer, f.eks. contraer og engelske danse.';

  @override
  String get settingsPerformSwapNewerVersion =>
      'Disse valg blev gemt af en nyere version af appen. Denne version bruger sine startvalg, hvor alle er slået til, og overskriver ikke dine. Opdater appen for at ændre dem.';

  @override
  String get settingsPerformSwapReadError =>
      'Dine valg for „Byt en dans“ kunne ikke læses og kan ikke ændres lige nu. Luk denne skærm, og prøv igen.';

  @override
  String get collectionRepertoireMenuItem => 'Repertoire';

  @override
  String get repertoireTitle => 'Repertoire';

  @override
  String get repertoireLoadError => 'Dit repertoire kunne ikke beregnes';

  @override
  String get repertoirePeriodLabel => 'Periode';

  @override
  String get repertoirePeriodAllTime => 'Hele perioden';

  @override
  String repertoirePeriodMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Seneste $count måneder',
      one: 'Seneste måned',
    );
    return '$_temp0';
  }

  @override
  String get repertoirePeriodSinceDate => 'Siden en dato…';

  @override
  String repertoirePeriodSince(String date) {
    return 'Siden $date';
  }

  @override
  String get repertoireTypeLabel => 'Type';

  @override
  String get repertoireTypeAll => 'Alle typer';

  @override
  String repertoireSummary(int calls, int called, int total) {
    return 'Calls i denne periode: $calls. Danse callet: $called af $total.';
  }

  @override
  String get repertoireMostCalledHeader => 'Oftest callet';

  @override
  String get repertoireLeastCalledHeader =>
      'Sjældnest callet (af dem, du har callet)';

  @override
  String get repertoireLeastCalledAllShown =>
      'Alle danse, du har callet i denne periode, står allerede under Oftest callet.';

  @override
  String get repertoireNoCalls => 'Ingen medregnede calls i denne periode.';

  @override
  String repertoireDanceCalls(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'callet $count gange',
      one: 'callet én gang',
    );
    return '$_temp0';
  }

  @override
  String repertoireDanceSemantics(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'callet $count gange',
      one: 'callet én gang',
    );
    return '$title: $_temp0';
  }

  @override
  String get repertoireNeverCalledHeader => 'Aldrig callet';

  @override
  String get repertoireNeverCalledLabel => 'Aldrig callet';

  @override
  String repertoireOfDances(int count, int total) {
    return '$count af $total danse';
  }

  @override
  String repertoireNeverCalledSemantics(int count, int total) {
    return 'Aldrig callet: $count af $total danse';
  }

  @override
  String repertoireNeverCalledDanceSemantics(String title) {
    return '$title: aldrig callet';
  }

  @override
  String get repertoireNotCalledInPeriodLabel => 'Ikke callet i denne periode';

  @override
  String repertoireNotCalledInPeriodSemantics(int count, int total) {
    return 'Ikke callet i denne periode: $count af $total danse';
  }

  @override
  String get repertoireFigureHeader => 'Figurhyppighed';

  @override
  String get repertoireNoFigures =>
      'Ingen af disse danse har indtastede figurer.';

  @override
  String repertoireFigureValue(int dances, int total, int percent, int calls) {
    String _temp0 = intl.Intl.pluralLogic(
      calls,
      locale: localeName,
      other: '$calls calls',
      one: '1 call',
    );
    return 'i $dances af $total danse ($percent %) · $_temp0';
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
    return '$move: i $dances af $total danse, $percent procent; $_temp0 i denne periode';
  }

  @override
  String repertoireShowAll(int count) {
    return 'Vis alle $count';
  }

  @override
  String get repertoireShowFewer => 'Vis færre';

  @override
  String get repertoireAuthorsHeader => 'Forfattere, hvis danse du caller';

  @override
  String repertoireAuthorsSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count forfattere callet i denne periode.',
      one: '1 forfatter callet i denne periode.',
      zero: 'Ingen forfatter callet i denne periode.',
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
    return '$_temp0 ($percent %)';
  }

  @override
  String repertoireShareSemantics(String label, int calls, int percent) {
    String _temp0 = intl.Intl.pluralLogic(
      calls,
      locale: localeName,
      other: '$calls calls',
      one: '1 call',
    );
    return '$label: $_temp0, $percent procent af callene i denne periode';
  }

  @override
  String get repertoireFormationHeader => 'Formationer';

  @override
  String get repertoireVenuesHeader => 'Gentagelser pr. spillested';

  @override
  String get repertoireNoRepeats =>
      'Ingen dans blev callet mere end én gang på samme spillested i denne periode.';

  @override
  String get repertoireVenueUnnamed => 'Unavngivet spillested';

  @override
  String repertoireVenueRepeats(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danse gentaget',
      one: '1 dans gentaget',
    );
    return '$_temp0';
  }

  @override
  String repertoireVenueSemantics(String venue, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danse callet mere end én gang',
      one: '1 dans callet mere end én gang',
    );
    return '$venue: $_temp0';
  }

  @override
  String get settingsExperimentalRepertoireHeader => 'Repertoire';

  @override
  String get settingsExperimentalShowRepertoireTitle => 'Repertoire';

  @override
  String get settingsExperimentalShowRepertoireSubtitle =>
      'Tilføjer Repertoire til Samlingens menu Flere handlinger: dine oftest og sjældnest callede danse, hvad du aldrig har callet, figurhyppighed, forfattere, formationer og gentagelser pr. spillested.';

  @override
  String get importSourceLabelCsv => 'dit eget regneark (CSV)';

  @override
  String get importCsvPickFile => 'Vælg en CSV-fil…';

  @override
  String get importSourceLabelTextDocument =>
      'din egen tekst- eller Markdown-fil';

  @override
  String get importTextHint =>
      'Vælg en .txt- eller .md-fil. Start hver dans med en overskrift (## Title) eller med dens titel efter en tom linje. Skriv detaljer på „Label: value“-linjer (Formation: Improper) og én figur pr. linje (A1 (8) Neighbor swing).';

  @override
  String get importTextPickFile => 'Vælg en tekst- eller Markdown-fil…';

  @override
  String get importTextMapTitle => 'Tilknyt betegnelser';

  @override
  String get importTextMapIntro =>
      'Vælg, hvad hver betegnelse i teksten indeholder. En betegnelse, som intet felt tager, beholdes i callingnoterne med sit navn; vælg Ignorer for at udelade den. Intet tilføjes, før du gennemser og bekræfter.';

  @override
  String get importTextDanceStartLabel => 'Hver dans starter ved';

  @override
  String importTextDanceStartHeading(String marks) {
    return 'En $marks-overskrift';
  }

  @override
  String get importTextDanceStartBlankLine => 'En titel efter en tom linje';

  @override
  String get importTextTargetLabelledNotes => 'Callingnoter, med betegnelsen';

  @override
  String get importTextNotUtf8 =>
      'Denne fil er ikke gemt som UTF-8-tekst, så bogstaver med accent ville komme forkert ind. Gem den igen som UTF-8-tekst, og vælg den fil.';

  @override
  String importTextTooManyDances(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'Denne fil har mere end $limitString danse. Del den op i mindre filer.';
  }

  @override
  String importTextLineTooLong(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'En linje i denne fil er længere end $limitString tegn.';
  }

  @override
  String importTextDanceTooLong(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'En dans i denne fil har mere end $limitString tegn i figurer, noter eller én detalje.';
  }

  @override
  String importTextTooManyLabels(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'Denne fil bruger mere end $limitString forskellige betegnelser.';
  }

  @override
  String get importCsvSaveAsHint =>
      'Vælg i dit regnearksprogram Filer ▸ Gem som (eller Download) og „CSV UTF-8“, og vælg så den fil her.';

  @override
  String get importCsvMapTitle => 'Tilknyt kolonner';

  @override
  String get importCsvMapIntro =>
      'Vælg, hvad hver kolonne indeholder. Kolonner sat til Ignorer udelades. Intet tilføjes, før du har gennemset og bekræftet.';

  @override
  String get importCsvSeparatorLabel => 'Skilletegn';

  @override
  String get importCsvSeparatorComma => 'Komma (,)';

  @override
  String get importCsvSeparatorSemicolon => 'Semikolon (;)';

  @override
  String get importCsvSeparatorTab => 'Tabulator';

  @override
  String get importCsvFirstRowHeader => 'Første række navngiver kolonnerne';

  @override
  String importCsvColumnFallback(int number) {
    return 'Kolonne $number';
  }

  @override
  String get importCsvTargetIgnore => 'Ignorer';

  @override
  String importCsvTargetPhrase(String phrase) {
    return 'Figurer, $phrase';
  }

  @override
  String importCsvTargetNewField(String type) {
    return 'Nyt brugerdefineret felt ($type)';
  }

  @override
  String importCsvTargetExistingField(String name) {
    return 'Brugerdefineret felt: $name';
  }

  @override
  String get importCsvNeedsTitle =>
      'Vælg den kolonne, der indeholder hver dans\' titel.';

  @override
  String get importCsvDefaultFormLabel => 'Type for danse uden angivelse';

  @override
  String get importCsvDefaultFormHint => 'Vælg en type';

  @override
  String get importCsvNeedsDefaultForm =>
      'Vælg typen for danse uden angivelse.';

  @override
  String get importCsvContinue => 'Fortsæt';

  @override
  String get importCsvPreviewHeading => 'Første rækker';

  @override
  String get importCsvNotUtf8 =>
      'Denne fil er ikke gemt som UTF-8-tekst, så bogstaver med accenter ville komme forkert ind. Gem den igen som „CSV UTF-8“ i dit regnearksprogram, og vælg den fil.';

  @override
  String get importCsvTooLarge =>
      'Denne fil er for stor til at importere. Del den op i mindre filer.';

  @override
  String importCsvTooManyRows(int limit) {
    return 'Denne fil har mere end $limit rækker. Del den op i mindre filer.';
  }

  @override
  String importCsvTooManyColumns(int limit) {
    return 'En række i denne fil har mere end $limit kolonner.';
  }

  @override
  String importCsvCellTooLong(int limit) {
    return 'En celle i denne fil er længere end $limit tegn.';
  }

  @override
  String get importCsvUnterminatedQuote =>
      'Denne fil har en celle i anførselstegn, der aldrig slutter, så den kan ikke læses.';

  @override
  String importCsvLargeBatch(int count) {
    return 'Denne fil har $count rækker. Gennemgangen kan tage et stykke tid.';
  }

  @override
  String get importCsvNoRows =>
      'Denne fil har ingen rækker med danse, kun kolonnenavnene.';

  @override
  String calendarImportUpdated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programmer opdateret fra din kalender.',
      one: '1 program opdateret fra din kalender.',
    );
    return '$_temp0';
  }

  @override
  String get calendarImportReviewed =>
      'Kalenderen er tjekket. Intet blev tilføjet eller ændret.';

  @override
  String calendarChangeDate(String before, String after) {
    return 'Dato: $before → $after';
  }

  @override
  String calendarChangeTitle(String before, String after) {
    return 'Titel: $before → $after';
  }

  @override
  String calendarChangeTime(String before, String after) {
    return 'Tid: $before → $after';
  }

  @override
  String calendarChangeVenue(String before, String after) {
    return 'Spillested: $before → $after';
  }

  @override
  String get calendarImportUpdatedHeader => 'Opdateret i din kalender';

  @override
  String get calendarImportChangedHeader => 'Ændret i din kalender';

  @override
  String get calendarImportChangedBody =>
      'Du har arbejdet på disse programmer, så intet ændres, medmindre du sætter flueben.';

  @override
  String get calendarImportFlaggedHeader => 'Aflyst eller væk fra din kalender';

  @override
  String get calendarImportFlaggedBody =>
      'Disse programmer forbliver, som de er, og bliver markeret. Arkivér eller slet dem selv, hvis du ikke længere har brug for dem.';

  @override
  String get calendarFlagCancelled => 'Aflyst i din kalender';

  @override
  String get calendarFlagMissing => 'Ikke længere i din kalender';

  @override
  String get calendarFlagOther => 'Markeret af din kalender';

  @override
  String get calendarFlagFieldLabel => 'Kalendermarkering';

  @override
  String get calendarClearFlag => 'Fjern kalendermarkering';

  @override
  String get calendarClearFlagError =>
      'Kunne ikke fjerne kalendermarkeringen. Prøv igen.';

  @override
  String get calendarOnStartupTitle => 'Importér kalender, når appen starter';

  @override
  String get calendarOnStartupSubtitle =>
      'Slået fra som standard. Når den er slået til, læser appen din kalender én gang ved hver start og siger intet, hvis det ikke lykkes.';

  @override
  String get calendarStartupModeTitle => 'Ved start';

  @override
  String get calendarStartupModeReport => 'Meld nye begivenheder';

  @override
  String get calendarStartupModeAdd => 'Tilføj dem som kladder';

  @override
  String get calendarStartupModeReportSubtitle =>
      'Melder nye begivenheder; intet tilføjes, før du har gennemgået dem.';

  @override
  String get calendarStartupModeAddSubtitle =>
      'Tilføjer nye begivenheder som programkladder, med Fortryd. Ændrede eller aflyste begivenheder bliver kun meldt.';

  @override
  String calendarLastResultFailed(String when) {
    return 'Kunne ikke nå kalenderen ved start ($when)';
  }

  @override
  String calendarLastResultAdded(String when, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kladder tilføjet',
      one: '1 kladde tilføjet',
    );
    return 'Tjekket ved start $when: $_temp0';
  }

  @override
  String calendarLastResultNew(String when, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nye begivenheder',
      one: '1 ny begivenhed',
      zero: 'ingen nye begivenheder',
    );
    return 'Tjekket ved start $when: $_temp0';
  }

  @override
  String calendarStartupFailureNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Kalenderen kunne ikke nås de sidste $count gange, appen startede.',
    );
    return '$_temp0';
  }

  @override
  String get calendarStartupFailureHint =>
      'Tjek kalenderadressen eller din forbindelse.';

  @override
  String calendarStartupNewEvents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nye begivenheder i din kalender.',
      one: '1 ny begivenhed i din kalender.',
    );
    return '$_temp0';
  }

  @override
  String calendarStartupChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ændringer venter på dig.',
      one: '1 ændring venter på dig.',
    );
    return '$_temp0';
  }

  @override
  String get calendarStartupShow => 'Vis';

  @override
  String get calendarStartupReview => 'Gennemgå';

  @override
  String calendarLastResultError(String when) {
    return 'Kunne ikke importere fra kalenderen ved start ($when)';
  }

  @override
  String get savedSearchSaveThis => 'Gem denne søgning…';

  @override
  String savedSearchUpdate(String name) {
    return 'Opdater „$name“';
  }

  @override
  String savedSearchRename(String name) {
    return 'Omdøb „$name“…';
  }

  @override
  String savedSearchDelete(String name) {
    return 'Slet „$name“';
  }

  @override
  String get savedSearchNeedsAttention => 'Kræver opmærksomhed';

  @override
  String get savedSearchUnreadableItem => 'En gemt søgning, der ikke kan åbnes';

  @override
  String get savedSearchUnreadableTitle => 'Kan ikke åbne denne gemte søgning';

  @override
  String get savedSearchUnreadableBody =>
      'Den er gemt af en nyere version af appen, eller den er beskadiget, så den bruges ikke. Du kan slette den og fortryde det.';

  @override
  String get savedSearchSaveDialogTitle => 'Gem denne søgning';

  @override
  String get savedSearchRenameDialogTitle => 'Omdøb gemt søgning';

  @override
  String get savedSearchNameLabel => 'Navn';

  @override
  String savedSearchWindowNotCalled(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ikke callet inden for de seneste $count måneder',
      one: 'Ikke callet inden for den seneste måned',
    );
    return '$_temp0';
  }

  @override
  String savedSearchWindowCalled(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Callet inden for de seneste $count måneder',
      one: 'Callet inden for den seneste måned',
    );
    return '$_temp0';
  }

  @override
  String savedSearchWindowInert(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Gemt periode i callinghistorikken: de seneste $count måneder',
      one: 'Gemt periode i callinghistorikken: den seneste måned',
    );
    return '$_temp0';
  }

  @override
  String get savedSearchTooLargeTitle => 'Søgningen er for stor';

  @override
  String get savedSearchTooLargeBody =>
      'Denne søgning har for mange filtre eller rækker til at blive gemt. Fjern nogle, og gem den så igen.';

  @override
  String get savedSearchLimitTitle => 'For mange gemte søgninger';

  @override
  String savedSearchLimitBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Du kan have op til $count gemte søgninger. Slet en for at gemme en anden.',
      one: 'Du kan have 1 gemt søgning. Slet den for at gemme en anden.',
    );
    return '$_temp0';
  }

  @override
  String get savedSearchNameRefused =>
      'Det navn kan ikke bruges. Prøv et andet.';

  @override
  String get savedSearchFailed =>
      'Det lykkedes ikke med dine gemte søgninger. Prøv igen.';

  @override
  String savedSearchSavedSnack(String name) {
    return '„$name“ gemt';
  }

  @override
  String savedSearchUpdatedSnack(String name) {
    return '„$name“ opdateret';
  }

  @override
  String savedSearchDeletedSnack(String name) {
    return '„$name“ slettet';
  }

  @override
  String savedSearchInUseTitle(String name) {
    return 'Kan ikke slette „$name“';
  }

  @override
  String get savedSearchInUseBody =>
      'Den bruges stadig af disse. Ret eller fjern dem først, og slet den så.';

  @override
  String savedSearchNoticeTitle(String name) {
    return '„$name“ bruger ting, der ikke findes længere:';
  }

  @override
  String get savedSearchNoticeRest =>
      'Resten af søgningen vises. Fjern disse selv for at opdatere den.';

  @override
  String get savedSearchNoticeFieldSkipped =>
      'Et filter på et slettet brugerdefineret felt udelades af resultaterne.';

  @override
  String get savedSearchNoticeClose => 'Luk besked';

  @override
  String savedSearchMissingTag(String name) {
    return 'Tagget $name, som blev slettet';
  }

  @override
  String get savedSearchMissingTagUnnamed => 'Et tag, der blev slettet';

  @override
  String savedSearchMissingAuthor(String name) {
    return 'Forfatteren $name, som blev slettet';
  }

  @override
  String get savedSearchMissingAuthorUnnamed =>
      'En forfatter, der blev slettet';

  @override
  String savedSearchMissingSource(String name) {
    return 'Kilden $name, som blev slettet';
  }

  @override
  String get savedSearchMissingSourceUnnamed => 'En kilde, der blev slettet';

  @override
  String savedSearchMissingLevel(String name) {
    return 'Niveauet $name, som blev slettet';
  }

  @override
  String get savedSearchMissingLevelUnnamed => 'Et niveau, der blev slettet';

  @override
  String savedSearchMissingVenue(String name) {
    return 'Spillestedet $name, som blev slettet';
  }

  @override
  String get savedSearchMissingVenueUnnamed =>
      'Et spillested, der blev slettet';

  @override
  String savedSearchMissingField(String name) {
    return 'Det brugerdefinerede felt $name, som blev slettet';
  }

  @override
  String get savedSearchMissingFieldUnnamed =>
      'Et brugerdefineret felt, der blev slettet';

  @override
  String savedSearchMissingFieldType(String name) {
    return 'Det brugerdefinerede felt $name, hvis type er ændret';
  }

  @override
  String savedSearchMissingFieldChoice(String choice, String name) {
    return 'Valget $choice i $name, som blev fjernet';
  }

  @override
  String get savedSearchMissingFigureDetail =>
      'En figurdetalje i Avanceret, der ikke kan vises';

  @override
  String get savedSearchMissingUserFigure =>
      'En af dine egne figurer, der blev slettet';

  @override
  String get savedSearchMissingInvalid => 'Noget, denne version ikke kan læse';

  @override
  String savedSearchSearchFor(String text) {
    return 'Søg efter „$text“';
  }

  @override
  String savedSearchHighlightedRow(String name, int index, int count) {
    return '$name, $index af $count';
  }

  @override
  String get savedSearchSaveAsNewSearch => 'Gem som ny søgning…';

  @override
  String get settingsCollectionTitle => 'Samling';

  @override
  String get settingsSavedSearchesHeader => 'Gemte søgninger';

  @override
  String get settingsSavedSearchesLoadError =>
      'Kunne ikke indlæse dine gemte søgninger. Intet blev ændret. Prøv igen.';

  @override
  String get settingsSavedSearchesEmpty =>
      'Ingen gemte søgninger endnu. Gem en fra Samlingen: lav en søgning, og vælg så Gem denne søgning… i menuen Flere handlinger.';

  @override
  String settingsSavedSearchRenameTooltip(String name) {
    return 'Omdøb „$name“';
  }

  @override
  String settingsSavedSearchDeleteTooltip(String name) {
    return 'Slet „$name“';
  }

  @override
  String savedSearchGone(String name) {
    return '„$name“ er slettet, her eller på en anden enhed, så intet blev ændret.';
  }

  @override
  String get settingsExperimentalEventRulesHeader => 'Aftenregler';

  @override
  String get settingsExperimentalEventRulesTitle =>
      'Tjek programmer mod dine regler';

  @override
  String get settingsExperimentalEventRulesSubtitle =>
      'Føj regler til et program, f.eks. ingen to Becket-danse i træk, så advarer byggeren dig, når programmet bryder en af dem. Advarsler forhindrer dig aldrig i at gemme eller calle.';

  @override
  String get settingsEventRulesCheckPerformSwapTitle =>
      'Tjek Byt denne dans i Fremfør';

  @override
  String get settingsEventRulesCheckPerformSwapSubtitle =>
      'Når du bytter en dans i Fremfør, markeres hver dans, der ville bryde en af programmets regler, og den vises sidst. Intet udelades.';

  @override
  String get eventRulesManageTitle => 'Administrer regler';

  @override
  String get eventRulesManageSubtitle =>
      'Se, tilføj, rediger, omarranger og slet dine regler.';

  @override
  String get eventRulesEmptyTitle => 'Ingen regler endnu';

  @override
  String get eventRulesEmptyBody =>
      'En regel bruger en af dine gemte søgninger til at sige, hvilke danse den gælder. Vælg Ny regel… for at tilføje en.';

  @override
  String get eventRulesLoadError =>
      'Kunne ikke indlæse dine regler. Intet blev ændret. Prøv igen.';

  @override
  String get eventRuleDeleteFailed => 'Kunne ikke slette reglen. Prøv igen.';

  @override
  String get eventRuleMoveFailed => 'Kunne ikke flytte reglen. Prøv igen.';

  @override
  String get eventRulesNewRule => 'Ny regel…';

  @override
  String get eventRuleEditorNewTitle => 'Ny regel';

  @override
  String get eventRuleEditorEditTitle => 'Rediger regel';

  @override
  String get eventRuleSearchLabel => 'Hvilke danse';

  @override
  String get eventRuleNoSavedSearches =>
      'Gem først en søgning i Samlingen: en regel bruger en gemt søgning til at sige, hvilke danse den gælder.';

  @override
  String get eventRuleSavedSearchGone =>
      'Den gemte søgning blev netop slettet, så reglen blev ikke gemt. Vælg en anden.';

  @override
  String get eventRuleSaveFailed => 'Kunne ikke gemme reglen. Prøv igen.';

  @override
  String eventRuleSaveLimit(int max) {
    return 'Denne enhed har $max regler, det højeste antal. Slet en for at tilføje en anden.';
  }

  @override
  String get eventRuleSearchesUnreadable =>
      'Dine gemte søgninger kan ikke læses lige nu, så ingen kan vælges her.';

  @override
  String get eventRuleQuantifierLabel => 'Hvor mange';

  @override
  String get eventRuleQuantifierAtMost => 'Højst';

  @override
  String get eventRuleQuantifierAtLeast => 'Mindst';

  @override
  String get eventRuleQuantifierNone => 'Ingen';

  @override
  String get eventRuleCountLabel => 'Antal danse';

  @override
  String eventRuleCountInvalid(int max) {
    return 'Indtast et helt tal fra 1 til $max.';
  }

  @override
  String get eventRuleCountOnlyOne =>
      'Indtast 1, det eneste tal, der er tilladt her.';

  @override
  String get eventRuleScopeLabel => 'Hvor';

  @override
  String get eventRuleScopeWholeProgram => 'Hele programmet';

  @override
  String get eventRuleScopeBeforeFirstBreak => 'Før første pause';

  @override
  String get eventRuleScopeAfterFirstBreak => 'Efter første pause';

  @override
  String get eventRuleScopeNeighbouring => 'To vilkårlige nabodanse';

  @override
  String get eventRuleNicknameLabel => 'Kaldenavn (valgfrit)';

  @override
  String get eventRuleNicknameHelp =>
      'Vises over reglens sætning og findes af regelvælgerens søgning.';

  @override
  String eventRuleSpokenTitle(String nickname, String sentence) {
    return '$nickname ($sentence)';
  }

  @override
  String get eventRulesOrderTitle => 'Regelrækkefølge';

  @override
  String get eventRulesOrderManual => 'Min rækkefølge';

  @override
  String get eventRulesOrderManualSubtitle =>
      'Regelvælgeren viser dine regler i den rækkefølge, du har givet dem i Administrer regler.';

  @override
  String get eventRulesOrderMostUsed => 'Mest brugte';

  @override
  String get eventRulesOrderMostUsedSubtitle =>
      'Regelvælgeren viser først de regler, dine programmer bruger mest, uden at tælle programmer i For nylig slettet.';

  @override
  String eventRulesDragToReorder(String rule) {
    return 'Træk for at flytte $rule';
  }

  @override
  String eventRuleSentenceAtMostWhole(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Højst $count danse, der matcher „$search“, i hele programmet',
      one: 'Højst 1 dans, der matcher „$search“, i hele programmet',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtMostBefore(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Højst $count danse, der matcher „$search“, før første pause',
      one: 'Højst 1 dans, der matcher „$search“, før første pause',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtMostAfter(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Højst $count danse, der matcher „$search“, efter første pause',
      one: 'Højst 1 dans, der matcher „$search“, efter første pause',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtMostNeighbouring(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Højst $count danse, der matcher „$search“, i to vilkårlige nabodanse',
      one: 'Højst 1 dans, der matcher „$search“, i to vilkårlige nabodanse',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtLeastWhole(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mindst $count danse, der matcher „$search“, i hele programmet',
      one: 'Mindst 1 dans, der matcher „$search“, i hele programmet',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtLeastBefore(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mindst $count danse, der matcher „$search“, før første pause',
      one: 'Mindst 1 dans, der matcher „$search“, før første pause',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtLeastAfter(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mindst $count danse, der matcher „$search“, efter første pause',
      one: 'Mindst 1 dans, der matcher „$search“, efter første pause',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtLeastNeighbouring(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Mindst $count danse, der matcher „$search“, i to vilkårlige nabodanse',
      one: 'Mindst 1 dans, der matcher „$search“, i to vilkårlige nabodanse',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceNoneWhole(String search) {
    return 'Ingen dans, der matcher „$search“, i hele programmet';
  }

  @override
  String eventRuleSentenceNoneBefore(String search) {
    return 'Ingen dans, der matcher „$search“, før første pause';
  }

  @override
  String eventRuleSentenceNoneAfter(String search) {
    return 'Ingen dans, der matcher „$search“, efter første pause';
  }

  @override
  String eventRuleSentenceNoneNeighbouring(String search) {
    return 'Ingen dans, der matcher „$search“, i to vilkårlige nabodanse';
  }

  @override
  String get eventRuleSentenceUnreadable =>
      'En regel fra en nyere version af appen';

  @override
  String get eventRuleSearchUnknown => '…';

  @override
  String get eventRuleAttentionUnreadable =>
      'Lavet af en nyere version af appen, så den tjekkes ikke.';

  @override
  String get eventRuleAttentionSearchGone =>
      'Dens gemte søgning er slettet eller kan ikke læses, så den tjekkes ikke.';

  @override
  String get eventRuleAttentionUnresolvable =>
      'Dens gemte søgning bruger ting, der ikke findes længere, så den tjekkes ikke:';

  @override
  String programsRulesButton(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Regler ($count)',
      zero: 'Regler',
    );
    return '$_temp0';
  }

  @override
  String get programsRulesLabel => 'Regler';

  @override
  String get programsRulesPickerTitle => 'Regler for dette program';

  @override
  String get programsRulesPickerEmpty => 'Du har ingen regler endnu.';

  @override
  String get programsRulesPickerSearchHint => 'Søg i regler';

  @override
  String get programsRulesPickerSearchClear => 'Ryd søgning';

  @override
  String programsRulesPickerNoMatches(String query) {
    return 'Ingen regel matcher „$query“.';
  }

  @override
  String programsRulesPickerNewNamed(String nickname) {
    return 'Ny regel „$nickname“…';
  }

  @override
  String programsRulesStripBroken(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count regler ikke opfyldt',
      one: '1 regel ikke opfyldt',
    );
    return '$_temp0';
  }

  @override
  String programsRulesStripAttention(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count regler kræver opmærksomhed',
      one: '1 regel kræver opmærksomhed',
    );
    return '$_temp0';
  }

  @override
  String programsRuleBreachMatching(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count matchende danse',
      one: '1 matchende dans',
      zero: 'Ingen matchende danse',
    );
    return '$_temp0';
  }

  @override
  String programsRuleBreachPairs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count par nabodanse',
      one: '1 par nabodanse',
    );
    return '$_temp0';
  }

  @override
  String programsRuleBreachDances(String titles) {
    return 'Danse: $titles';
  }

  @override
  String programsRuleBreachIfCalled(String title) {
    return 'Hvis du caller $title';
  }

  @override
  String get programsSlotRuleMarker => 'Bryder en regel';

  @override
  String get programsSlotRuleMarkerAlternate =>
      'Bryder en regel, hvis den calles';

  @override
  String programsSlotRuleMarkerSemantic(int count, String rules) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Bryder $count regler: $rules',
      one: 'Bryder reglen: $rules',
    );
    return '$_temp0';
  }

  @override
  String programsSlotRuleMarkerAlternateSemantic(int count, String rules) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Bryder $count regler, hvis den calles: $rules',
      one: 'Bryder reglen, hvis den calles: $rules',
    );
    return '$_temp0';
  }

  @override
  String get savedSearchInUseRulesOff =>
      'Aftenregler er slået fra, men med Administrer regler kan du ændre dine regler nu. Slå „Tjek programmer mod dine regler“ til under Indstillinger ▸ Eksperimentelt ▸ Aftenregler for at tjekke programmer mod dem.';

  @override
  String programsRulesPickerFull(int max) {
    return 'Dette program bruger $max regler, det højeste antal. Fjern fluebenet ved en for at tilføje en anden.';
  }

  @override
  String get programTemplateRulesLabel => 'Regler';

  @override
  String get programTemplateRulesNone => 'Ingen';

  @override
  String programTemplateDuplicateSearchGone(String label) {
    return 'Kunne ikke duplikere: den gemte søgning til slotreglen „$label“ er slettet. Rediger eller fjern reglen, og prøv igen.';
  }

  @override
  String get programTemplateSlotRuleNotSavedSearchGone =>
      'Den gemte søgning blev netop slettet, så slotreglen blev ikke gemt.';

  @override
  String get programTemplateRulesHelp =>
      'Tilføjes til hvert nyt program, der laves ud fra denne skabelon.';

  @override
  String programTemplateRuleRemoved(String rule) {
    return 'Fjernet: $rule';
  }

  @override
  String get programTemplateRuleRemovedUnknown =>
      'En regel, der ikke er på denne enhed';

  @override
  String get programTemplateRulesPickerTitle => 'Regler for denne skabelon';

  @override
  String programTemplateRulesPickerFull(int max) {
    return 'Denne skabelon bruger $max regler, det højeste antal. Fjern fluebenet ved en for at tilføje en anden.';
  }

  @override
  String programsRulesPickerNotHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count regler findes ikke på denne enhed',
      one: '1 regel findes ikke på denne enhed',
    );
    return '$_temp0';
  }

  @override
  String get programsRulesPickerNotHereHelp =>
      'Tilføjet på en anden enhed og stadig på vej, eller væk for altid. Fjern tager dem af dette program.';

  @override
  String get programTemplateRulesPickerNotHereHelp =>
      'Tilføjet på en anden enhed og stadig på vej, eller væk for altid. Fjern tager dem af denne skabelon.';

  @override
  String get programsRulesPickerUnreadable =>
      'Dine regler kan ikke læses lige nu.';

  @override
  String get programsRulesChangeFailed =>
      'Kunne ikke ændre dette programs regler. Prøv igen.';

  @override
  String get eventRuleCountNeighbouringHelp =>
      'To nabodanse rummer højst 2 matchende danse.';

  @override
  String settingsSyncNoticeCountEventRule(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count aftenregler',
      one: '1 aftenregel',
    );
    return '$_temp0';
  }

  @override
  String get syncReviewKindEventRule => 'Aftenregel';

  @override
  String get danceEditorFigureNeedsValues =>
      'Udfyld hvert felt i denne figur, før du gemmer.';

  @override
  String get danceEditorSaveNeedsFigureValues =>
      'Nogle figurer har stadig tomme felter. Udfyld dem for at gemme.';

  @override
  String get programTemplateAddSlotRule => 'Tilføj slotregel';

  @override
  String get programTemplateSlotRuleBadge => 'Slotregel';

  @override
  String programTemplateSlotEditTooltip(int position, String name) {
    return 'Slot $position, $name: rediger';
  }

  @override
  String programTemplateSlotDeleteTooltip(int position, String name) {
    return 'Slot $position, $name: slet';
  }

  @override
  String programTemplateSlotMoveUpTooltip(int position, String name) {
    return 'Slot $position, $name: flyt op';
  }

  @override
  String programTemplateSlotMoveDownTooltip(int position, String name) {
    return 'Slot $position, $name: flyt ned';
  }

  @override
  String programTemplateSlotRuleSubtitle(String name) {
    return 'Udfyldes fra den gemte søgning „$name“';
  }

  @override
  String get programTemplateSlotRuleSearchGone =>
      'Dens gemte søgning er slettet';

  @override
  String get programTemplateSlotRuleDialogTitle => 'Tilføj slotregel';

  @override
  String get programTemplateSlotRuleDialogBody =>
      'Beskriv en slags dans i stedet for at nævne én. Et program lavet ud fra denne skabelon viser den som en pladsholder, som du udfylder fra den gemte søgning.';

  @override
  String get programTemplateSlotRuleLabel => 'Etiket';

  @override
  String get programTemplateSlotRuleLabelHint => 'Let improper-åbner';

  @override
  String get programTemplateSlotRuleSearch => 'Gemt søgning';

  @override
  String get programTemplateSlotRuleNoSearches =>
      'En slotregel bruger en gemt søgning. Gem først en søgning i Samling, og vælg den så her.';

  @override
  String get programsPlaceholderSubtitle => 'Pladsholder';

  @override
  String get programsFillPlaceholderButton => 'Udfyld';

  @override
  String programsFillPlaceholderSemantics(String label) {
    return 'Udfyld „$label“ med en dans';
  }

  @override
  String programsFillSheetTitle(String label) {
    return 'Udfyld „$label“';
  }

  @override
  String programsFillSearchGone(String label) {
    return 'Den gemte søgning for „$label“ er slettet, så alle danse vises.';
  }

  @override
  String programsFillSearchUnresolvable(String label, String name) {
    return '„$label“ kan ikke bruge sin gemte søgning „$name“, som bruger ting, der ikke findes længere, så alle danse vises:';
  }

  @override
  String savedSearchUsedBySlotRule(String rule, String template) {
    return 'Slotreglen „$rule“ i skabelonen $template';
  }

  @override
  String get programTemplateSlotRuleSearchUnreadable =>
      'Dens gemte søgning kan ikke åbnes';

  @override
  String get programTemplateSlotRuleEditTitle => 'Rediger slotregel';

  @override
  String get programTemplateSlotRuleLabelBreak =>
      '„Break“ markerer en pause i programmet, så en slotregel kan ikke bruge det som etiket.';

  @override
  String programsFillSearchUnreadable(String label) {
    return 'Den gemte søgning for „$label“ kan ikke åbnes: den er gemt af en nyere version af appen, eller den er beskadiget. Alle danse vises.';
  }

  @override
  String get settingsExperimentalSeriesHeader => 'Weekender og serier';

  @override
  String get settingsExperimentalSeriesTitle => 'Tjek flere programmer samlet';

  @override
  String get settingsExperimentalSeriesSubtitle =>
      'Vælg „Vælg programmer“ under Flere handlinger på programlisten, vælg to eller flere, og se én matrix på tværs af dem og de danse, de gentager. Intet nyt gemmes.';

  @override
  String get programsSelectPrograms => 'Vælg programmer';

  @override
  String programsSelectProgramLabel(String title) {
    return 'Vælg $title';
  }

  @override
  String get programsCombinedView => 'Samlet visning';

  @override
  String get programsCombinedViewNeedsTwo => 'Vælg mindst to programmer';

  @override
  String get programsCombinedRepeatsTab => 'Gentagelser';

  @override
  String get programsCombinedLoadError =>
      'Kunne ikke indlæse programmerne. Intet blev ændret. Prøv igen.';

  @override
  String get programsCombinedGoneTitle => 'Programmerne findes ikke længere';

  @override
  String get programsCombinedGoneBody =>
      'De programmer, du valgte, er blevet slettet. Gå tilbage til programlisten for at vælge andre.';

  @override
  String programsCombinedBlockLabel(String title, String date) {
    return '$title · $date';
  }

  @override
  String programsCombinedRowInProgram(String title, String program) {
    return '$title, i $program';
  }

  @override
  String get programsCombinedPdfTitle => 'Samlet matrix';

  @override
  String get programsCombinedRepeatsEmptyTitle => 'Ingen gentagne danse';

  @override
  String get programsCombinedRepeatsEmptyBody =>
      'Ingen dans optræder i mere end ét af disse programmer.';

  @override
  String programsCombinedRepeatsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count danse optræder i mere end ét program',
      one: '1 dans optræder i mere end ét program',
    );
    return '$_temp0';
  }

  @override
  String programsCombinedRepeatProgramCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'I $count programmer',
      one: 'I 1 program',
    );
    return '$_temp0';
  }

  @override
  String get programsCombinedRepeatAlternateChip => 'Kun alternativ i nogle';

  @override
  String programsCombinedRepeatUse(String program, String position) {
    return '$program: $position';
  }

  @override
  String programsCombinedPositionDance(int number) {
    return 'dans $number';
  }

  @override
  String programsCombinedPositionAlternateFor(int number) {
    return 'alternativ til dans $number';
  }

  @override
  String get programsCombinedPositionAlternate => 'alternativ';

  @override
  String get programsCombinedRepeatAlternateEverywhereChip => 'Kun alternativ';

  @override
  String get danceCheckTooltip => 'Koreografitjek (eksperimentelt)';

  @override
  String get danceCheckRunning => 'Tjekker koreografien…';

  @override
  String get danceCheckWorks => 'Verificeret';

  @override
  String get danceCheckWorksIfProgressionAssumed =>
      'Verificeret, progression antaget';

  @override
  String get danceCheckDoesNotProgress => 'Progresserer ikke';

  @override
  String get danceCheckFigureDidNotFit => 'En figur passede ikke';

  @override
  String get danceCheckCannotCheckYet => 'Kan ikke tjekkes endnu';

  @override
  String get danceCheckWorksBody =>
      'Hver figur kan danses derfra, hvor danserne står, og sættet progresserer, som dansen angiver.';

  @override
  String get danceCheckWorksIfProgressionAssumedBody =>
      'Hver figur kan danses, og sættet progresserer, hvis dansen progresserer dér, hvor tjekket antog.';

  @override
  String get danceCheckAssumedNote =>
      'Dansen angiver ikke, hvor den progresserer, så tjekket antog, at det sker her:';

  @override
  String get danceCheckAssumedHint =>
      'Hvis dansen progresserer et andet sted, så markér den figur som progressionen, når du redigerer dansen.';

  @override
  String get danceCheckDoesNotProgressBody =>
      'Hver figur kan danses, men danserne ender ikke dér, hvor dansens progression siger, de skal.';

  @override
  String get danceCheckFigureDidNotFitBody =>
      'Denne figur kunne ikke danses derfra, hvor danserne stod:';

  @override
  String get danceCheckNoFigurePerformsProgression =>
      'Ingen figur udfører den progression, dansen beskriver.';

  @override
  String get danceCheckFreeTextBody =>
      'En figur er skrevet som fritekst, som tjekket ikke kan læse.';

  @override
  String get danceCheckFreeTextFigureBody =>
      'Denne figur er helt eller delvist fritekst, som tjekket ikke kan læse:';

  @override
  String get danceCheckNoFiguresBody =>
      'Denne dans har ingen figurer at tjekke.';

  @override
  String get danceCheckNotYetFigureBody =>
      'Tjekket kan endnu ikke håndtere denne figur eller en af dens indstillinger:';

  @override
  String get danceCheckNotYetDanceBody =>
      'Tjekket kan endnu ikke håndtere en af dansens figurer, dens formation eller dens progression.';

  @override
  String danceCheckProgressionNoneBody(String progression) {
    return 'Dansens progression er „$progression“, og tjekket håndterer kun danse, der progresserer.';
  }

  @override
  String get danceCheckUnreadableBody => 'Figurerne kunne ikke læses.';

  @override
  String get danceCheckInternalErrorBody =>
      'Tjekket stødte selv på et problem med denne dans.';

  @override
  String get danceCheckExperimentalNote =>
      'Dette tjek er eksperimentelt. Det danser figurerne i rækkefølge og fortæller, hvad det fandt, ikke en dom over dansen: det kender måske endnu ikke den sædvanlige tolkning af alle figurer.';

  @override
  String danceCheckFigureInPart(String part, String figure) {
    return '$part: $figure';
  }

  @override
  String danceCheckFigureNumbered(int number, String figure) {
    return 'Figur $number: $figure';
  }

  @override
  String get settingsExperimentalCheckChoreographyHeader => 'Dansvalidering';

  @override
  String get settingsExperimentalCheckChoreographyTitle => 'Tjek koreografi';

  @override
  String get settingsExperimentalCheckChoreographySubtitle =>
      'Viser i en contras detaljer og i editoren, om dens figurer kan danses i rækkefølge og får sættet til at progressere. Det, tjekket viser, kan være en mangel i tjekket, ikke i dansen.';

  @override
  String get danceCheckFigureDidNotFitUnnamedBody =>
      'En figur kunne ikke danses derfra, hvor danserne stod.';

  @override
  String get danceCheckAssumedUnnamedNote =>
      'Dansen angiver ikke, hvor den progresserer, så tjekket antog hvor.';

  @override
  String get danceCheckNoProgressionBody =>
      'Dansen angiver ikke, hvilken figur der er dens progression, så tjekket kan ikke se, hvor sættet skal ende.';

  @override
  String get danceCheckNoProgressionHint =>
      'Markér den figur, hvor dansen progresserer, når du redigerer dansen, så kan tjekket køre.';
}
