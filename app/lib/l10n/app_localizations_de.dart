// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'Caller\'s Compendium';

  @override
  String get danceEditorAddedMeanwhileAnnouncement =>
      'Ein Meanwhile-Container wurde hinzugefügt.';

  @override
  String get danceEditorAddedModifierAnnouncement =>
      'Ein Modifier-Container wurde hinzugefügt.';

  @override
  String get danceEditorAddedSequenceAnnouncement =>
      'Ein Sequenz-Container wurde hinzugefügt.';

  @override
  String get navCollection => 'Sammlung';

  @override
  String get settingsDefaultsMeanwhileTitle => 'Meanwhile-Standards';

  @override
  String get settingsDefaultsMeanwhileSubtitle =>
      'Die Seitenfiguren, die beim Hinzufügen eines Meanwhile-Containers verwendet werden. Leere die Liste für zwei leere Seiten; eine konfigurierte Seite erhält eine leere Begleitseite. Du kannst den Container nach dem Einfügen bearbeiten.';

  @override
  String get settingsDefaultsModifierTitle => 'Modifier-Standards';

  @override
  String get settingsDefaultsModifierSubtitle =>
      'Die Figuren, die beim Hinzufügen eines Modifier-Containers eingefügt werden. Leere die Einstellung für zwei leere Figuren; eine konfigurierte Figur erhält eine leere Begleitfigur.';

  @override
  String get navPrograms => 'Programme';

  @override
  String get navSettings => 'Einstellungen';

  @override
  String get navGlossary => 'Glossar';

  @override
  String get navGuide => 'Leitfaden';

  @override
  String get navGuideTooltip => 'Benutzerhandbuch';

  @override
  String get navSearch => 'Suche';

  @override
  String navSearchTooltip(String hint) {
    return 'Suchen ($hint)';
  }

  @override
  String get menuFile => 'Ablage';

  @override
  String get menuNewDance => 'Neuer Tanz';

  @override
  String get menuImportDances => 'Tänze importieren …';

  @override
  String get menuClose => 'Schließen';

  @override
  String get menuSettings => 'Einstellungen …';

  @override
  String get menuView => 'Darstellung';

  @override
  String get menuWindow => 'Fenster';

  @override
  String get menuHelp => 'Hilfe';

  @override
  String get menuUserGuide => 'Benutzerhandbuch';

  @override
  String get appBootstrapPreparing => 'Bibliothek wird vorbereitet';

  @override
  String get appBootstrapRebuildingIndex => 'Suchindex wird neu aufgebaut';

  @override
  String appBootstrapRebuildingIndexProgress(int percent) {
    return 'Suchindex wird neu aufgebaut… $percent%';
  }

  @override
  String get appBootstrapError =>
      'Deine Bibliothek konnte nicht vorbereitet werden. Versuche es erneut.';

  @override
  String get appBootstrapCopyDetails => 'Details kopieren';

  @override
  String get appBootstrapCopiedDetails => 'Kopiert';

  @override
  String get appBootstrapLogHint =>
      'Die Details wurden auch in das Diagnoseprotokoll im Support-Ordner der App geschrieben.';

  @override
  String get appBootstrapReleasesLink => 'Releases-Seite öffnen';

  @override
  String get appBootstrapBugReportLink => 'Fehler melden';

  @override
  String appBootstrapEmailLink(String address) {
    return 'E-Mail an $address senden';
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

    return 'Deine Daten verwenden Speicherformat $fileVersionString. Diese Version der App liest bis Format $appVersionString.';
  }

  @override
  String get migrationDowngradeMessage =>
      'Diese Daten wurden mit einer neueren Version von Caller\'s Compendium erstellt. Aktualisiere die App und öffne sie dann erneut.';

  @override
  String get migrationRelocationBothExist =>
      'Caller\'s Compendium wurde nicht gestartet, weil gespeicherte Datendateien am neuen Speicherort und zusätzlich in einem Ordner gefunden wurden, den eine frühere Version verwendet hat. Es wurde nichts geändert oder gelöscht. Behalte die gewünschte Kopie, verschiebe die andere an einen anderen Ort und öffne die App dann erneut. Der FAQ-Eintrag „Wo werden meine Daten gespeichert?“ nennt die Speicherorte.';

  @override
  String get migrationRelocationMultipleLegacy =>
      'Caller\'s Compendium wurde nicht gestartet, weil gespeicherte Daten in mehr als einem Ordner gefunden wurden, den frühere Versionen verwendet haben. Es wurde nichts geändert oder gelöscht. Behalte die gewünschte Kopie, verschiebe die anderen an einen anderen Ort und öffne die App dann erneut. Der FAQ-Eintrag „Wo werden meine Daten gespeichert?“ nennt die Speicherorte.';

  @override
  String get migrationRelocationFailed =>
      'Caller\'s Compendium wurde nicht gestartet, weil das Verschieben deiner gespeicherten Daten an den neuen Speicherort nicht abgeschlossen werden konnte. Es wurde nichts gelöscht. Schaffe Speicherplatz, schließe andere Programme, die die Daten möglicherweise verwenden, oder prüfe die Ordnerberechtigungen und öffne die App dann erneut, um es noch einmal zu versuchen.';

  @override
  String get migrationRelocationLegacyUnreachable =>
      'Caller\'s Compendium wurde nicht gestartet, weil dein Dokumente-Ordner nicht erreichbar war, in dem frühere Versionen deine gespeicherten Daten abgelegt haben. Es wurde nichts geändert oder angelegt. Liegt der Dokumente-Ordner auf einem anderen Laufwerk oder in einem Netzwerkordner, verbinde ihn erneut und öffne die App dann noch einmal. Hast du keinen Dokumente-Ordner, lege einen leeren an und öffne die App dann noch einmal. Der FAQ-Eintrag „Wo werden meine Daten gespeichert?“ erklärt mehr.';

  @override
  String get migrationRelocationCopiesHeading =>
      'Größe und letzte Änderung jeder Kopie (die größere, zuletzt geänderte Kopie ist meist deine Bibliothek):';

  @override
  String get migrationRelocationCopyNewLocation => 'Neuer Speicherort';

  @override
  String get migrationRelocationCopyDocuments => 'Dokumente-Ordner';

  @override
  String get migrationRelocationCopyEarlierAppFolder =>
      'Früherer App-Datenordner';

  @override
  String migrationRelocationCopyDetails(
    String location,
    int kilobytes,
    String date,
  ) {
    final intl.NumberFormat kilobytesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String kilobytesString = kilobytesNumberFormat.format(kilobytes);

    return '$location: $kilobytesString KB, zuletzt geändert $date';
  }

  @override
  String migrationSnapshotAbortedMessage(String cause) {
    return 'Caller\'s Compendium wurde nicht gestartet, weil vor Änderungen an deinen gespeicherten Daten keine automatische Sicherung erstellt werden konnte. ${cause}Schaffe Speicherplatz (oder repariere den Sicherungsordner) und öffne die App dann erneut – oder öffne sie erneut und fahre ohne Sicherung fort.';
  }

  @override
  String get migrationSnapshotCauseDiskFull =>
      'Auf deinem Gerät ist offenbar wenig Speicherplatz frei.';

  @override
  String get migrationSnapshotCauseUnwritableBackupsDir =>
      'Der Ordner für automatische Sicherungen ist nicht beschreibbar.';

  @override
  String get migrationSnapshotCauseDatabaseInUse =>
      'Eine andere App hat deine Bibliothek geöffnet, daher würden einer jetzt erstellten Sicherung deine neuesten Änderungen fehlen. Schließe alle anderen Apps, die deine Bibliothek geöffnet haben, und versuche es dann erneut.';

  @override
  String get migrationSnapshotInUseConsentBody =>
      'Bevor deine gespeicherten Daten geändert werden, erstellt Caller\'s Compendium eine automatische Sicherung, damit sich die Änderungen rückgängig machen lassen, falls etwas schiefgeht. Gerade hat eine andere App deine Bibliothek geöffnet, daher würden einer jetzt erstellten Sicherung deine neuesten Änderungen fehlen.\n\nWenn du ohne Sicherung fortfährst und die Änderungen unterbrochen werden, könnten einige deiner Tänze oder Programme verloren gehen. Du kannst Caller\'s Compendium beenden, alle anderen Apps schließen, die deine Bibliothek geöffnet haben, und Caller\'s Compendium dann erneut öffnen, um es noch einmal zu versuchen.';

  @override
  String get migrationSnapshotInUseAbortedMessage =>
      'Caller\'s Compendium wurde nicht gestartet, weil eine andere App deine Bibliothek geöffnet hat, sodass der automatischen Sicherung vor Änderungen an deinen gespeicherten Daten deine neuesten Änderungen fehlen würden. Schließe alle anderen Apps, die deine Bibliothek geöffnet haben, und öffne Caller\'s Compendium dann erneut – oder öffne es erneut und fahre ohne Sicherung fort.';

  @override
  String get migrationSnapshotConsentTitle =>
      'Sicherung deiner Daten fehlgeschlagen';

  @override
  String migrationSnapshotConsentBody(String cause) {
    return 'Bevor deine gespeicherten Daten geändert werden, erstellt Caller\'s Compendium eine automatische Sicherung, damit sich die Änderungen rückgängig machen lassen, falls etwas schiefgeht. Diese Sicherung konnte diesmal nicht erstellt werden.$cause\n\nWenn du ohne Sicherung fortfährst und die Änderungen unterbrochen werden, könnten einige deiner Tänze oder Programme verloren gehen. Du kannst die App beenden, Speicherplatz schaffen (oder den Sicherungsordner reparieren) und sie erneut öffnen, um es noch einmal zu versuchen.';
  }

  @override
  String get migrationSnapshotConsentQuit => 'Beenden';

  @override
  String get migrationSnapshotConsentProceed => 'Ohne Sicherung fortfahren';

  @override
  String get migrationBelowFloorHeadline =>
      'Diese Daten stammen aus einer Version, die zu alt ist zum Öffnen';

  @override
  String migrationBelowFloorBody(String bridgeTag) {
    return 'Deine Daten können wiederhergestellt werden. Installiere $bridgeTag, öffne die App einmal, damit sie deine Daten aktualisiert, und installiere dann diese Version erneut.\n\nWenn du lieber neu beginnen möchtest, nutze die Optionen unten – deine aktuellen Daten gehen dabei verloren.';
  }

  @override
  String migrationBelowFloorBodyAndroid(String bridgeTag) {
    return 'Deine Daten sind noch auf diesem Gerät, aber diese Version kann sie hier nicht aktualisieren. Deinstalliere die App nicht: Dabei werden deine Daten gelöscht, und Android installiert $bridgeTag ohnehin nicht über diese Version. Damit deine Daten erhalten bleiben, wähle „Eine Kopie deiner Daten teilen“ und speichere die Datei außerhalb der App, zum Beispiel auf einem Computer oder in einem Cloud-Speicher. Ein Computer mit $bridgeTag kann sie aktualisieren, und diese App kann sie dann wiederherstellen: siehe „So aktualisierst du sie auf einem Computer“.\n\nWenn du lieber neu beginnen möchtest, nutze die Optionen unten – deine aktuellen Daten gehen dabei verloren.';
  }

  @override
  String migrationBelowFloorBodyIos(String bridgeVersion) {
    return 'Deine Daten sind noch auf diesem Gerät, aber diese Version kann sie hier nicht aktualisieren. Lösche die App nicht: Dabei werden deine Daten gelöscht. Damit deine Daten erhalten bleiben, wähle „Eine Kopie deiner Daten teilen“ und speichere die Datei außerhalb der App, zum Beispiel auf einem Computer oder in einem Cloud-Speicher. Ein Computer mit Version $bridgeVersion kann sie aktualisieren, und diese App kann sie dann wiederherstellen: siehe „So aktualisierst du sie auf einem Computer“.\n\nWenn du die Beta in TestFlight nutzt, brauchst du vielleicht keinen Computer. Öffne in TestFlight Caller\'s Compendium und suche unter „Frühere Builds“ nach Version $bridgeVersion. Wenn sie dort steht, installiere sie, öffne die App einmal, damit sie deine Daten aktualisiert, und installiere dann wieder den neuesten Build.\n\nWenn du lieber neu beginnen möchtest, nutze die Optionen unten – deine aktuellen Daten gehen dabei verloren.';
  }

  @override
  String get migrationBelowFloorShareCopy => 'Eine Kopie deiner Daten teilen';

  @override
  String get migrationBelowFloorShareBackup => 'Kopie teilen';

  @override
  String get migrationBelowFloorBackupKeptInApp =>
      'Die Sicherung liegt in der App, wo du sie nicht öffnen kannst. Wenn du eine Kopie behalten willst, die du auf einem Computer nutzen kannst, wähle vor dem Zurücksetzen „Kopie teilen“.';

  @override
  String get migrationBelowFloorShareCopyFailedTitle =>
      'Kopie konnte nicht erstellt werden';

  @override
  String get migrationBelowFloorShareCopyFailedBody =>
      'Es wurde nichts geteilt, und deine Daten wurden nicht geändert. Gib etwas Speicherplatz frei und versuche es dann erneut.';

  @override
  String get migrationBelowFloorShareSheetFailedTitle =>
      'Das Teilen-Menü ließ sich nicht öffnen';

  @override
  String get migrationBelowFloorShareSheetFailedBody =>
      'Die Kopie wurde erstellt, konnte aber nicht geteilt werden. Deine Daten wurden nicht geändert. Versuche es erneut.';

  @override
  String get migrationBelowFloorComputerGuide =>
      'So aktualisierst du sie auf einem Computer';

  @override
  String migrationBelowFloorGetBridge(String bridgeTag) {
    return '$bridgeTag holen';
  }

  @override
  String get migrationBelowFloorStartFresh => 'Stattdessen neu beginnen';

  @override
  String get migrationBelowFloorBackUpAndReset => 'Sichern + Zurücksetzen';

  @override
  String get migrationBelowFloorResetOnly => 'Nur zurücksetzen';

  @override
  String get migrationBelowFloorBackupFailedTitle => 'Sicherung fehlgeschlagen';

  @override
  String get migrationBelowFloorBackupFailedBody =>
      'Die Sicherung konnte nicht geschrieben werden, daher wurden deine Daten nicht zurückgesetzt. Schaffe etwas Speicherplatz und versuche es dann erneut.';

  @override
  String get migrationBelowFloorResetConfirmTitle => 'App-Daten zurücksetzen?';

  @override
  String get migrationBelowFloorResetConfirmBody =>
      'Eine Sicherung wurde gespeichert. Das Zurücksetzen ersetzt deine aktuellen Daten durch eine neue, leere Datenbank.';

  @override
  String get migrationBelowFloorResetConfirmAction => 'Zurücksetzen';

  @override
  String migrationBelowFloorBackupSavedAt(String backupPath) {
    return 'Sicherung gespeichert unter: $backupPath';
  }

  @override
  String migrationBelowFloorDiagnosticLogSavedAt(String logPath) {
    return 'Diagnoseprotokoll gespeichert unter: $logPath';
  }

  @override
  String get migrationBelowFloorResetOnlyConfirmBody =>
      'Es wird keine Sicherung erstellt. Beim Zurücksetzen werden alle deine aktuellen Daten dauerhaft gelöscht und durch eine neue, leere Datenbank ersetzt. Das lässt sich nicht rückgängig machen.';

  @override
  String get migrationBelowFloorWipeFailedTitle =>
      'Zurücksetzen fehlgeschlagen';

  @override
  String get migrationBelowFloorWipeFailedBody =>
      'Die Datenbankdatei konnte nicht gelöscht werden. Deine Daten wurden nicht verändert. Schließe andere Apps, die möglicherweise auf die Datei zugreifen, und versuche es dann erneut.';

  @override
  String get confirmDeleteTitle => 'Löschen?';

  @override
  String confirmDeleteBody(String itemLabel) {
    return '„$itemLabel“ wird gelöscht. Du kannst dies rückgängig machen.';
  }

  @override
  String confirmDeleteDancesBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tänze werden gelöscht. Du kannst dies rückgängig machen.',
      one: '1 Tanz wird gelöscht. Du kannst dies rückgängig machen.',
    );
    return '$_temp0';
  }

  @override
  String confirmDeleteDancesNotShownBody(int count, int notShown) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Tänze werden gelöscht, davon $notShown durch deine Suche ausgeblendet. Du kannst dies rückgängig machen.',
      one:
          '1 Tanz wird gelöscht. Deine Suche blendet ihn aus. Du kannst dies rückgängig machen.',
    );
    return '$_temp0';
  }

  @override
  String confirmDeleteProgramHistoryBody(String itemLabel, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Tänze verlieren dieses Programm aus ihrem Calling-Verlauf.',
      one: '1 Tanz verliert dieses Programm aus seinem Calling-Verlauf.',
    );
    return '„$itemLabel“ wird gelöscht. $_temp0 Du kannst dies rückgängig machen.';
  }

  @override
  String get colorEditHexInvalid => 'Gib sechs Hex-Ziffern ein, z. B. #804020.';

  @override
  String get colorEditHexLabel => 'Hex';

  @override
  String get colorEditChannelRed => 'Rot';

  @override
  String get colorEditChannelGreen => 'Grün';

  @override
  String get colorEditChannelBlue => 'Blau';

  @override
  String get settingsTitle => 'Einstellungen';

  @override
  String get settingsGeneralTitle => 'Allgemein';

  @override
  String get settingsProgramTitle => 'Programm';

  @override
  String get settingsAppearanceTitle => 'Darstellung';

  @override
  String get settingsDialectTitle => 'Dialekt';

  @override
  String get settingsDefaultsTitle => 'Standardwerte';

  @override
  String get settingsUpdatesTitle => 'Updates';

  @override
  String get settingsDiagnosticsTitle => 'Diagnose';

  @override
  String get settingsExperimentalTitle => 'Experimentell';

  @override
  String get settingsDeveloperOptionsHeader => 'Entwickleroptionen';

  @override
  String get settingsDeveloperResetTitle => 'Datenbank zurücksetzen';

  @override
  String get settingsDeveloperResetSubtitle =>
      'Alles auf diesem Gerät löschen und neu beginnen, wie bei einer frischen Installation.';

  @override
  String get settingsDeveloperResetConfirmTitle => 'Datenbank zurücksetzen?';

  @override
  String get settingsDeveloperResetConfirmBody =>
      'Dadurch wird deine gesamte Bibliothek auf diesem Gerät dauerhaft gelöscht (alle Tänze, Programme, Einstellungen und Notizen), und die App startet neu, als wäre sie gerade erst installiert worden. Das lässt sich nicht rückgängig machen.';

  @override
  String get settingsDeveloperResetConfirmSyncNote =>
      'Dieses Gerät ist mit einem Synchronisierungsspeicher verbunden. Es entfernt sich zuerst selbst aus dem Speicher, damit es nicht als verwaistes Gerät zurückbleibt. Alles, was es noch nicht mit deinen anderen Geräten synchronisiert hat, geht verloren.';

  @override
  String get settingsDeveloperResetConfirmCheckbox =>
      'Ich verstehe, dass sich das nicht rückgängig machen lässt, und ich habe bereits eine Sicherung erstellt, falls ich eine möchte.';

  @override
  String get settingsDeveloperResetConfirmAction => 'Datenbank zurücksetzen';

  @override
  String get settingsDeveloperResetLeaveFailed =>
      'Dieses Gerät konnte nicht aus dem Synchronisierungsspeicher entfernt werden, daher wurde nichts zurückgesetzt. Prüfe deine Verbindung und versuche es erneut.';

  @override
  String get settingsDeveloperResetFailed =>
      'Die Datenbank konnte nicht zurückgesetzt werden. Falls dieses Gerät mit einem Synchronisierungsspeicher verbunden war, hat es ihn bereits verlassen.';

  @override
  String get settingsExperimentalPlaceholder =>
      'Hier können neue Funktionen erscheinen, solange sie sich noch in der Entwicklung befinden. Diese Funktionen sind experimentell, und die Ergebnisse können gemischt ausfallen.';

  @override
  String get settingsSearchLabel => 'Einstellungen suchen';

  @override
  String get settingsSearchClear => 'Suche löschen';

  @override
  String get settingsSearchAliasesDialects =>
      'lerchen, rotkehlchen, führende, folgende, rollennamen, rollen, herren, damen, vorlage, vorlagen, aktiver dialekt, terminologie, begriffe, larks, robins, leads, follows, gents, ladies, role names, roles';

  @override
  String get settingsSearchAliasesTextSize =>
      'textgröße, schriftgröße, größere schrift, größerer text, kleinere schrift, kleinerer text, zoom';

  @override
  String settingsSearchNoMatches(String query) {
    return 'Keine Einstellungen passen zu „$query“.';
  }

  @override
  String get glossaryTitle => 'Glossar';

  @override
  String get glossarySearchHint => 'Figuren suchen';

  @override
  String get glossaryFormEcdShort => 'ECD';

  @override
  String glossaryNoMatches(String query) {
    return 'Keine Figur passt zu „$query“.';
  }

  @override
  String get glossarySelectPrompt =>
      'Wähle eine Figur aus, um ihre Definition zu sehen.';

  @override
  String get glossaryCopyAsOwnFigure => 'In Eigene Figuren kopieren';

  @override
  String glossaryCustomCopiedFrom(String name) {
    return 'Kopiert von $name';
  }

  @override
  String get importCcTermsTitle => 'Begriffe in dieser Datei';

  @override
  String get importCcTermsIntro =>
      'Deine Caller\'s-Companion-Datei hat eigene Begriffe. Wähle, welche du deinem Glossar als Begriffe hinzufügen willst. Jede Beschreibung beginnt als Definition: Bearbeite einen Begriff, um sie, die Definition oder den Namen zu ändern.';

  @override
  String get importCcTermsNameTaken =>
      'Eine Figur, Abkürzung oder ein Begriff hat bereits diesen Namen. Benenne ihn um, um ihn hinzuzufügen, oder lass ihn weg.';

  @override
  String get importCcTermsNeedsDefinition =>
      'Er hat keine Definition. Bearbeite ihn, um ihm eine zu geben und ihn hinzuzufügen.';

  @override
  String get importCcTermsIncomplete =>
      'Er braucht einen Namen, eine Definition und eine Beschreibung. Bearbeite ihn, um sie auszufüllen und ihn hinzuzufügen.';

  @override
  String get importCcTermsTooLong =>
      'Er ist länger, als ein Glossareintrag sein kann. Bearbeite ihn, um ihn zu kürzen und hinzuzufügen.';

  @override
  String get importCcTermsEditTitle => 'Begriff bearbeiten';

  @override
  String importCcTermsEditLabel(String name) {
    return '$name bearbeiten';
  }

  @override
  String get importCcTermsSkip => 'Überspringen';

  @override
  String importCcTermsConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Begriffe hinzufügen',
      one: '1 Begriff hinzufügen',
      zero: 'Begriffe hinzufügen',
    );
    return '$_temp0';
  }

  @override
  String importCcTermsAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Begriffe zu deinem Glossar hinzugefügt.',
      one: '1 Begriff zu deinem Glossar hinzugefügt.',
    );
    return '$_temp0';
  }

  @override
  String importCcTermsFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Begriffe konnten nicht hinzugefügt werden: Sie sind zu lang, oder dein Glossar ist voll.',
      one:
          '1 Begriff konnte nicht hinzugefügt werden: Er ist zu lang, oder dein Glossar ist voll.',
    );
    return '$_temp0';
  }

  @override
  String glossaryTermSource(String source) {
    return 'Quelle: $source';
  }

  @override
  String glossaryCustomShippedNameBody(String name) {
    return 'Die App hat jetzt eine eigene Figur namens $name. Benenne deine um oder stelle deine Tänze auf die Figur der App um und entferne deine.';
  }

  @override
  String get glossaryCustomRenameMine => 'Meine umbenennen';

  @override
  String get glossaryCustomSwitchToShipped => 'Zur Figur der App wechseln';

  @override
  String userFigureSwitchTitle(String name) {
    return 'Zu $name wechseln';
  }

  @override
  String userFigureSwitchIntro(String name) {
    return 'Wähle, welcher Parameter von $name jeder Parameter deiner Figur wird und welcher seiner Werte jede deiner Optionen wird. Alle müssen gewählt sein, bevor du wechseln kannst.';
  }

  @override
  String userFigureSwitchParam(String param) {
    return 'Dein $param wird zu';
  }

  @override
  String userFigureSwitchChoice(String choice) {
    return 'Dein $choice wird zu';
  }

  @override
  String userFigureSwitchNoTarget(String name, String param) {
    return '$name hat nichts, was dein $param werden kann. Entferne es zuerst aus deiner Figur, oder benenne deine stattdessen um.';
  }

  @override
  String userFigureSwitchAllTaken(String name, String param) {
    return 'Jeder Parameter von $name, der dein $param werden könnte, ist schon für einen anderen deiner Parameter gewählt. Wähle dort zuerst anders.';
  }

  @override
  String get userFigureSwitchAction => 'Wechseln';

  @override
  String userFigureSwitchConfirmTitle(String name) {
    return 'Zu $name wechseln?';
  }

  @override
  String userFigureSwitchConfirmUses(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Tänze verwenden deine Figur und werden stattdessen $name verwenden. Deine wird aus deinem Glossar entfernt.',
      one:
          '1 Tanz verwendet deine Figur und wird stattdessen $name verwenden. Deine wird aus deinem Glossar entfernt.',
      zero:
          'Kein Tanz in deiner Sammlung verwendet deine Figur. Sie wird aus deinem Glossar entfernt.',
    );
    return '$_temp0';
  }

  @override
  String get userFigureSwitchConfirmDefaults =>
      'Deine Standardfiguren verwenden sie auch und wechseln ebenso.';

  @override
  String userFigureSwitchConfirmKeepsWording(String name) {
    return 'Jede Verwendung einer Gruppe von Tanzenden, die $name nicht hat, behält stattdessen ihren Wortlaut.';
  }

  @override
  String userFigureSwitchConfirmShorthands(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Die $count Abkürzungen dafür fügen dann $name ein.',
      one: 'Die Abkürzung dafür fügt dann $name ein.',
    );
    return '$_temp0';
  }

  @override
  String get userFigureSwitchFailed =>
      'Nichts wurde gewechselt: Deine Figur hat sich geändert oder ist weg. Öffne sie erneut, um zu wechseln.';

  @override
  String get glossaryNoDefinition => 'Noch keine Definition.';

  @override
  String glossaryVariantOf(String figure) {
    return 'Eine Variante von $figure.';
  }

  @override
  String glossaryNameWithDetail(String name, String detail) {
    return '$name ($detail)';
  }

  @override
  String get glossaryExample => 'Beispiel';

  @override
  String get glossaryParameters => 'Parameter';

  @override
  String get glossaryAlsoKnownAs => 'Auch bekannt als';

  @override
  String get settingsGlossaryTitle => 'Glossar & eigene Figuren';

  @override
  String get settingsExperimentalShowGlossaryTitle => 'Glossar anzeigen';

  @override
  String get settingsExperimentalShowGlossarySubtitle =>
      'Fügt der Navigation zwischen Programmen und Einstellungen ein Glossar der integrierten Figuren hinzu.';

  @override
  String get settingsSyncHeader => 'Gerätesynchronisierung';

  @override
  String get settingsSyncIntro =>
      'Halte deine Bibliothek auf deinen eigenen Geräten auf dem gleichen Stand. Die Gerätesynchronisierung ist ausgeschaltet, bis du sie einschaltest, und solange sie aus ist, wird nichts gesendet.';

  @override
  String get settingsSyncExperimentalNote =>
      'Die Gerätesynchronisierung ist experimentell und kann sich daher noch ändern, bevor sie eine reguläre Funktion wird.';

  @override
  String get settingsSyncEnableTitle => 'Gerätesynchronisierung einschalten';

  @override
  String get settingsSyncEnableSubtitle =>
      'Standardmäßig aus. Wenn du sie einschaltest, wird nichts gesendet, bis du einen Speicher verbunden hast.';

  @override
  String get settingsSyncWifiOnlyTitle => 'Nur über WLAN synchronisieren';

  @override
  String get settingsSyncWifiOnlySubtitle =>
      'Standardmäßig an. Bei mobilen Daten wartet die Synchronisierung, bis du im WLAN bist.';

  @override
  String get settingsSyncExcludeImportsTitle =>
      'Ungenutzte importierte Tänze überspringen';

  @override
  String get settingsSyncExcludeImportsSubtitle =>
      'Standardmäßig aus. Reduziert, was dieses Gerät hochlädt, wenn du eine große importierte Sammlung hast; ein Tanz, der in einem Programm verwendet oder von einem anderen Tanz verlinkt wird, ist immer enthalten. Auf deinen anderen Geräten wird nichts entfernt, und wenn du die Einstellung wieder ausschaltest, werden die übersprungenen Tänze erneut hochgeladen.';

  @override
  String get settingsSyncStatusHeader => 'Status';

  @override
  String get settingsSyncIdTitle => 'Deine Synchronisierungsphrase';

  @override
  String get settingsSyncIdMasked => 'Ausgeblendet';

  @override
  String get settingsSyncIdShow => 'Synchronisierungsphrase anzeigen';

  @override
  String get settingsSyncIdHide => 'Synchronisierungsphrase ausblenden';

  @override
  String get settingsSyncIdCopy => 'Synchronisierungsphrase kopieren';

  @override
  String get settingsSyncIdCopied =>
      'Synchronisierungsphrase kopiert. Jeder, der sie hat, kann deine geteilte Bibliothek öffnen – füge sie nur auf einem Gerät ein, das dir gehört.';

  @override
  String get settingsSyncIdCaution =>
      'Gib sie auf deinem anderen Gerät ein, um es zu verbinden. Die Phrase ist der Ort, an dem deine geteilte Bibliothek liegt, also kann jeder, der die Phrase hat, diese Bibliothek öffnen: alles lesen, was du synchronisierst, davon auf jedem verbundenen Gerät Beliebiges ändern oder löschen und den gesamten Speicher vom Server löschen. Zu einer anderen Phrase zu wechseln heißt, alle Geräte auf sie umzustellen.';

  @override
  String get settingsSyncStatusNotPaired =>
      'Noch nicht mit einem Speicher verbunden.';

  @override
  String get settingsSyncStatusNeverSynced =>
      'Verbunden. Noch nicht synchronisiert.';

  @override
  String settingsSyncStatusLastSynced(String when) {
    return 'Zuletzt synchronisiert: $when';
  }

  @override
  String settingsSyncEndpointStatus(String url) {
    return 'Synchronisiert mit $url';
  }

  @override
  String settingsSyncCustomEndpointStatus(String url) {
    return 'Synchronisiert mit einem eigenen Server: $url';
  }

  @override
  String settingsSyncMergedDuplicates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count doppelte Tänze gefunden und zusammengeführt.',
      one: '$count doppelten Tanz gefunden und zusammengeführt.',
    );
    return '$_temp0';
  }

  @override
  String get settingsSyncStatusSyncing => 'Wird synchronisiert …';

  @override
  String get settingsSyncStatusFailed =>
      'Die letzte Synchronisierung ist fehlgeschlagen.';

  @override
  String get settingsSyncStatusSettingsUnreadable =>
      'Die Einstellungen der Gerätesynchronisierung konnten nicht gelesen werden, daher können die hier angezeigten Einstellungen veraltet sein, und die Gerätesynchronisierung kann ausgeschaltet sein, obwohl du sie eingeschaltet hast. Starte die App neu, um es erneut zu versuchen.';

  @override
  String get syncRestoredCopyNotice =>
      'Die Gerätesynchronisierung ist ausgeschaltet, weil diese Bibliothek aus einer Gerätesicherung wiederhergestellt wurde. Schalte sie unter Einstellungen ▸ Gerätesynchronisierung wieder ein, dann synchronisiert dieses Gerät als neues Gerät und nicht als das Gerät, von dem die Sicherung stammt.';

  @override
  String get settingsSyncFailureUnreachable =>
      'Der Synchronisierungsserver war nicht erreichbar.';

  @override
  String get settingsSyncFailureUnreachableAdvice =>
      'Prüfe, ob dieses Gerät online ist. Wenn du einen eigenen Server betreibst, prüfe, ob er läuft und ob seine Adresse stimmt.';

  @override
  String get settingsSyncFailureTimedOut =>
      'Der Synchronisierungsserver hat zu lange für eine Antwort gebraucht.';

  @override
  String get settingsSyncFailureTimedOutAdvice =>
      'Meist liegt das an einer langsamen oder instabilen Verbindung. Versuche es erneut, wenn die Verbindung besser ist.';

  @override
  String get settingsSyncFailureServerError =>
      'Beim Synchronisierungsserver selbst ist ein Problem aufgetreten.';

  @override
  String get settingsSyncFailureServerErrorAdvice =>
      'Mit diesem Gerät und deiner Bibliothek ist alles in Ordnung. Warte eine Weile und versuche es erneut. Wenn es weiterhin passiert, gib der Person Bescheid, die den Server betreibt, und nenne die hier angezeigten Details.';

  @override
  String get settingsSyncFailureRateLimited =>
      'Der Synchronisierungsserver hat dieses Gerät gebeten, langsamer zu machen.';

  @override
  String get settingsSyncFailureRateLimitedAdvice =>
      'Er hat in kurzer Zeit zu viele Anfragen erhalten. Warte ein paar Minuten, bevor du es erneut versuchst.';

  @override
  String get settingsSyncFailureStoreFull =>
      'Der Synchronisierungsserver kann gerade nichts mehr speichern.';

  @override
  String get settingsSyncFailureStoreFullAdvice =>
      'Änderungen von diesem Gerät können erst gespeichert werden, wenn wieder Platz ist. Wenn du „Ungenutzte importierte Tänze überspringen“ einschaltest, kann dieses Gerät weniger hochladen. Wenn du einen eigenen Server betreibst, erhöhe sein Speicherlimit oder schaffe Speicherplatz.';

  @override
  String get settingsSyncFailureTooLarge =>
      'Etwas, das dieses Gerät hochladen wollte, ist größer, als der Synchronisierungsserver annimmt.';

  @override
  String get settingsSyncFailureTooLargeAdvice =>
      'Wenn du eine große importierte Sammlung hast, bringt sie das Einschalten von „Ungenutzte importierte Tänze überspringen“ vielleicht unter das Limit. Wenn du einen eigenen Server betreibst, prüfe sein Limit für die Uploadgröße.';

  @override
  String get settingsSyncFailureRejected =>
      'Der Synchronisierungsserver hat abgelehnt, was dieses Gerät gesendet hat.';

  @override
  String get settingsSyncFailureRejectedAdviceDefaultServer =>
      'Diese Version der App ist neuer als der Synchronisierungsserver. Deine Änderungen sind hier gespeichert und werden synchronisiert, sobald der Server aktualisiert ist.';

  @override
  String get settingsSyncFailureRejectedAdviceCustomServer =>
      'Aktualisiere deinen Synchronisierungsserver passend zu dieser Version der App.';

  @override
  String get settingsSyncStatusWaiting =>
      'Warten auf Synchronisierung. Deine Änderungen sind hier gespeichert.';

  @override
  String get settingsSyncQuotaNearlyFull =>
      'Dein Synchronisierungsspeicher ist fast voll.';

  @override
  String get settingsSyncQuotaExcludeImports =>
      'Ungenutzte importierte Tänze überspringen';

  @override
  String settingsSyncNoticeNewerVersionItems(String items) {
    return 'Ein anderes Gerät verwendet eine neuere Version der App. Aktualisiere die App auf diesem Gerät, um $items zu erhalten. Wenn du sie hier vor dem Aktualisieren bearbeitest, können die Änderungen des anderen Geräts daran verloren gehen.';
  }

  @override
  String settingsSyncNoticeCountDance(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tänze',
      one: '1 Tanz',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountProgram(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Programme',
      one: '1 Programm',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountChoreographer(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Autoren',
      one: '1 Autor',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountTag(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tags',
      one: '1 Tag',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountCustomField(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count benutzerdefinierte Felder',
      one: '1 benutzerdefiniertes Feld',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountDifficulty(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Schwierigkeitsgrade',
      one: '1 Schwierigkeitsgrad',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountPublishedSource(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count veröffentlichte Quellen',
      one: '1 veröffentlichte Quelle',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountVenue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Veranstaltungsorte',
      one: '1 Veranstaltungsort',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountSetting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Einstellungen',
      one: '1 Einstellung',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountGlossaryEntry(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count deiner eigenen Figuren',
      one: '1 deiner eigenen Figuren',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeCountFigureNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'deine Notizen zu $count Figuren',
      one: 'deine Notizen zu 1 Figur',
    );
    return '$_temp0';
  }

  @override
  String get settingsSyncNoticeNewerVersionUncounted =>
      'Ein anderes Gerät verwendet eine neuere Version der App. Aktualisiere die App auf diesem Gerät, um seine Änderungen zu erhalten. Wenn du vor dem Aktualisieren hier etwas bearbeitest, das es geändert hat, können seine Änderungen verloren gehen.';

  @override
  String settingsSyncNoticeKeptNewerItems(String items) {
    return 'Für eine neuere Version der App aufbewahrt: $items. Sie werden weiter synchronisiert, mit Details, die diese Version nicht anzeigen kann. Aktualisiere die App auf diesem Gerät, um sie zu sehen.';
  }

  @override
  String get settingsSyncCopyDetails => 'Details kopieren';

  @override
  String get settingsSyncDetailsCopied => 'Details kopiert.';

  @override
  String get settingsSyncFailureAccessDenied =>
      'Der Synchronisierungsserver hat die Synchronisierungsphrase dieses Geräts nicht akzeptiert.';

  @override
  String get settingsSyncFailureAccessDeniedAdvice =>
      'Vergleiche die Phrase mit der auf deinem anderen Gerät und prüfe, ob die Serveradresse stimmt.';

  @override
  String get settingsSyncFailureUnexpectedResponse =>
      'Der Synchronisierungsserver hat eine Antwort gesendet, mit der diese App nichts anfangen kann.';

  @override
  String get settingsSyncFailureUnexpectedResponseAdvice =>
      'Wenn du einen eigenen Server betreibst, prüfe seine Adresse und ob er eine Version hat, die diese App unterstützt. Andernfalls aktualisiere die App und versuche es später erneut.';

  @override
  String get settingsSyncFailurePeerUnavailable =>
      'Was eines deiner anderen Geräte zuletzt geteilt hat, konnte nicht gelesen werden.';

  @override
  String get settingsSyncFailurePeerUnavailableAdvice =>
      'Um sich mit einem Speicher zu verbinden, wird die neueste Liste jedes Geräts darin benötigt. Öffne die App auf deinen anderen Geräten, lass sie synchronisieren und versuche es dann erneut. Wenn ein Gerät endgültig weg ist, entferne es unter „Andere Geräte“.';

  @override
  String get settingsSyncFailureInternal =>
      'Das Synchronisieren wurde wegen eines Problems in der App angehalten.';

  @override
  String get settingsSyncFailureInternalAdvice =>
      'Das liegt nicht an deiner Verbindung oder am Server. Versuche es erneut. Wenn es weiterhin passiert, exportiere das Protokoll unter Einstellungen ▸ Diagnose und füge es bei, wenn du das Problem meldest.';

  @override
  String settingsSyncFailureStep(String step) {
    String _temp0 = intl.Intl.selectLogic(step, {
      'lookup': 'Beim Suchen des Speichers abgebrochen.',
      'download': 'Beim Herunterladen von deinen anderen Geräten abgebrochen.',
      'upload': 'Beim Hochladen der Änderungen dieses Geräts abgebrochen.',
      'publish':
          'Beim Veröffentlichen der Änderungen dieses Geräts abgebrochen.',
      'createStore': 'Beim Erstellen des Speichers abgebrochen.',
      'other': 'Mittendrin abgebrochen.',
    });
    return '$_temp0';
  }

  @override
  String settingsSyncFailureStatusCode(int code) {
    return 'Statuscode des Servers: $code.';
  }

  @override
  String settingsSyncFailureDetails(String details) {
    return 'Details: $details';
  }

  @override
  String commonSyncFailed(String explanation) {
    return 'Die Synchronisierung wurde nicht abgeschlossen. $explanation';
  }

  @override
  String settingsSyncNoticeAffected(String records) {
    return 'Betrifft: $records';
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
    return '$kind nicht auf diesem Gerät';
  }

  @override
  String settingsSyncNoticeRecordNewerFigures(String kind, String name) {
    return '$kind „$name“ (enthält Figuren, die nur eine neuere Version lesen kann)';
  }

  @override
  String settingsSyncNoticeRecordNotHereNewerFigures(String kind) {
    return '$kind nicht auf diesem Gerät (enthält Figuren, die nur eine neuere Version lesen kann)';
  }

  @override
  String settingsSyncNoticeAffectedMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'und $count weitere',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeFromDevices(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Von $count anderen Geräten.',
      one: 'Von 1 anderen Gerät.',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncDevicesFailedBecause(String explanation) {
    return 'Die Geräteliste konnte nicht geladen werden. $explanation';
  }

  @override
  String settingsSyncAdminFailedBecause(String message, String explanation) {
    return '$message $explanation';
  }

  @override
  String get settingsSyncStatusStaleStore =>
      'Dieser Speicher wurde seit deiner letzten Synchronisierung von einem anderen Gerät ersetzt. Die nächste Synchronisierung verbindet sich mit dem neuen.';

  @override
  String get settingsSyncStatusStoreUnavailable =>
      'Dieser Speicher ist möglicherweise durch Inaktivität abgelaufen oder wurde entfernt.';

  @override
  String get settingsSyncStatusStoreNotFound =>
      'Kein Speicher hat diese Synchronisierungsphrase. Vergleiche sie mit deinem anderen Gerät.';

  @override
  String get settingsSyncStatusPaused =>
      'Die Synchronisierung ist pausiert, weil der Speicher, den dieses Gerät genutzt hat, nicht mehr existiert. Tippe auf „Jetzt synchronisieren“, um erneut zu entscheiden.';

  @override
  String get settingsSyncNoticeDivergence =>
      'Einige Einträge wurden im selben Moment auf zwei Geräten geändert und unterscheiden sich weiterhin. Wenn sie unter Synchronisierungsentscheidungen aufgeführt sind, wähle dort; andernfalls bearbeite einen davon, um das zu klären.';

  @override
  String get syncConflictTitle => 'Wähle, welche Fassung du behältst';

  @override
  String get syncConflictIntro =>
      'Diese Einträge wurden auf mehr als einem Gerät geändert, und die App kann nicht erkennen, welche Änderung gelten soll. Beide Fassungen bleiben erhalten, bis du wählst.';

  @override
  String get syncConflictThisDevice => 'Dieses Gerät';

  @override
  String get syncConflictOtherDevice => 'Ein anderes Gerät';

  @override
  String syncConflictOtherDeviceNumbered(int number) {
    return 'Ein anderes Gerät ($number)';
  }

  @override
  String get syncConflictKeepAllThisDevice => 'Alle von diesem Gerät behalten';

  @override
  String get syncConflictKeepAllOtherDevice =>
      'Alle vom anderen Gerät behalten';

  @override
  String get syncConflictApply => 'Auswahl behalten';

  @override
  String get syncConflictDecideLater => 'Abbrechen';

  @override
  String get syncConflictShowDifferences => 'Unterschiede anzeigen';

  @override
  String syncConflictChangedAt(String when) {
    return 'Geändert am $when';
  }

  @override
  String get syncConflictOnlyHereHeader => 'Nur auf diesem Gerät';

  @override
  String get syncConflictOnlyThereHeader => 'Nur auf dem anderen Gerät';

  @override
  String get syncConflictDifferentHeader => 'Auf jedem Gerät anders';

  @override
  String syncConflictSameCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weitere sind auf beiden gleich',
      one: '1 weiterer ist auf beiden gleich',
    );
    return '$_temp0';
  }

  @override
  String syncConflictSummaryOnlyHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nur auf diesem Gerät',
      one: '1 nur auf diesem Gerät',
    );
    return '$_temp0';
  }

  @override
  String syncConflictSummaryOnlyThere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nur auf dem anderen Gerät',
      one: '1 nur auf dem anderen Gerät',
    );
    return '$_temp0';
  }

  @override
  String syncConflictSummaryChanged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unterschiedlich',
      one: '1 unterschiedlich',
    );
    return '$_temp0';
  }

  @override
  String syncConflictDiffersInFields(String fields) {
    return 'Unterschiede bei: $fields';
  }

  @override
  String syncConflictComparedWith(String version) {
    return 'Verglichen mit $version';
  }

  @override
  String get syncConflictNothingToShow =>
      'Diese Fassungen unterscheiden sich nur in Details, die hier nicht angezeigt werden.';

  @override
  String get syncConflictFiguresUnreadable =>
      'Die Figuren können hier nicht verglichen werden.';

  @override
  String get syncConflictSlotsReordered =>
      'Dieselben Tänze in anderer Reihenfolge.';

  @override
  String get syncConflictSlotsDetailsDiffer =>
      'Dieselben Tänze mit anderen Details, etwa Zeiten oder Alternativen.';

  @override
  String get syncConflictUnknownItem => 'Nicht auf diesem Gerät';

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
  String get syncConflictCombineBoth => 'Beide zusammenführen';

  @override
  String syncConflictCombineSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Behält alle $count Einträge von beiden Geräten',
      one: 'Behält den einen Eintrag von beiden Geräten',
    );
    return '$_temp0';
  }

  @override
  String syncConflictCombineOverLimit(int count, int limit) {
    return 'Zusammenführen nicht möglich: Zusammen wären es $count, und diese Liste fasst höchstens $limit.';
  }

  @override
  String get syncConflictCombineSnippetVersions =>
      'Einige ältere Fassungen deiner Ausschnitte gehen verloren: Zusammen sind es mehr, als die App behalten kann.';

  @override
  String get syncConflictCombinePickEach =>
      'Beide Geräte haben diese geändert. Wähle jeweils, welche Fassung du behältst:';

  @override
  String get syncConflictCombineUnavailable =>
      'Diese lassen sich nicht zusammenführen, daher wurde nichts geändert.';

  @override
  String get syncConflictCombineOverLimitError =>
      'Zusammen wären es mehr, als die App behalten kann, daher wurde nichts geändert.';

  @override
  String get syncConflictVersionsChanged =>
      'Einige dieser Fassungen haben sich geändert, daher wurde nichts gespeichert. Prüfe deine Auswahl und speichere erneut. Wenn das nicht klappt, synchronisiere zuerst.';

  @override
  String get syncConflictNotApplied =>
      'Dieses Gerät konnte eine der gewählten Fassungen nicht speichern, daher wurde nichts gespeichert. Möglicherweise verweist die Fassung auf etwas, das dieses Gerät nicht hat.';

  @override
  String get syncConflictSaved => 'Deine Auswahl ist gespeichert.';

  @override
  String get syncConflictUndo => 'Rückgängig';

  @override
  String get syncConflictReconsiderIntro =>
      'Wähle erneut zwischen den Fassungen, die du hattest. Nichts ändert sich, bis du speicherst.';

  @override
  String get syncConflictUndoChanged =>
      'Nach deiner Auswahl ist etwas Neueres eingetroffen, daher wurde nichts geändert.';

  @override
  String get syncConflictFieldProvenance => 'Herkunft';

  @override
  String get syncConflictFieldColour => 'Farbe';

  @override
  String get syncConflictThemeBrightness => 'Hell oder dunkel';

  @override
  String syncConflictFigureWalkthrough(String text) {
    return 'Ablauf: $text';
  }

  @override
  String syncConflictFigureWording(String text) {
    return 'Wortlaut: $text';
  }

  @override
  String syncConflictFigureDetailsDiffer(String figure) {
    return '$figure (weitere Details unterscheiden sich)';
  }

  @override
  String get syncConflictLinkInGroup => 'in der Gruppe verwandter Tänze';

  @override
  String get syncConflictValueNotSet => 'Nicht festgelegt';

  @override
  String get syncConflictValueOn => 'Ein';

  @override
  String get syncConflictValueOff => 'Aus';

  @override
  String syncConflictValueItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Einträge',
      one: '1 Eintrag',
      zero: 'Keine',
    );
    return '$_temp0';
  }

  @override
  String syncConflictValueNamesAndMore(String names, int count) {
    return '$names und $count weitere';
  }

  @override
  String get syncConflictNone => 'Im Moment gibt es nichts zu entscheiden.';

  @override
  String get syncConflictClockWrong =>
      'Datum und Uhrzeit dieses Geräts scheinen falsch zu sein, deshalb konnte deine Auswahl nicht gespeichert werden. Korrigiere Datum und Uhrzeit und versuche es dann erneut.';

  @override
  String get syncConflictFailed =>
      'Deine Auswahl konnte nicht gespeichert werden. Versuche es erneut.';

  @override
  String get syncSettingActiveCustomTheme =>
      'Verwendetes benutzerdefiniertes Design';

  @override
  String get syncSettingActiveDialect => 'Verwendeter Dialekt';

  @override
  String get syncSettingLastCollectionSort =>
      'Sortierung der Sammlung (zuletzt verwendet)';

  @override
  String get syncSettingLastCollectionSortDirection =>
      'Sortierrichtung der Sammlung (zuletzt verwendet)';

  @override
  String get syncSettingLastProgramSort =>
      'Sortierung der Programme (zuletzt verwendet)';

  @override
  String get syncSettingLastProgramSortDirection =>
      'Sortierrichtung der Programme (zuletzt verwendet)';

  @override
  String get syncSettingDefaultCollectionSortDirection =>
      'Sortierrichtung der Sammlung (Standard)';

  @override
  String get syncSettingDefaultProgramSortDirection =>
      'Sortierrichtung der Programme (Standard)';

  @override
  String get syncSettingPerformStageTheme => 'Bühnen-Design im Perform-Modus';

  @override
  String settingsSyncConflictsSubtitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Einträge wurden auf zwei Geräten geändert und warten auf deine Wahl.',
      one:
          '1 Eintrag wurde auf zwei Geräten geändert und wartet auf deine Wahl.',
    );
    return '$_temp0';
  }

  @override
  String get settingsSyncConflictsCheckFailed =>
      'Konflikte konnten nicht geprüft werden. Versuche es erneut.';

  @override
  String commonSyncNowConflictsTooltip(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Jetzt synchronisieren ($count Einträge warten auf deine Wahl)',
      one: 'Jetzt synchronisieren (1 Eintrag wartet auf deine Wahl)',
    );
    return '$_temp0';
  }

  @override
  String get settingsSyncNoticeKeptLocalCreation =>
      'Etwas, das auf diesem Gerät erstellt wurde, wäre von einem anderen Gerät entfernt worden, das es nie gesehen hatte. Es wurde stattdessen hier behalten.';

  @override
  String get settingsSyncNoticeQuarantinedLocal =>
      'Einige Einträge auf diesem Gerät haben ein Datum, dem die App nicht trauen kann, und werden deshalb nicht an deine anderen Geräte gesendet. Prüfe Datum und Uhrzeit dieses Geräts und bearbeite dann einen der Einträge, damit er ein frisches Datum bekommt.';

  @override
  String get settingsSyncNoticeWithheldUnreadable =>
      'Einige Tänze auf diesem Gerät haben gespeicherte Figuren oder Melodien, die die App nicht lesen kann, und werden deshalb nicht an deine anderen Geräte gesendet. Es wurde nichts gelöscht – öffne einen davon und gib seine Figuren oder Melodien erneut ein, damit er einbezogen wird.';

  @override
  String get settingsSyncNoticeTooLarge =>
      'Einige Einträge auf diesem Gerät enthalten zu viel, um synchronisiert zu werden. Deine anderen Geräte haben deshalb nicht deine neueste Version davon, und Änderungen daran auf anderen Geräten kommen hier nicht an. Was sie verwendet, wartet möglicherweise auch. Kürze ihre Notizen oder andere lange Texte, um sie wieder zu synchronisieren. Wenn du einen Tanz oder ein Programm gelöscht hast, lösche den Eintrag dauerhaft.';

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

    return 'Einige Einträge auf diesem Gerät enthalten Text, der zum Synchronisieren zu lang ist oder wie ein als Text gespeichertes Bild oder eine Datei aussieht. Deine anderen Geräte haben eventuell nicht deine neueste Version davon, und alles, was sie verwendet, wartet eventuell auch. Kürze Namen und andere kurze Texte auf $shortString Zeichen, Notizen auf $longString und Weblinks auf $linkString, und entferne jede Folge von mehr als $runString Buchstaben und Ziffern ohne Leerzeichen. Wenn du einen Tanz oder ein Programm gelöscht hast, lösche den Eintrag endgültig.';
  }

  @override
  String get settingsSyncNoticeSkippedRecord =>
      'Einige Einträge von einem anderen Gerät konnten nicht verwendet werden und wurden übersprungen. Prüfe, ob deine anderen Geräte dieselbe App-Version verwenden, und synchronisiere erneut.';

  @override
  String get settingsSyncNoticeClock =>
      'Die Uhr eines anderen Geräts weicht deutlich von der dieses Geräts ab. Prüfe Datum und Uhrzeit auf deinen Geräten – die Synchronisierung entscheidet danach, welche Änderung neuer ist.';

  @override
  String get settingsSyncNoticeDeferredInbound =>
      'Eine Aktualisierung von einem anderen Gerät kam an, während du denselben Eintrag bearbeitet hast, und wurde daher nicht übernommen. Die nächste Synchronisierung holt sie nach.';

  @override
  String settingsSyncNoticePeerNotTaking(int count, String tag) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Gerät $tag synchronisiert, nimmt aber $count Änderungen von diesem Gerät nicht an. Sie sind hier sicher. Das andere Gerät braucht vielleicht ein App-Update, oder Datum und Uhrzeit dieses Geräts stimmen nicht.',
      one:
          'Gerät $tag synchronisiert, nimmt aber 1 Änderung von diesem Gerät nicht an. Die Änderung ist hier sicher. Das andere Gerät braucht vielleicht ein App-Update, oder Datum und Uhrzeit dieses Geräts stimmen nicht.',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncNoticeAwaitingDevice(String tag) {
    return 'Einige neue Arten von Daten auf diesem Gerät werden synchronisiert, sobald Gerät $tag auf die neueste Version der App aktualisiert oder aus „Andere Geräte“ entfernt wurde. Sie sind hier sicher.';
  }

  @override
  String get settingsSyncNoticeNeedsYou => 'Erfordert dein Handeln';

  @override
  String get settingsSyncNoticeSeeDevices => 'Andere Geräte anzeigen';

  @override
  String get settingsSyncNotBackup =>
      'Synchronisierung ist keine Sicherung. Ein Speicher, der 30 Tage lang nicht genutzt wird, wird entfernt. Erstelle also weiterhin Dateisicherungen.';

  @override
  String get settingsSyncExpiryWarning =>
      'Dieser Speicher wurde länger nicht synchronisiert und wird nach 30 Tagen ohne Nutzung entfernt. Öffne die App auf einem verbundenen Gerät und synchronisiere, um ihn zu behalten.';

  @override
  String get settingsSyncNowTitle => 'Jetzt synchronisieren';

  @override
  String get settingsSyncDisconnectTitle => 'Dieses Gerät trennen';

  @override
  String get settingsSyncDisconnectSubtitle =>
      'Die Synchronisierung hier beenden. Deine Bibliothek bleibt, wie sie ist – hier und auf deinen anderen Geräten.';

  @override
  String get settingsSyncDisconnectConfirmTitle => 'Dieses Gerät trennen?';

  @override
  String get settingsSyncDisconnectConfirmBody =>
      'Dieses Gerät synchronisiert dann nicht mehr und vergisst seine Synchronisierungsphrase. Deine Bibliothek auf diesem Gerät bleibt, wie sie ist, und auf deinen anderen Geräten ebenso. Beim Trennen wird dieses Gerät aus dem Synchronisierungsspeicher entfernt, wenn deine anderen Geräte schon alles von ihm haben. Wenn nicht, bleibt es unter „Andere Geräte“ aufgeführt, bis du es dort entfernst. Um dich später wieder zu verbinden, brauchst du die Phrase – stell also sicher, dass du sie hast.';

  @override
  String get settingsSyncDisconnectConfirmAction => 'Trennen';

  @override
  String get settingsSyncDisconnectFailed =>
      'Dieses Gerät konnte nicht getrennt werden. Es ist weiterhin verbunden; versuche es erneut.';

  @override
  String get settingsSyncDevicesTitle => 'Andere Geräte';

  @override
  String get settingsSyncDevicesSubtitle =>
      'Sieh nach, was sonst noch mit diesem Speicher verbunden ist, und entferne ein Gerät, das du nicht mehr benutzt.';

  @override
  String get settingsSyncDevicesScreenTitle => 'Andere Geräte';

  @override
  String get settingsSyncDevicesCaution =>
      'Jedes Gerät denkt sich seine eigene zufällige Kennung aus, und bei jeder Verbindung eine neue. Deshalb werden Geräte hier mit einem kurzen Kürzel aus dieser Kennung angezeigt statt mit einem Namen. Dieses Gerät steht nicht in der Liste; sein eigenes Kürzel steht unten, damit du es auf deinen anderen Geräten wiederfindest. Wenn du nicht sicher bist, welches du entfernen sollst, kannst du es gefahrlos stehen lassen: Ein entferntes Gerät kann sich mit der Synchronisierungsphrase wieder verbinden.';

  @override
  String settingsSyncDevicesThisDevice(String tag) {
    return 'Dieses Gerät: $tag';
  }

  @override
  String settingsSyncDeviceTag(String tag) {
    return 'Gerät $tag';
  }

  @override
  String get settingsSyncDeviceLastSharedToday =>
      'Hat heute zuletzt Änderungen geteilt';

  @override
  String settingsSyncDeviceLastSharedDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Hat vor $count Tagen zuletzt Änderungen geteilt',
      one: 'Hat gestern zuletzt Änderungen geteilt',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncDeviceLastSharedWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Hat vor etwa $count Wochen zuletzt Änderungen geteilt',
      one: 'Hat vor etwa einer Woche zuletzt Änderungen geteilt',
    );
    return '$_temp0';
  }

  @override
  String settingsSyncDeviceWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Änderungen von diesem Gerät warten noch darauf, dort anzukommen.',
      one: '1 Änderung von diesem Gerät wartet noch darauf, dort anzukommen.',
    );
    return '$_temp0';
  }

  @override
  String get settingsSyncDevicesEmptyTitle => 'Noch keine anderen Geräte';

  @override
  String get settingsSyncDevicesEmptyBody =>
      'Andere mit diesem Speicher verbundene Geräte erscheinen hier.';

  @override
  String get settingsSyncDevicesFailed =>
      'Die Geräteliste konnte nicht geladen werden. Prüfe deine Verbindung und versuche es erneut.';

  @override
  String get settingsSyncDevicesStoreMissing =>
      'Dieser Speicher liegt nicht mehr auf dem Server, es gibt also keine Geräte anzuzeigen.';

  @override
  String get settingsSyncDevicesRetry => 'Erneut versuchen';

  @override
  String get settingsSyncDeviceRemoveTooltip => 'Dieses Gerät entfernen';

  @override
  String get settingsSyncDeviceRemoveTitle => 'Dieses Gerät entfernen?';

  @override
  String get settingsSyncDeviceRemoveBody =>
      'Der Speicher verwirft die Liste dieses Geräts über das, was es geteilt hat, und gibt den Platz frei, den es belegt hat. Auf jenem Gerät wird nichts gelöscht, und auf deinem wird nichts gelöscht. Das ist für ein Gerät gedacht, das wirklich weg ist: Entfernen trennt es nicht, also veröffentlicht ein noch laufendes Gerät seine Liste beim nächsten Synchronisieren erneut, und jedes Gerät kann sich mit der Synchronisierungsphrase wieder verbinden.';

  @override
  String get settingsSyncDeviceRemoveAction => 'Entfernen';

  @override
  String get settingsSyncDeviceRemoveFailed =>
      'Das Gerät konnte nicht entfernt werden. Es ist weiterhin verbunden; versuche es erneut.';

  @override
  String get settingsSyncWipeTitle =>
      'Alle Geräte trennen und den Speicher löschen';

  @override
  String get settingsSyncWipeSubtitle =>
      'Alles entfernen, was dieser Speicher enthält – für alle Geräte auf einmal. Das lässt sich nicht rückgängig machen.';

  @override
  String get settingsSyncWipeConfirmTitle =>
      'Diesen Speicher vom Server löschen?';

  @override
  String get settingsSyncWipeConfirmBody =>
      'Alles, was der Speicher enthält, wird vom Server gelöscht, für alle Geräte auf einmal. Das lässt sich nicht rückgängig machen. Deine Bibliothek bleibt auf diesem Gerät und auf jedem deiner anderen Geräte – aber alles, was bisher nur über die Synchronisierung auf ein anderes Gerät gelangt war, kommt hier nicht mehr an. Dieses Gerät wird getrennt und vergisst seine Synchronisierungsphrase; deine anderen Geräte finden den Speicher beim nächsten Synchronisieren nicht mehr vor und bieten an, eine neue Phrase einzurichten. Nutze das, wenn du die Adresse dieses Speichers nicht mehr verwenden willst: Nur so wird sofort entfernt, was der Speicher enthält. Um weiter zu synchronisieren, richte auf jedem Gerät eine neue Phrase ein – erneutes Verbinden mit der alten legt wieder einen neuen Speicher unter derselben Adresse an.';

  @override
  String get settingsSyncWipeConfirmAction => 'Speicher löschen';

  @override
  String get settingsSyncWipeFailed =>
      'Der Speicher konnte nicht gelöscht werden, oder die Löschung ließ sich nicht bestätigen. Dieses Gerät ist weiterhin verbunden. Prüfe deine anderen Geräte, bevor du es erneut versuchst.';

  @override
  String get settingsSyncWipeDetachFailed =>
      'Der Speicher wurde vom Server gelöscht, aber dieses Gerät konnte die Verbindung dazu nicht trennen. Der Speicher ist weg und lässt sich nicht zurückholen. Nutze „Dieses Gerät trennen“, um es abzuschließen.';

  @override
  String get settingsSyncWipeDetachFailedTitle =>
      'Speicher gelöscht, dieses Gerät noch verbunden';

  @override
  String get settingsSyncMeteredRouted =>
      'Du nutzt mobile Daten und „Nur über WLAN synchronisieren“ ist an. Schalte diese Einstellung unten aus, um jetzt zu synchronisieren.';

  @override
  String get settingsSyncOffline =>
      'Gerade keine Verbindung. Die Synchronisierung läuft bei der nächsten Gelegenheit.';

  @override
  String get settingsSyncNotPairedNow =>
      'Verbinde einen Speicher, bevor du synchronisierst.';

  @override
  String get commonSyncNowTooltip => 'Jetzt synchronisieren';

  @override
  String get commonSyncMeteredBlocked =>
      'Du nutzt mobile Daten, und „Nur über WLAN synchronisieren“ ist für dieses Gerät an.';

  @override
  String get commonSyncSettings => 'Sync-Einstellungen';

  @override
  String get settingsSyncConnectTitle => 'Verbinden';

  @override
  String get settingsSyncPairingTitle => 'Gerätesynchronisierung verbinden';

  @override
  String get settingsSyncPairingChooseHeading =>
      'Ist das das erste Gerät, oder fügst du ein weiteres hinzu?';

  @override
  String get settingsSyncPairingCreateTitle => 'Neuen Speicher erstellen';

  @override
  String get settingsSyncPairingCreateSubtitle =>
      'Ganz neu beginnen. Du erhältst eine Phrase, die du deinen anderen Geräten vorlesen kannst.';

  @override
  String get settingsSyncPairingConnectTitle =>
      'Mit vorhandenem Speicher verbinden';

  @override
  String get settingsSyncPairingConnectSubtitle =>
      'Gib die Phrase ein, die auf dem bereits eingerichteten Gerät angezeigt wird.';

  @override
  String get settingsSyncPairingYourPhrase => 'Deine Synchronisierungsphrase';

  @override
  String get settingsSyncPairingYourPhraseHelper =>
      'Vier durch Bindestriche getrennte Wörter. Behalte die erzeugte Phrase oder gib deine eigene ein.';

  @override
  String get settingsSyncPairingRegenerate => 'Andere Phrase erzeugen';

  @override
  String get settingsSyncPairingPersonalInfoTitle =>
      'Keine persönlichen Daten in die Phrase';

  @override
  String get settingsSyncPairingPersonalInfoBody =>
      'Wenn du deine eigene Phrase eingibst, lass Namen, Adressen, Geburtstage und alles andere über dich heraus. Die Phrase geht bei jeder Anfrage an den Server und wird auf jedem Gerät, das du verbindest, vorgelesen oder eingetippt – behandle sie also wie etwas, das außen auf einer Kiste steht, und nicht als Ort für Privates.';

  @override
  String get settingsSyncPairingWeakPhraseTitle =>
      'Diese Phrase ist möglicherweise leicht zu erraten';

  @override
  String get settingsSyncPairingWeakPhraseBody =>
      'Wer sie errät, kann alles lesen und ändern, was du synchronisierst. Eine erzeugte Phrase ist deutlich schwerer zu erraten. Du kannst diese trotzdem verwenden.';

  @override
  String get settingsSyncPairingEnterPhrase => 'Synchronisierungsphrase';

  @override
  String get settingsSyncPairingEnterPhraseHint => 'wort-wort-wort-wort';

  @override
  String get settingsSyncPairingEndpointLabel => 'Server';

  @override
  String get settingsSyncPairingEndpointHelper =>
      'Lass dies unverändert, außer du betreibst einen eigenen Synchronisierungsserver.';

  @override
  String get settingsSyncPairingInvalidPhrase =>
      'Das sieht nicht nach einer vollständigen Synchronisierungsphrase aus.';

  @override
  String get settingsSyncPairingInvalidEndpoint =>
      'Das ist keine gültige Serveradresse. Verwende eine https://-Adresse ohne Benutzernamen und ohne ?- oder #-Teil (einfaches http:// funktioniert nur für localhost oder 127.0.0.1).';

  @override
  String get settingsSyncPairingNotFound =>
      'Kein Speicher hat diese Phrase. Vergleiche sie mit dem anderen Gerät und versuche es erneut.';

  @override
  String get settingsSyncPairingAlreadyInUse =>
      'Diese Phrase wird bereits von einem anderen Speicher verwendet. Erzeuge eine andere.';

  @override
  String settingsSyncPairingCustomEndpointTitle(String host) {
    return 'Eigener Server: $host';
  }

  @override
  String get settingsSyncPairingCustomEndpointBody =>
      'Das ist nicht der Standardserver der Gerätesynchronisierung. Wer ihn betreibt, kann alles, was du synchronisierst, lesen, ändern und löschen – verwende also nur einen Server, dem du vertraust.';

  @override
  String get settingsSyncPairingSharingTitle =>
      'Teilen ist keine Zusammenarbeit';

  @override
  String get settingsSyncPairingSharingBody =>
      'Eine zweite Person kann dieselbe Phrase auf ihrem Gerät verwenden. Wenn ihr beide gleichzeitig denselben Tanz oder dasselbe Programm bearbeitet, überschreibt eine Änderung die andere stillschweigend – es gibt keine Warnung und keine Möglichkeit, sie zu kombinieren.';

  @override
  String get settingsSyncPairingNewerDataTitle =>
      'Alle Geräte brauchen eine aktuelle App';

  @override
  String get settingsSyncPairingNewerDataBody =>
      'Diese Version synchronisiert einiges, das frühere Versionen der App nicht lesen können. Aktualisiere jedes Gerät, bevor du es verbindest: Ein Gerät mit einer früheren Version kann sich womöglich nicht verbinden. Bis alle verbundenen Geräte aktuell sind, wird dies nicht an deine anderen Geräte gesendet.';

  @override
  String get settingsSyncPairingBearerTitle =>
      'Wer diese Phrase hat, kann deine Bibliothek öffnen';

  @override
  String get settingsSyncPairingBearerBody =>
      'Die Phrase ist der Ort, an dem deine geteilte Bibliothek liegt – kein Passwort davor. Es gibt nichts, wo man sich anmeldet. Jeder, dem du sie gibst, und jeder, der sie einfach in die Hände bekommt, kann diese Bibliothek vom eigenen Gerät aus öffnen: alles lesen, was du synchronisierst, davon überall, wo es angekommen ist, Beliebiges ändern oder löschen und das Ganze vom Server löschen. Es gibt keine Variante einer Phrase, die weniger kann.';

  @override
  String get settingsSyncPairingCredentialTitle =>
      'Von dieser Phrase gibt es keine Kopie, und zurückholen lässt sie sich nicht';

  @override
  String get settingsSyncPairingCredentialBody =>
      'Nichts sonst kennt diese Phrase irgendwo. Verlierst du sie, bleibt die Bibliothek an dieser Stelle liegen und niemand kommt mehr heran. Jemandem die Phrase zu nennen, lässt sich ebenso wenig rückgängig machen. Stellst du deine Geräte auf eine neue Phrase um, beginnst du damit nur eine zweite Bibliothek an anderer Stelle: Die erste liegt weiterhin dort, und wer die alte Phrase behalten hat, kann sie weiterhin öffnen und ändern. Nur das Löschen des Speichers nimmt sie sofort weg.';

  @override
  String get settingsSyncPairingBackupOfferTitle =>
      'Zuerst deine Bibliothek sichern?';

  @override
  String get settingsSyncPairingBackupOfferBody =>
      'Das ist optional und dient nur deiner eigenen Sicherheit – das Verbinden selbst sichert nichts.';

  @override
  String get settingsSyncPairingBackupOfferAccept => 'Jetzt sichern';

  @override
  String get settingsSyncPairingBackupOfferSkip => 'Nicht jetzt';

  @override
  String get settingsSyncPairingContinue => 'Weiter';

  @override
  String get settingsSyncPairingComplete => 'Verbunden';

  @override
  String get settingsSyncPairingCompleteBody =>
      'Deine Bibliothek ist verbunden, und die erste Synchronisierung ist abgeschlossen.';

  @override
  String get settingsSyncPairingCompleteFailed =>
      'Deine Bibliothek ist verbunden, aber die erste Synchronisierung wurde nicht abgeschlossen. Sie versucht es von selbst erneut.';

  @override
  String get settingsSyncPairingCompleteMetered =>
      'Deine Bibliothek ist verbunden. Die erste Synchronisierung wartet auf WLAN, weil „Nur über WLAN synchronisieren“ an ist.';

  @override
  String get settingsSyncPairingCompleteOffline =>
      'Deine Bibliothek ist verbunden. Die erste Synchronisierung läuft, sobald du wieder online bist.';

  @override
  String get settingsSyncPairingCompletePending =>
      'Deine Bibliothek ist verbunden. Die erste Synchronisierung ist noch nicht gelaufen; sie läuft, wenn dieses Gerät das nächste Mal synchronisiert.';

  @override
  String get settingsSyncReplacementTitle =>
      'Dieser Speicher ist nicht mehr vorhanden';

  @override
  String get settingsSyncReplacementBody =>
      'Der Speicher, mit dem dieses Gerät synchronisiert hat, ist nicht mehr vorhanden. Er könnte durch Inaktivität abgelaufen oder entfernt worden sein. Um die Adresse dieses Speichers nicht mehr zu verwenden, richte eine neue Phrase ein: Dieses Gerät wird getrennt, und du erstellst danach einen neuen Speicher oder verbindest dich mit einem, den du auf einem anderen Gerät eingerichtet hast. Mach das auf jedem deiner Geräte. „Neu verbinden“ erstellt stattdessen einen neuen Speicher unter derselben Adresse, mit derselben Phrase, und sendet deine ganze Bibliothek dorthin; hat ein anderes Gerät das schon getan, tritt dieses Gerät diesem Speicher bei.';

  @override
  String get settingsSyncReplacementConfirm => 'Neu verbinden';

  @override
  String get settingsSyncReplacementNewPhrase => 'Mit neuer Phrase einrichten';

  @override
  String get settingsSyncReplacementCancel => 'Nicht jetzt';

  @override
  String get settingsSyncReplacementFailed =>
      'Der letzte Versuch, neu zu verbinden, ist nicht durchgegangen. Du kannst es erneut versuchen oder „Nicht jetzt“ wählen und später entscheiden.';

  @override
  String get settingsAboutTitle => 'Über';

  @override
  String get commonSystemDefault => 'Systemstandard';

  @override
  String get settingsRegionalFormatsHeader => 'Formate';

  @override
  String get settingsRegionalLanguageHeader => 'Sprache';

  @override
  String get settingsDateFormatTitle => 'Datumsformat';

  @override
  String settingsDateFormatSubtitle(String example) {
    return 'Wie die Datumsangaben von Veranstaltungen angezeigt werden. Beispiel: $example';
  }

  @override
  String get settingsDateFormatYmd => 'Jahr-Monat-Tag (2026-07-15)';

  @override
  String get settingsDateFormatDmy => 'Tag/Monat/Jahr (15/07/2026)';

  @override
  String get settingsDateFormatMdy => 'Monat/Tag/Jahr (07/15/2026)';

  @override
  String get settingsDateFormatCustom => 'Benutzerdefiniert…';

  @override
  String get settingsDateFormatCustomPatternLabel =>
      'Benutzerdefiniertes Datumsmuster';

  @override
  String get settingsDateFormatCustomPatternHint => 'MM.DD.YY';

  @override
  String get settingsDateFormatCustomLegend =>
      'Tokens: yyyy oder yy = Jahr, MM = Monat (MMM = Kurzname, MMMM = vollständiger Name), d oder dd = Tag. Trennzeichen: - / . , oder Leerzeichen.';

  @override
  String get settingsDateFormatCustomInvalid =>
      'Unbekanntes Muster – bis zur Korrektur wird die Systemvorgabe verwendet.';

  @override
  String get settingsFirstDayOfWeekTitle => 'Erster Wochentag';

  @override
  String get settingsFirstDayOfWeekSubtitle =>
      'Mit welchem Tag die Woche in den eigenen Datumsansichten der App beginnt, etwa im Wochenstreifen der Programmliste.';

  @override
  String get settingsFirstDayOfWeekSunday => 'Sonntag';

  @override
  String get settingsFirstDayOfWeekMonday => 'Montag';

  @override
  String get settingsFirstDayOfWeekSaturday => 'Samstag';

  @override
  String get settingsAppLanguageTitle => 'App-Sprache';

  @override
  String get settingsAppLanguageSubtitle =>
      'Wähle die Sprache der App-Oberfläche.';

  @override
  String get settingsTranslationFeedbackTitle => 'Eine Übersetzung korrigieren';

  @override
  String get settingsTranslationFeedbackSubtitle =>
      'Die Übersetzungen sind maschinell erstellt, daher können manche Formulierungen falsch sein. Öffnet ein Formular auf GitHub.';

  @override
  String get settingsAboutHelpHeader => 'Hilfe';

  @override
  String get settingsAboutUserGuideTitle => 'Benutzerhandbuch';

  @override
  String get settingsAboutUserGuideSubtitle =>
      'Lies die integrierten Anleitungen – Erste Schritte, Dialekte, Importe und mehr. Funktioniert offline.';

  @override
  String get settingsAboutLicenseHeader => 'Lizenz';

  @override
  String get settingsAboutLicenseBody =>
      'Caller\'s Compendium ist freie Software, lizenziert unter der GNU Affero General Public License, Version 3 (AGPL-3.0-only). Du darfst es unter dieser Lizenz frei verwenden, studieren, teilen und modifizieren. Da die AGPL es vorschreibt, wird der vollständige entsprechende Quellcode jedem angeboten, der die App verwendet.';

  @override
  String get settingsAboutViewSourceTitle => 'Quellcode auf GitHub ansehen';

  @override
  String get settingsAboutFontsHeader => 'Schriftarten';

  @override
  String get settingsAboutFontsBody =>
      'Diese App bündelt die folgenden Schriftarten, jede unter der bei ihr genannten Lizenz. Die vollständigen Lizenztexte sind unter „Lizenzen ansehen“ unten verfügbar.';

  @override
  String get settingsAboutFontFrauncesSubtitle =>
      'SIL Open Font License 1.1 · © The Fraunces Project Authors – Display und Überschriften';

  @override
  String get settingsAboutFontAtkinsonSubtitle =>
      'SIL Open Font License 1.1 · © Braille Institute of America, Inc. – Fließtext, Oberfläche und Perform-Modus';

  @override
  String get settingsAboutFontRobotoSubtitle =>
      'SIL Open Font License 1.1 · © The Roboto Project Authors – Fallback';

  @override
  String get settingsAboutFontDejaVuSubtitle =>
      'Bitstream-Vera-Lizenz · © Bitstream, Inc. und Tavmjong Bah – Diagramme';

  @override
  String get settingsAboutThemesHeader => 'Designs';

  @override
  String get settingsAboutThemesBody =>
      'Einige optionale Farbdesigns sind von beliebten Code-Editor-Paletten inspiriert – One Dark, Dracula, Nord, Tokyo Night, Gruvbox und Catppuccin darunter – neu abgeleitet und kontrastoptimiert für diese App. Designnamen dienen nur zur Nennung der jeweiligen Inspiration.';

  @override
  String get settingsAboutDanceDataHeader => 'Tanzdaten';

  @override
  String get settingsAboutDanceDataBody =>
      'Die Tanzdaten stützen sich dankbar auf The Caller\'s Box (Chris Page und Michael Dyck), deren Sammlung unter der Creative-Commons-Lizenz Attribution-NonCommercial (CC BY-NC) veröffentlicht ist.';

  @override
  String get settingsAboutLicensesHeader => 'Lizenzen';

  @override
  String get settingsAboutViewLicensesTitle => 'Lizenzen ansehen';

  @override
  String get settingsAboutViewLicensesSubtitle =>
      'Vollständige Open-Source-Lizenztexte, einschließlich der gebündelten Schriftarten.';

  @override
  String get settingsAboutLegalese =>
      '© Die Caller\'s Compendium-Mitwirkenden. Lizenziert unter AGPL-3.0-only.';

  @override
  String get settingsAboutTagline => 'Deine Caller-Kiste in deiner Hand';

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
  String get settingsUpdatesHeader => 'Updates';

  @override
  String get settingsUpdatesCheckNowTitle => 'Nach Updates suchen';

  @override
  String settingsUpdatesStatusIdle(String version) {
    return 'Du verwendest Version $version.';
  }

  @override
  String get settingsUpdatesStatusChecking => 'Wird geprüft…';

  @override
  String settingsUpdatesStatusNoUpdate(String version) {
    return 'Kein Update gefunden. Du verwendest Version $version.';
  }

  @override
  String settingsUpdatesStatusCouldNotCheck(String version) {
    return 'Die Suche nach Updates war gerade nicht möglich. Du verwendest Version $version.';
  }

  @override
  String get settingsUpdatesStatusNewerFormat =>
      'Eine neuere Version ist auf der Releases-Seite verfügbar.';

  @override
  String settingsUpdatesStatusAvailable(String version) {
    return 'Version $version ist verfügbar. Sieh dir das Banner für weitere Details an.';
  }

  @override
  String get settingsUpdatesChannelHeader => 'Kanal';

  @override
  String get settingsUpdatesBetaTitle => 'Beta-Kanal';

  @override
  String get settingsUpdatesBetaSubtitle =>
      'Beta-Vorabversionen erhalten. Deaktiviert bedeutet nur stabile Versionen.';

  @override
  String get settingsUpdatesAutoHeader => 'Automatische Prüfungen';

  @override
  String get settingsUpdatesAutoTitle => 'Automatisch prüfen';

  @override
  String get settingsUpdatesAutoSubtitle =>
      'Beim App-Start im Hintergrund nach einer neueren Version suchen. Standardmäßig deaktiviert.';

  @override
  String get settingsUpdatesAutoStoreSubtitle =>
      'Beim Start der App im Hintergrund nach einem Datum für das Ende des Supports dieser Version suchen. Standardmäßig aus.';

  @override
  String get settingsUpdatesPrivacyNote =>
      'Die Update-Prüfung lädt über HTTPS nur eine kleine Versionsdatei herunter – es werden keinerlei Daten über dich, dein Gerät oder deine Nutzung übertragen. Es wird nichts automatisch heruntergeladen oder installiert: Du entscheidest, wann ein Update heruntergeladen wird, es wird vor dem Öffnen verifiziert, und dein Systeminstallationsprogramm schließt die Installation ab.';

  @override
  String get settingsUpdatesDownloadingTitle => 'Update wird heruntergeladen';

  @override
  String get settingsUpdatesDownloadingIndeterminate => 'Wird heruntergeladen…';

  @override
  String settingsUpdatesDownloadingPercent(int percent) {
    return 'Wird heruntergeladen… $percent%';
  }

  @override
  String get settingsUpdatesVerifyingTitle => 'Download wird verifiziert';

  @override
  String get settingsUpdatesVerifyingSubtitle =>
      'Es wird geprüft, ob der Download vollständig und unverändert ist…';

  @override
  String get settingsUpdatesHandoffTitle =>
      'Installationsprogramm wird vorbereitet';

  @override
  String get settingsUpdatesHandoffSubtitle =>
      'Das verifizierte Update wird an dein System übergeben…';

  @override
  String get settingsUpdatesCompletedTitle => 'Update heruntergeladen';

  @override
  String get settingsUpdatesCompletedSubtitle =>
      'Folge den Anweisungen deines Systeminstallationsprogramms, um die Aktualisierung abzuschließen.';

  @override
  String get settingsUpdatesCompletedSubtitleRevealed =>
      'Verifiziert und im Dateimanager angezeigt – führe das Installationsprogramm aus, um die Aktualisierung abzuschließen.';

  @override
  String get settingsUpdatesMacosReadyTitle => 'Aktualisieren und neu starten';

  @override
  String get settingsUpdatesMacosReadySubtitle =>
      'Dein Update ist bereit. Binde das Disk-Image ein und schließe die App, damit du sie im Ordner „Programme“ ersetzen kannst.';

  @override
  String get settingsUpdatesStoreTitle => 'Updates kommen aus deinem App-Store';

  @override
  String get settingsUpdatesStoreSubtitle =>
      'Diese Kopie wurde aus einem App-Store installiert, der sie daher auch aktualisiert. Die App sucht nur nach einem Datum für das Ende des Supports, nie nach einer neuen Version.';

  @override
  String get settingsUpdatesPortableTitle =>
      'Portable Kopie: neues Archiv herunterladen';

  @override
  String get settingsUpdatesPortableSubtitle =>
      'Diese Kopie läuft aus einem entpackten Archiv, daher kann die App das Update nicht für dich installieren. Lade das neue zip oder tar.gz vom Release herunter und entpacke es.';

  @override
  String get settingsUpdatesDownloadTitle =>
      'Update herunterladen & installieren';

  @override
  String get settingsUpdatesDownloadError =>
      'Das Update konnte nicht heruntergeladen werden. Versuche es erneut.';

  @override
  String settingsUpdatesDownloadSubtitle(String version) {
    return 'Version $version herunterladen, verifizieren und Installationsprogramm öffnen. Die App ersetzt sich nie selbst.';
  }

  @override
  String get settingsDialectHeader => 'Dialekte';

  @override
  String get settingsDialectFormHelper =>
      'Jeder Tanztyp hat seine eigenen Dialekte. Wähle einen Typ, um seine Dialekte zu sehen und einzurichten.';

  @override
  String get settingsDialectDanceDetailsHeader => 'Tanzdetails und Abkürzungen';

  @override
  String get settingsDialectCanonicalFigureTextTitle =>
      'Kanonischer Figurentext';

  @override
  String get settingsDialectCanonicalFigureTextSubtitle =>
      'Wenn aktiviert, können Tanzdetails kanonische Rollen- und Bewegungsnamen anzeigen, und der Schalter „Kanonisch“ ist bei nichtkanonischen Dialekten verfügbar. Standardmäßig aus.';

  @override
  String get settingsDialectCanonicalDiscouragedTermsTitle =>
      'Alle unerwünschten Begriffe automatisch umwandeln';

  @override
  String get settingsDialectCanonicalDiscouragedTermsSubtitle =>
      'Wenn aktiviert, verwenden Tanzdetails, Notizen und Exporte für unterstützte unerwünschte Begriffe einen kanonischen Wortlaut. Gespeicherter Text und Eingabefelder bleiben unverändert. Standardmäßig aktiviert.';

  @override
  String get settingsDialectNewButton => 'Neuer Dialekt';

  @override
  String get settingsDialectNewDefaultName => 'Mein Dialekt';

  @override
  String get settingsDialectCreateConfirm => 'Erstellen';

  @override
  String get settingsDialectDuplicateFrom => 'Duplizieren von…';

  @override
  String get settingsDialectDuplicateFromOtherForm =>
      'Von einem anderen Typ duplizieren…';

  @override
  String get settingsDialectDuplicateFromOtherFormEmpty =>
      'Noch hat kein anderer Tanztyp einen eigenen Dialekt von dir.';

  @override
  String get settingsDialectRenameTitle => 'Dialekt umbenennen';

  @override
  String get settingsDialectRename => 'Umbenennen';

  @override
  String get settingsDialectEditTerms => 'Begriffe bearbeiten';

  @override
  String get settingsDialectDuplicateToCustomize => 'Duplizieren zum Anpassen';

  @override
  String settingsDialectEditConflictSnack(String name) {
    return '„$name“ wurde umbenannt oder gelöscht, während du ihn bearbeitet hast. Deine Änderungen wurden nicht gespeichert.';
  }

  @override
  String get settingsDialectActionsTooltip => 'Dialekt-Aktionen';

  @override
  String get settingsDialectPresetBadge => 'Voreinstellung';

  @override
  String get settingsDialectNameLabel => 'Name';

  @override
  String get settingsAppearanceThemeHeader => 'Design';

  @override
  String get settingsAppearanceCustomThemesHeader =>
      'Benutzerdefinierte Designs';

  @override
  String get appThemeGroupSystem => 'System';

  @override
  String get appThemeGroupDefault => 'Standard';

  @override
  String get appThemeGroupLight => 'Hell';

  @override
  String get appThemeGroupDark => 'Dunkel';

  @override
  String get themeScreenSearchHint => 'Designs suchen…';

  @override
  String get themeScreenClearSearchTooltip => 'Suche löschen';

  @override
  String get themeScreenNoMatches => 'Keine Designs entsprechen deiner Suche.';

  @override
  String themeScreenResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Designs',
      one: '1 Design',
    );
    return '$_temp0';
  }

  @override
  String get themeScreenNewCustomTheme => 'Eigenes Design';

  @override
  String get themeScreenNewCustomThemeSemantic => 'Neues eigenes Design';

  @override
  String get appThemeKeywordRed => 'rot, karmin, scharlach, koralle';

  @override
  String get appThemeKeywordOrange => 'orange, bernstein, kupfer';

  @override
  String get appThemeKeywordYellow => 'gelb, gold, senf';

  @override
  String get appThemeKeywordGreen => 'grün, salbei, oliv, wald';

  @override
  String get appThemeKeywordTeal => 'petrol, cyan, türkis, aqua, mint';

  @override
  String get appThemeKeywordBlue => 'blau, marine, azur, himmelblau';

  @override
  String get appThemeKeywordPurple => 'lila, violett, flieder, lavendel, mauve';

  @override
  String get appThemeKeywordPink => 'rosa, pink, magenta, fuchsia';

  @override
  String get appThemeKeywordBrown => 'braun, beige, sand, creme, sepia';

  @override
  String get appThemeKeywordGrey => 'grau, anthrazit, schiefer, silber';

  @override
  String get appThemeKeywordWarm => 'warm, gemütlich, erdig';

  @override
  String get appThemeKeywordCool => 'kühl, kalt, eisig, arktisch, frostig';

  @override
  String get appThemeKeywordPastel => 'pastell, sanft, zart';

  @override
  String get appThemeKeywordVivid => 'lebhaft, leuchtend, kräftig, neon, satt';

  @override
  String get appThemeKeywordMuted => 'gedämpft, dezent, ruhig, sanft';

  @override
  String get appThemeKeywordRetro => 'retro, vintage, klassisch';

  @override
  String get appThemeKeywordAccessible =>
      'barrierefrei, lesbar, gut lesbar, kontrast';

  @override
  String get appThemeKeywordAutomatic => 'automatisch, auto, gerät, folgen';

  @override
  String get appThemeLabelSystem => 'System';

  @override
  String get appThemeLabelLight => 'Hell';

  @override
  String get appThemeLabelDark => 'Dunkel';

  @override
  String get appThemeLabelSoftDark => 'Sanftes Dunkel';

  @override
  String get appThemeLabelHighContrast => 'Hoher Kontrast';

  @override
  String get appThemeDescriptionSystem =>
      'Folgt der Hell-/Dunkel-Einstellung des Geräts';

  @override
  String get appThemeDescriptionLight => 'Warme helle Palette';

  @override
  String get appThemeDescriptionDark => 'Warme dunkle Palette';

  @override
  String get appThemeDescriptionSoftDark =>
      'Warmes Dunkel auf einem weicheren, helleren Hintergrund';

  @override
  String get appThemeDescriptionHighContrast =>
      'Maximaler Kontrast für dunkle Räume und eingeschränktes Sehvermögen';

  @override
  String get appThemeDescriptionBlulocoLight =>
      'Klare, kühl-neutrale Fläche mit lebhaften Juwelentönen';

  @override
  String get appThemeDescriptionOneDarkPro =>
      'One Dark Pro, das beliebte Editor-Theme';

  @override
  String get appThemeDescriptionMonokai =>
      'One Monokai – Monokai-Syntax auf Anthrazit';

  @override
  String get appThemeDescriptionNoctis =>
      'Die originale tiefe petrolfarbene Noctis-Nacht';

  @override
  String get appThemeDescriptionGithubLight => 'GitHubs klares, neutrales Hell';

  @override
  String get appThemeDescriptionCatppuccinLatte =>
      'Sanftes Pastell-Hell, Liebling der Community';

  @override
  String get appThemeDescriptionGruvboxLight =>
      'Warmes Retro-Creme und Erdtöne';

  @override
  String get appThemeDescriptionEverforestLight =>
      'Sanftes Grün, schonend für die Augen';

  @override
  String get appThemeDescriptionRosePineDawn =>
      'Gedämpftes Rosé und Iris auf warmem Papier';

  @override
  String get appThemeDescriptionAyuLight =>
      'Helles, minimalistisches Hell mit Bernstein-Akzenten';

  @override
  String get appThemeDescriptionTokyoNightLight =>
      'Klares Indigo-Tageslicht, der Tag von Tokyo Night';

  @override
  String get appThemeDescriptionNordLight =>
      'Kühle arktische Schneesturm-Neutraltöne';

  @override
  String get appThemeDescriptionKanagawaLotus =>
      'Warmes Sumi-e-Papier mit Tuscheakzenten';

  @override
  String get appThemeDescriptionDracula =>
      'Der klassische Favorit: Lila auf Anthrazit';

  @override
  String get appThemeDescriptionNord =>
      'Kühle arktische Blautöne, zurückhaltend';

  @override
  String get appThemeDescriptionTokyoNight =>
      'Neon-Indigo-Palette einer Stadt bei Nacht';

  @override
  String get appThemeDescriptionGruvboxDark =>
      'Warmes Retro-Bernstein auf Anthrazit';

  @override
  String get appThemeDescriptionCatppuccinMocha =>
      'Gemütliches Pastell-Dunkel, Liebling der Community';

  @override
  String get appThemeDescriptionGithubDark => 'GitHubs neutrales Dunkel';

  @override
  String get appThemeDescriptionEverforestDark =>
      'Sanftes Waldgrün, ermüdungsarm';

  @override
  String get appThemeDescriptionRosePine =>
      'Gedämpftes Rosé und Iris im Dunkeln';

  @override
  String get appThemeDescriptionAyuMirage =>
      'Weiches Schiefergrau mit Bernstein-Akzenten';

  @override
  String get appThemeDescriptionCutiePro =>
      'Verspieltes dunkles Pastell, rosabetont';

  @override
  String get appThemeDescriptionPinkAsHeck =>
      'Unverschämt grelles Pink auf Beerenton';

  @override
  String get appThemeDescriptionVitesseLight =>
      'Modernes, gedämpftes Salbei, Petrol und Rosé';

  @override
  String get appThemeDescriptionZenburn =>
      'Das klassische, kontrastarme warme Grau';

  @override
  String get appThemeDescriptionShadesOfPurple =>
      'Kräftiges Gold auf tiefem Indigo';

  @override
  String get appThemeDescriptionCatppuccinFrappe =>
      'Helleres blaugraues Pastell-Catppuccin';

  @override
  String get appThemeDescriptionSynthwave84 =>
      'Leuchtendes Neon auf Retro-Lila';

  @override
  String get appThemeDescriptionNoctisLilac =>
      'Sanftes Flieder-Tageslicht von Noctis';

  @override
  String get themeEditorGroupPrimary => 'Primär';

  @override
  String get themeEditorGroupSecondary => 'Sekundär';

  @override
  String get themeEditorGroupTertiary => 'Tertiär';

  @override
  String get themeEditorGroupError => 'Fehler';

  @override
  String get themeEditorGroupSurfaceText => 'Oberfläche & Text';

  @override
  String get themeEditorGroupSurfaceContainers => 'Oberflächen-Container';

  @override
  String get themeEditorGroupOutlineEffects => 'Umriss & Effekte';

  @override
  String get themeEditorRolePrimary => 'Primär';

  @override
  String get themeEditorRoleOnPrimary => 'Auf Primär';

  @override
  String get themeEditorRolePrimaryContainer => 'Primär-Container';

  @override
  String get themeEditorRoleOnPrimaryContainer => 'Auf Primär-Container';

  @override
  String get themeEditorRoleSecondary => 'Sekundär';

  @override
  String get themeEditorRoleOnSecondary => 'Auf Sekundär';

  @override
  String get themeEditorRoleSecondaryContainer => 'Sekundär-Container';

  @override
  String get themeEditorRoleOnSecondaryContainer => 'Auf Sekundär-Container';

  @override
  String get themeEditorRoleTertiary => 'Tertiär';

  @override
  String get themeEditorRoleOnTertiary => 'Auf Tertiär';

  @override
  String get themeEditorRoleTertiaryContainer => 'Tertiär-Container';

  @override
  String get themeEditorRoleOnTertiaryContainer => 'Auf Tertiär-Container';

  @override
  String get themeEditorRoleError => 'Fehler';

  @override
  String get themeEditorRoleOnError => 'Auf Fehler';

  @override
  String get themeEditorRoleErrorContainer => 'Fehler-Container';

  @override
  String get themeEditorRoleOnErrorContainer => 'Auf Fehler-Container';

  @override
  String get themeEditorRoleSurface => 'Oberfläche';

  @override
  String get themeEditorRoleOnSurface => 'Auf Oberfläche';

  @override
  String get themeEditorRoleOnSurfaceVariant => 'Auf Oberflächenvariante';

  @override
  String get themeEditorRoleInverseSurface => 'Inverse Oberfläche';

  @override
  String get themeEditorRoleOnInverseSurface => 'Auf inverser Oberfläche';

  @override
  String get themeEditorRoleInversePrimary => 'Inverse Primärfarbe';

  @override
  String get themeEditorRoleSurfaceContainerLowest => 'Container (niedrigste)';

  @override
  String get themeEditorRoleSurfaceContainerLow => 'Container (niedrig)';

  @override
  String get themeEditorRoleSurfaceContainer => 'Container';

  @override
  String get themeEditorRoleSurfaceContainerHigh => 'Container (hoch)';

  @override
  String get themeEditorRoleSurfaceContainerHighest => 'Container (höchste)';

  @override
  String get themeEditorRoleOutline => 'Umriss';

  @override
  String get themeEditorRoleOutlineVariant => 'Umrissvariante';

  @override
  String get themeEditorRoleSurfaceTint => 'Oberflächentönung';

  @override
  String get themeEditorRoleShadow => 'Schatten';

  @override
  String get themeEditorRoleScrim => 'Abdunkelung';

  @override
  String get themeEditorPairOnPrimary => 'Text auf Primär';

  @override
  String get themeEditorPairOnPrimaryContainer => 'Text auf Primär-Container';

  @override
  String get themeEditorPairOnSecondary => 'Text auf Sekundär';

  @override
  String get themeEditorPairOnSecondaryContainer =>
      'Text auf Sekundär-Container';

  @override
  String get themeEditorPairOnTertiary => 'Text auf Tertiär';

  @override
  String get themeEditorPairOnTertiaryContainer => 'Text auf Tertiär-Container';

  @override
  String get themeEditorPairOnError => 'Text auf Fehler';

  @override
  String get themeEditorPairOnErrorContainer => 'Text auf Fehler-Container';

  @override
  String get themeEditorPairOnSurface => 'Fließtext auf Oberfläche';

  @override
  String get themeEditorPairOnSurfaceVariant => 'Sekundärtext auf Oberfläche';

  @override
  String get themeEditorPairOnInverseSurface => 'Text auf inverser Oberfläche';

  @override
  String get themeEditorPairOutline => 'Umriss auf Oberfläche';

  @override
  String get settingsAppearanceNavigationHeader => 'Navigation';

  @override
  String get settingsAppearanceHorizontalNavTitle =>
      'Horizontale Navigationsleiste';

  @override
  String get settingsAppearanceHorizontalNavSubtitle =>
      'Ordne die Hauptbereiche in einer Leiste oben im Fenster statt links an. Nur Desktop-Fenster, die breit genug für die Seitenleiste sind, sind betroffen.';

  @override
  String get settingsAppearanceTopNavSizeTitle => 'Größe der Navigationsleiste';

  @override
  String get settingsAppearanceTopNavSizeCompact => 'Kompakt';

  @override
  String get settingsAppearanceTopNavSizeMedium => 'Mittel';

  @override
  String get settingsAppearanceTopNavSizeFull => 'Volle Größe';

  @override
  String get settingsAppearanceEasterEggsHeader => 'Easter Eggs';

  @override
  String get settingsAppearanceSetListsHeader => 'Setlisten';

  @override
  String get settingsAppearanceFormationColoursHeader => 'Formationsfarben';

  @override
  String get settingsAppearanceColourDanceTitle =>
      'Farbnamen in Tanztiteln tönen das Design ein';

  @override
  String get settingsAppearanceColourDanceSubtitle =>
      'Eine spielerische Überraschung: Wenn du einen Tanz öffnest, dessen Titel einen Farbnamen enthält – wie Baby Rose oder Blue Boy –, wird seine Ansicht in dieser Farbe getönt. Standardmäßig deaktiviert, und die Tönung entfällt, wenn ein Hochkontrast-Design aktiv ist, damit die Lesbarkeit immer gewährleistet bleibt.';

  @override
  String get settingsAppearanceSetListColorTitle =>
      'Setlisten-Zeilen farblich codieren';

  @override
  String get settingsAppearanceSetListColorSubtitle =>
      'Jede Tanzzeile nach Formationsfamilie (Contra, Mixer, Square, …) einfärben – es sei denn, du hast dieser Formation eine eigene Farbe gegeben; sie hat Vorrang. Tänze, die als Mixer markiert sind, erhalten stets die Mixer-Farbe, unabhängig von der Formation. Die Formation wird immer auch als Text angezeigt, sodass Zeilen auch ohne Farbe lesbar bleiben.';

  @override
  String get settingsAppearanceFormationColoursTitle =>
      'Farben der Formationsbezeichnungen';

  @override
  String get settingsAppearanceFormationColoursSubtitle =>
      'Einzelne Formationen in eigenen Farben hervorheben – z. B. Becket (CW) in Gelb, Becket (CCW) in Pink – auf Tanzkarten, in den Tanzdetails, im Perform-Header und in Setlisten-Zeilen.';

  @override
  String get settingsAppearanceSelectedBadge => 'Ausgewählt';

  @override
  String get settingsAppearancePreviewHeading => 'Aa Vorschau';

  @override
  String get settingsAppearancePreviewBody => 'Beispiel für Fließtext';

  @override
  String get settingsAppearanceNewThemeDefaultName => 'Mein Design';

  @override
  String settingsAppearanceCustomThemeSemantic(String name) {
    return 'Benutzerdefiniertes Design $name';
  }

  @override
  String get settingsAppearanceThemeActionsTooltip => 'Design-Aktionen';

  @override
  String get settingsDefaultsProgramHeader => 'Programm-Standardwerte';

  @override
  String get settingsDefaultsCallerLabel => 'Standard-Caller';

  @override
  String get settingsDefaultsPrefilledHelper =>
      'In neuen Programmen vorausgefüllt; pro Programm bearbeitbar.';

  @override
  String get settingsDefaultsStartingProgramTitle => 'Startprogramm';

  @override
  String get settingsDefaultsStartingProgramPickerTitle => 'Tanz hinzufügen';

  @override
  String get settingsDefaultsStartingProgramTextLabel => 'Notiztext';

  @override
  String get settingsDefaultsStartingProgramNoteLabel =>
      'Caller-Notiz (optional)';

  @override
  String get settingsDefaultsStartingProgramUnavailableDance =>
      'Dieser Tanz ist nicht mehr verfügbar';

  @override
  String get settingsDefaultsDifficultyLevelEmpty =>
      'Ein Schwierigkeitsgrad braucht einen Namen.';

  @override
  String settingsDefaultsDifficultyLevelDuplicate(String label) {
    return 'Es gibt bereits einen Schwierigkeitsgrad namens „$label“.';
  }

  @override
  String settingsDefaultsDifficultyLevelInUse(String label, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tänze verwenden $label. Ändere sie zuerst.',
      one: '1 Tanz verwendet $label. Ändere ihn zuerst.',
    );
    return '$_temp0';
  }

  @override
  String get settingsDefaultsDifficultyLevelActionFailed =>
      'Die Schwierigkeitsgrade konnten nicht gespeichert werden. Versuche es erneut.';

  @override
  String settingsDefaultsDifficultyLevelDeleted(String label) {
    return '„$label“ gelöscht.';
  }

  @override
  String get settingsDefaultsBandLabel => 'Standard-Band';

  @override
  String get settingsDefaultsDisplayHeader => 'Anzeigestandards';

  @override
  String get settingsDefaultsSortTitle => 'Sortierreihenfolge der Sammlung';

  @override
  String get settingsDefaultsSortSubtitle =>
      'Wie die Sammlung beim Öffnen sortiert ist. Die Sortierung kann beim Durchsuchen noch geändert werden.';

  @override
  String get settingsDefaultsSortLastUsed => 'Zuletzt verwendet';

  @override
  String get settingsDefaultsProgramSortTitle =>
      'Sortierreihenfolge der Programme';

  @override
  String get settingsDefaultsProgramSortSubtitle =>
      'Wie die Programmliste beim Öffnen sortiert wird. Du kannst die Sortierung beim Durchsuchen weiterhin ändern.';

  @override
  String get settingsDefaultsSortLastUsedSubtitle =>
      'Öffnet mit der Sortierung und Richtung, die du zuletzt verwendet hast.';

  @override
  String get settingsDefaultsSortAscending => 'Aufsteigend';

  @override
  String get settingsDefaultsSortDescending => 'Absteigend';

  @override
  String get settingsDefaultsCanonicalTitle =>
      'Tanzdetails in kanonischen Begriffen öffnen';

  @override
  String get settingsDefaultsCanonicalSubtitle =>
      'Wenn Kanonischer Figurentext aktiviert ist, wird ein Tanz mit kanonischen Rollen- und Bewegungsnamen statt deines aktiven Dialekts geöffnet. Wenn es deaktiviert ist, werden Details in deinem aktiven Dialekt geöffnet und diese Einstellung bleibt erhalten.';

  @override
  String get settingsDefaultsCollectionCardHeader =>
      'Felder der Sammlungskarte';

  @override
  String get settingsDefaultsCollectionCardSubtitle =>
      'Wähle aus, welche Details in jeder Tanzzeile erscheinen. Standardmäßig werden alle Felder angezeigt.';

  @override
  String get settingsCollectionRowExampleLabel =>
      'Nur ein Beispiel · nicht in deiner Sammlung';

  @override
  String get settingsCollectionRowExampleSemantics =>
      'Beispielzeile, nicht in deiner Sammlung. So verändern deine Einstellungen eine Tanzzeile.';

  @override
  String get settingsCollectionRowExampleWarningsNote =>
      'Warnungen zu nicht lesbaren Figuren werden immer angezeigt.';

  @override
  String get settingsCollectionRowExampleTitle => 'Beispiel-Reel';

  @override
  String get settingsCollectionRowExampleAuthor => 'A. Beispiel';

  @override
  String get settingsCollectionRowExampleTag => 'Neu';

  @override
  String get settingsCollectionRowExampleCustomField => 'Tonart';

  @override
  String get settingsCollectionRowExampleCustomFieldValue => 'G';

  @override
  String get settingsDefaultsCollectionCardAuthors => 'Autoren';

  @override
  String get settingsDefaultsCollectionCardCalledCount => 'Mal gecallt';

  @override
  String get settingsDefaultsCollectionCardFormation => 'Formation';

  @override
  String get settingsDefaultsCollectionCardStatus => 'Status';

  @override
  String get settingsDefaultsCollectionCardLevel => 'Niveau';

  @override
  String get settingsDefaultsCollectionCardRating => 'Bewertung';

  @override
  String get settingsDefaultsCollectionCardTags => 'Tags';

  @override
  String get settingsDefaultsCollectionCardCustomFields =>
      'Benutzerdefinierte Felder';

  @override
  String get settingsDefaultsShareFieldsHeader => 'Geteilte Tanzfelder';

  @override
  String get settingsDefaultsShareFieldsSubtitle =>
      'Wähle aus, welche Details angezeigt werden, wenn du ein Programm oder einen Tanz teilst, kopierst oder exportierst. Melodien, Hook und Quellen sind ausgeblendet, bis du sie aktivierst; alles andere wird standardmäßig angezeigt.';

  @override
  String get settingsDefaultsShareFieldsAuthors => 'Autoren';

  @override
  String get settingsDefaultsShareFieldsFormation => 'Formation';

  @override
  String get settingsDefaultsShareFieldsLevel => 'Niveau';

  @override
  String get settingsDefaultsShareFieldsMixer => 'Mixer';

  @override
  String get settingsDefaultsShareFieldsStatus => 'Status';

  @override
  String get settingsDefaultsShareFieldsPhraseStructure => 'Phrasierung';

  @override
  String get settingsDefaultsShareFieldsCallingNotes => 'Calling-Notizen';

  @override
  String get settingsDefaultsShareFieldsWalkthrough => 'Ablauf';

  @override
  String get settingsDefaultsShareFieldsTunes => 'Melodien';

  @override
  String get settingsDefaultsShareFieldsHook => 'Hook';

  @override
  String get settingsDefaultsShareFieldsSources => 'Quellen';

  @override
  String get settingsDefaultsShareFieldsMusic =>
      'Taktart, Tonart, Tempo und Barnes';

  @override
  String get settingsDefaultsCollectionFiltersHeader => 'Sammlungsfilter';

  @override
  String get settingsDefaultsCollectionFiltersSubtitle =>
      'Wähle aus, welche Filter erscheinen, wenn du die Sammlung filterst und wenn du Tänze für ein Programm auswählst. Standardmäßig werden alle Filter angezeigt. Beim Ausblenden eines Filters wird seine Auswahl zurückgesetzt.';

  @override
  String get settingsDefaultsImportHeader => 'Import-Standardwerte';

  @override
  String get settingsDefaultsImportTagsTitle => 'Tags für importierte Tänze';

  @override
  String get settingsDefaultsImportTagsSubtitle =>
      'Wird jedem neuen Tanz hinzugefügt, den ein Import anlegt, auch Tänzen aus einer Datei, die jemand mit dir geteilt hat. Tänze, die beim Import eines Programms für seine Slots angelegt werden, erhalten keine Tags.';

  @override
  String get settingsDefaultsImportTagsEmpty =>
      'Du hast noch keine Tags. Füge im Editor einem Tanz eines hinzu und wähle es dann hier aus.';

  @override
  String get settingsDefaultsAuthoringHeader =>
      'Standardwerte für die Tanzerstellung';

  @override
  String get settingsDefaultsFreeTextEntryTitle => 'Freitexteingabe';

  @override
  String get settingsDefaultsAggressiveBeatsUpdateTitle =>
      'Schlagzahl der Figuren aggressiv neu berechnen';

  @override
  String get settingsDefaultsAggressiveBeatsUpdateSubtitle =>
      'Wenn aktiviert, wird die Schlagzahl einer Figur sofort neu berechnet, sobald sich die Bewegung oder ein zeitrelevanter Parameter ändert – auch wenn dabei eine manuell eingegebene Schlagzahl überschrieben wird. Wenn deaktiviert (Standard), wird eine von dir bearbeitete Schlagzahl nur automatisch geändert, wenn du eine Balance-Option ein- oder ausschaltest; dabei werden 4 Schläge hinzugefügt oder entfernt.';

  @override
  String get settingsDefaultsFigureShorthandsTitle => 'Figur-Abkürzungen';

  @override
  String get settingsDefaultsFigureShorthandsEmptySubtitle =>
      'Kurze Tokens einer oder mehreren Figuren zuordnen, die bei der Freitexteingabe eingefügt werden können.';

  @override
  String settingsDefaultsFigureShorthandsCountSubtitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Abkürzungen definiert.',
      one: '1 Abkürzung definiert.',
    );
    return '$_temp0';
  }

  @override
  String get settingsDefaultsFormTitle => 'Typ';

  @override
  String get settingsDefaultsFormSubtitle =>
      'Der Tanztyp, mit dem ein neuer Tanz beginnt. Pro Tanz noch änderbar.';

  @override
  String get settingsDefaultsFormLastUsed => 'Zuletzt verwendet';

  @override
  String get settingsDefaultsFormationTitle => 'Formation';

  @override
  String get settingsDefaultsFormationSubtitle =>
      'Die Formation, in der ein neuer Tanz beginnt. Pro Tanz noch änderbar.';

  @override
  String get settingsDefaultsProgressionTitle => 'Progression';

  @override
  String get settingsDefaultsProgressionSubtitle =>
      'Die Progression, mit der ein neuer Tanz beginnt. Pro Tanz noch änderbar.';

  @override
  String get settingsDefaultsPhraseLabel => 'Standard-Phrasierungsstruktur';

  @override
  String get settingsDefaultsPhraseHelper =>
      'Wird in neue Tänze übernommen. Leer = Standard 4×16 (A1 A2 B1 B2); sonst z. B. 6*8*2.';

  @override
  String get settingsDefaultsStartingFiguresTitle => 'Startfiguren';

  @override
  String get settingsDefaultsStartingFiguresSubtitle =>
      'Die Figuren, mit denen ein neuer Tanz beginnt. Standard sind acht „Stand still“ (je 8 Schläge); Liste leeren für einen neuen Tanz ohne Figuren. Pro Tanz bearbeitbar.';

  @override
  String get settingsDefaultsMoveDefaultsTitle => 'Bewegungsstandards';

  @override
  String get settingsDefaultsUserFiguresTitle => 'Standards für Eigene Figuren';

  @override
  String get settingsDefaultsUserFiguresSubtitle =>
      'Jede deiner eigenen Figuren behält ihre eigenen Standards: die Werte, mit denen sie beginnt, und ihre Schläge. Wähle eine aus, um sie zu ändern.';

  @override
  String get settingsDefaultsMoveDefaultsSubtitle =>
      'Bevorzugte Parameterwerte, die beim Einfügen einer Bewegung während der Tanzeingabe angewendet werden. Diese überschreiben die integrierten Standardwerte der Bewegung; du kannst anschließend noch jeden Parameter der Figur ändern. Nicht gesetzte Bewegungen und Parameter verwenden die integrierten Standardwerte.';

  @override
  String get settingsDefaultsAddMoveButton => 'Bewegungsstandard hinzufügen';

  @override
  String get settingsDefaultsRemoveMoveTooltip => 'Entfernen';

  @override
  String get settingsDefaultsMoveGone =>
      'Diese Bewegung ist nicht mehr verfügbar.';

  @override
  String get settingsDefaultsMoveNoParams =>
      'Für diese Bewegung lassen sich keine Standardwerte festlegen.';

  @override
  String get settingsFormationColoursTitle => 'Formationsfarben';

  @override
  String get settingsFormationColoursIntro =>
      'Gib einer Formation eine eigene Farbe, um die Symbole ihrer Tänze in den Zeilen von Tanzlisten damit zu füllen, ihre Bezeichnung in Tanzdetails und im Perform-Header hervorzuheben und ihre Setlisten-Zeilen einzufärben (Mixer behalten die Mixer-Farbe). Während du mehrere Tänze auswählst, sind diese Symbole Kontrollkästchen; dann zeigt stattdessen ein kleiner Punkt vor der Formation die Farbe. Nur die angepassten Formationen werden hervorgehoben; die übrigen zeigen ihre Bezeichnung wie gewöhnlich. Die Formation wird immer auch als Text angezeigt, sodass Bezeichnungen auch ohne Farbe lesbar bleiben.';

  @override
  String get settingsFormationColoursListHeader => 'Formationen';

  @override
  String get settingsFormationColoursCustom => 'Benutzerdefinierte Farbe';

  @override
  String get settingsFormationColoursNotCustomised => 'Nicht angepasst';

  @override
  String get settingsFormationColoursNotCustomisedSetLists =>
      'Nicht angepasst · Setlisten verwenden die Familienfarbe';

  @override
  String settingsFormationColoursResetTooltip(String label) {
    return 'Farbe von $label entfernen';
  }

  @override
  String get settingsAppearanceTagColoursHeader => 'Tag-Farben';

  @override
  String get settingsAppearanceTagColoursTitle => 'Tag-Farben';

  @override
  String get settingsAppearanceTagColoursSubtitle =>
      'Gib einem Tag eine eigene Farbe, damit es auf Tanzkarten und in den Tanzdetails hervorsticht. Der Name des Tags wird immer mit angezeigt, sodass Tags auch ohne Farbe lesbar bleiben.';

  @override
  String get settingsTagColoursEmptyTitle => 'Noch keine Tags';

  @override
  String get settingsTagColoursEmptyBody =>
      'Füge einem Tanz ein Tag hinzu, dann erscheint es hier.';

  @override
  String get settingsTagColoursSaveError =>
      'Die Farbe konnte nicht gespeichert werden. Versuche es erneut.';

  @override
  String get settingsTagColoursLoadError =>
      'Deine Tags konnten nicht geladen werden. Es wurde nichts geändert. Versuche es erneut.';

  @override
  String get tagManagerTitle => 'Tags';

  @override
  String get tagManagerSearchHint => 'Tags durchsuchen';

  @override
  String get tagManagerNameLabel => 'Tag-Name';

  @override
  String get tagManagerShowDances => 'Tänze anzeigen';

  @override
  String get tagManagerColour => 'Farbe…';

  @override
  String get tagManagerRemoveColour => 'Farbe entfernen';

  @override
  String tagManagerDeletedSnack(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '„$name“ aus $count Tänzen gelöscht',
      one: '„$name“ aus 1 Tanz gelöscht',
      zero: '„$name“ gelöscht',
    );
    return '$_temp0';
  }

  @override
  String tagManagerRenamedSnack(String from, String to) {
    return '„$from“ in „$to“ umbenannt';
  }

  @override
  String tagManagerMergedSnack(String from, String into) {
    return '„$from“ mit „$into“ zusammengeführt';
  }

  @override
  String tagManagerMergedSeveralSnack(int count, String into) {
    return '$count Tags zu „$into“ zusammengeführt';
  }

  @override
  String get authorManagerTitle => 'Autoren';

  @override
  String get authorManagerSearchHint => 'Autoren durchsuchen';

  @override
  String get authorManagerNameLabel => 'Name des Autors';

  @override
  String get authorManagerEmptyTitle => 'Noch keine Autoren';

  @override
  String get authorManagerEmptyBody =>
      'Autoren, die du bei einem Tanz angibst, erscheinen hier.';

  @override
  String get authorManagerLoadError =>
      'Deine Autoren konnten nicht geladen werden. Es wurde nichts geändert. Versuche es erneut.';

  @override
  String authorManagerMergedSeveralSnack(int count, String into) {
    return '$count Autoren zu „$into“ zusammengeführt';
  }

  @override
  String get sourceManagerTitle => 'Quellen';

  @override
  String get sourceManagerSearchHint => 'Quellen durchsuchen';

  @override
  String get sourceManagerTitleLabel => 'Titel der Quelle';

  @override
  String get sourceManagerEmptyTitle => 'Noch keine Quellen';

  @override
  String get sourceManagerEmptyBody =>
      'Bücher und Websites, die du bei einem Tanz zitierst, erscheinen hier.';

  @override
  String get sourceManagerLoadError =>
      'Deine Quellen konnten nicht geladen werden. Es wurde nichts geändert. Versuche es erneut.';

  @override
  String get libraryManagerClearSearch => 'Suche löschen';

  @override
  String get libraryManagerNotUsed => 'Nicht verwendet';

  @override
  String get libraryManagerSortTooltip => 'Sortieren';

  @override
  String get libraryManagerSortByName => 'Name';

  @override
  String get libraryManagerSortByDanceCount => 'Anzahl der Tänze';

  @override
  String get libraryManagerNoMatches => 'Nichts passt zu deiner Suche.';

  @override
  String libraryManagerDanceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tänze',
      one: '1 Tanz',
      zero: 'Nicht verwendet',
    );
    return '$_temp0';
  }

  @override
  String libraryManagerActionsTooltip(String name) {
    return 'Aktionen für $name';
  }

  @override
  String get libraryManagerRename => 'Umbenennen';

  @override
  String libraryManagerRenameTitle(String name) {
    return '„$name“ umbenennen';
  }

  @override
  String get libraryManagerMergeInto => 'Zusammenführen mit…';

  @override
  String libraryManagerMergePickerTitle(String name) {
    return '„$name“ zusammenführen mit…';
  }

  @override
  String get libraryManagerMergeOfferTitle => 'Name bereits vergeben';

  @override
  String libraryManagerMergeOfferOne(String existing, String from) {
    return '„$existing“ gibt es bereits. „$from“ damit zusammenführen?';
  }

  @override
  String libraryManagerMergeOfferOneRenamed(
    String existing,
    String from,
    String name,
  ) {
    return '„$existing“ gibt es bereits. „$from“ damit zusammenführen und „$name“ nennen?';
  }

  @override
  String libraryManagerMergeOfferSeveral(String name, String from) {
    return 'Mehrere Einträge heißen bereits „$name“. Wähle den, mit dem „$from“ zusammengeführt wird; die anderen werden ebenfalls damit zusammengeführt.';
  }

  @override
  String get libraryManagerMerge => 'Zusammenführen';

  @override
  String libraryManagerUndoConflict(String name) {
    return 'Rückgängig nicht möglich: „$name“ wird jetzt von einem anderen Eintrag verwendet.';
  }

  @override
  String get libraryManagerEditFailed =>
      'Die Änderung konnte nicht gespeichert werden. Versuche es erneut.';

  @override
  String get libraryManagerEditDetails => 'Details bearbeiten…';

  @override
  String libraryManagerRenamedSnack(String from, String to) {
    return '„$from“ in „$to“ umbenannt';
  }

  @override
  String libraryManagerMergedSnack(String from, String into) {
    return '„$from“ mit „$into“ zusammengeführt';
  }

  @override
  String libraryManagerDeletedSnack(String name) {
    return '„$name“ gelöscht';
  }

  @override
  String libraryManagerMergeConfirmTitle(String from, String into) {
    return '„$from“ mit „$into“ zusammenführen?';
  }

  @override
  String get libraryManagerMergeDropsHeading =>
      'Diese Details unterscheiden sich. Der zusammengeführte Eintrag behält seine eigenen, diese werden verworfen:';

  @override
  String libraryManagerMergeDroppedLine(String field, String value) {
    return '$field: $value';
  }

  @override
  String get settingsGeneralLibraryHeader => 'Tänze';

  @override
  String get settingsGeneralSortIgnoreArticlesTitle =>
      'Führende Artikel beim Sortieren ignorieren';

  @override
  String get settingsGeneralSortIgnoreArticlesSubtitle =>
      'Wenn aktiviert, alphabetisiert die Tanzliste Titel ohne führendes „the“, „a“ oder „an“ – so wird „The Nice Combination“ unter N einsortiert. Deaktivieren, um nach dem wörtlichen Titel zu sortieren.';

  @override
  String get settingsGeneralVenuesHeader => 'Veranstaltungsorte';

  @override
  String get settingsGeneralVenueEntityModeTitle =>
      'Wiederverwendbare Veranstaltungsort-Einträge verwenden';

  @override
  String get settingsGeneralVenueEntityModeSubtitle =>
      'Veranstaltungsorte in wiederverwendbare Einträge mit Adresse, Kontakten und Terminen umwandeln, die von vielen Programmen geteilt und zentral bearbeitet werden können. Wenn deaktiviert, ist der Veranstaltungsort eines Programms ein einfaches Freitextfeld. Das Umschalten ist verlustfrei – dein eingetippter Veranstaltungsort und alle verknüpften Einträge bleiben erhalten.';

  @override
  String get settingsGeneralManageVenuesTitle => 'Veranstaltungsorte verwalten';

  @override
  String get settingsGeneralManageVenuesSubtitle =>
      'Wiederverwendbare Veranstaltungsort-Einträge durchsuchen, bearbeiten und löschen.';

  @override
  String get settingsGeneralProgramsHeader => 'Programme';

  @override
  String get settingsSharingHeader => 'Teilen';

  @override
  String get settingsSharingTitleTitle =>
      'Programmtitel beim Teilen einer Setliste einbeziehen';

  @override
  String get settingsSharingCallerBandTitle =>
      'Caller und Band beim Teilen einer Setliste einbeziehen';

  @override
  String get settingsSharingDateVenueTitle =>
      'Datum, Uhrzeiten und Veranstaltungsort beim Teilen einer Setliste einbeziehen';

  @override
  String get settingsSharingSubtitle =>
      'Diese Einstellungen gelten nur für kopierten oder geteilten Setlisten-Text. Geteilte Programmdateien enthalten weder die Gage noch den Perform-Dialekt des Programms.';

  @override
  String get settingsGeneralMatrixExactCollisionTitle =>
      'Nur exakte Überschneidung der Schläge markieren';

  @override
  String get settingsGeneralMatrixExactCollisionSubtitle =>
      'In der Programmiermatrix wird eine wiederholte Bewegung zwischen zwei aufeinanderfolgenden Tänzen nur markiert, wenn sich ihre Schläge tatsächlich überschneiden – nicht schon, wenn sie in dieselbe benannte Phrase (A1, A2, B1, B2…) fällt. Schalte dies aus, um jede Wiederholung in derselben Phrase zu markieren, selbst wenn sich die Schläge selbst nicht überschneiden.';

  @override
  String get settingsProgramAutoCommitTitle =>
      'Programmänderungen automatisch speichern';

  @override
  String get settingsProgramAutoCommitSubtitle =>
      'Wenn diese Option aktiviert ist, werden gültige Änderungen während der Arbeit gespeichert, sodass beim Verlassen des Editors nicht gefragt wird, ob sie verworfen werden sollen. Deaktiviere sie, um Programme ausdrücklich zu speichern.';

  @override
  String get settingsProgramShowPayTitle => 'Gage anzeigen';

  @override
  String get settingsProgramShowPaySubtitle =>
      'Wenn deaktiviert, blenden Editor, Übersicht und Programmtabelle die Gage aus. Bereits eingetragene Gagen bleiben erhalten und erscheinen wieder, wenn du dies erneut aktivierst.';

  @override
  String get settingsProgramRepeatedDancesTitle => 'Wiederholte Tänze';

  @override
  String get settingsProgramRepeatedDancesSubtitle =>
      'Was der Programmeditor tut, wenn du einen Tanz hinzufügst, der bereits im Programm ist.';

  @override
  String get settingsProgramRepeatedDancesAsk => 'Erst fragen';

  @override
  String get settingsProgramRepeatedDancesMark => 'In der Liste markieren';

  @override
  String get settingsProgramRepeatedDancesAdd => 'Einfach hinzufügen';

  @override
  String get settingsMatrixColumnsHeader => 'Matrixspalten';

  @override
  String get settingsMatrixColumnsSubtitle =>
      'Ordne die Spalten der Programmiermatrix neu an, benenne sie um oder entferne sie. Änderungen gelten für jedes Programm.';

  @override
  String settingsMatrixColumnsDragToReorder(String label) {
    return 'Ziehen, um Spalte $label neu anzuordnen';
  }

  @override
  String get settingsMatrixColumnsRenamedBadge => 'Umbenannt';

  @override
  String get settingsMatrixColumnsRenameTooltip => 'Spalte umbenennen';

  @override
  String get settingsMatrixColumnsRemoveTooltip => 'Spalte entfernen';

  @override
  String get settingsMatrixColumnsRestoreTooltip => 'Spalte wiederherstellen';

  @override
  String get settingsMatrixColumnsRenameTitle => 'Spalte umbenennen';

  @override
  String get settingsMatrixColumnsRenameLabel => 'Spaltenbezeichnung';

  @override
  String get settingsMatrixColumnsResetRemoved =>
      'Entfernte Spalten wiederherstellen';

  @override
  String get settingsMatrixColumnsResetTrue =>
      'Alle Standardwerte wiederherstellen';

  @override
  String get settingsMatrixColumnsResetTrueTitle =>
      'Alle Standardwerte wiederherstellen?';

  @override
  String get settingsMatrixColumnsResetTrueBody =>
      'Dadurch werden alle Umsortierungen, Umbenennungen und Entfernungen von Spalten – einschließlich benutzerdefinierter Spalten – gelöscht und die Matrix wird auf ihre Standardspalten zurückgesetzt. Dies kann nicht rückgängig gemacht werden.';

  @override
  String get settingsMatrixColumnsResetTrueConfirm =>
      'Standard wiederherstellen';

  @override
  String get settingsMatrixColumnsParameterizedAdd =>
      'Parametrisierte Spalte hinzufügen';

  @override
  String get settingsMatrixColumnsParameterizedTitle =>
      'Parametrisierte Spalte hinzufügen';

  @override
  String get settingsMatrixColumnsParameterizedEditTitle =>
      'Parametrisierte Spalte bearbeiten';

  @override
  String get settingsMatrixColumnsParameterizedMove => 'Bewegung';

  @override
  String get settingsMatrixColumnsParameterizedConstraints =>
      'Exakt abzugleichende Parameter';

  @override
  String get settingsMatrixColumnsParameterizedNoParams =>
      'Diese Bewegung hat keine Parameter.';

  @override
  String get settingsMatrixColumnsParameterizedLabel => 'Spaltenname';

  @override
  String get settingsMatrixColumnsParameterizedEdit =>
      'Abgleichdetails bearbeiten';

  @override
  String get settingsMatrixColumnsParameterizedDelete =>
      'Parametrisierte Spalte löschen';

  @override
  String get settingsMatrixColumnsCompoundAdd =>
      'Zusammengesetzte Spalte hinzufügen';

  @override
  String get settingsMatrixColumnsCompoundTitle =>
      'Zusammengesetzte Spalte hinzufügen';

  @override
  String get settingsMatrixColumnsCompoundEditTitle =>
      'Zusammengesetzte Spalte bearbeiten';

  @override
  String get settingsMatrixColumnsCompoundSteps => 'Schritte';

  @override
  String get settingsMatrixColumnsCompoundMove => 'Bewegung';

  @override
  String get settingsMatrixColumnsCompoundParameters => 'Exakte Parameter';

  @override
  String get settingsMatrixColumnsCompoundAddStep => 'Schritt hinzufügen';

  @override
  String get settingsMatrixColumnsCompoundRemoveStep => 'Schritt entfernen';

  @override
  String get settingsMatrixColumnsCompoundMoveUp =>
      'Schritt nach oben verschieben';

  @override
  String get settingsMatrixColumnsCompoundMoveDown =>
      'Schritt nach unten verschieben';

  @override
  String get settingsMatrixColumnsCompoundLabel => 'Spaltenname';

  @override
  String get settingsMatrixColumnsCompoundEdit => 'Sequenz bearbeiten';

  @override
  String get settingsMatrixColumnsCompoundDelete =>
      'Zusammengesetzte Spalte löschen';

  @override
  String get settingsGeneralPerformanceHeader => 'Perform-Modus';

  @override
  String get settingsGeneralAutoSizePerformTitle =>
      'Perform-Karten automatisch skalieren';

  @override
  String get settingsGeneralAutoSizePerformSubtitle =>
      'Jede Karte so skalieren, dass sie auf den Bildschirm passt, aber nie kleiner als deine übliche Textgröße: Ein längerer Tanz oder Slot wird stattdessen gescrollt. Deaktivieren, um die Größe selbst mit A− / A+ einzustellen.';

  @override
  String get settingsShowIndividualPerformTimerTitle =>
      'Timer im Perform-Modus für einen einzelnen Tanz anzeigen';

  @override
  String get settingsShowIndividualPerformTimerSubtitle =>
      'Verstrichene Zeit beim Aufführen eines einzelnen Tanzes anzeigen. Der Timer startet, sobald er angezeigt wird, und kann pausiert werden.';

  @override
  String get settingsConfirmPerformExitTitle =>
      'Vor dem Verlassen des Perform-Modus bestätigen';

  @override
  String get settingsConfirmPerformExitSubtitle =>
      'Nachfragen, bevor dich die Schließen-Schaltfläche oder Zurück aus dem Perform-Modus führt. Schalte das aus, um ihn mit einem Tippen zu verlassen; der Perform-Modus für ein Programm behält deine Position in jedem Fall.';

  @override
  String get settingsShowProgramSlotCallerNotesTitle =>
      'Caller-Notizen im Perform-Modus für ein Programm anzeigen';

  @override
  String get settingsShowProgramSlotCallerNotesSubtitle =>
      'Zeigt nicht leere Caller-Notizen pro Slot über dem Tanztitel an, wenn du ein Programm im Perform-Modus callst.';

  @override
  String get settingsCallingHistoryWhatCountsHeader =>
      'Calling-Verlauf: was zählt';

  @override
  String get settingsGeneralRequirePerformedForHistoryTitle =>
      '„Als aufgeführt markieren“ für Calling-Verlauf erfordern';

  @override
  String get settingsGeneralRequirePerformedForHistorySubtitle =>
      'Legt fest, was als gecallt zählt. Wenn aktiviert, zählen nur als aufgeführt markierte Slots überall, wo der Calling-Verlauf gelesen wird: Verlaufsliste, die Anzahl der Calls (×N), Gecallt-Filter und die Sortierung nach zuletzt gecallt. Wenn deaktiviert, zählt ein Slot, sobald sein Programm den Tanz enthält. Ein Slot, den dies ausschließt, bleibt ausgeschlossen, was auch immer die Einstellungen zu Datierung und Sortierung sagen.';

  @override
  String get settingsGeneralShowPerformedTogglesTitle =>
      'Schalter „Als aufgeführt markieren“ anzeigen';

  @override
  String get settingsGeneralShowPerformedTogglesSubtitle =>
      'Wenn aktiviert, hat jeder Tanz in der Programmansicht einen Schalter, um ihn als aufgeführt zu markieren oder nicht – ohne den Editor zu öffnen. Wenn deaktiviert, zeigen die Zeilen nur an, ob ein Tanz aufgeführt wurde.';

  @override
  String get settingsGeneralMarkAllSetsStatusTitle =>
      '„Alle als aufgeführt markieren“ setzt den Status';

  @override
  String get settingsGeneralMarkAllSetsStatusSubtitle =>
      'Wenn aktiviert, setzt „Alle als aufgeführt markieren“ auch den Programmstatus auf Aufgeführt, und Rückgängig stellt beides wieder her. Wenn deaktiviert, bleibt der Status unverändert.';

  @override
  String get settingsGeneralRequireEventDateForHistoryTitle =>
      'Veranstaltungsdatum für Calling-Verlauf erfordern';

  @override
  String get settingsGeneralRequireEventDateForHistorySubtitle =>
      'Legt fest, was als gecallt zählt. Wenn aktiviert, zählt ein Programm ohne Veranstaltungsdatum nirgends im Calling-Verlauf, bis du ihm eines gibst. Duplizierte und empfangene Programme kommen ohne Datum an. Wenn deaktiviert, zählt ein Programm unabhängig davon, ob es ein Datum hat. Ein Programm, das hierdurch ausgeschlossen wird, bleibt ausgeschlossen, was auch immer die Einstellungen zu Datierung und Sortierung sagen.';

  @override
  String get settingsCallingHistoryDateSortHeader =>
      'Calling-Verlauf: Datierung und Sortierung';

  @override
  String get settingsCallingHistoryProgramControlsHeader =>
      'Calling-Verlauf: Bedienelemente im Programm';

  @override
  String get settingsRecencyRequireEventDateTitle =>
      'Aktualität zählt nur Programme mit Datum';

  @override
  String get settingsRecencyRequireEventDateSubtitle =>
      'Ändert nur die Zeitfenster des Gecallt-Filters, nie die Zählungen. Wenn aktiviert, liegt ein Programm ohne Veranstaltungsdatum in keinem Fenster, auch wenn seine Tänze weiterhin als gecallt zählen. Wenn deaktiviert, wird ein undatiertes Programm danach datiert, wann sein Slot als aufgeführt markiert wurde, sonst nach seiner letzten Bearbeitung.';

  @override
  String get settingsRecencyRequirePerformedTitle =>
      'Aktualität zählt nur als aufgeführt markierte Slots';

  @override
  String get settingsRecencyRequirePerformedSubtitle =>
      'Ändert nur die Zeitfenster des Gecallt-Filters, nie die Zählungen. Wenn aktiviert, liegt ein nicht als aufgeführt markierter Slot in keinem Fenster, zählt aber weiterhin als gecallt. Bis du es selbst festlegst, folgt diese Einstellung der Einstellung „aufgeführt erfordern“ weiter oben.';

  @override
  String get settingsHistoryOrderIgnoreUndatedTitle =>
      'Verlaufsreihenfolge und Zuletzt gecallt ignorieren Programme ohne Datum';

  @override
  String get settingsHistoryOrderIgnoreUndatedSubtitle =>
      'Ändert nur die Reihenfolge im Verlauf eines Tanzes und die Sortierung nach zuletzt gecallt, nie die Zählungen. Wenn aktiviert, steht ein Programm ohne Veranstaltungsdatum nach den datierten und liefert kein Datum für Zuletzt gecallt. Wenn deaktiviert, wird es danach einsortiert, wann sein Slot als aufgeführt markiert wurde, sonst nach seiner letzten Bearbeitung.';

  @override
  String get settingsHistoryOrderIgnoreUnperformedTitle =>
      'Verlaufsreihenfolge und Zuletzt gecallt ignorieren nicht als aufgeführt markierte Slots';

  @override
  String get settingsHistoryOrderIgnoreUnperformedSubtitle =>
      'Ändert nur die Reihenfolge im Verlauf eines Tanzes und die Sortierung nach zuletzt gecallt, nie die Zählungen. Wenn aktiviert, steht ein nicht als aufgeführt markierter Slot nach den übrigen und liefert kein Datum für Zuletzt gecallt. Wenn deaktiviert, wird er nach dem Datum seines Programms einsortiert.';

  @override
  String get settingsGeneralTrackHistoryForAllCallersTitle =>
      'Calling-Verlauf für alle Caller erfassen';

  @override
  String get settingsGeneralTrackHistoryForAllCallersSubtitle =>
      'Wenn deaktiviert und ein Standard-Caller festgelegt ist, enthalten Calling-Verlauf und Zählungen Programme, die von diesem Caller geleitet wurden, sowie Programme ohne eingetragenen Caller (die als deine eigenen gezählt werden). Wenn aktiviert – oder wenn kein Standard-Caller festgelegt ist –, wird jedes Programm erfasst, das den Tanz enthält.';

  @override
  String get settingsProgramVenueCallCountTitle =>
      'Mehrfach genutzte Veranstaltungsorte im Calling-Verlauf';

  @override
  String get settingsProgramVenueCallCountSubtitle =>
      'Die wichtigsten Veranstaltungsorte anzeigen, an denen ein Tanz mehr als einmal gecallt wurde. „Nicht anzeigen“ wählen, um diese Übersicht auszublenden.';

  @override
  String settingsProgramVenueCallCountOption(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Veranstaltungsorte',
      one: '1 Veranstaltungsort',
      zero: 'Nicht anzeigen',
    );
    return '$_temp0';
  }

  @override
  String get settingsAppearanceDancePagesHeader => 'Tanzseiten';

  @override
  String get settingsAppearanceDanceSidePanelTitle =>
      'Tanzdetails neben den Figuren';

  @override
  String get settingsAppearanceDanceSidePanelSubtitle =>
      'In einem breiten Fenster zeigt die Seite eines Tanzes seine Figuren in einer Spalte und Notizen, Ablauf, Melodien, Links und Verlauf daneben, und der Tanzeditor zeigt Titel und Figuren in einer Spalte und Urheber, Formation, Musik und Notizen daneben. Schmale Fenster und Telefone bleiben unverändert.';

  @override
  String get settingsFigureCountFormatHeader => 'Figurenlängen';

  @override
  String get settingsFigureCountFormatDescription =>
      'Wie die Länge jeder Figur vor ihr steht: in der Tanzansicht, im Figureneditor und im Perform-Modus. Screenreader, Exporte und Ausdrucke nennen die Länge weiterhin in Worten.';

  @override
  String get settingsFigureCountFormatBeats => 'Schläge: 8 Schläge';

  @override
  String get settingsFigureCountFormatNumber => 'Zahl: 8';

  @override
  String get settingsFigureCountFormatParenthesized => 'In Klammern: (8)';

  @override
  String get settingsFigureCountFormatBars => 'Takte: 4 Takte';

  @override
  String get settingsFigureCountFormatBarRange => 'Taktnummern: 5–8';

  @override
  String get settingsGeneralCapitalizeFiguresTitle => 'Figuren großschreiben';

  @override
  String get settingsGeneralCapitalizeFiguresSubtitle =>
      'Wenn aktiviert, beginnt jede Figur in der Tanzansicht, im Perform-Modus und im Figureneditor mit einem Großbuchstaben („Neighbors allemande left“). Wenn deaktiviert, werden Figuren so angezeigt, wie sie geschrieben sind; eingebaute Figuren beginnen wie in ContraDB mit einem Kleinbuchstaben. Nur die Darstellung der Figuren an diesen Stellen ändert sich; Exporte, Suche, Sync-Vergleiche und Screenreader-Wortlaut bleiben unverändert.';

  @override
  String get settingsGeneralNumberedHeadingsTitle =>
      'Nummerierte Überschriften einheitlich anzeigen';

  @override
  String get settingsGeneralNumberedHeadingsSubtitle =>
      'Wenn aktiviert, stehen Überschriften, die die Teile eines Tanzes nummerieren, etwa „Second Figure“ oder „II“, in der Tanzansicht, im Perform-Modus und im Druck alle als „Part 2“ da. Andere Überschriften behalten ihren Wortlaut, ebenso alle Überschriften eines Tanzes, dessen Nummern nicht 1, 2, 3 lauten. Wenn deaktiviert, werden Überschriften so angezeigt, wie sie geschrieben sind. Der Tanz selbst, Text- und Dateiexporte sowie Sync-Vergleiche bleiben unverändert.';

  @override
  String get settingsGeneralLibraryTagsTitle => 'Tags';

  @override
  String get settingsGeneralLibraryTagsSubtitle =>
      'Tags umbenennen, zusammenführen, einfärben und löschen.';

  @override
  String get settingsGeneralLibraryAuthorsTitle => 'Autoren';

  @override
  String get settingsGeneralLibraryAuthorsSubtitle =>
      'Autoren umbenennen, zusammenführen und löschen und ihre Details bearbeiten.';

  @override
  String get settingsGeneralLibrarySourcesTitle => 'Quellen';

  @override
  String get settingsGeneralLibrarySourcesSubtitle =>
      'Quellen umbenennen, zusammenführen und löschen und ihre Details bearbeiten.';

  @override
  String get settingsGeneralAccessibilityHeader => 'Barrierefreiheit';

  @override
  String get settingsGeneralReduceMotionTitle => 'Bewegung reduzieren';

  @override
  String get settingsGeneralReduceMotionSubtitle =>
      'Nicht wesentliche Animationen dämpfen oder überspringen, z. B. animiertes Scrollen beim Navigieren zwischen Suchergebnissen oder Figuren.';

  @override
  String get settingsGeneralVerboseFiguresTitle =>
      'Ausführlichen Figurentext immer anzeigen';

  @override
  String get settingsGeneralVerboseFiguresSubtitle =>
      'Den vollständigen Figurentext im Sprechstil in der Tanzansicht auf dem Bildschirm anzeigen, nicht nur für Bildschirmleseprogramme. Deaktivieren für die Kurznotation.';

  @override
  String get settingsGeneralDecimalTurnsTitle =>
      'Drehungen als Dezimalzahlen anzeigen';

  @override
  String get settingsGeneralDecimalTurnsSubtitle =>
      'Dreh- und Rotationsangaben als Dezimalzahlen (0,75) statt als Brüche (¾) anzeigen. Bildschirmleseprogramm-Text ist nicht betroffen.';

  @override
  String get settingsGeneralConfirmBeforeDeleteTitle =>
      'Vor dem Löschen bestätigen';

  @override
  String get settingsGeneralConfirmBeforeDeleteSubtitle =>
      'Vor dem Löschen gespeicherter Einträge fragen, die du wiederherstellen kannst. Schwierigkeitsgrade und Löschen per Wischgeste überspringen diese Abfrage. Endgültiges Löschen erfordert immer eine Bestätigung.';

  @override
  String get settingsGeneralUndoPromptTitle => 'Rückgängig-Hinweis';

  @override
  String get settingsGeneralUndoPromptSubtitle =>
      'Wie lange der Hinweis „Rückgängig“ nach dem Löschen oder Ändern sichtbar bleibt. Er bleibt auch, solange du mit dem Zeiger darauf zeigst oder ihn mit der Tastatur ansteuerst.';

  @override
  String settingsGeneralUndoPromptSeconds(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds Sekunden',
      one: '1 Sekunde',
    );
    return '$_temp0';
  }

  @override
  String get settingsGeneralUndoPromptUntilClosed => 'Bis ich ihn schließe';

  @override
  String get settingsGeneralDeletedItemsHeader => 'Zuletzt gelöscht';

  @override
  String get settingsGeneralSoftDeleteRetentionTitle =>
      'Zuletzt gelöschte Einträge behalten für';

  @override
  String get settingsGeneralSoftDeleteRetentionSubtitle =>
      'Gelöschte Tänze und Programme werden so lange aufbewahrt, bevor sie beim App-Start dauerhaft entfernt werden. Mit der Gerätesynchronisierung gilt das auf all deinen Geräten: Ein geteilter Eintrag wird überall geleert, nur ein kleiner Löschvermerk bleibt. „Nie“ behält sie, bis du sie selbst endgültig löschst.';

  @override
  String settingsGeneralSoftDeleteRetentionDays(int days) {
    return '$days Tage';
  }

  @override
  String get settingsGeneralSoftDeleteRetentionNever => 'Nie';

  @override
  String get syncReviewSettingsTitle => 'Synchronisierungsentscheidungen';

  @override
  String get syncReviewSettingsSubtitle =>
      'Entscheide, wie Konflikte zwischen deinen Geräten gelöst werden, die die Synchronisierung nicht selbst klären kann.';

  @override
  String get syncReviewTitle => 'Synchronisierungsentscheidungen';

  @override
  String get syncReviewLoading =>
      'Synchronisierungsentscheidungen werden geladen';

  @override
  String get syncReviewEmpty =>
      'Es stehen keine Synchronisierungsentscheidungen aus.';

  @override
  String get syncReviewIntro =>
      'Für diese Einträge ist eine Entscheidung nötig, bevor eine Änderung von einem anderen Gerät angewendet werden kann.';

  @override
  String get syncReviewLoadFailed =>
      'Die Synchronisierungsentscheidungen konnten nicht geladen werden. Versuche es erneut.';

  @override
  String get syncReviewResolved => 'Synchronisierungsentscheidung angewendet.';

  @override
  String get syncReviewActionFailed =>
      'Diese Synchronisierungsentscheidung konnte nicht angewendet werden. Der Eintrag wurde behalten, du kannst es also erneut versuchen.';

  @override
  String get syncReviewKindChoreographer => 'Autor';

  @override
  String get syncReviewKindTag => 'Tag';

  @override
  String get syncReviewKindCustomField => 'Benutzerdefiniertes Feld';

  @override
  String get syncReviewKindDifficulty => 'Schwierigkeitsgrad';

  @override
  String get syncReviewKindDance => 'Tanz';

  @override
  String get syncReviewKindProgram => 'Programm';

  @override
  String get syncReviewKindPublishedSource => 'Veröffentlichte Quelle';

  @override
  String get syncReviewKindVenue => 'Veranstaltungsort';

  @override
  String get syncReviewKindSetting => 'Einstellung';

  @override
  String get syncReviewKindGlossaryEntry => 'Deine Figur';

  @override
  String get syncReviewKindFigureNote => 'Deine Notizen zu einer Figur';

  @override
  String syncConflictFigureNoteTitle(String figure) {
    return 'Deine Notizen zu $figure';
  }

  @override
  String syncReviewLocalRecord(String id) {
    return 'Auf diesem Gerät: $id';
  }

  @override
  String syncReviewPeerRecord(String identity) {
    return 'Vom anderen Gerät: $identity';
  }

  @override
  String get syncReviewTombstoneReason =>
      'Ein anderes Gerät hat einen passenden Eintrag gelöscht, den dieses Gerät erstellt hat.';

  @override
  String get syncReviewDanceAmbiguityReason =>
      'Vorhandene Tänze haben denselben Titel, aber eine unterschiedliche Choreografie.';

  @override
  String get syncReviewRenameCollisionReason =>
      'Ein anderes Gerät hat diesen Datensatz in einen Namen umbenannt, den hier bereits ein anderer Datensatz verwendet.';

  @override
  String get syncReviewMergeDiscardsContactsTitle =>
      'Diese Autoren zusammenführen?';

  @override
  String get syncReviewMergeDiscardsContactsBody =>
      'Es wird nur ein Datensatz behalten. E-Mail-Adresse, Ort und Verstorben-Markierung des anderen sind nur auf diesem Gerät gespeichert und gehen verloren. Das lässt sich nicht rückgängig machen.';

  @override
  String get syncReviewCounterpartDeleted =>
      'Der andere Datensatz wurde gelöscht, daher lassen sich die beiden nicht zusammenführen. Verwende „Beide behalten“, um ihm einen anderen Namen zu geben.';

  @override
  String get syncReviewUnsupportedReason =>
      'Dieser Synchronisierungskonflikt bleibt vorerst erhalten; hier ist keine sichere Aktion verfügbar.';

  @override
  String get syncReviewUnsupportedAction =>
      'Behalte diesen Eintrag vorerst; eine spätere Synchronisierung oder ein App-Update kann ihn eventuell verarbeiten.';

  @override
  String get syncReviewMergeAction => 'Zusammenführen';

  @override
  String get syncReviewKeepBothAction => 'Beide behalten';

  @override
  String get syncReviewKeepBothTitle => 'Neuen lokalen Namen wählen';

  @override
  String get syncReviewNewNameLabel => 'Neuer lokaler Name';

  @override
  String get syncReviewNameRequired => 'Gib einen Namen ein.';

  @override
  String get syncReviewNameNotDistinct => 'Wähle einen anderen Namen.';

  @override
  String get syncReviewCandidateInvalid =>
      'Die gespeicherte Änderung von einem anderen Gerät ist ungültig und wurde daher behalten.';

  @override
  String get syncReviewCandidateChanged =>
      'Die gespeicherte Änderung von einem anderen Gerät ist nicht mehr aktuell und wurde daher behalten.';

  @override
  String get syncReviewTargetMissing =>
      'Der lokale Datensatz ist nicht mehr verfügbar; die Entscheidung wurde behalten.';

  @override
  String get syncReviewCandidateAlreadyPresent =>
      'Der Eintrag vom anderen Gerät ist bereits vorhanden; die Entscheidung wurde behalten.';

  @override
  String get settingsGeneralImportHeader => 'Import';

  @override
  String get settingsGeneralImportDancesSubtitle =>
      'Hol dir Tänze aus The Caller\'s Box oder ContraDB, einer Tabelle oder Textdatei, einer Caller\'s Compendium-Datei oder einer Caller\'s Companion- oder Dance-Organiser-Bibliothek in deine Sammlung. Du überprüfst jeden Tanz und bestätigst, bevor etwas hinzugefügt wird.';

  @override
  String get settingsGeneralImportEllipsisAction => 'Importieren…';

  @override
  String get settingsGeneralReparseCustomFiguresTitle =>
      'Nicht erkannte Figuren erneut prüfen';

  @override
  String get settingsGeneralReparseCustomFiguresSubtitle =>
      'Prüft importierte Tänze erneut, deren Figuren nur deshalb als nicht erkannte Figuren behalten wurden, weil sie beim Import nicht erkannt werden konnten. Erkennt die App sie jetzt, werden sie an Ort und Stelle aktualisiert – deine Tags, Bewertungen und Notizen bleiben erhalten. Du siehst vorab eine Vorschau und bestätigst, bevor etwas geändert wird.';

  @override
  String get settingsGeneralReparseCustomFiguresAction => 'Erneut prüfen…';

  @override
  String get settingsGeneralBackupRestoreHeader =>
      'Sicherung & Wiederherstellung';

  @override
  String get backupExported => 'Sicherung exportiert.';

  @override
  String get backupExportFailed =>
      'Die Sicherung konnte nicht exportiert werden. Deine Daten sind unverändert. Versuche es erneut.';

  @override
  String get backupRestoreIntegrityFailed =>
      'Diese Sicherung hat die Sicherheitsprüfung nicht bestanden, sie ist also möglicherweise beschädigt oder wurde nach dem Export verändert. Die Wiederherstellung wurde abgebrochen und deine Daten sind unverändert.';

  @override
  String get backupRestoreIncompatibleVersion =>
      'Diese Sicherung enthält Einträge, die diese App-Version nicht lesen kann (sie stammt möglicherweise von einer neueren Version), daher wurde die Wiederherstellung abgebrochen. Deine Daten sind unverändert.';

  @override
  String get backupRestoreMissingAppSection =>
      'Diese Sicherung enthält deine App-Einstellungen, Designs und Dialekte nicht und kann deine aktuellen Daten daher nicht ersetzen. Die Wiederherstellung wurde abgebrochen. Deine Daten sind unverändert.';

  @override
  String get backupRestoreInvalidFile =>
      'Wiederherstellung fehlgeschlagen: Die Datei ist keine gültige Sicherung. Deine Daten sind unverändert.';

  @override
  String backupRestoreSkippedProblems(int count) {
    return 'Sicherung wiederhergestellt, $count Problem(e) übersprungen.';
  }

  @override
  String get backupRestored => 'Sicherung wiederhergestellt.';

  @override
  String backupRestoreRemovedEventRules(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Abendregeln wurden gelöscht, weil die Sicherung ihre gespeicherten Suchen nicht enthält.',
      one:
          '1 Abendregel wurde gelöscht, weil die Sicherung ihre gespeicherte Suche nicht enthält.',
    );
    return '$_temp0';
  }

  @override
  String get backupRestoreFailed =>
      'Die Sicherung konnte nicht wiederhergestellt werden. Versuche es erneut.';

  @override
  String get backupRestoreSettingsFailed =>
      'Deine Tänze und Programme wurden wiederhergestellt, aber deine gespeicherten Einstellungen konnten nicht angewendet werden. Die wiederhergestellten Inhalte sind sicher – du kannst versuchen, die Einstellungen erneut anzuwenden.';

  @override
  String get backupRestoreSettingsRetryAction => 'Erneut versuchen';

  @override
  String get backupRestoreSettingsRetried => 'Einstellungen angewendet.';

  @override
  String get backupExportTitle => 'Sicherung exportieren';

  @override
  String get backupExportSubtitle =>
      'Speichere deine gesamte Bibliothek in einer einzelnen JSON-Datei, die du sicher aufbewahren oder auf ein anderes Gerät übertragen kannst. Sie enthält deine Tänze, Programme, benutzerdefinierten Felder, Dialekte, Designs und Einstellungen.';

  @override
  String get backupExportAction => 'Exportieren';

  @override
  String get backupRestoreTitle => 'Aus einer Sicherung wiederherstellen';

  @override
  String get backupRestoreSubtitle =>
      'Ersetzt alles, was sich derzeit in der App befindet, durch den Inhalt einer Sicherungsdatei. Das lässt sich nicht rückgängig machen.';

  @override
  String get backupRestoreAction => 'Wiederherstellen';

  @override
  String get backupReminderTitle => 'Sicherungserinnerung';

  @override
  String get backupLastBackupNever => 'Letzte Sicherung: nie';

  @override
  String backupLastBackupDate(String date) {
    return 'Letzte Sicherung: $date';
  }

  @override
  String get backupReminderOff => 'Aus';

  @override
  String get backupReminderWeekly => 'Wöchentlich';

  @override
  String get backupReminderMonthly => 'Monatlich';

  @override
  String get backupOverdueHint =>
      'Es ist schon eine Weile her seit deiner letzten Sicherung – erwäge, jetzt eine zu exportieren.';

  @override
  String get backupReminderBannerText =>
      'Deine Sicherung ist überfällig. Exportiere jetzt eine, um deine Bibliothek zu schützen.';

  @override
  String get backupReminderBannerExport => 'Sicherung exportieren';

  @override
  String get backupReminderBannerNotNow => 'Nicht jetzt';

  @override
  String get backupRestoreDialogBody =>
      'Bei der Wiederherstellung wird alles in der App – deine Sammlung, Programme, Dialekte, Designs und Einstellungen – durch den Inhalt der Sicherung ersetzt. Das lässt sich nicht rückgängig machen.';

  @override
  String get backupRestoreDialogSyncNote =>
      'Dieses Gerät ist mit der Gerätesynchronisierung verbunden. Alles, was die Gerätesynchronisierung überträgt und nach dieser Sicherung auf einem Gerät geändert wurde, mit dem du synchronisierst, kommt bei der nächsten Synchronisierung von dort zurück – auch hier vorgenommene und bereits synchronisierte Änderungen. Alles andere erhält die Version der Sicherung.';

  @override
  String get backupChooseFileAction => 'Datei auswählen…';

  @override
  String get backupChooseFileFailed =>
      'Die Datei konnte nicht gelesen werden. Wähle sie erneut aus oder nimm eine andere Datei.';

  @override
  String get backupPasteJsonLabel => 'Oder Sicherungs-JSON einfügen';

  @override
  String get backupReplaceAllDataAction => 'Alle Daten ersetzen';

  @override
  String backupFileSummary(String date, int dances, int programs, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      dances,
      locale: localeName,
      other: '$dances Tänze',
      one: '$dances Tanz',
    );
    String _temp1 = intl.Intl.pluralLogic(
      programs,
      locale: localeName,
      other: '$programs Programme',
      one: '$programs Programm',
    );
    return 'Sicherung vom $date: $_temp0, $_temp1, $size';
  }

  @override
  String backupFileIntegrityFailed(String size) {
    return 'Diese Datei lässt sich nicht wiederherstellen, denn sie hat die Sicherheitsprüfung nicht bestanden. Womöglich ist sie beschädigt oder wurde nach dem Export verändert ($size). Wähle eine andere Datei.';
  }

  @override
  String backupFileUnreadable(String size) {
    return 'Diese Datei lässt sich nicht wiederherstellen, denn sie ist keine Sicherung, die diese App lesen kann ($size). Wähle eine andere Datei.';
  }

  @override
  String get backupFileClearAction => 'Entfernen';

  @override
  String backupFileTooLarge(String sizeMb, String limitMb) {
    return 'Diese Datei ist zu groß für eine Sicherung von Caller\'s Compendium ($sizeMb MB; Grenze $limitMb MB). Deine Daten bleiben unverändert.';
  }

  @override
  String backupExportTooLarge(String sizeMb, String limitMb) {
    return 'Deine Bibliothek ist zu groß, um sie als einzelne Sicherung zu exportieren ($sizeMb MB; Grenze $limitMb MB), daher wurde nichts gespeichert. Deine Daten sind unverändert.';
  }

  @override
  String backupExportDiskFull(String neededMb, String freeMb) {
    return 'Es ist nicht genug Speicherplatz frei, um diese Sicherung zu ersetzen ($neededMb MB benötigt; $freeMb MB frei), daher wurde nichts gespeichert. Deine frühere Sicherung bleibt unverändert.';
  }

  @override
  String get backupExportInProgress => 'Sicherung wird vorbereitet…';

  @override
  String get backupRestorePreparing => 'Sicherung wird gelesen…';

  @override
  String backupRestoreProgress(int done, int total) {
    return '$done von $total werden wiederhergestellt…';
  }

  @override
  String get diagnosticsNoDiagnosticsToExport =>
      'Keine Diagnosedaten zum Exportieren.';

  @override
  String get diagnosticsScrubbedExportUnavailable =>
      'Ein sicherer (bereinigter) Export konnte nicht vorbereitet werden, daher wurde nichts gespeichert. Versuche es erneut oder verwende bewusst den vollständigen Detail-Export.';

  @override
  String get diagnosticsLogExported => 'Diagnoseprotokoll exportiert.';

  @override
  String get diagnosticsExportCancelled => 'Export abgebrochen.';

  @override
  String get diagnosticsExportFailed =>
      'Das Diagnoseprotokoll konnte nicht exportiert werden. Versuche es erneut.';

  @override
  String get diagnosticsClearFailed =>
      'Das Diagnoseprotokoll konnte nicht gelöscht werden. Versuche es erneut.';

  @override
  String get diagnosticsClearLogTitle => 'Diagnoseprotokoll löschen?';

  @override
  String get diagnosticsClearLogBody =>
      'Dadurch wird das lokale Absturzprotokoll dauerhaft von diesem Gerät gelöscht. Das lässt sich nicht rückgängig machen.';

  @override
  String get diagnosticsClearAction => 'Löschen';

  @override
  String get diagnosticsLogCleared => 'Diagnoseprotokoll geleert.';

  @override
  String get diagnosticsHeader => 'Diagnose';

  @override
  String get diagnosticsIntro =>
      'Wenn etwas schiefgeht, zeichnet die App einen technischen Hinweis in einem lokalen Protokoll auf diesem Gerät auf, um das Problem zu diagnostizieren. Es wird nie übermittelt – es gibt keine Telemetrie. Du kannst es exportieren, um es einem Fehlerbericht beizufügen, oder es jederzeit löschen.';

  @override
  String get diagnosticsRecentEntriesHeader => 'Neueste Einträge';

  @override
  String get diagnosticsReadFailedTitle =>
      'Diagnoseprotokoll konnte nicht gelesen werden';

  @override
  String get diagnosticsReadFailedSubtitle =>
      'Das lokale Protokoll ist auf diesem Gerät möglicherweise nicht zugänglich. Du kannst trotzdem versuchen, es zu exportieren oder zu löschen.';

  @override
  String get diagnosticsEmptyTitle => 'Keine Fehler aufgezeichnet';

  @override
  String get diagnosticsEmptySubtitle =>
      'Auf diesem Gerät wurde nichts erfasst.';

  @override
  String get diagnosticsExportHeader => 'Export';

  @override
  String get diagnosticsFullDetailTitle =>
      'Vollständige Details einschließen (kann deine Inhalte enthalten)';

  @override
  String get diagnosticsFullDetailSubtitle =>
      'Standardmäßig deaktiviert. Wenn deaktiviert, entfernt der Export deine Inhalte, Dateipfade, E-Mails und Telefonnummern.';

  @override
  String get diagnosticsExportShareLogTitle => 'Protokoll exportieren / teilen';

  @override
  String get diagnosticsExportShareFullSubtitle =>
      'Teilt das vollständige, ungeschwärzte Protokoll.';

  @override
  String get diagnosticsExportShareScrubbedSubtitle =>
      'Teilt eine bereinigte Kopie, die sicher einem Fehlerbericht beigefügt werden kann.';

  @override
  String get diagnosticsClearLogRowTitle => 'Protokoll leeren';

  @override
  String get diagnosticsClearLogRowSubtitle =>
      'Das lokale Absturzprotokoll von diesem Gerät löschen.';

  @override
  String get crashFallbackTitle =>
      'Dieser Teil der App konnte nicht angezeigt werden';

  @override
  String get crashFallbackBody =>
      'In diesem Teil der App ist ein unerwarteter Fehler aufgetreten. Die Details wurden in einem lokalen Diagnoseprotokoll (Einstellungen ▸ Diagnose) gespeichert, das die App nirgendwohin sendet. Geh zurück und versuche es erneut.';

  @override
  String get crashFallbackCopied => 'Kopiert';

  @override
  String get crashFallbackCopyDetails => 'Details kopieren';

  @override
  String get commonCancel => 'Abbrechen';

  @override
  String get commonDiscardChangesTitle => 'Änderungen verwerfen?';

  @override
  String get commonDiscardChangesBody =>
      'Du hast nicht gespeicherte Änderungen.';

  @override
  String get commonKeepEditing => 'Weiter bearbeiten';

  @override
  String get commonDiscard => 'Verwerfen';

  @override
  String get commonContinue => 'Weiter';

  @override
  String get commonUndo => 'Rückgängig';

  @override
  String get commonUndoFailed =>
      'Das konnte nicht rückgängig gemacht werden. Prüfe das Ergebnis und versuche es dann erneut.';

  @override
  String commonUndoAlsoRestores(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Rückgängig macht auch $count frühere Änderungen rückgängig.',
      one: 'Rückgängig macht auch 1 frühere Änderung rückgängig.',
    );
    return '$_temp0';
  }

  @override
  String get commonDelete => 'Löschen';

  @override
  String get commonDuplicate => 'Duplizieren';

  @override
  String commonDuplicateTitleSuffix(String title) {
    return '$title (Kopie)';
  }

  @override
  String get commonYes => 'Ja';

  @override
  String get commonNo => 'Nein';

  @override
  String get commonOk => 'OK';

  @override
  String get commonApply => 'Anwenden';

  @override
  String get commonCouldntOpenLink => 'Link konnte nicht geöffnet werden';

  @override
  String get commonProgression => 'Progression';

  @override
  String get commonDanceFormContra => 'Contra';

  @override
  String get commonDanceFormEcd => 'Englisch (ECD)';

  @override
  String get commonDanceFormSquare => 'Square';

  @override
  String get commonProgressionNone => 'Keine Progression';

  @override
  String get commonProgressionSingle => 'Einfach';

  @override
  String get commonProgressionDouble => 'Doppelt';

  @override
  String get commonProgressionTriple => 'Dreifach';

  @override
  String get commonProgressionQuadruple => 'Vierfach';

  @override
  String get commonProgressionOther => 'Sonstige';

  @override
  String get commonDanceStatusActive => 'Aktiv';

  @override
  String get commonDanceStatusDeprecated => 'Veraltet';

  @override
  String get commonDanceStatusBroken => 'Fehlerhaft';

  @override
  String get commonDanceStatusDraft => 'Entwurf';

  @override
  String get commonDanceStatusVariation => 'Variation';

  @override
  String get commonDanceLevelBeginner => 'Anfänger';

  @override
  String get commonDanceLevelIntermediate => 'Mittelstufe';

  @override
  String get commonDanceLevelAdvanced => 'Fortgeschritten';

  @override
  String get commonFormationDupleImproper => 'Improper';

  @override
  String get commonFormationProgressedImproper =>
      'Improper, bereits weitergerückt';

  @override
  String get commonFormationReverseProgressionImproper =>
      'Improper mit umgekehrter Progression';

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
  String get commonFormationOther => 'Sonstige';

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
  String get commonFormationCircle => 'Kreis';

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
      other: '$count Paare',
      one: '$count Paar',
    );
    return '$_temp0';
  }

  @override
  String commonFormationSetOfTrios(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Trios',
      one: '$count Trio',
    );
    return '$_temp0';
  }

  @override
  String commonFormationSetOfPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tanzende',
      one: '$count tanzende Person',
    );
    return '$_temp0';
  }

  @override
  String get commonFormationTrios => 'Trios';

  @override
  String get commonFormationSingleDancers => 'einzelne Tanzende';

  @override
  String get commonFormationAsManyAsWill => 'für beliebig viele';

  @override
  String commonFormationMinorSets(int count) {
    return 'Minor Sets zu $count';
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
    return '$first und $last';
  }

  @override
  String commonFormationFinishing(String order) {
    return 'endet $order';
  }

  @override
  String get danceEditorMeterLabel => 'Taktart';

  @override
  String get danceEditorMusicalKeyLabel => 'Tonart';

  @override
  String get danceEditorMeterHint => 'z. B. 3/2';

  @override
  String get danceEditorMusicalKeyHint => 'z. B. g-Moll';

  @override
  String get danceEditorAlternateTitlesLabel => 'Weitere Titel';

  @override
  String get danceEditorAlternateTitlesHelper =>
      'Einer pro Zeile. Die Titelsuche findet den Tanz unter jedem davon.';

  @override
  String get danceEditorBarnesReferenceLabel => 'Barnes-Verweis';

  @override
  String get danceEditorBarnesReferenceHint => 'z. B. BIII p. 92 oder NiB';

  @override
  String get danceEditorTempoLabel => 'Tempo';

  @override
  String get danceEditorTempoSuffix => 'BPM';

  @override
  String danceEditorTempoOutOfRange(int min, int max) {
    return 'Gib ein Tempo von $min bis $max Schlägen pro Minute ein oder lass das Feld leer';
  }

  @override
  String get danceEditorBeatsPerBarLabel => 'Gezählt in';

  @override
  String get danceEditorBeatsPerBarSuffix => 'Schlägen pro Takt';

  @override
  String danceEditorBeatsPerBarOutOfRange(int min, int max) {
    return 'Gib eine Zahl von $min bis $max Schlägen ein oder lass das Feld leer, um nach der Taktart zu zählen';
  }

  @override
  String danceAlsoKnownAs(String titles) {
    return 'Auch bekannt als $titles';
  }

  @override
  String get danceAlsoKnownAsSeparator => '; ';

  @override
  String get danceSectionBarnes => 'Barnes-Bücher';

  @override
  String danceAuthorsWithYear(String names, String year) {
    return '$names ($year)';
  }

  @override
  String danceComposedYear(String year) {
    return 'Komponiert $year';
  }

  @override
  String danceInterpretedBy(String names) {
    return 'Interpretiert von $names';
  }

  @override
  String danceInterpretedByWithYear(String names, String year) {
    return 'Interpretiert von $names ($year)';
  }

  @override
  String danceInterpretedYear(String year) {
    return 'Interpretiert $year';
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
    return 'Gezählt in $beats';
  }

  @override
  String danceMeterValue(String meter) {
    return 'Taktart: $meter';
  }

  @override
  String danceMusicalKeyValue(String key) {
    return 'Tonart: $key';
  }

  @override
  String get commonMixedLevel => 'Gemischtes Niveau';

  @override
  String get commonMixer => 'Mixer';

  @override
  String commonShowDancesTaggedTooltip(String tagName) {
    return '„$tagName“ zu den Filtern der Sammlung hinzufügen';
  }

  @override
  String commonDeletedSnack(String title) {
    return '„$title“ gelöscht.';
  }

  @override
  String get commonCantBeUndone => 'Das lässt sich nicht rückgängig machen.';

  @override
  String get importGapMessage =>
      'Dieser Call wurde nicht erkannt – genau wie geschrieben als nicht erkannte Figur gespeichert.';

  @override
  String get importGapDialogTitle => 'Nicht erkannte Figur';

  @override
  String get importGapSemanticLabel =>
      'Nicht erkannte Figur. Genau wie geschrieben gespeichert.';

  @override
  String get collectionScreenTitle => 'Sammlung';

  @override
  String get collectionNewDance => 'Neuer Tanz';

  @override
  String get collectionSelectDancesTooltip => 'Tänze auswählen';

  @override
  String get collectionRowDisplayMenuItem => 'Zeilenanzeige…';

  @override
  String get collectionManageCustomFieldsTooltip =>
      'Benutzerdefinierte Felder verwalten';

  @override
  String get collectionRecentlyDeletedTooltip => 'Zuletzt gelöscht';

  @override
  String collectionSortByTooltip(String sortLabel) {
    return 'Sortieren nach ($sortLabel)';
  }

  @override
  String get collectionSortRelevance => 'Relevanz';

  @override
  String get collectionSortTitle => 'Titel';

  @override
  String get collectionSortAuthor => 'Autor';

  @override
  String get collectionSortRecentlyAdded => 'Zuletzt hinzugefügt';

  @override
  String get collectionSortLastCalled => 'Zuletzt gecallt';

  @override
  String get collectionSortAscendingTooltip =>
      'Aufsteigend (für absteigend tippen)';

  @override
  String get collectionSortDescendingTooltip =>
      'Absteigend (für aufsteigend tippen)';

  @override
  String get collectionGroupByCategoryTooltip => 'Nach Kategorie gruppieren';

  @override
  String collectionGroupByCategoryActiveTooltip(String tag) {
    return 'Gruppiert nach $tag';
  }

  @override
  String get collectionGroupByNone => 'Keine Gruppierung';

  @override
  String get collectionGroupByHeader => 'Kategorie';

  @override
  String get collectionGroupOther => 'Sonstige';

  @override
  String collectionGroupSectionSemantics(String label, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tänze',
      one: '1 Tanz',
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
      other: '$count Tänze',
      one: '1 Tanz',
    );
    return '$label, $_temp0, $selected ausgewählt';
  }

  @override
  String get collectionExitSelectionTooltip => 'Auswahl beenden';

  @override
  String collectionSelectedCount(int count) {
    return '$count ausgewählt';
  }

  @override
  String collectionSelectAllTooltip(int count) {
    return 'Alle $count auswählen';
  }

  @override
  String collectionDeselectAllTooltip(int count) {
    return 'Alle $count abwählen';
  }

  @override
  String collectionSelectionNotShown(int selected, int hidden) {
    return '$selected ausgewählt ($hidden nicht angezeigt)';
  }

  @override
  String get collectionDeselectNotShown => 'Nicht angezeigte abwählen';

  @override
  String get collectionAddTags => 'Tags hinzufügen';

  @override
  String get collectionRemoveTags => 'Tags entfernen';

  @override
  String get collectionSetLevel => 'Niveau festlegen';

  @override
  String get collectionSearchFieldLabel => 'Tänze suchen';

  @override
  String get collectionSearchFieldHint =>
      'Titel, Autoren, Figuren, Notizen suchen…';

  @override
  String get collectionSearchScopeLabel => 'Suchen in';

  @override
  String get collectionSearchScopeOmni => 'Alle Felder';

  @override
  String get collectionSearchScopeTitle => 'Titel';

  @override
  String get collectionSearchScopeAuthor => 'Autor';

  @override
  String get collectionSearchScopeFigure => 'Figur';

  @override
  String get collectionClearSearchTooltip =>
      'Text, Filter, Nach Phrase und Erweitert löschen';

  @override
  String get collectionLoadError =>
      'Die Sammlung konnte nicht geladen werden. Es wurde nichts geändert. Versuche es erneut.';

  @override
  String collectionDuplicatedSnack(String title) {
    return 'Als „$title“ dupliziert.';
  }

  @override
  String get collectionEmptyBody =>
      'Füge einen Tanz hinzu oder importiere einen, um loszulegen – oder aktiviere oben die Online-Suche, um aus einer Online-Quelle zu importieren.';

  @override
  String get collectionEmptyTitle => 'Deine Sammlung ist leer';

  @override
  String get collectionImportCardTitle => 'Bring deine Tänze mit';

  @override
  String get collectionImportCardBody =>
      'Importiere Tänze, die du bereits hast, oder schreibe deinen ersten. „The Baby Rose“ liegt als Beispiel zum Umsehen bei.';

  @override
  String get collectionBrowsePublishedCollections =>
      'Veröffentlichte Sammlungen durchsuchen';

  @override
  String get collectionFiltersTitle => 'Filter';

  @override
  String collectionFiltersActive(int count) {
    return 'Filter ($count aktiv)';
  }

  @override
  String get collectionByPhraseTitle => 'Nach Phrase';

  @override
  String collectionByPhraseActive(int count) {
    return 'Nach Phrase ($count aktiv)';
  }

  @override
  String get collectionAdvancedTitle => 'Erweitert';

  @override
  String get collectionAdvancedActive => 'Erweitert (an)';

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
    return '$criterion entfernen';
  }

  @override
  String searchCriteriaMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count weitere',
    );
    return '$_temp0';
  }

  @override
  String searchCriteriaMoreSemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weitere nicht angezeigt. Anzeigen',
      one: '1 weiterer nicht angezeigt. Anzeigen',
    );
    return '$_temp0';
  }

  @override
  String get searchCriteriaAdvancedSemantics =>
      'Erweiterte Suche ist aktiv. Bearbeiten';

  @override
  String get searchCriteriaByPhraseSemantics =>
      'Suche nach Phrase ist aktiv. Bearbeiten';

  @override
  String get searchCriterionTag => 'Tag';

  @override
  String get searchCriterionTune => 'Melodie';

  @override
  String searchCriterionTempoRange(int min, int max) {
    return '$min–$max BPM';
  }

  @override
  String searchCriterionTempoAtLeast(int min) {
    return '$min BPM oder schneller';
  }

  @override
  String searchCriterionTempoAtMost(int max) {
    return '$max BPM oder langsamer';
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
    return '$criterion entfernt';
  }

  @override
  String searchCriterionRatingSpoken(int min) {
    String _temp0 = intl.Intl.pluralLogic(
      min,
      locale: localeName,
      other: 'mindestens $min Sterne',
      one: 'mindestens 1 Stern',
    );
    return '$_temp0';
  }

  @override
  String searchCriterionTempoRangeSpoken(int min, int max) {
    return '$min bis $max BPM';
  }

  @override
  String searchCriterionNumberRangeSpoken(String lo, String hi) {
    return '$lo bis $hi';
  }

  @override
  String searchCriterionLessThan(String value) {
    return 'kleiner als $value';
  }

  @override
  String searchCriterionGreaterThan(String value) {
    return 'größer als $value';
  }

  @override
  String searchCriterionEqualTo(String value) {
    return 'gleich $value';
  }

  @override
  String collectionDanceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tänze',
      one: '1 Tanz',
    );
    return '$_temp0';
  }

  @override
  String get collectionSearchError =>
      'Die Suche konnte nicht ausgeführt werden. Es wurde nichts geändert. Versuche es erneut.';

  @override
  String collectionSavedNotInResults(String title) {
    return 'Nicht in diesen Ergebnissen: $title. Deine Suche oder deine Filter blenden ihn aus.';
  }

  @override
  String get collectionNoResults => 'Keine Tänze entsprechen deiner Suche.';

  @override
  String get collectionBatchNoChanges => 'Keine Änderungen';

  @override
  String collectionBatchTagged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tänze getaggt',
      one: '1 Tanz getaggt',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchUntagged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tags von $count Tänzen entfernt',
      one: 'Tags von 1 Tanz entfernt',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchLevelSet(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Niveau bei $count Tänzen gesetzt',
      one: 'Niveau bei 1 Tanz gesetzt',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchLevelCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Niveau bei $count Tänzen gelöscht',
      one: 'Niveau bei 1 Tanz gelöscht',
    );
    return '$_temp0';
  }

  @override
  String get collectionBatchMore => 'Weitere Stapelaktionen';

  @override
  String get collectionSetRating => 'Bewertung festlegen';

  @override
  String get collectionSetStatus => 'Status festlegen';

  @override
  String get collectionAddTunes => 'Melodien hinzufügen';

  @override
  String get collectionClearTunes => 'Melodien löschen';

  @override
  String get collectionEditCustomField => 'Benutzerdefiniertes Feld bearbeiten';

  @override
  String collectionBatchRatingSet(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Bewertung bei $count Tänzen gesetzt',
      one: 'Bewertung bei 1 Tanz gesetzt',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchRatingCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Bewertung bei $count Tänzen gelöscht',
      one: 'Bewertung bei 1 Tanz gelöscht',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchStatusSet(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Status bei $count Tänzen gesetzt',
      one: 'Status bei 1 Tanz gesetzt',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchTunesAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Melodien zu $count Tänzen hinzugefügt',
      one: 'Melodien zu 1 Tanz hinzugefügt',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchTunesCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Melodien von $count Tänzen entfernt',
      one: 'Melodien von 1 Tanz entfernt',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchCustomFieldSet(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Feld bei $count Tänzen aktualisiert',
      one: 'Feld bei 1 Tanz aktualisiert',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchCustomFieldCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Feld bei $count Tänzen geleert',
      one: 'Feld bei 1 Tanz geleert',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tänze gelöscht',
      one: '1 Tanz gelöscht',
    );
    return '$_temp0';
  }

  @override
  String collectionBatchDeletedAnnouncement(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Tänze gelöscht. Unter „Zuletzt gelöscht“ wiederherstellen.',
      one: '1 Tanz gelöscht. Unter „Zuletzt gelöscht“ wiederherstellen.',
    );
    return '$_temp0';
  }

  @override
  String collectionSelectDanceLabel(String title) {
    return '$title auswählen';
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
      other: '$count gezählte Vorkommen',
      one: '$count gezähltes Vorkommen',
    );
    return '$_temp0';
  }

  @override
  String collectionRatingSemantic(int rating) {
    return 'Bewertung: $rating von 5 Sternen';
  }

  @override
  String collectionRowActionsSemantic(String title) {
    return 'Aktionen für $title';
  }

  @override
  String get collectionSplitEmptyTitle => 'Tanz auswählen';

  @override
  String get collectionSplitEmptySubtitle =>
      'Wähle einen Tanz aus der Liste, um seine Details anzuzeigen.';

  @override
  String get collectionFacetType => 'Typ';

  @override
  String get collectionFacetFormation => 'Formation';

  @override
  String get collectionFacetStatus => 'Status';

  @override
  String get collectionFacetCallStatus => 'Calling-Verlauf';

  @override
  String get collectionFacetCalled => 'Gecallt';

  @override
  String get collectionFacetNotCalled => 'Nicht gecallt';

  @override
  String get collectionFacetHistoryInert =>
      'Gilt mit Gecallt oder Nicht gecallt';

  @override
  String get collectionFacetVenue => 'Am Veranstaltungsort';

  @override
  String get collectionFacetVenueAny => 'Beliebiger Ort';

  @override
  String get collectionFacetVenueUnnamed => 'Unbenannter Veranstaltungsort';

  @override
  String get collectionFacetVenueClear => 'Veranstaltungsort entfernen';

  @override
  String get collectionFacetVenueSheetTitle => 'Veranstaltungsort';

  @override
  String collectionFacetVenuePrograms(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Programme',
      one: '1 Programm',
    );
    return '$_temp0';
  }

  @override
  String get collectionFacetVenueTyped => 'getippt';

  @override
  String get collectionFacetWithin => 'Zeitraum';

  @override
  String get collectionFacetWithinAnyTime => 'Jederzeit';

  @override
  String get collectionFacetWithinNever => 'Nie gecallt';

  @override
  String collectionFacetWithinMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Monate',
      one: '1 Monat',
    );
    return '$_temp0';
  }

  @override
  String collectionFacetWithinMonthsSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Monate, gespeichert',
      one: '1 Monat, gespeichert',
    );
    return '$_temp0';
  }

  @override
  String get collectionFacetWithinSince => 'Seit einem Datum…';

  @override
  String collectionFacetWithinSinceDate(String date) {
    return 'Seit $date';
  }

  @override
  String get collectionFacetLevel => 'Niveau';

  @override
  String get collectionFacetMinRating => 'Mindestbewertung';

  @override
  String collectionFacetMinRatingChip(int min) {
    return '≥$min★';
  }

  @override
  String get collectionFacetTags => 'Tags';

  @override
  String get collectionFacetUntagged => 'Ohne Tags';

  @override
  String get collectionFacetTagsMatchLabel => 'Tag-Übereinstimmung';

  @override
  String get collectionFacetTagsMatchAll => 'Alle Tags';

  @override
  String get collectionFacetTagsMatchAllTooltip =>
      'Tänze anzeigen, die alle gewählten Tags haben';

  @override
  String get collectionFacetTagsMatchAny => 'Mind. ein Tag';

  @override
  String get collectionFacetTagsMatchAnyTooltip =>
      'Tänze anzeigen, die mindestens eines der gewählten Tags haben';

  @override
  String get collectionFacetMeter => 'Taktart';

  @override
  String get collectionFacetMusicalKey => 'Tonart';

  @override
  String get collectionFacetTempo => 'Tempo';

  @override
  String get collectionFacetSource => 'Quelle';

  @override
  String get collectionFacetAuthor => 'Autor';

  @override
  String get collectionFacetNone =>
      'Für diese Sammlung sind noch keine Filter verfügbar.';

  @override
  String get collectionFacetAllHidden =>
      'Alle Filter sind ausgeblendet. Du kannst sie unter Einstellungen ▸ Sammlung wieder einblenden.';

  @override
  String get collectionFacetMissingValue => 'Nicht in deiner Bibliothek';

  @override
  String get collectionFacetStaleFields =>
      'Gelöschte oder geänderte benutzerdefinierte Felder';

  @override
  String collectionFacetStaleFieldValue(String field, String value) {
    return '$field: $value';
  }

  @override
  String get collectionFacetClear => 'Filter löschen';

  @override
  String collectionFacetRemoveAuthor(String name) {
    return '$name entfernen';
  }

  @override
  String get collectionFacetAuthorSearchHint => 'Autoren suchen…';

  @override
  String get collectionFacetTunes => 'Melodien';

  @override
  String get collectionFacetTunesSearchHint =>
      'Melodie suchen oder hinzufügen…';

  @override
  String collectionFacetAddTune(String name) {
    return '„$name“ hinzufügen';
  }

  @override
  String collectionFacetRemoveTune(String name) {
    return '$name entfernen';
  }

  @override
  String get collectionFacetOpContains => 'enthält';

  @override
  String get collectionFacetOpEquals => 'entspricht';

  @override
  String collectionFacetTextHint(String label) {
    return 'Nach $label filtern…';
  }

  @override
  String get collectionFacetTextClearTooltip => 'Filter löschen';

  @override
  String get collectionFacetNumOpEq => '=';

  @override
  String get collectionFacetNumOpLt => '<';

  @override
  String get collectionFacetNumOpGt => '>';

  @override
  String get collectionFacetNumOpBetween => 'zwischen';

  @override
  String get collectionFacetNumFrom => 'Von';

  @override
  String get collectionFacetNumValue => 'Wert';

  @override
  String get collectionFacetNumTo => 'Bis';

  @override
  String get collectionByPhraseOrdinalFirst => 'erste Phrase';

  @override
  String get collectionByPhraseOrdinalSecond => 'zweite Phrase';

  @override
  String get collectionByPhraseOrdinalThird => 'dritte Phrase';

  @override
  String get collectionByPhraseOrdinalFourth => 'vierte Phrase';

  @override
  String collectionByPhraseOrdinalN(int number) {
    return 'Phrase $number';
  }

  @override
  String collectionByPhraseCaption(String ordinal, String label) {
    return '$ordinal (gewöhnlich $label)';
  }

  @override
  String get collectionByPhraseContains => 'Enthält';

  @override
  String get collectionByPhraseMustNotContain => 'Darf nicht enthalten';

  @override
  String collectionByPhraseFieldMatch(String caption) {
    return 'Enthält, $caption';
  }

  @override
  String collectionByPhraseFieldExclude(String caption) {
    return 'Darf nicht enthalten, $caption';
  }

  @override
  String collectionByPhraseRemoveMove(String move, String field) {
    return '$move aus $field entfernen';
  }

  @override
  String get collectionQueryMatchLabel => 'Übereinstimmung';

  @override
  String get collectionQueryGroupAll => 'Alle von';

  @override
  String get collectionQueryGroupAny => 'Beliebige von';

  @override
  String get collectionQueryGroupNone => 'Keine von';

  @override
  String get collectionQueryTheseConditions => 'diesen Bedingungen';

  @override
  String get collectionQueryRemoveGroup => 'Gruppe entfernen';

  @override
  String get collectionQueryEmptyGroup =>
      'Noch keine Bedingungen – füge unten eine hinzu.';

  @override
  String get collectionQueryAddCondition => 'Bedingung hinzufügen';

  @override
  String get collectionQueryHasFigure => 'Hat Figur';

  @override
  String get collectionQueryHasTag => 'Hat Tag';

  @override
  String collectionQueryHasTagUnavailable(String source) {
    return 'Hat Tag (bei $source nicht verfügbar)';
  }

  @override
  String get collectionQueryAnyFigure => 'Beliebige Figur';

  @override
  String get collectionQueryTagLabel => 'Tag';

  @override
  String get collectionQueryTagHint => 'Tag auswählen';

  @override
  String get collectionQueryRemoveTag => 'Tag entfernen';

  @override
  String get collectionQuerySequenceThen => 'Sequenz (dann)';

  @override
  String get collectionQueryConditionGroup => 'Bedingungsgruppe';

  @override
  String get collectionQueryAddButton => 'Hinzufügen';

  @override
  String get collectionQueryRemoveFigure => 'Figur entfernen';

  @override
  String get collectionQueryThenFirst => 'Zuerst';

  @override
  String get collectionQueryThenConnector => 'dann';

  @override
  String get collectionQueryThenNext => 'Danach';

  @override
  String get collectionQueryRemoveSequence => 'Sequenz entfernen';

  @override
  String get collectionQueryGroupFigures => 'Figuren gruppieren';

  @override
  String get collectionQueryFigureGroupMatch =>
      'Figurengruppen-Übereinstimmung';

  @override
  String get collectionQueryOfTheseFigures => 'diesen Figuren';

  @override
  String get collectionQuerySingleFigure => 'Einzelne Figur';

  @override
  String get collectionQueryAddFigure => 'Figur hinzufügen';

  @override
  String get collectionQueryRemoveFigureGroup => 'Figurengruppe entfernen';

  @override
  String get collectionQueryMoveLabel => 'Bewegung';

  @override
  String get collectionQueryMoveHint => 'z. B. swing';

  @override
  String get collectionQuerySectionLabel => 'Abschnitt';

  @override
  String get collectionQueryAnySection => 'Beliebiger Abschnitt';

  @override
  String collectionQueryAnyParam(String param) {
    return 'Beliebig: $param';
  }

  @override
  String collectionQueryParamNotOffered(String param, String value) {
    return '$param: $value (nicht angeboten)';
  }

  @override
  String get collectionBatchLevelUnspecified => 'Nicht angegeben (löschen)';

  @override
  String get collectionBatchLevelConfirm => 'Festlegen';

  @override
  String get collectionBatchTagEmptyAdd =>
      'Noch keine Tags. Erstelle unten eines.';

  @override
  String get collectionBatchTagEmptyRemove =>
      'Die ausgewählten Tänze haben keine Tags zum Entfernen.';

  @override
  String get collectionCreateTagLabel => 'Tag erstellen';

  @override
  String get collectionCreateTagButton => 'Tag erstellen';

  @override
  String get collectionBatchApplyError =>
      'Die Batch-Änderungen konnten nicht angewendet werden. Versuche es erneut.';

  @override
  String get collectionBatchTagAddConfirm => 'Hinzufügen';

  @override
  String get collectionBatchTagRemoveConfirm => 'Entfernen';

  @override
  String collectionBatchRatingStars(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Sterne',
      one: '1 Stern',
    );
    return '$_temp0';
  }

  @override
  String get collectionBatchRatingUnrated => 'Ohne Bewertung (löschen)';

  @override
  String get collectionBatchRatingConfirm => 'Festlegen';

  @override
  String get collectionBatchStatusConfirm => 'Festlegen';

  @override
  String get collectionBatchTunesFieldLabel => 'Melodie hinzufügen';

  @override
  String get collectionBatchTunesAddButton => 'Melodie zur Liste hinzufügen';

  @override
  String get collectionBatchTunesEmpty =>
      'Melodienamen eingeben und zur Liste hinzufügen.';

  @override
  String collectionBatchTunesRemove(String tune) {
    return '$tune aus der Liste entfernen';
  }

  @override
  String get collectionBatchTunesConfirm => 'Hinzufügen';

  @override
  String get collectionBatchClearTunesConfirmTitle => 'Melodien löschen?';

  @override
  String get collectionBatchClearTunesConfirmBody =>
      'Dadurch werden alle Melodien von den ausgewählten Tänzen entfernt. Du kannst dies danach rückgängig machen.';

  @override
  String get collectionBatchClearTunesConfirmButton => 'Melodien löschen';

  @override
  String get collectionBatchCustomFieldKeyLabel => 'Feld';

  @override
  String get collectionBatchCustomFieldClearOption => 'Dieses Feld leeren';

  @override
  String get collectionBatchCustomFieldEmpty =>
      'Noch keine benutzerdefinierten Felder definiert.';

  @override
  String get collectionBatchCustomFieldNumberInvalid => 'Gib eine Zahl ein';

  @override
  String get collectionBatchCustomFieldConfirm => 'Anwenden';

  @override
  String get danceFiguresEmpty => 'Noch keine Figuren.';

  @override
  String danceFigureBeats(int beats) {
    String _temp0 = intl.Intl.pluralLogic(
      beats,
      locale: localeName,
      other: '$beats Schläge',
      one: '1 Schlag',
    );
    return '$_temp0';
  }

  @override
  String danceFigureNotCounted(String count) {
    return '$count, nicht mitgezählt';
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
      other: '$phrases Phrasen',
      one: '1 Phrase',
    );
    return '$_temp0 à $bars';
  }

  @override
  String exportBarsOfBeats(String bars, int beats) {
    String _temp0 = intl.Intl.pluralLogic(
      beats,
      locale: localeName,
      other: '$beats Schläge',
      one: '1 Schlag',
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
      other: '$bars Takte',
      two: '$bars Takt',
      one: '$bars Takt',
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
    return 'Takte $first bis $last';
  }

  @override
  String danceFigureBarSemantic(int bar) {
    return 'Takt $bar';
  }

  @override
  String get danceEditorBarsLabel => 'Takte';

  @override
  String get danceEditorStepUntimed => 'Ohne eigene Länge';

  @override
  String danceEditorBarsRangeError(int max) {
    return 'Gib ganze oder halbe Takte ein, bis $max';
  }

  @override
  String danceEditorBarsSpanRangeError(String min, int max) {
    return 'Gib $min bis $max Takte ein';
  }

  @override
  String danceEditorHalfBarRefused(int beatsPerBar) {
    return 'Nur ganze Takte bei $beatsPerBar Schlägen pro Takt';
  }

  @override
  String danceEditorMeterFigureBarsKept(int beatsPerBar) {
    String _temp0 = intl.Intl.pluralLogic(
      beatsPerBar,
      locale: localeName,
      other: '$beatsPerBar Schlägen',
      one: '1 Schlag',
    );
    return 'Die Schlagzahlen der Figuren wurden angepasst, damit jede Figur ihre Takte behält, jetzt mit $_temp0 pro Takt.';
  }

  @override
  String danceEditorMeterFigureBarsNotKept(int beatsPerBar) {
    String _temp0 = intl.Intl.pluralLogic(
      beatsPerBar,
      locale: localeName,
      other: '$beatsPerBar Schlägen',
      one: '1 Schlag',
    );
    return 'Schlagzahlen nicht geändert: Nicht jede Figur konnte ihre Takte genau behalten, darum zählen sie jetzt in Takten zu $_temp0. Prüfe sie.';
  }

  @override
  String get danceEditorPhraseFigureBarsKept =>
      'Die Schlagzahlen der Figuren wurden angepasst, damit jede Figur ihre Takte behält.';

  @override
  String get danceEditorPhraseFigureBarsNotKept =>
      'Schlagzahlen nicht geändert: Nicht jede Figur konnte ihre Takte genau behalten, darum zählen sie jetzt in den Takten ihrer Phrase. Prüfe sie.';

  @override
  String get danceEditorSequenceSpanLabel => 'Takte für alle';

  @override
  String get danceEditorSequenceSpanEmptyHelp =>
      'Leer lassen, um die Takte der Schritte zu addieren, oder die Takte der ganzen Sequenz angeben, etwa „A, B und C in Takt 1–4“.';

  @override
  String get danceEditorSequenceSpanHelp =>
      'Die Schritte teilen sich diese Takte, und jeder darf seine eigenen Takte leer lassen.';

  @override
  String danceEditorSequenceSpanMismatch(String steps, String span) {
    return 'Die Schritte dauern $steps, die Sequenz aber $span.';
  }

  @override
  String danceEditorSequenceSpanNoRoom(String steps, String span) {
    return 'Die Schritte mit eigenen Takten dauern $steps der $span der Sequenz, sodass für die übrigen nichts bleibt.';
  }

  @override
  String get danceEditorSequenceSpanBeatsLabel => 'Schläge für alle';

  @override
  String get danceEditorSequenceSpanBeatsEmptyHelp =>
      'Leer lassen, um die Schläge der Schritte zu addieren, oder die Schläge der ganzen Sequenz angeben, etwa „forward again and swing (8)“.';

  @override
  String get danceEditorSequenceSpanBeatsHelp =>
      'Die Schritte teilen sich diese Schläge, und jeder darf seine eigenen Schläge leer lassen.';

  @override
  String danceEditorSequenceSpanBeatsNoRoom(String steps, String span) {
    return 'Die Schritte mit eigenen Schlägen dauern $steps der $span der Sequenz, sodass für die übrigen nichts bleibt.';
  }

  @override
  String danceEditorSequenceOverPhraseTimed(String length, String limit) {
    return 'Diese Sequenz dauert $length, länger als ihre Phrase ($limit).';
  }

  @override
  String get danceFigureProgressionSemantic => 'Progression';

  @override
  String danceFigureNote(String note) {
    return 'Notiz: $note';
  }

  @override
  String get danceScreenTitle => 'Tanz';

  @override
  String get danceNotFound => 'Tanz nicht gefunden.';

  @override
  String get danceLoadError =>
      'Dieser Tanz konnte nicht geladen werden. Es wurde nichts geändert. Versuche es erneut.';

  @override
  String get danceEditFab => 'Bearbeiten';

  @override
  String get danceDuplicateTooltip => 'Tanz duplizieren';

  @override
  String get danceDeleteTooltip => 'Tanz löschen';

  @override
  String get danceMoreActions => 'Weitere Aktionen';

  @override
  String danceDialectMenuHeading(String danceType) {
    return 'Dialekt für alle Tänze vom Typ $danceType';
  }

  @override
  String get danceManageDialects => 'Dialekte verwalten…';

  @override
  String get programsMoreActions => 'Weitere Aktionen';

  @override
  String get programsFormMatchLabel => 'Typ-Übereinstimmung';

  @override
  String get programsFormMatchOnly => 'Nur';

  @override
  String get programsFormMatchOnlyTooltip =>
      'Programme nur mit den gewählten Typen';

  @override
  String get programsFormMatchIncludes => 'Enthält';

  @override
  String get programsFormMatchIncludesTooltip =>
      'Programme mit dem gewählten Typ';

  @override
  String get danceSectionFigures => 'Figuren';

  @override
  String get danceSectionCallingNotes => 'Calling-Notizen';

  @override
  String get danceSectionWalkthrough => 'Ablauf';

  @override
  String get danceFiguresUnreadable =>
      'Diese Figuren können nicht gelesen werden.';

  @override
  String get danceTunesUnreadable =>
      'Diese Melodien können nicht gelesen werden.';

  @override
  String get danceUnreadableReassurance =>
      'Es wurde nichts gelöscht. Das Gespeicherte bleibt genau so erhalten, und wenn du etwas anderes an diesem Tanz bearbeitest, wird es nicht ersetzt.';

  @override
  String get danceEditorFiguresUnreadable =>
      'Die gespeicherten Figuren können nicht gelesen werden und werden daher hier nicht angezeigt. Sie bleiben unverändert, sofern du nicht selbst Figuren hinzufügst.';

  @override
  String get danceEditorTunesUnreadable =>
      'Die gespeicherten Melodien können nicht gelesen werden und werden daher hier nicht angezeigt. Sie bleiben unverändert, sofern du nicht eigene Melodien hinzufügst.';

  @override
  String get danceListUnreadableBadge => 'Nicht lesbar';

  @override
  String danceRowMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count weitere',
    );
    return '$_temp0';
  }

  @override
  String danceRowMoreSemantics(int count, String title, String hidden) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weitere für $title anzeigen: $hidden',
      one: '1 weiteren für $title anzeigen: $hidden',
    );
    return '$_temp0';
  }

  @override
  String get danceRowShowLess => 'Weniger anzeigen';

  @override
  String danceRowShowLessSemantics(String title) {
    return 'Weniger Details für $title anzeigen';
  }

  @override
  String get danceSectionTunes => 'Melodien';

  @override
  String get danceSectionLinks => 'Links';

  @override
  String danceSectionLinksFolded(int count) {
    return 'Links ($count)';
  }

  @override
  String get danceMissingRelated => '(fehlender Tanz)';

  @override
  String get danceSectionPublishedSources => 'Veröffentlichte Quellen';

  @override
  String get danceSectionCustomFields => 'Benutzerdefinierte Felder';

  @override
  String get danceSectionCallingHistory => 'Calling-Verlauf';

  @override
  String callingHistoryEventDate(String date) {
    return 'Veranstaltungsdatum: $date';
  }

  @override
  String callingHistoryMarkedDate(String date) {
    return 'Markierungsdatum: $date';
  }

  @override
  String callingHistoryEditedDate(String date) {
    return 'Programm zuletzt bearbeitet: $date';
  }

  @override
  String get callingHistoryAbout => 'Über den Calling-Verlauf';

  @override
  String get callingHistorySettings => 'Einstellungen für den Calling-Verlauf';

  @override
  String get callingHistoryCountMeaning =>
      '×N zählt berücksichtigte Programm-Slots, nicht bestätigte Aufführungen. Derselbe Tanz kann in einem Programm mehrmals zählen.';

  @override
  String get callingHistoryDateMeaning =>
      'Das Datum zeigt zuerst den Veranstaltungstag, sonst den Tag der Markierung, sonst die letzte Programmbearbeitung. Eine fehlende Markierung bedeutet nicht, dass der Tanz nicht aufgeführt wurde.';

  @override
  String get callingHistoryRequireMarksHelp =>
      'Um nur markierte Slots zu zählen, aktiviere „Als aufgeführt markieren“ für Calling-Verlauf erfordern. Das ändert, was berücksichtigt wird; Markierungen werden weder hinzugefügt noch entfernt.';

  @override
  String get callingHistoryRequireMarksOnHelp =>
      '„Als aufgeführt markieren“ für Calling-Verlauf erfordern ist aktiviert, daher zählen nur markierte Slots. Das ändert, was berücksichtigt wird; Markierungen werden weder hinzugefügt noch entfernt.';

  @override
  String get callingHistoryPrimaryRule =>
      'Haupt-Slots zählen ohne Aufführungsmarkierung; Alternativen zählen nur, wenn sie markiert sind.';

  @override
  String get callingHistoryMarkedRule =>
      'Nur als aufgeführt markierte Slots zählen.';

  @override
  String get callingHistoryEventRequired =>
      'Ein Veranstaltungsdatum ist erforderlich.';

  @override
  String get callingHistoryEventOptional =>
      'Ein Veranstaltungsdatum ist nicht erforderlich.';

  @override
  String get callingHistoryAllCallers => 'Caller-Auswahl: alle Caller.';

  @override
  String callingHistoryNamedCaller(String caller) {
    return 'Caller-Auswahl: $caller und Programme ohne angegebenen Caller.';
  }

  @override
  String get callingHistoryConfiguredCaller =>
      'Die Caller-Auswahl folgt den Einstellungen für den Calling-Verlauf.';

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
    return '$countLabel. $policy Siehe „Über den Calling-Verlauf“ in der Detailansicht des Tanzes.';
  }

  @override
  String get danceCallingHistoryEmpty => 'Noch in keinem Programm enthalten.';

  @override
  String danceCallingHistoryNoneCounts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'In $count Programmen, aber keines davon zählt nach deinen Einstellungen für den Calling-Verlauf.',
      one:
          'In 1 Programm, aber es zählt nach deinen Einstellungen für den Calling-Verlauf nicht.',
    );
    return '$_temp0 „Über den Calling-Verlauf“ erklärt, warum.';
  }

  @override
  String get danceCallingHistoryError =>
      'Der Calling-Verlauf konnte nicht geladen werden. Es wurde nichts geändert. Versuche es erneut.';

  @override
  String danceVenueCallCount(int count, String venue) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count-mal in $venue gecallt',
      one: '1-mal in $venue gecallt',
    );
    return '$_temp0';
  }

  @override
  String get danceShowCanonicalTerms => 'Kanonische Begriffe anzeigen';

  @override
  String get danceCanonicalToggleLabel => 'Kanonisch';

  @override
  String get danceRoleTermsOverrideNote =>
      'Mit larks und robins angezeigt: Der Autor bzw. die Autorin hat darum gebeten, diesen Tanz nur mit diesen Rollenbezeichnungen zu callen, daher werden die Rollenbezeichnungen deines Dialekts hier nicht verwendet.';

  @override
  String danceProvenanceVia(String source) {
    return 'via $source';
  }

  @override
  String get danceProvenanceSourceManual => 'manuelle Eingabe';

  @override
  String get danceProvenanceFromManual => 'manueller Eingabe';

  @override
  String get danceProvenanceViaPublishedCollection =>
      'eine veröffentlichte Sammlung';

  @override
  String get danceProvenanceSourceJson => 'JSON-Import';

  @override
  String get danceLinkKindVideo => 'Video';

  @override
  String get danceLinkKindSource => 'Quellenlink';

  @override
  String get danceLinkKindLink => 'Link';

  @override
  String danceOpenLinkSemantic(String kind, String display) {
    return '$kind öffnen: $display';
  }

  @override
  String danceOpenProgramSemantic(String title, String details) {
    return 'Programm öffnen: $title, $details';
  }

  @override
  String danceHalfStatsFirstHalf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count-mal in der ersten Hälfte gecallt',
      one: '1-mal in der ersten Hälfte gecallt',
    );
    return '$_temp0';
  }

  @override
  String danceHalfStatsSecondHalf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count-mal in der zweiten Hälfte',
      one: '1-mal in der zweiten Hälfte',
    );
    return '$_temp0';
  }

  @override
  String danceHalfStatsOpened(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'die erste Hälfte $count-mal eröffnet',
      one: 'die erste Hälfte 1-mal eröffnet',
    );
    return '$_temp0';
  }

  @override
  String danceHalfStatsClosed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'den Abend $count-mal abgeschlossen (letzter Tanz der zweiten Hälfte)',
      one: 'den Abend 1-mal abgeschlossen (letzter Tanz der zweiten Hälfte)',
    );
    return '$_temp0';
  }

  @override
  String danceHalfStatsSemanticLabel(String description) {
    return 'Halbzeit-Aufschlüsselung: $description';
  }

  @override
  String get danceSourceUnknown => '(unbekannte Quelle)';

  @override
  String danceSourcePage(String page) {
    return 'S. $page';
  }

  @override
  String danceSourceNumber(String number) {
    return 'Nr. $number';
  }

  @override
  String danceOpenSourceLinkSemantic(String title) {
    return 'Quellenlink öffnen: $title';
  }

  @override
  String danceSourceSemanticPrefix(String title) {
    return 'Quelle: $title';
  }

  @override
  String danceOpenDanceCrossRefSemantic(String title) {
    return 'Tanz öffnen: $title';
  }

  @override
  String get commonAddToProgram => 'Zum Programm hinzufügen';

  @override
  String get programsEmptyTitle => 'Noch keine Programme';

  @override
  String get programsAddToProgramEmptyBody =>
      'Erstelle ein Programm, um eine Setliste aufzubauen.';

  @override
  String get programsCreateWithDance =>
      'Neues Programm mit diesem Tanz erstellen';

  @override
  String programsAddDanceToProgramSemantic(
    String danceTitle,
    String programTitle,
    String details,
  ) {
    return '„$danceTitle“ zu $programTitle hinzufügen, $details';
  }

  @override
  String get programsDanceInThisProgram => 'In diesem Programm';

  @override
  String programsDanceInThisProgramCount(int count) {
    return 'In diesem Programm ×$count';
  }

  @override
  String get programsAddAgainTitle => 'Bereits in diesem Programm';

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
          '„$danceTitle“ ist bereits $count-mal in „$programTitle“. Erneut hinzufügen?',
      one: '„$danceTitle“ ist bereits in „$programTitle“. Erneut hinzufügen?',
    );
    return '$_temp0';
  }

  @override
  String programsSlotRepeated(int count, String slots) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Auch in den Slots $slots',
      one: 'Auch in Slot $slots',
    );
    return '$_temp0';
  }

  @override
  String get programsSlotRepeatedElsewhere =>
      'Auch an anderer Stelle in diesem Programm';

  @override
  String get programsAddAgain => 'Erneut hinzufügen';

  @override
  String get programsAddToProgramSearchHint => 'Programme durchsuchen';

  @override
  String get programsAddToProgramSearchClear => 'Suche löschen';

  @override
  String get programsAddToProgramNoMatches =>
      'Kein Programm passt zu deiner Suche.';

  @override
  String programsAddToProgramPerformedGroup(int count) {
    return 'Aufgeführt ($count)';
  }

  @override
  String programsAddedToProgramSnack(String danceTitle, String programTitle) {
    return '„$danceTitle“ zu $programTitle hinzugefügt.';
  }

  @override
  String get programsNewProgram => 'Neues Programm';

  @override
  String programsCreatedProgramSnack(String programTitle, String danceTitle) {
    return '„$programTitle“ mit „$danceTitle“ erstellt.';
  }

  @override
  String get dancePerformTooltip => 'Diesen Tanz aufführen';

  @override
  String get performDialectScope => 'Nur für diese Aufführung';

  @override
  String performDialectSwitchTooltip(String dialect, String form) {
    return 'Dialekt wechseln: $dialect. $form. Nur für diese Aufführung.';
  }

  @override
  String get commonSwitchDialectTooltip => 'Dialekt wechseln';

  @override
  String get programsStatusDraft => 'Entwurf';

  @override
  String get programsStatusFinalized => 'Abgeschlossen';

  @override
  String get programsStatusPerformed => 'Aufgeführt';

  @override
  String get programsNoLongerExists => 'Dieses Programm existiert nicht mehr.';

  @override
  String get programsUntitledDanceFallback => 'Tanz';

  @override
  String programsAddedDanceSnack(String title) {
    return '„$title“ hinzugefügt.';
  }

  @override
  String programsAddedDanceAnnounce(String title) {
    return '$title zum Programm hinzugefügt.';
  }

  @override
  String get programsAddedNoteAnnounce => 'Notiz zum Programm hinzugefügt.';

  @override
  String get programsAddedBreakAnnounce => 'Pause zum Programm hinzugefügt.';

  @override
  String get programsMarkedAllPerformed =>
      'Alle Tänze als aufgeführt markiert.';

  @override
  String get programsMarkedAllPerformedExceptAlternates =>
      'Alle Tänze außer Alternativen als aufgeführt markiert. Markiere eine Alternative selbst, wenn du sie gecallt hast.';

  @override
  String get programsMarkedAllPerformedSetStatus =>
      'Alle Tänze als aufgeführt markiert und den Status auf Aufgeführt gesetzt.';

  @override
  String get programsMarkedAllPerformedExceptAlternatesSetStatus =>
      'Alle Tänze außer Alternativen als aufgeführt markiert und den Status auf Aufgeführt gesetzt. Markiere eine Alternative selbst, wenn du sie gecallt hast.';

  @override
  String programsSavedSnack(String title) {
    return '„$title“ gespeichert.';
  }

  @override
  String get programsSaveError =>
      'Das Programm konnte nicht gespeichert werden. Deine Änderungen sind noch da. Versuche es erneut.';

  @override
  String get programsUndoPerformedError =>
      'Das konnte nicht rückgängig gemacht werden. Die Aufführungsmarkierungen sind weiterhin gespeichert.';

  @override
  String get programsUndoRefreshError =>
      'Das Rückgängigmachen wurde gespeichert, aber der Editor konnte nicht aktualisiert werden. Öffne das Programm erneut, um es zu sehen.';

  @override
  String programsDuplicatedSnack(String title) {
    return 'Als „$title“ dupliziert.';
  }

  @override
  String programsDeletedSnack(String title) {
    return '„$title“ gelöscht.';
  }

  @override
  String get programsArchive => 'Archivieren';

  @override
  String get programsUnarchive => 'Aus dem Archiv holen';

  @override
  String programsArchivedSnack(String title) {
    return '„$title“ archiviert.';
  }

  @override
  String programsUnarchivedSnack(String title) {
    return '„$title“ aus dem Archiv geholt.';
  }

  @override
  String get programsArchivedLabel => 'Archiviert';

  @override
  String get programsShowArchived => 'Archivierte anzeigen';

  @override
  String get programsHideArchived => 'Archivierte ausblenden';

  @override
  String get programsAllArchivedTitle => 'Keine Programme anzuzeigen';

  @override
  String get programsAllArchivedBody => 'Alle deine Programme sind archiviert.';

  @override
  String get programsDiscardTitle => 'Änderungen verwerfen?';

  @override
  String get programsDiscardBody =>
      'Du hast nicht gespeicherte Änderungen an diesem Programm.';

  @override
  String get programsKeepEditing => 'Weiter bearbeiten';

  @override
  String get programsDiscard => 'Verwerfen';

  @override
  String get programsDraftTitle => 'Nicht gespeicherter Entwurf';

  @override
  String get programsDraftBody =>
      'Du hast einen nicht gespeicherten Entwurf für dieses Programm. Möchtest du ihn wiederherstellen?';

  @override
  String programsDraftAnotherNewProgramBody(String title) {
    return 'Du hast einen nicht gespeicherten Entwurf eines anderen neuen Programms, „$title“. Möchtest du ihn wiederherstellen, statt ein neues zu beginnen?';
  }

  @override
  String get programsDraftAnotherNewProgramUntitledBody =>
      'Du hast einen nicht gespeicherten Entwurf eines anderen neuen Programms, noch ohne Titel. Möchtest du ihn wiederherstellen, statt ein neues zu beginnen?';

  @override
  String get programsDraftRestore => 'Wiederherstellen';

  @override
  String get programsDraftDiscard => 'Verwerfen';

  @override
  String get programsBuildProgram => 'Programm zusammenstellen';

  @override
  String get programsBuildTab => 'Aufbau';

  @override
  String get programsMatrixTab => 'Matrix';

  @override
  String get programsPerformTooltip => 'Dieses Programm aufführen';

  @override
  String get programsMarkAllPerformedTooltip => 'Alle als aufgeführt markieren';

  @override
  String get commonSave => 'Speichern';

  @override
  String get programsLoading => 'Programm wird geladen';

  @override
  String get programsLoadError =>
      'Das Programm konnte nicht geladen werden. Es wurde nichts geändert. Versuche es erneut.';

  @override
  String get programsUndoRecoveryFailed =>
      'Das Programm konnte nach dem Rückgängigmachen nicht neu geladen werden. Geh zurück und öffne es erneut, um den aktuellen Stand zu sehen.';

  @override
  String get programsDeletedDanceFallback => '(gelöschter Tanz)';

  @override
  String get programsRestoreDeletedDance =>
      'Aus „Zuletzt gelöscht“ wiederherstellen';

  @override
  String programsRestoreDeletedDanceError(String title) {
    return '„$title“ konnte nicht wiederhergestellt werden. Der Tanz ist weiterhin unter „Zuletzt gelöscht“.';
  }

  @override
  String get programsBlankedDanceTitle => 'Gelöschter Tanz';

  @override
  String get programsSlotsLabel => 'Slots';

  @override
  String get programsSlotsHelper =>
      'Jeder Slot ist eine Stelle in deiner Setliste: ein Tanz, eine Notiz oder eine Pause.';

  @override
  String get programsAddDanceButton => 'Tanz hinzufügen';

  @override
  String get programsAddNoteBreakButton => 'Notiz hinzufügen';

  @override
  String get programsInsertBreakButton => 'Pause einfügen';

  @override
  String get programsBreakSlotLabel => 'Pause';

  @override
  String get programsAddADanceSheetTitle => 'Tanz hinzufügen';

  @override
  String get commonClose => 'Schließen';

  @override
  String get viewDetails => 'Details anzeigen';

  @override
  String get programsNoDateSet => 'Kein Datum festgelegt';

  @override
  String get programsTitleLabel => 'Titel';

  @override
  String get programsTitleHint => 'z. B. Freitagabend-Contra';

  @override
  String get programsTitleRequired => 'Ein Titel ist erforderlich.';

  @override
  String get programsEventDateLabel => 'Veranstaltungsdatum';

  @override
  String get programsSetDate => 'Datum festlegen';

  @override
  String get programsChangeDate => 'Ändern';

  @override
  String get programsClearEventDate => 'Veranstaltungsdatum löschen';

  @override
  String get programsStartTimeLabel => 'Beginn';

  @override
  String get programsEndTimeLabel => 'Ende';

  @override
  String get programsLessonTimeLabel => 'Einsteigerkurs';

  @override
  String get programsArrivalTimeLabel => 'Ankunft bis';

  @override
  String get programsNoTimeSet => 'Nicht festgelegt';

  @override
  String get programsSetTime => 'Festlegen';

  @override
  String get programsChangeTime => 'Ändern';

  @override
  String programsSetTimeFor(String field) {
    return '$field festlegen';
  }

  @override
  String programsChangeTimeFor(String field) {
    return '$field ändern';
  }

  @override
  String programsClearTime(String field) {
    return '$field löschen';
  }

  @override
  String get programsTimeNextDay => 'Endet am nächsten Tag';

  @override
  String programsVenueUsualTimeHint(String time) {
    return 'Übliche Zeit des Veranstaltungsorts: $time';
  }

  @override
  String programsSummaryLessonTime(String time) {
    return 'Kurs $time';
  }

  @override
  String programsSummaryDanceTime(String times) {
    return 'Tanz $times';
  }

  @override
  String programsSummaryArriveBy(String time) {
    return 'Ankunft bis $time';
  }

  @override
  String get programsVenueLabel => 'Veranstaltungsort';

  @override
  String get programsVenueHint => 'z. B. Gemeindesaal';

  @override
  String programsVenueLinkedHint(String venueName) {
    return 'Auch mit gespeichertem Veranstaltungsort verknüpft: $venueName. Aktiviere wiederverwendbare Veranstaltungsorte in den Einstellungen, um ihn anzuzeigen oder zu ändern.';
  }

  @override
  String get programsVenueLinkedHintNoName =>
      'Auch mit einem gespeicherten Veranstaltungsort verknüpft. Aktiviere wiederverwendbare Veranstaltungsorte in den Einstellungen, um ihn anzuzeigen oder zu ändern.';

  @override
  String get programsVenueLinkedHintFallbackName =>
      'einem gespeicherten Veranstaltungsort';

  @override
  String programsVenueLegacyTextHint(String venueText) {
    return 'Zuvor eingegebener Veranstaltungsort: „$venueText“. Verknüpfe unten einen gespeicherten Veranstaltungsort, um wiederverwendbare Details zu nutzen – dein eingetippter Veranstaltungsort bleibt erhalten.';
  }

  @override
  String get programsBandLabel => 'Band';

  @override
  String get programsBandHint => 'z. B. The Fiddleheads';

  @override
  String get programsCallerLabel => 'Caller';

  @override
  String get programsCallerHint => 'Haupt-Caller für die Veranstaltung';

  @override
  String get programsDancerLevelLabel => 'Niveau der Tanzenden';

  @override
  String get programsDancerLevelHint => 'z. B. Alle willkommen, Erfahren';

  @override
  String get programsNotesLabel => 'Notizen';

  @override
  String get programsPayLabel => 'Gage';

  @override
  String get programsPayHint => 'z. B. 250,00';

  @override
  String get programsPayCurrencyLabel => 'Währung';

  @override
  String get programsPayInvalid =>
      'Gib einen Betrag wie 250 oder 250,50 in dieser Währung ein.';

  @override
  String get programsAutoSavePausedNoTitle =>
      'Automatisches Speichern pausiert: Gib dem Programm einen Titel.';

  @override
  String get programsAutoSavePausedPay =>
      'Automatisches Speichern pausiert: Korrigiere den Gagenbetrag.';

  @override
  String get programsAutoSavePausedInvalid =>
      'Automatisches Speichern pausiert: Diese Änderungen können noch nicht gespeichert werden.';

  @override
  String get programsStatusFieldLabel => 'Status';

  @override
  String get programsStatusHelper =>
      'Wenn du eine Änderung zu Aufgeführt speicherst, werden alle nicht markierten Tänze außer Alternativen als aufgeführt markiert. Wenn du den Status zurücksetzt, bleiben die Markierungen erhalten.';

  @override
  String get programsStatusHelperMarkAllSetsStatus =>
      'Wenn du eine Änderung zu Aufgeführt speicherst, werden alle nicht markierten Tänze außer Alternativen als aufgeführt markiert, und „Alle als aufgeführt markieren“ setzt diesen Status. Wenn du den Status zurücksetzt, bleiben die Markierungen erhalten.';

  @override
  String get programsHideAlternatesTitle =>
      'Alternativen in Setliste ausblenden';

  @override
  String get programsHideAlternatesSubtitle =>
      'Lässt ALT-Slots aus dem PDF und der exportierten Setliste aus, und aus der Übersicht, solange sie nicht als aufgeführt markiert sind. Der Editor zeigt weiterhin jeden Slot.';

  @override
  String get programsDialectFieldLabel => 'Perform-Dialekt';

  @override
  String get programsDialectUseApp => 'App-Dialekt verwenden';

  @override
  String programsDialectUnavailable(String name) {
    return '$name (nicht verfügbar)';
  }

  @override
  String get programsDialectHelper =>
      'Wird nur im Perform-Modus dieses Programms verwendet. Editor, Übersicht und Exporte behalten den App-Dialekt.';

  @override
  String programsWarningCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Warnungen',
      one: '1 Warnung',
    );
    return '$_temp0';
  }

  @override
  String get programsAddNoteBreakDialogTitle => 'Notiz hinzufügen';

  @override
  String get programsFreeTextLabel => 'Text';

  @override
  String get programsFreeTextHint => 'z. B. Walzer, Ankündigung';

  @override
  String get commonAdd => 'Hinzufügen';

  @override
  String get programsTitle => 'Programme';

  @override
  String get programsSearchTooltip => 'Programme suchen';

  @override
  String get programsSearchHint => 'Programme suchen…';

  @override
  String get programsSortTitle => 'Titel';

  @override
  String get programsSortRecentlyUpdated => 'Zuletzt aktualisiert';

  @override
  String get programsSortEventDate => 'Veranstaltungsdatum';

  @override
  String programsSortByTooltip(String label) {
    return 'Sortieren nach ($label)';
  }

  @override
  String get programsListLoadError =>
      'Deine Programme konnten nicht geladen werden. Es wurde nichts geändert. Versuche es erneut.';

  @override
  String get programsListEmptyBody =>
      'Erstelle hier Setlisten für deine Veranstaltungen. Erstelle dein erstes Programm, um loszulegen.';

  @override
  String programsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Programme',
      one: '1 Programm',
    );
    return '$_temp0';
  }

  @override
  String get programsSummaryTitle => 'Programm';

  @override
  String get programsEditProgram => 'Programm bearbeiten';

  @override
  String get programsSummaryUnavailable =>
      'Dieses Programm ist nicht mehr verfügbar.';

  @override
  String get programsPerformDisabledTooltip =>
      'Füge mindestens einen Slot hinzu, um dieses Programm aufzuführen';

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
    return 'Gage: $amount';
  }

  @override
  String programsSetListHeader(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tänze',
      one: '1 Tanz',
    );
    return 'Setliste ($_temp0)';
  }

  @override
  String programsSetListHeaderWithNotes(int dances, int notes) {
    String _temp0 = intl.Intl.pluralLogic(
      dances,
      locale: localeName,
      other: '$dances Tänze',
      one: '1 Tanz',
    );
    String _temp1 = intl.Intl.pluralLogic(
      notes,
      locale: localeName,
      other: '$notes Notizen',
      one: '1 Notiz',
    );
    return 'Setliste ($_temp0 · $_temp1)';
  }

  @override
  String get programsSummaryEmptySetList =>
      'Noch keine Slots – öffne den Editor, um Tänze hinzuzufügen.';

  @override
  String programsSummaryGuest(String caller) {
    return 'Gast: $caller';
  }

  @override
  String programsPlannedMinutes(int minutes) {
    return '$minutes Min.';
  }

  @override
  String get programsAltBadge => 'ALT';

  @override
  String get programsDanceUnavailable => 'Tanz nicht verfügbar';

  @override
  String get programsSummaryNoCues =>
      'Keine Figuren, keine Notizen, kein Ablauf';

  @override
  String programsSummaryNote(String note) {
    return 'Notiz: $note';
  }

  @override
  String programsSummaryAlternateSemantic(String title) {
    return 'Alternative: $title';
  }

  @override
  String get programsPerformed => 'Aufgeführt';

  @override
  String programsDanceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tänze',
      one: '1 Tanz',
    );
    return '$_temp0';
  }

  @override
  String programsDanceAndNoteCount(int dances, int notes) {
    String _temp0 = intl.Intl.pluralLogic(
      dances,
      locale: localeName,
      other: '$dances Tänze',
      one: '1 Tanz',
    );
    String _temp1 = intl.Intl.pluralLogic(
      notes,
      locale: localeName,
      other: '$notes Notizen',
      one: '1 Notiz',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String programsMarkAllBothMarkedCue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Bei $count Positionen sind jetzt der geplante Tanz und seine Alternative markiert.',
      one:
          'Bei 1 Position sind jetzt der geplante Tanz und seine Alternative markiert.',
    );
    return '$_temp0';
  }

  @override
  String get programsMarkAllBothMarkedReview => 'Prüfen';

  @override
  String programsMarkAllBothMarkedRevealed(String dance) {
    return '$dance und seine Alternative sind beide als aufgeführt markiert.';
  }

  @override
  String get programsSlotNoteFallback => 'Notiz';

  @override
  String get programsSlotEditorEmptyTitle => 'Noch keine Slots';

  @override
  String get programsSlotEditorEmptyBody =>
      'Füge einen Tanz oder eine Notiz hinzu, um loszulegen.';

  @override
  String get programsSlotMovedUp => 'Slot nach oben verschoben.';

  @override
  String get programsSlotMovedDown => 'Slot nach unten verschoben.';

  @override
  String get programsMarkedPrimary => 'Als primär markiert.';

  @override
  String get programsMarkedAlternate => 'Als Alternative markiert.';

  @override
  String get programsMarkedPerformed => 'Als aufgeführt markiert.';

  @override
  String programsSummaryPerformedToggleOn(String title) {
    return '$title: aufgeführt';
  }

  @override
  String programsSummaryPerformedToggleOff(String title) {
    return '$title: nicht aufgeführt';
  }

  @override
  String programsSummaryMarkPerformedTooltip(String title) {
    return '$title als aufgeführt markieren';
  }

  @override
  String programsSummaryClearPerformedTooltip(String title) {
    return 'Aufführungsmarkierung von $title entfernen';
  }

  @override
  String programsSummaryMarkedPerformedSnack(String title) {
    return '$title als aufgeführt markiert.';
  }

  @override
  String programsSummaryClearedPerformedSnack(String title) {
    return 'Aufführungsmarkierung von $title entfernt.';
  }

  @override
  String get programsSummaryPerformedToggleError =>
      'Die Aufführungsmarkierung konnte nicht aktualisiert werden. Versuche es erneut.';

  @override
  String get programsSummaryUndoPerformedToggleError =>
      'Die Änderung der Aufführungsmarkierung konnte nicht rückgängig gemacht werden. Versuche es erneut.';

  @override
  String get programsPerformedCleared => 'Aufführungsmarkierung entfernt.';

  @override
  String programsRemovedSlot(String name) {
    return '$name entfernt.';
  }

  @override
  String programsAlternatePromoted(String name) {
    return '$name tritt an seine Stelle.';
  }

  @override
  String programsAltMoveOutTitle(String name) {
    return 'Wohin soll $name?';
  }

  @override
  String programsAltMoveOutBody(String name, String target) {
    return '$name ist eine Alternative und wurde von ihrem primären Tanz wegbewegt. Hier primär machen oder zur Alternative zu $target machen?';
  }

  @override
  String programsAltMoveOutBodyPrimaryOnly(String name) {
    return '$name ist eine Alternative und wurde von ihrem primären Tanz wegbewegt. Hier primär machen?';
  }

  @override
  String get programsAltMoveOutMakePrimary => 'Primär machen';

  @override
  String programsAltMoveOutMakeAlternate(String target) {
    return 'Zur Alternative zu $target machen';
  }

  @override
  String programsAltMovedOutPrimary(String name) {
    return '$name ist jetzt primär.';
  }

  @override
  String programsAltMovedOutAlternate(String name, String target) {
    return '$name ist jetzt eine Alternative zu $target.';
  }

  @override
  String get programsAltOrdinal => 'ALT';

  @override
  String programsDragToReorder(String title) {
    return '$title zum Neuordnen ziehen';
  }

  @override
  String programsMoveSlotUp(String title) {
    return '$title nach oben verschieben';
  }

  @override
  String programsMoveSlotDown(String title) {
    return '$title nach unten verschieben';
  }

  @override
  String programsCutSlot(String title) {
    return '$title ausschneiden';
  }

  @override
  String programsMoreActionsForSlot(String title) {
    return 'Weitere Aktionen für $title';
  }

  @override
  String get programsAddDanceBeforeMenu => 'Tanz davor einfügen';

  @override
  String get programsAddDanceAfterMenu => 'Tanz danach einfügen';

  @override
  String programsAddBeforeSheetTitle(String title) {
    return 'Vor $title einfügen';
  }

  @override
  String programsAddAfterSheetTitle(String title) {
    return 'Nach $title einfügen';
  }

  @override
  String programsAddingBeforeBanner(String title) {
    return 'Einfügen vor $title';
  }

  @override
  String programsAddingAfterBanner(String title) {
    return 'Einfügen nach $title';
  }

  @override
  String programsAddedDanceBeforeAnnounce(String title, String target) {
    return '$title vor $target eingefügt.';
  }

  @override
  String programsAddedDanceAfterAnnounce(String title, String target) {
    return '$title nach $target eingefügt.';
  }

  @override
  String get programsInsertionCancelledAnnounce =>
      'Abgebrochen. Neue Tänze kommen ans Ende.';

  @override
  String get programsEditSlotMenu => 'Slot bearbeiten';

  @override
  String get programsMakePrimaryMenu => 'Primär machen';

  @override
  String get programsSwapWithPrimaryMenu => 'Mit primärem Tanz tauschen';

  @override
  String get programsMarkAlternateMenu => 'Als Alternative markieren';

  @override
  String get programsClearPerformedMenu => 'Aufführung zurücksetzen';

  @override
  String get programsMarkPerformedMenu => 'Als aufgeführt markieren';

  @override
  String get programsCreateDanceFromNoteMenu => 'Tanz daraus erstellen';

  @override
  String programsCreatedDanceFromNoteAnnounce(String title) {
    return '„$title“ wurde erstellt und mit diesem Slot verknüpft.';
  }

  @override
  String get programsSlotTextRequiredError => 'Gib Text für diesen Slot ein.';

  @override
  String get programsWholeNumberError => 'Gib eine ganze Zahl ≥ 0 ein.';

  @override
  String get programsEditDanceSlotTitle => 'Tanzslot bearbeiten';

  @override
  String get programsCurrentDanceLabel => 'Tanz';

  @override
  String get programsReplaceDanceButton => 'Ersetzen…';

  @override
  String get programsReplaceDanceSheetTitle => 'Tanz ersetzen';

  @override
  String programsReplacedDanceAnnounce(String title) {
    return 'Ersetzt durch $title.';
  }

  @override
  String get programsEditNoteTitle => 'Notiz bearbeiten';

  @override
  String get programsCallerNoteLabel => 'Caller-Notiz (optional)';

  @override
  String get programsCallerNoteHint => 'z. B. zuerst das Hey lehren';

  @override
  String get programsGuestCallerLabel => 'Gastcaller (optional)';

  @override
  String get programsPlannedTimingHeader => 'Geplante Zeit';

  @override
  String get programsWalkthroughMinutesLabel => 'Durchlaufminuten (optional)';

  @override
  String get programsDanceMinutesLabel => 'Tanzminuten (optional)';

  @override
  String get programsAlternateDanceTitle => 'Alternativer Tanz';

  @override
  String get programsAlternateDanceSubtitle =>
      'Als Alternative zur Zeile darüber festlegen';

  @override
  String get commonDone => 'Fertig';

  @override
  String programsMatrixSemanticLabel(int danceCount, int moveCount) {
    String _temp0 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount Tänze',
      one: '1 Tanz',
    );
    String _temp1 = intl.Intl.pluralLogic(
      moveCount,
      locale: localeName,
      other: '$moveCount Bewegungen',
      one: '1 Bewegung',
    );
    return 'Programmiermatrix: $_temp0 mal $_temp1';
  }

  @override
  String programsMatrixOmittedCaption(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Freitext-Slots',
      one: '1 Freitext-Slot',
    );
    return '$_temp0 (Pausen, Notizen) ausgelassen – die Matrix zeigt nur Tänze.';
  }

  @override
  String programsMatrixMoveHeaderSemantic(String label) {
    return 'Bewegung: $label';
  }

  @override
  String programsMatrixHideColumnSemantic(String label) {
    return 'Spalte „$label“ ausblenden';
  }

  @override
  String get programsMatrixShowAllColumnsSemantic => 'Alle Spalten anzeigen';

  @override
  String programsMatrixHiddenColumns(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Spalten nur in dieser Ansicht ausgeblendet.',
      one: '$count Spalte nur in dieser Ansicht ausgeblendet.',
    );
    return '$_temp0';
  }

  @override
  String get programsMatrixChangeColumns => 'Spalten für alle Programme ändern';

  @override
  String get programsMatrixHideAlternatesSemantic =>
      'Alternative Zeilen ausblenden';

  @override
  String get programsMatrixShowAlternatesSemantic =>
      'Alternative Zeilen anzeigen';

  @override
  String get programsMatrixShowPhrasesSemantic =>
      'Phrasenbezeichnungen anzeigen';

  @override
  String get programsMatrixHidePhrasesSemantic => 'Präsenzsymbole anzeigen';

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
      'none': 'Alternativer Tanz: $title',
      'other': 'Alternativer Tanz: $title, Abschnitt $section',
    });
    String _temp1 = intl.Intl.selectLogic(section, {
      'none': 'Tanz: $title',
      'other': 'Tanz: $title, Abschnitt $section',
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
      'none': '$title (alternativer Tanz)',
      'other': '$title (alternativer Tanz, Abschnitt $section)',
    });
    String _temp1 = intl.Intl.selectLogic(section, {
      'none': '$title',
      'other': '$title (Abschnitt $section)',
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
    return '$dance, Formation: $label';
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
      'phrase':
          ', wiederholt sich in derselben Phrase wie ein angrenzender Tanz',
      'beats': ', teilt Schläge mit einem angrenzenden Tanz',
      'other': '',
    });
    String _temp1 = intl.Intl.selectLogic(debut, {
      'yes': ', hier eingeführt',
      'other': '',
    });
    String _temp2 = intl.Intl.selectLogic(first, {
      'yes': ', erste Figur des Tanzes',
      'other': '',
    });
    String _temp3 = intl.Intl.selectLogic(present, {
      'no': 'nicht vorhanden',
      'other': 'vorhanden$_temp0$_temp1$_temp2',
    });
    String _temp4 = intl.Intl.selectLogic(phrases, {
      'none': '',
      'other': ', Phrase(n): $phrases',
    });
    return '$dance, $move: $_temp3$_temp4';
  }

  @override
  String programsMatrixMoveUsedInSemantic(String label, int count, int total) {
    return 'Bewegung: $label, verwendet in $count von $total Tänzen';
  }

  @override
  String programsMatrixNOfTotal(int count, int total) {
    return '$count von $total';
  }

  @override
  String get programsMatrixNoComparableMoves =>
      'Keiner dieser Tänze hat bisher strukturierte Figuren, daher gibt es keine Bewegungen zu vergleichen.';

  @override
  String get programsMatrixRepeatedMovesHeader => 'Wiederholte Bewegungen';

  @override
  String get programsMatrixRepeatedMovesSubtitle =>
      'Bewegungen, die in zwei oder mehr Tänzen vorkommen, häufigste zuerst.';

  @override
  String get programsMatrixNoRepeatsNote =>
      'Keine Bewegungen wiederholen sich über diese Tänze hinweg – jede Bewegung unten wird von einem einzigen Tanz verwendet.';

  @override
  String get programsMatrixUsedOnceHeader => 'Einmal verwendet';

  @override
  String get programsMatrixLegendIntroduced => 'Hier eingeführt';

  @override
  String get programsMatrixLegendFirstFigure => 'Erste Figur des Tanzes';

  @override
  String get programsMatrixLegendNoFigures => 'Keine strukturierten Figuren';

  @override
  String programsMatrixRowNoFigures(String row) {
    return '$row, keine strukturierten Figuren';
  }

  @override
  String programsMatrixCellNoFiguresSemantic(String dance, String move) {
    return '$dance, $move: keine strukturierten Figuren';
  }

  @override
  String get programsMatrixLegendPresent => 'Vorhanden';

  @override
  String get programsMatrixLegendCollision => 'Gleiche Phrase wie Nachbartanz';

  @override
  String get programsMatrixLegendCollisionBeats =>
      'Teilt Schläge mit Nachbartanz';

  @override
  String get programsMatrixEmptyTitle => 'Noch keine strukturierten Figuren';

  @override
  String get programsMatrixEmptyBody =>
      'Die Matrix wird automatisch gefüllt, wenn die Tänze des Programms strukturierte Figuren erhalten.';

  @override
  String get performTitle => 'Perform';

  @override
  String get performExitTooltip => 'Perform-Modus verlassen';

  @override
  String get performExitTitle => 'Perform verlassen?';

  @override
  String get performExitBody =>
      'Perform-Modus verlassen? Deine Position und die laufende Uhr werden gespeichert, sodass du dort weitermachen kannst, wo du aufgehört hast.';

  @override
  String get performDanceExitBody =>
      'Perform-Modus verlassen? Im Perform-Modus für einen einzelnen Tanz wird deine Position nicht gespeichert, daher beginnt es beim nächsten Mal von vorn.';

  @override
  String get performExitCancel => 'Weitermachen';

  @override
  String get performExitConfirm => 'Verlassen';

  @override
  String get performTapTempo => 'Tempo klopfen';

  @override
  String performBpmReadout(int bpm) {
    return '$bpm BPM';
  }

  @override
  String get performTapToSetTempo => 'Zum Tempo-Setzen klopfen';

  @override
  String performBpmSemantic(int bpm) {
    return '$bpm Schläge pro Minute';
  }

  @override
  String get performNoTempoSemantic =>
      'Noch kein Tempo eingestellt. Tippe auf das Ziel, um ein Tempo festzulegen.';

  @override
  String get performRecordBeatHint => 'Schlag aufzeichnen';

  @override
  String get performTapRefineHint =>
      'Weiter klopfen zum Verfeinern · Zurücksetzen zum Neustart';

  @override
  String get performTapTwiceHint => 'Mindestens zweimal im Takt klopfen';

  @override
  String get performResetTempo => 'Zurücksetzen';

  @override
  String get performUntitledSlot => 'Unbenannter Slot';

  @override
  String performMarkedPerformedAnnounce(String label) {
    return '$label als aufgeführt markiert';
  }

  @override
  String get performClearedPerformedAnnounce =>
      'Aufführungsmarkierung entfernt';

  @override
  String performMovedToPosition(String label, int position) {
    return '$label auf Position $position verschoben';
  }

  @override
  String get performDanceFallback => 'Tanz';

  @override
  String performInsertedAnnounce(String title) {
    return '$title eingefügt';
  }

  @override
  String get performAddedNoteAnnounce => 'Notiz hinzugefügt';

  @override
  String get performInsertADance => 'Tanz einfügen';

  @override
  String get performAdjustProgram => 'Programm anpassen';

  @override
  String get performAdjustKeepsCaption =>
      'Schließen behält diese Änderungen · gemeinsam rückgängig';

  @override
  String get performCurrentSlotSection => 'Aktueller Slot';

  @override
  String get performPerformedTapToClear =>
      'Aufgeführt – tippen zum Zurücksetzen';

  @override
  String get performReorderSection => 'Verbleibende Slots neu ordnen';

  @override
  String get performNoLaterSlots => 'Keine weiteren Slots zum Neuordnen.';

  @override
  String get performInsertDanceFromSearch => 'Tanz aus Suche einfügen';

  @override
  String get performAdHocNoteLabel => 'Ad-hoc-Notiz / Pause';

  @override
  String get performAdHocNoteHint => 'z. B. Walzer, Ankündigungen';

  @override
  String get performAddNote => 'Notiz hinzufügen';

  @override
  String performAlternatesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Alternativen',
      one: '1 Alternative',
    );
    return '$_temp0';
  }

  @override
  String performJumpOpensAlternate(
    int alternate,
    int alternates,
    String label,
  ) {
    return 'Öffnet Alternative $alternate von $alternates: $label';
  }

  @override
  String performMoveLabelUp(String label) {
    return '„$label“ nach oben verschieben';
  }

  @override
  String performMoveLabelDown(String label) {
    return '„$label“ nach unten verschieben';
  }

  @override
  String performSlotPosition(int current, int total) {
    return 'Slot $current von $total';
  }

  @override
  String performSlotPositionAlternate(
    int current,
    int total,
    int alternate,
    int alternates,
  ) {
    return 'Slot $current von $total · Alternative $alternate von $alternates';
  }

  @override
  String performResumeDanceChanged(int slot) {
    return 'Der Tanz in Slot $slot hat sich geändert, seit du gegangen bist, daher startet sein Timer neu. Die Programmuhr bleibt erhalten.';
  }

  @override
  String performResumeSlotChanged(int slot) {
    return 'Slot $slot hat sich geändert, seit du gegangen bist, daher startet sein Timer neu. Die Programmuhr bleibt erhalten.';
  }

  @override
  String performResumeSlotRemoved(int slot) {
    return 'Die Karte, die du angezeigt hast, ist nicht mehr im Programm, daher ist dies Slot $slot, mit neu gestartetem Timer. Die Programmuhr bleibt erhalten.';
  }

  @override
  String get performProgramClockLabel => 'Programm';

  @override
  String get performSlotClockLabel => 'Slot';

  @override
  String performShowingSlot(String label) {
    return '$label wird angezeigt';
  }

  @override
  String get performAdjustmentUndone => 'Anpassung rückgängig gemacht';

  @override
  String get performUndoNoLongerAvailable =>
      'Rückgängig nicht möglich: Das Programm wurde inzwischen geändert.';

  @override
  String get performProgramChangedElsewhere =>
      'Dieses Programm wurde an anderer Stelle geändert, seit der Perform-Modus geöffnet wurde. Der Perform-Modus zeigt jetzt die neueste Fassung, mit deiner Änderung.';

  @override
  String get performProgramAdjustedSnack => 'Programm angepasst.';

  @override
  String get performProgramAdjustedAnnounce => 'Programm angepasst';

  @override
  String get performNoSlots => 'Dieses Programm hat keine Slots.';

  @override
  String get performJumpToSlot => 'Zu Slot springen';

  @override
  String get performShowAlternate => 'Alternative anzeigen';

  @override
  String get performPreviousSlot => 'Vorheriger Slot';

  @override
  String get performNextSlot => 'Nächster Slot';

  @override
  String get performResumeTimers => 'Timer fortsetzen';

  @override
  String get performPauseTimers => 'Timer pausieren';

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
      other: '$planned Minuten',
      one: '1 Minute',
    );
    String _temp1 = intl.Intl.selectLogic(hasPlanned, {
      'yes':
          ', geplant $_temp0: $walkthrough Min. Durchlauf und $dance Min. Tanz',
      'other': '',
    });
    String _temp2 = intl.Intl.selectLogic(direction, {
      'over': ', $delta über Plan',
      'under': ', $delta unter Plan',
      'other': ', planmäßig',
    });
    String _temp3 = intl.Intl.selectLogic(manual, {
      'yes': ', Durchlauf endete bei $actual$_temp2',
      'other': '',
    });
    String _temp4 = intl.Intl.selectLogic(walkthroughComplete, {
      'yes': ', Durchlauf abgeschlossen',
      'other': '',
    });
    String _temp5 = intl.Intl.selectLogic(over, {
      'yes': ', über der geplanten Zeit',
      'other': '',
    });
    String _temp6 = intl.Intl.selectLogic(paused, {
      'yes': ', pausiert',
      'other': '',
    });
    return 'Programmzeit $programTime, Slotzeit $slotTime$_temp1$_temp3$_temp4$_temp5$_temp6';
  }

  @override
  String performIndividualTimingSemantic(String elapsedTime, String paused) {
    String _temp0 = intl.Intl.selectLogic(paused, {
      'yes': ', pausiert',
      'other': '',
    });
    return 'Verstrichene Zeit $elapsedTime$_temp0';
  }

  @override
  String performPlannedSplit(int planned, int walkthrough, int dance) {
    return 'geplant $planned Min. ($walkthrough + $dance)';
  }

  @override
  String get performDanceStartUnused => 'Durchlauf fertig – Tanz starten';

  @override
  String get performDanceStartUsed =>
      'Tanz gestartet – zum Rückgängigmachen tippen';

  @override
  String get performDanceStartCaption => 'Nur Timing';

  @override
  String performWalkthroughActual(
    String actual,
    String direction,
    String delta,
  ) {
    String _temp0 = intl.Intl.selectLogic(direction, {
      'over': ' (+$delta)',
      'under': ' (−$delta)',
      'other': ' (planmäßig)',
    });
    return 'Durchlauf $actual$_temp0';
  }

  @override
  String get performWalkthroughCompleteSuffix => ' Durchlauf abgeschlossen';

  @override
  String get performOverSuffix => ' überzogen';

  @override
  String get performSlotCallerNote => 'Caller-Notiz';

  @override
  String get performCallingNotes => 'Calling-Notizen';

  @override
  String get performWalkthrough => 'Ablauf';

  @override
  String get performShowWalkthrough => 'Ablauf anzeigen';

  @override
  String get performFullScreen => 'Vollbild';

  @override
  String get performWalkthroughEmpty => 'Kein Ablauf für diesen Tanz.';

  @override
  String get performNoFigures => 'Noch keine Figuren.';

  @override
  String get performNoFiguresWalkthrough =>
      'Noch keine Figuren. Dieser Tanz hat einen Ablauf.';

  @override
  String get performDecreaseTextSize => 'Textgröße verringern';

  @override
  String get performIncreaseTextSize => 'Textgröße vergrößern';

  @override
  String get performShowCanonicalTerms => 'Kanonische Begriffe anzeigen';

  @override
  String get performMoreActions => 'Weitere Aktionen';

  @override
  String get performAutoSizeMenuLabel =>
      'Text automatisch an Bildschirm anpassen';

  @override
  String get performAutoSizeOnTooltip =>
      'Automatische Skalierung ein – tippen für manuelle Textgröße';

  @override
  String get performAutoSizeOffTooltip =>
      'Automatische Skalierung aus – tippen zum Anpassen an den Bildschirm';

  @override
  String get performStageThemeOnTooltip =>
      'Bühnen-Design ein – tippen für App-Design';

  @override
  String get performStageThemeOffTooltip =>
      'Bühnen-Design aus – tippen für dunkle Bühne';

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
      'yes': ', Progression',
      'other': '',
    });
    String _temp2 = intl.Intl.selectLogic(hasNote, {
      'yes': ', Notiz: $note',
      'other': '',
    });
    return '$main$_temp0$_temp1, $timing$_temp2';
  }

  @override
  String get programsSelectTitle => 'Programmübersicht';

  @override
  String get programsSelectBody =>
      'Wenn du ein Programm aus der Liste öffnest, erscheint hier seine Übersicht.';

  @override
  String get commonEdit => 'Bearbeiten';

  @override
  String get commonChange => 'Ändern';

  @override
  String get commonTryAgain => 'Erneut versuchen';

  @override
  String get exportTooltip => 'Exportieren';

  @override
  String get exportShareDanceText => 'Tanz teilen (Text)';

  @override
  String get exportShareDanceBundle => 'Tanzdatei teilen';

  @override
  String get exportSaveDanceBundle => 'Tanzdatei speichern…';

  @override
  String get exportShowCode => 'Code anzeigen';

  @override
  String get exportShowCodeError =>
      'Der Code konnte nicht angezeigt werden. Dein Tanz ist unverändert. Versuche es erneut.';

  @override
  String get danceCodeScreenTitle => 'Tanzcode';

  @override
  String danceCodeSemanticLabel(String title) {
    return 'QR-Code für $title';
  }

  @override
  String get danceCodeTooLong =>
      'Dieser Tanz ist zu lang, um ihn als Code zu teilen. Teile ihn stattdessen als Datei.';

  @override
  String get exportCopyDance => 'Tanz kopieren';

  @override
  String get exportShareDanceJson => 'Tanz als JSON exportieren';

  @override
  String get exportPrintPdf => 'PDF exportieren / drucken';

  @override
  String get exportDanceCopied => 'Tanz in die Zwischenablage kopiert.';

  @override
  String get exportShareDanceError =>
      'Dieser Tanz konnte nicht geteilt werden. Dein Tanz ist unverändert. Versuche es erneut.';

  @override
  String get exportDanceError =>
      'Dieser Tanz konnte nicht exportiert werden. Dein Tanz ist unverändert. Versuche es erneut.';

  @override
  String get exportShareSetListText => 'Setliste teilen (Text)';

  @override
  String get exportShareProgramBundle => 'Programm und Tänze teilen';

  @override
  String get exportSaveProgramBundle => 'Programmdatei speichern…';

  @override
  String get exportCopySetList => 'Setliste kopieren';

  @override
  String get exportSetListCopied => 'Setliste in die Zwischenablage kopiert.';

  @override
  String get exportShareProgramJson => 'Als JSON-Datei exportieren';

  @override
  String get exportJsonDialogTitle => 'JSON exportieren';

  @override
  String get exportJsonDialogMessage =>
      'Wähle, wie diese JSON-Datei bereitgestellt werden soll.';

  @override
  String get exportJsonSave => 'Speichern';

  @override
  String get exportJsonCopy => 'Rohes JSON kopieren';

  @override
  String get exportJsonShare => 'Teilen';

  @override
  String get exportSaveEllipsis => 'Speichern…';

  @override
  String get exportJsonCancel => 'Abbrechen';

  @override
  String get exportJsonCopied => 'JSON in die Zwischenablage kopiert.';

  @override
  String exportJsonSaved(String fileName) {
    return '„$fileName“ gespeichert.';
  }

  @override
  String get exportJsonSavedGeneric => 'JSON-Datei gespeichert.';

  @override
  String exportJsonSavedTo(String fileName, String destination) {
    return '„$fileName“ in $destination gespeichert.';
  }

  @override
  String get exportJsonSaveError =>
      'Diese JSON-Datei konnte nicht gespeichert werden. Versuche es erneut.';

  @override
  String get exportJsonCopyError =>
      'Dieses JSON konnte nicht kopiert werden. Versuche es erneut.';

  @override
  String get exportJsonShareError =>
      'Diese JSON-Datei konnte nicht geteilt werden. Versuche es erneut.';

  @override
  String get exportShareSetListError =>
      'Diese Setliste konnte nicht geteilt werden. Versuche es erneut.';

  @override
  String get exportShareProgramError =>
      'Dieses Programm konnte nicht geteilt werden. Dein Programm ist unverändert. Versuche es erneut.';

  @override
  String get exportSetListError =>
      'Diese Setliste konnte nicht exportiert werden. Versuche es erneut.';

  @override
  String get exportIncludeFiguresTitle => 'Figuren einschließen?';

  @override
  String get exportIncludeFiguresSetListOnly => 'Nur Setliste';

  @override
  String get exportIncludeFiguresSetListAndFigures => 'Setliste und Figuren';

  @override
  String get exportIncludeFiguresAlternate => 'Alternative';

  @override
  String get exportMatrixPdfTooltip =>
      'Matrix als PDF exportieren oder drucken';

  @override
  String get exportMatrixPdfFilename => 'Programmiermatrix';

  @override
  String get exportLabelFormation => 'Formation';

  @override
  String get exportLabelLevel => 'Niveau';

  @override
  String get exportLabelMixer => 'Mixer';

  @override
  String get exportLabelStatus => 'Status';

  @override
  String get exportLabelPhrase => 'Phrasierung';

  @override
  String get exportLabelFigures => 'Figuren';

  @override
  String get exportLabelCallingNotes => 'Calling-Notizen';

  @override
  String get exportLabelWalkthrough => 'Ablauf';

  @override
  String get exportLabelTunes => 'Melodien';

  @override
  String get exportLabelHook => 'Hook';

  @override
  String get exportLabelSources => 'Quellen';

  @override
  String exportSlotAuthorSuffix(String names) {
    return 'von $names';
  }

  @override
  String exportBeatsLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Schläge',
      one: '1 Schlag',
    );
    return '$_temp0';
  }

  @override
  String get exportLevelMixedOnly => 'Gemischt';

  @override
  String exportLevelWithMixed(String level) {
    return '$level (gemischt)';
  }

  @override
  String get exportLabelBand => 'Band';

  @override
  String get exportLabelCaller => 'Caller';

  @override
  String get exportLabelNotes => 'Notizen';

  @override
  String get exportLabelAlt => 'ALT';

  @override
  String get exportLabelGuest => 'Gast';

  @override
  String get exportUnknownDanceLabel => 'Unbenannter Tanz';

  @override
  String exportMinutesLabel(int count) {
    return '$count Min.';
  }

  @override
  String exportPageOfPages(int page, int pages) {
    return 'Seite $page von $pages';
  }

  @override
  String exportContinuedTitle(String title) {
    return '$title (Fortsetzung)';
  }

  @override
  String exportContinuedPhrase(String phrase) {
    return '$phrase (Fortsetzung)';
  }

  @override
  String get exportLabelLesson => 'Kurs';

  @override
  String exportTimeRange(String start, String end) {
    return '$start–$end';
  }

  @override
  String exportEndsAt(String end) {
    return 'bis $end';
  }

  @override
  String exportNextDay(String times) {
    return '$times (nächster Tag)';
  }

  @override
  String get exportLabelVenue => 'Veranstaltungsort';

  @override
  String get exportLabelTime => 'Uhrzeit';

  @override
  String get exportLabelSchedule => 'Zeitplan';

  @override
  String get exportLabelPrice => 'Preis';

  @override
  String get exportLabelSponsor => 'Sponsor';

  @override
  String get exportMatrixDefaultTitle => 'Programmiermatrix';

  @override
  String get exportMatrixDanceColumn => 'Tanz';

  @override
  String get exportMatrixFormationColumn => 'Formation';

  @override
  String get exportMatrixEmptyState =>
      'Noch keine strukturierten Figuren – die Matrix wird automatisch gefüllt, wenn die Tänze des Programms strukturierte Figuren erhalten.';

  @override
  String get exportMatrixLegendDebut => 'Hier eingeführt';

  @override
  String get exportMatrixLegendFirst => 'Erste Figur des Tanzes';

  @override
  String get exportMatrixLegendPresent => 'Vorhanden';

  @override
  String get exportMatrixLegendCollision => 'Gleiche Phrase wie Nachbartanz';

  @override
  String get exportMatrixLegendCollisionBeats =>
      'Teilt Schläge mit Nachbartanz';

  @override
  String exportMatrixOmittedCaption(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Freitext-Slots',
      one: '1 Freitext-Slot',
    );
    return '$_temp0 (Pausen, Notizen) ausgelassen – die Matrix zeigt nur Tänze.';
  }

  @override
  String get exportMatrixShortenedInTable => 'In der Tabelle gekürzt';

  @override
  String get exportVenueContactTitle =>
      'Veranstaltungsort-Kontaktdaten in diesen Export einschließen?';

  @override
  String get exportVenueContactBody =>
      'Dies sind persönliche Kontaktdaten des Veranstaltungsortes. Sie werden aus diesem Export ausgelassen, es sei denn, du entscheidest dich, sie einzuschließen.';

  @override
  String get exportVenueContact1Name => 'Kontaktperson 1 Name';

  @override
  String get exportVenueContact1Phone => 'Kontaktperson 1 Telefon';

  @override
  String get exportVenueContact1Email => 'Kontaktperson 1 E-Mail';

  @override
  String get exportVenueContact2Name => 'Kontaktperson 2 Name';

  @override
  String get exportVenueContact2Phone => 'Kontaktperson 2 Telefon';

  @override
  String get exportVenueContact2Email => 'Kontaktperson 2 E-Mail';

  @override
  String get onlineSearchToggleTitle => 'Online-Suche';

  @override
  String get onlineSearchToggleSubtitle =>
      'Online suchen und Tänze direkt importieren (Internetverbindung erforderlich). Lokale Filter gelten nicht.';

  @override
  String onlineSearchFieldLabel(String source) {
    return '$source durchsuchen';
  }

  @override
  String get collectionOnlineSearchFieldHint =>
      'Online-Tänze nach Titel, Autor oder Figur suchen…';

  @override
  String onlineResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Online-Ergebnisse',
      one: '1 Online-Ergebnis',
    );
    return '$_temp0';
  }

  @override
  String onlineResultCountCapped(int count) {
    return '$count Online-Ergebnisse angezeigt. Es gibt möglicherweise mehr: Scrolle nach unten, um sie zu laden.';
  }

  @override
  String onlineResultCountOfTotal(int count, int total) {
    return '$count von $total Online-Ergebnissen angezeigt. Scrolle nach unten, um mehr zu laden.';
  }

  @override
  String onlineResultCountOfTotalStopped(int count, int total) {
    return '$count von $total Online-Ergebnissen angezeigt.';
  }

  @override
  String onlineResultCountMaybeMore(int count) {
    return '$count Online-Ergebnisse angezeigt. Es gibt möglicherweise mehr.';
  }

  @override
  String get onlineAdvancedPartlyApplied =>
      'Einige erweiterte Bedingungen gibt es bei ContraDB nicht; sie wurden weggelassen.';

  @override
  String onlineSearchHintByPhrase(String source) {
    return 'Gib einen Titel oder Autor ein oder füge Figuren für die Phrasensuche hinzu, um $source zu durchsuchen.';
  }

  @override
  String onlineSearchHintTitle(String source) {
    return 'Gib einen Titel oder Autor ein, um $source zu durchsuchen.';
  }

  @override
  String collectionOnlineSearchHintByPhrase(String source) {
    return 'Gib einen Titel, Autor oder eine Figur ein oder füge Figuren für die Phrasensuche hinzu, um $source zu durchsuchen.';
  }

  @override
  String collectionOnlineSearchHintTitle(String source) {
    return 'Gib einen Titel, Autor oder eine Figur ein, um $source zu durchsuchen.';
  }

  @override
  String onlineNoResults(String source) {
    return 'Keine Tänze auf $source entsprechen deiner Suche.';
  }

  @override
  String onlineLoadError(String source) {
    return 'Dieser Tanz konnte nicht von $source geladen werden. Versuche es erneut.';
  }

  @override
  String get onlineImportError =>
      'Dieser Tanz konnte nicht importiert werden. Versuche es erneut.';

  @override
  String onlineSearchFailed(String source) {
    return '$source konnte nicht durchsucht werden. Versuche es erneut.';
  }

  @override
  String onlineImportCreated(String title) {
    return '„$title“ importiert.';
  }

  @override
  String onlineImportUpdated(String title) {
    return '„$title“ mit der Online-Version aktualisiert.';
  }

  @override
  String onlineImportUndoKeptChanged(String title) {
    return '„$title“ wurde seit dem Import geändert, daher hat Rückgängig ihn unverändert gelassen.';
  }

  @override
  String onlineImportAlreadyInCollection(String title) {
    return '„$title“ ist bereits in deiner Sammlung.';
  }

  @override
  String onlineImportVariationDialogBody(String existingTitle) {
    return 'Titel und Autor dieses Tanzes stimmen mit „$existingTitle“ überein, aber seine Figuren unterscheiden sich. Wie möchtest du ihn importieren?';
  }

  @override
  String get onlineImportVariationDialogActionVariation =>
      'Als Variante importieren';

  @override
  String get onlineImportVariationDialogActionLink =>
      'Derselbe Tanz (vorhandenen aktualisieren)';

  @override
  String onlineImportVariationDialogLinkWarning(String existingTitle) {
    return 'Deine Version von „$existingTitle“ wird durch den Online-Eintrag ersetzt – einschließlich ihres Titels, ihrer Figuren, Notizen und Tags. Sie behält deine Bewertung, deine benutzerdefinierten Felder, ihren Platz in deinen Programmen und ihren Calling-Verlauf.';
  }

  @override
  String get onlineImportCrossSourceDuplicateDialogTitle =>
      'Du hast diesen Tanz bereits';

  @override
  String onlineImportChosenDanceDetails(String details) {
    return 'Dein gewählter Tanz: $details';
  }

  @override
  String onlineImportCrossSourceDuplicateDialogBody(String existingTitle) {
    return 'Deine Sammlung enthält „$existingTitle“ bereits. Beide Versionen haben dieselbe Abfolge von Bewegungen.';
  }

  @override
  String get onlineImportCrossSourceDuplicateDialogActionDuplicate =>
      'Eine zweite Kopie importieren';

  @override
  String get onlineImportPossibleMatchDialogTitle =>
      'Hast du diesen Tanz bereits?';

  @override
  String onlineImportPossibleMatchDialogBody(String incomingTitle) {
    return '„$incomingTitle“ ist möglicherweise ein Tanz, den du bereits unter einem anderen Titel hast. Wähle den Tanz, der durch diese Version ersetzt werden soll, oder importiere diesen als neuen Tanz.';
  }

  @override
  String get onlineImportPossibleMatchDialogLinkWarning =>
      'Der Tanz, den du auswählst, wird durch den Online-Eintrag ersetzt – einschließlich seines Titels, seiner Figuren, Notizen und Tags. Er behält deine Bewertung, deine benutzerdefinierten Felder, seinen Platz in deinen Programmen und seinen Calling-Verlauf.';

  @override
  String get importFigurelessCannotReplace =>
      'Dieser Datensatz enthält keine Figuren und kann daher keinen deiner Tänze ersetzen. Er kann aber weiterhin als neuer Tanz importiert werden.';

  @override
  String get onlineImportPossibleMatchDialogActionNew =>
      'Als neuen Tanz importieren';

  @override
  String get onlineImportConfidentMatchDialogTitle =>
      'Welcher deiner Tänze ist das?';

  @override
  String onlineImportConfidentMatchDialogBody(String incomingTitle) {
    return 'Mehr als ein Tanz in deiner Sammlung hat den Titel und die Autorschaft von „$incomingTitle“. Wähle den Tanz, mit dem verglichen werden soll, oder importiere ihn als neuen Tanz.';
  }

  @override
  String onlineImportConfidentMatchNoneOffered(String incomingTitle) {
    return 'Mehr als ein Tanz in deiner Sammlung hat den Titel und die Autorschaft von „$incomingTitle“, und sie sehen genau gleich aus, daher kann hier keiner davon gewählt werden. Du kannst diesen als neuen Tanz importieren.';
  }

  @override
  String get onlineImportConfidentMatchWithheld =>
      'Einige davon sehen genau gleich aus, daher werden sie hier nicht angeboten. Du kannst diesen trotzdem als neuen Tanz importieren.';

  @override
  String get onlineAttributionCallersBox => 'Aus The Caller\'s Box (online)';

  @override
  String get onlineAttributionContraDb => 'Aus ContraDB (online)';

  @override
  String get importDances => 'Tänze importieren';

  @override
  String get importAction => 'Importieren';

  @override
  String get importProgramTooltip => 'Programm importieren';

  @override
  String get importFromTitleList => 'Aus Titelliste';

  @override
  String get importProgramFromTitleList => 'Aus Titelliste importieren';

  @override
  String get importFromContraDb => 'Aus ContraDB';

  @override
  String get importProgramFromContraDb => 'Aus ContraDB importieren';

  @override
  String get importProgramTitleLabel => 'Programmtitel';

  @override
  String get importProgramCreateError =>
      'Das importierte Programm konnte nicht gespeichert werden. Versuche es erneut.';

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
      other: '$slots Slots',
      one: '1 Slot',
    );
    String _temp1 = intl.Intl.pluralLogic(
      notes,
      locale: localeName,
      other: '$notes Notizen',
      one: '1 Notiz',
    );
    return '„$title“ importiert – $_temp0 ($linked verknüpft, $_temp1).';
  }

  @override
  String get importContraDbTitle => 'Aus ContraDB importieren';

  @override
  String get importContraDbPasteUrl => 'URL einfügen';

  @override
  String get importContraDbSearchByName => 'Nach Name suchen';

  @override
  String get importContraDbUrlLabel => 'ContraDB-Programm-URL';

  @override
  String get importContraDbUrlHint => 'z. B. https://contradb.com/programs/33';

  @override
  String get importContraDbFetching => 'Wird abgerufen…';

  @override
  String get importContraDbFetch => 'Programm abrufen';

  @override
  String get importContraDbSearchLabel => 'ContraDB-Programme suchen';

  @override
  String get importContraDbSearchHint => 'Teil eines Programmnamens eingeben';

  @override
  String get importContraDbListError =>
      'Die ContraDB-Programmliste konnte nicht geladen werden. Es wurde nichts importiert. Versuche es erneut.';

  @override
  String get importContraDbSearchPrompt =>
      'Gib einen Teil eines Programmnamens ein, um ContraDB zu durchsuchen.';

  @override
  String get importContraDbNoMatches => 'Keine passenden Programme.';

  @override
  String get importContraDbMarkerImported => 'Importiert';

  @override
  String importContraDbMarkerImportedTooltip(String date) {
    return 'Importiert am $date';
  }

  @override
  String get importContraDbMarkerImportedTooltipNoDate =>
      'Bereits aus ContraDB importiert';

  @override
  String get importContraDbMarkerPossible => 'Möglicherweise importiert';

  @override
  String get importContraDbMarkerPossibleTooltip =>
      'Ein Programm mit diesem Titel existiert bereits';

  @override
  String importContraDbFetchError(String error) {
    return 'Dieses Programm konnte nicht abgerufen werden.\n$error';
  }

  @override
  String get importContraDbFetchGenericError =>
      'Dieses Programm konnte nicht abgerufen werden. Versuche es erneut.';

  @override
  String get importContraDbPastePrompt =>
      'Füge oben eine ContraDB-Programm-URL ein und tippe auf „Programm abrufen“.';

  @override
  String get importContraDbEmptyProgram =>
      'Auf dieser Programmseite wurden keine Tänze oder Notizen gefunden.';

  @override
  String get importContraDbResolveError =>
      'Das ContraDB-Programm konnte nicht importiert werden. Versuche es erneut.';

  @override
  String importContraDbProgramProgress(int done, int total) {
    return 'Tanz $done von $total wird importiert…';
  }

  @override
  String get importContraDbProgramConnectionFailed =>
      'Die Online-Archive konnten nicht erreicht werden, daher wurde nichts importiert. Versuche es erneut, sobald du online bist.';

  @override
  String get importContraDbProgramCancelled =>
      'Import abgebrochen – es wurde nichts hinzugefügt.';

  @override
  String importContraDbActivityCount(int activities, int dances, int notes) {
    String _temp0 = intl.Intl.pluralLogic(
      activities,
      locale: localeName,
      other: '$activities Aktivitäten',
      one: '1 Aktivität',
    );
    String _temp1 = intl.Intl.pluralLogic(
      dances,
      locale: localeName,
      other: '$dances Tänze',
      one: '1 Tanz',
    );
    String _temp2 = intl.Intl.pluralLogic(
      notes,
      locale: localeName,
      other: '$notes Notizen',
      one: '1 Notiz',
    );
    return '$_temp0 ($_temp1, $_temp2)';
  }

  @override
  String get importContraDbDanceFallback => 'ContraDB-Tanz';

  @override
  String get importEventDateNone => 'Kein Datum festgelegt';

  @override
  String get importEventDateLabel => 'Veranstaltungsdatum';

  @override
  String get importEventDateSet => 'Datum festlegen';

  @override
  String get importEventDateClear => 'Veranstaltungsdatum löschen';

  @override
  String get importEventDateDetected =>
      'Datum aus Titel erkannt – vor dem Import prüfen.';

  @override
  String get importTitleListTitle => 'Aus Titelliste importieren';

  @override
  String get importCollectionLoadError =>
      'Deine Sammlung konnte nicht geladen werden. Es wurde nichts geändert. Versuche es erneut.';

  @override
  String get importTitleListDancesLabel => 'Tanztitel (einer pro Zeile)';

  @override
  String get importTitleListDancesHint =>
      'Füge einen Tanztitel pro Zeile ein.\nNicht erkannte Zeilen werden als Notizen gespeichert.';

  @override
  String get importTitleListEmptyHint =>
      'Füge oben eine Titelliste ein, um eine Vorschau des Programms zu sehen.';

  @override
  String get importResolving => 'Wird gesucht…';

  @override
  String get importResolveOnline => 'Nicht zugeordnete online suchen';

  @override
  String get importPlaintextImportedOnline => 'Online importiert';

  @override
  String get importPlaintextLinked => 'Mit Tanz verknüpft';

  @override
  String get importPlaintextAmbiguous =>
      'Mehrere Übereinstimmungen – als Notiz hinzugefügt';

  @override
  String get importPlaintextUnmatched =>
      'Keine Übereinstimmung – als Notiz hinzugefügt';

  @override
  String get importPlaintextSearchError =>
      'Die Online-Suche ist fehlgeschlagen. Versuche es erneut.';

  @override
  String importPlaintextSlotCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Slots',
      one: '1 Slot',
    );
    return '$_temp0';
  }

  @override
  String importPlaintextResolvedNone(int remaining) {
    String _temp0 = intl.Intl.pluralLogic(
      remaining,
      locale: localeName,
      other: '$remaining Titel als Notizen gespeichert',
      one: '$remaining Titel als Notiz gespeichert',
    );
    return 'Keine sicheren Online-Treffer gefunden – $_temp0.';
  }

  @override
  String importPlaintextResolvedLinked(int linked, int remaining) {
    String _temp0 = intl.Intl.pluralLogic(
      linked,
      locale: localeName,
      other: '$linked Titel',
      one: '$linked Titel',
    );
    String _temp1 = intl.Intl.pluralLogic(
      remaining,
      locale: localeName,
      other: '; $remaining weiterhin Notizen.',
      one: '; $remaining weiterhin eine Notiz.',
      zero: '.',
    );
    return '$_temp0 online verknüpft$_temp1';
  }

  @override
  String importPlaintextResolveConnectionFailed(int linked) {
    String _temp0 = intl.Intl.pluralLogic(
      linked,
      locale: localeName,
      other: ' – $linked Titel online verknüpft.',
      one: ' – $linked Titel online verknüpft.',
      zero: '.',
    );
    return 'Die Suche nach Titeln wurde nach einem Verbindungsfehler abgebrochen$_temp0 Versuche es mit dem Rest erneut, sobald du online bist.';
  }

  @override
  String importPlaintextResolveCancelled(int linked) {
    String _temp0 = intl.Intl.pluralLogic(
      linked,
      locale: localeName,
      other: ' – $linked Titel online verknüpft.',
      one: ' – $linked Titel online verknüpft.',
      zero: '.',
    );
    return 'Die Suche nach Titeln wurde abgebrochen$_temp0';
  }

  @override
  String get importReviewClose => 'Import schließen';

  @override
  String get importReviewDiscardTitle => 'Diesen Import verwerfen?';

  @override
  String get importReviewDiscardBody =>
      'Wenn du jetzt gehst, werden die Liste, die du gerade prüfst, und deine Auswahl darauf verworfen.';

  @override
  String importReviewDiscardBodyImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Die $count Tänze, die du schon importiert hast, bleiben in deiner Sammlung.',
      one:
          'Der 1 Tanz, den du schon importiert hast, bleibt in deiner Sammlung.',
    );
    return 'Wenn du jetzt gehst, werden die Liste, die du gerade prüfst, und deine Auswahl darauf verworfen. $_temp0';
  }

  @override
  String importReviewAlreadyImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bereits importiert · bleiben, wenn du gehst',
      one: '1 bereits importiert · bleibt, wenn du gehst',
    );
    return '$_temp0';
  }

  @override
  String importReviewSelectedOnly(int count) {
    return 'Auswahl prüfen ($count)';
  }

  @override
  String importReviewShowingSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ausgewählte Tänze werden angezeigt',
      one: '1 ausgewählter Tanz wird angezeigt',
    );
    return '$_temp0';
  }

  @override
  String get importReviewShowAll => 'Alle anzeigen';

  @override
  String get importReviewKeepReviewing => 'Weiter prüfen';

  @override
  String get importReviewSourceLabel => 'Quelle';

  @override
  String importReviewFromSource(String source) {
    return 'Aus $source importieren.';
  }

  @override
  String importReviewDancesFromSource(String source) {
    return 'Tänze aus $source importieren.';
  }

  @override
  String get importSourceLabelGenericJson =>
      'einer Caller\'s Compendium JSON-Datei';

  @override
  String get fileDialogTypeBackupJson => 'Sicherung (JSON)';

  @override
  String get fileDialogTypeCompendiumShare => 'Compendium-Freigabedatei';

  @override
  String get fileDialogTypeCompanionUsr => 'Caller\'s Companion .USR';

  @override
  String get fileDialogTypeDanceOrganiser => 'Dance-Organiser-Datenbank';

  @override
  String get fileDialogTypeDiagnosticsLog => 'Diagnoseprotokoll';

  @override
  String get fileDialogTypeMacosUpdate => 'Update für Caller\'s Compendium';

  @override
  String get fileDialogTypeImages => 'Bilder';

  @override
  String get importSourceLabelCallersBox => 'The Caller\'s Box';

  @override
  String get importSourceLabelContraDb => 'ContraDB';

  @override
  String get importSourceLabelCallersCompanionUsr =>
      'einer Caller\'s Companion .USR-Datei';

  @override
  String get importSourceLabelDanceOrganiser =>
      'einer Dance-Organiser-Datenbank';

  @override
  String get importSourceLabelTitleList => 'einer Liste von Titeln';

  @override
  String get importReviewTitleListSubtitle =>
      'Füge einen Tanztitel pro Zeile ein. Jeder Titel wird zur Prüfung aufgeführt – die bereits vorhandenen werden angezeigt, aber nie erneut importiert, und nichts wird deiner Sammlung hinzugefügt, bevor du bestätigst.';

  @override
  String get importReviewPasteTitles => 'Tanztitel, einer pro Zeile';

  @override
  String importReviewTitleListCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Titel',
      one: '1 Titel',
      zero: 'Noch keine Titel',
    );
    return '$_temp0';
  }

  @override
  String importReviewTitleListDuplicates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count wiederholte Titel ignoriert',
      one: '1 wiederholter Titel ignoriert',
    );
    return '$_temp0';
  }

  @override
  String importTitleListTooManyTitles(int count, int max) {
    return 'Das sind $count Titel. Importiere bis zu $max auf einmal.';
  }

  @override
  String get importTitleListTextTooLong =>
      'Dieser eingefügte Text ist zu lang, um als Liste von Titeln gelesen zu werden. Versuche es mit einer kürzeren Liste.';

  @override
  String importReviewTitleListProgress(int done, int total) {
    return '$done von $total wird gesucht…';
  }

  @override
  String importReviewCommitProgress(int done, int total) {
    return '$done / $total';
  }

  @override
  String get importReviewCommitFinishing => 'Import wird abgeschlossen…';

  @override
  String importReviewTitleListPasted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count eingefügte Titel',
      one: '1 eingefügter Titel',
    );
    return '$_temp0';
  }

  @override
  String importReviewProgramAmbiguousLine(String title) {
    return '„$title“ – einen auswählen oder als Notiz belassen';
  }

  @override
  String importReviewAmbiguousGroup(String title) {
    return '„$title“ – einen auswählen oder überspringen';
  }

  @override
  String importReviewMetadataAuthor(String author) {
    return 'Von $author';
  }

  @override
  String importReviewMetadataFormation(String formation) {
    return '$formation';
  }

  @override
  String importReviewMetadataSource(String source) {
    return 'Aus $source';
  }

  @override
  String importReviewTitleListToImport(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count zu importieren',
      one: '1 zu importieren',
    );
    return '$_temp0';
  }

  @override
  String importReviewTitleListAmbiguous(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count benötigen eine Auswahl',
      one: '1 benötigt eine Auswahl',
    );
    return '$_temp0';
  }

  @override
  String importReviewTitleListOwned(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bereits in deiner Sammlung',
      one: '1 bereits in deiner Sammlung',
    );
    return '$_temp0';
  }

  @override
  String importReviewTitleListNotFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nicht gefunden',
      one: '1 nicht gefunden',
    );
    return '$_temp0';
  }

  @override
  String importReviewTitleListOwnedBy(String authors) {
    return 'Du hast diesen Tanz bereits, von $authors.';
  }

  @override
  String get importReviewTitleListOwnedUnknownAuthor =>
      'Du hast diesen Tanz bereits.';

  @override
  String importReviewTitleListOwnedMany(int count) {
    return 'Du hast $count Tänze mit diesem Titel.';
  }

  @override
  String get importTitleListReasonNoResults =>
      'The Caller\'s Box hat keinen Tanz dieses Namens.';

  @override
  String get importTitleListReasonNoExactMatch =>
      'Nur ähnliche Treffer – nichts mit genau diesem Titel.';

  @override
  String get importTitleListReasonMultipleExactMatches =>
      'Mehrere Tänze tragen genau diesen Titel, daher ist nicht klar, welchen du meintest.';

  @override
  String get importTitleListReasonFetchError =>
      'The Caller\'s Box konnte für diesen Titel nicht erreicht werden.';

  @override
  String get importTitleListReasonConnectionFailed =>
      'The Caller\'s Box konnte nicht erreicht werden – prüfe deine Verbindung.';

  @override
  String get importTitleListConnectionBanner =>
      'Die Suche nach Titeln wurde nach einem Verbindungsfehler abgebrochen. Die Titel, die bereits in deiner Sammlung sind, werden aufgelistet; versuche es mit dem Rest, sobald du online bist.';

  @override
  String get importTitleListReasonLineTooLong =>
      'Zu lang für einen Tanztitel, daher wurde nicht danach gesucht.';

  @override
  String get importReviewTitleListNothingToImport =>
      'Hier gibt es nichts zu importieren – jeder Titel ist entweder bereits in deiner Sammlung oder konnte nicht gefunden werden.';

  @override
  String importReviewSummaryAlreadyOwned(int count) {
    return 'Bereits in deiner Sammlung: $count';
  }

  @override
  String importReviewSummaryNotFound(int count) {
    return 'Nicht gefunden: $count';
  }

  @override
  String importErrorFileTooLarge(int megabytes) {
    return 'Die Datei überschreitet das Limit von $megabytes MB. Wähle eine kleinere Datei und versuche es erneut.';
  }

  @override
  String get archiveIntakeRejectedTooLarge =>
      'Diese Datei ist zu groß zum Importieren.';

  @override
  String get archiveIntakeRejectedUnreadable =>
      'Die geteilte Datei konnte nicht gelesen werden. Versuche es erneut oder bitte den Absender, sie noch einmal zu teilen.';

  @override
  String get archiveIntakeRejectedEmpty => 'Diese Datei ist leer.';

  @override
  String get danceLinkRefusedNewerVersion =>
      'Dieser Tanzcode wurde mit einer neueren Version von Caller\'s Compendium erstellt. Aktualisiere die App, um ihn zu öffnen.';

  @override
  String get danceLinkRefusedDamaged =>
      'Dieser Tanzcode ist beschädigt oder unvollständig und kann nicht geöffnet werden.';

  @override
  String get danceLinkRefusedNotADance =>
      'Dieser Code ist kein Tanzcode von Caller\'s Compendium.';

  @override
  String get danceLinkRefusedNoContent =>
      'Dieser Tanzcode enthält keine Tänze oder Programme.';

  @override
  String get importScanDanceCode => 'Tanzcode scannen';

  @override
  String get importScanNoCode =>
      'Im Bild wurde kein Tanzcode gefunden. Achte darauf, dass der ganze Code darauf und scharf ist.';

  @override
  String get importScanUnreadable => 'Das Bild konnte nicht gelesen werden.';

  @override
  String get importDanceCodePicture => 'Tanzcode aus einem Bild…';

  @override
  String get importPhotoText => 'Aus einem Foto von Text…';

  @override
  String get importPhotoTextTitle => 'Aus einem Foto von Text importieren';

  @override
  String get importPhotoTextHelp =>
      'Lies einen geschriebenen oder gedruckten Tanz aus einem Bild und korrigiere den Text dann hier. Schreibe den Titel in die erste Zeile, dann Angaben wie „Formation: Improper“ und danach eine Figur pro Zeile, die jeweils mit einer Phrase oder einer Anzahl Schläge beginnt, z. B. „A1 (8) neighbor swing“. Der Text eines weiteren Bildes wird am Ende angefügt. Lass nur vor dem Titel eines weiteren Tanzes eine Zeile leer. Es wird nichts hinzugefügt, bis du alles geprüft und bestätigt hast.';

  @override
  String get importPhotoTextFieldLabel => 'Text des Tanzes';

  @override
  String get importPhotoTextChosen => 'Text aus einem Foto';

  @override
  String importScanTooLarge(int limit) {
    return 'Dieses Bild ist größer als $limit MB und wurde daher nicht gelesen. Wähle ein kleineres.';
  }

  @override
  String get importScanNoCamera =>
      'Dieses Gerät hat keine Kamera-App für das Foto. Wähle stattdessen „Tanzcode aus einem Bild…“.';

  @override
  String get importScanCameraOff =>
      'Der Kamerazugriff ist für Caller\'s Compendium ausgeschaltet. Um einen Code zu scannen, schalte ihn in der App „Einstellungen“ ein.';

  @override
  String get archiveIntakeRejectedNotArchive =>
      'Diese Datei ist keine Freigabedatei von Caller\'s Compendium.';

  @override
  String get archiveIntakeRejectedNoContent =>
      'Diese Datei enthielt keine Tänze oder Programme.';

  @override
  String get archiveIntakeRejectedBackup =>
      'Diese Datei ist eine Sicherung, keine Freigabedatei. Um sie auf dieses Gerät zu bringen, öffne Einstellungen ▸ Allgemein und wähle „Aus einer Sicherung wiederherstellen“.';

  @override
  String get importErrorInsecureScheme =>
      'Importe müssen eine sichere https://-URL verwenden.';

  @override
  String get importErrorBlockedHost =>
      'Diese URL verweist auf einen Netzwerkort, von dem die App nicht importieren kann. Prüfe die URL und versuche es erneut.';

  @override
  String get importErrorInvalidUrl =>
      'Das sieht nicht wie eine gültige http(s)-URL aus.';

  @override
  String get importErrorUnsupportedSharedLink =>
      'Dieser Link wird für den Import nicht unterstützt.';

  @override
  String get importErrorTooManyRedirects =>
      'Diese URL wurde zu oft umgeleitet. Öffne sie in einem Browser, um die endgültige Adresse zu finden, und verwende stattdessen diese.';

  @override
  String get importErrorResponseTooLarge =>
      'Diese Antwort war zu groß zum Importieren.';

  @override
  String get importErrorEmptyUrl => 'Gib eine URL zum Importieren ein.';

  @override
  String importErrorTimeout(int seconds) {
    return 'Die Anfrage hat nach $seconds s das Zeitlimit überschritten. Überprüfe die URL und deine Verbindung, dann versuche es erneut.';
  }

  @override
  String get importErrorUnreachable =>
      'Diese URL konnte nicht erreicht werden. Überprüfe die URL und deine Verbindung, dann versuche es erneut.';

  @override
  String importErrorHttpStatus(int status) {
    return 'Der Server hat eine unerwartete Antwort gesendet (Code $status). Überprüfe die URL und versuche es erneut.';
  }

  @override
  String get importErrorHttpNotFound =>
      'Unter dieser Adresse wurde nichts gefunden. Überprüfe die URL und versuche es erneut.';

  @override
  String get importErrorHttpBusy =>
      'Der Server ist ausgelastet oder hat Probleme. Versuche es in einer Minute erneut.';

  @override
  String get importErrorEmptyResponse =>
      'Die URL hat eine leere Antwort geliefert. Prüfe, ob der Link auf die Daten verweist, die du importieren möchtest, und versuche es erneut.';

  @override
  String get importErrorCallersBoxEmptyInput =>
      'Gib eine Caller\'s Box-Tanz-URL oder -ID zum Importieren ein.';

  @override
  String get importErrorCallersBoxInvalidUrl =>
      'Das sieht nicht wie eine Caller\'s Box-Tanz-URL oder eine numerische ID aus.';

  @override
  String get importErrorCallersBoxMissingId =>
      'Dieser Caller\'s Box-URL fehlt eine Tanz-ID (…dance.php?id=N).';

  @override
  String get importErrorCallersBoxUnsupportedHost =>
      'Dieser Link ist kein unterstützter Caller\'s-Box-Link. Füge einen Link von ibiblio.org oder www.ibiblio.org unter /contradance/thecallersbox/ ein oder gib die numerische ID des Tanzes ein.';

  @override
  String get importErrorCallersBoxEmptySearch =>
      'Gib einen Titel oder Figuren nach Phrase ein, um The Caller\'s Box zu durchsuchen.';

  @override
  String importErrorSearchTimeout(int seconds) {
    return 'Die Suche hat nach $seconds s das Zeitlimit überschritten. Überprüfe deine Verbindung, dann versuche es erneut.';
  }

  @override
  String get importErrorCallersBoxUnreachable =>
      'The Caller\'s Box konnte nicht erreicht werden. Überprüfe deine Verbindung, dann versuche es erneut.';

  @override
  String importErrorCallersBoxTimeout(int seconds) {
    return 'The Caller\'s Box hat nicht innerhalb von $seconds s geantwortet. Überprüfe deine Verbindung, dann versuche es erneut.';
  }

  @override
  String importErrorCallersBoxHttpStatus(int status) {
    return 'The Caller\'s Box hat eine unerwartete Antwort gesendet (Code $status). Versuche es in einer Minute erneut.';
  }

  @override
  String get importErrorCallersBoxHttpNotFound =>
      'The Caller\'s Box hat keinen Tanz mit dieser ID. Überprüfe die Nummer oder den Link und versuche es erneut.';

  @override
  String get importErrorCallersBoxHttpBusy =>
      'The Caller\'s Box ist gerade ausgelastet. Versuche es in einer Minute erneut.';

  @override
  String get importErrorCallersBoxEmptyPage =>
      'The Caller\'s Box gab eine leere Seite zurück. Versuche es in einer Minute erneut.';

  @override
  String get importErrorCallersBoxNoDance =>
      'The Caller\'s Box hat keinen importierbaren Tanz geliefert. Überprüfe die ID oder den Link und versuche es erneut.';

  @override
  String get importErrorCallersBoxImportFailed =>
      'Der Caller\'s Box-Tanz konnte nicht importiert werden.';

  @override
  String get importErrorContraDbEmptyTitle =>
      'Gib einen Titel oder Autor ein, um ContraDB zu durchsuchen.';

  @override
  String get importErrorContraDbUnsupportedFigure =>
      'ContraDB-Figurensuchen verwenden einen vollständigen Bewegungsnamen, z. B. „box circulate“.';

  @override
  String get importErrorContraDbUnsupportedAdvanced =>
      'ContraDB kann nur erweiterte Suchen ausführen, die aus Gruppen „Alle von“, „Beliebige von“ und „Keine von“ mit „Hat Figur“- und „Sequenz (dann)“-Bedingungen bestehen. Entferne Tags, Figurabschnitte, Bewegungen ohne genaue Entsprechung in ContraDB und andere Bedingungen, um ContraDB zu durchsuchen.';

  @override
  String get importErrorContraDbEmptyDanceInput =>
      'Gib eine ContraDB-Tanz-URL oder -ID zum Importieren ein.';

  @override
  String get importErrorContraDbInvalidDanceUrl =>
      'Das sieht nicht wie eine ContraDB-Tanz-URL oder eine numerische ID aus.';

  @override
  String get importErrorContraDbMissingDanceId =>
      'Dieser ContraDB-URL fehlt eine Tanz-ID (…/dances/N).';

  @override
  String get importErrorContraDbEmptyProgramInput =>
      'Gib eine ContraDB-Programm-URL oder -ID zum Importieren ein.';

  @override
  String get importErrorContraDbInvalidProgramUrl =>
      'Das sieht nicht wie eine ContraDB-Programm-URL oder eine numerische ID aus.';

  @override
  String get importErrorContraDbMissingProgramId =>
      'Dieser ContraDB-URL fehlt eine Programm-ID (…/programs/N).';

  @override
  String get importErrorContraDbInvalidProgramLink =>
      'Das sieht nicht wie ein ContraDB-Programm-Link aus.';

  @override
  String get importErrorContraDbUnsupportedHost =>
      'Dieser Link stammt nicht von einem unterstützten ContraDB-Host. Füge einen Link von contradb.com oder www.contradb.com ein oder gib die numerische ID des Tanzes oder Programms ein.';

  @override
  String get importErrorContraDbUnreachable =>
      'ContraDB konnte nicht erreicht werden. Überprüfe deine Verbindung, dann versuche es erneut.';

  @override
  String importErrorContraDbTimeout(int seconds) {
    return 'ContraDB hat nicht innerhalb von $seconds s geantwortet. Überprüfe deine Verbindung, dann versuche es erneut.';
  }

  @override
  String importErrorContraDbHttpStatus(int status) {
    return 'ContraDB hat eine unerwartete Antwort gesendet (Code $status). Versuche es in einer Minute erneut.';
  }

  @override
  String get importErrorContraDbHttpNotFound =>
      'ContraDB hat keinen Tanz mit dieser ID. Überprüfe die Nummer oder den Link und versuche es erneut.';

  @override
  String get importErrorContraDbHttpBusy =>
      'ContraDB ist gerade ausgelastet. Versuche es in einer Minute erneut.';

  @override
  String get importErrorContraDbEmptyResponse =>
      'ContraDB gab eine leere Antwort zurück. Versuche es in einer Minute erneut.';

  @override
  String get importErrorContraDbNoDance =>
      'ContraDB hat keinen importierbaren Tanz geliefert. Überprüfe die ID oder den Link und versuche es erneut.';

  @override
  String get importErrorContraDbImportFailed =>
      'Der ContraDB-Tanz konnte nicht importiert werden.';

  @override
  String get importIssueGeneric =>
      'Dieser Eintrag wurde mit einem Hinweis importiert.';

  @override
  String get importIssueProgramEmptySlot =>
      'Ein leerer Programm-Slot wurde übersprungen.';

  @override
  String get importIssueProgramDeletedDance =>
      'Ein Programm verwies auf einen Tanz, der in Caller\'s Companion gelöscht wurde; der Slot wurde weggelassen.';

  @override
  String get importIssueProgramUnresolvedDance =>
      'Ein Programm verwies auf einen Tanz, der nicht importiert wurde; der Slot wurde als Text-Platzhalter beibehalten.';

  @override
  String get importIssueProgramUnresolvedVenue =>
      'Ein Programm verwies auf einen Veranstaltungsort, der nicht importiert wurde; das Programm wurde ohne Veranstaltungsort-Verknüpfung beibehalten.';

  @override
  String get importIssueArchiveReadError =>
      'Ein Eintrag in der geteilten Datei konnte nicht gelesen werden und wurde übersprungen.';

  @override
  String get importIssueArchiveReadWarning =>
      'Beim Dekodieren der geteilten Datei wurde eine Warnung gemeldet.';

  @override
  String get importIssueArchiveNewerSchema =>
      'Dies wurde mit einer neueren Version von Caller\'s Compendium erstellt. Aktualisiere die App vor dem Import, sonst fehlen möglicherweise einige Details.';

  @override
  String importIssueArchiveEntriesUnreadable(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Einträge konnten nicht gelesen werden und werden nicht importiert.',
      one: '1 Eintrag konnte nicht gelesen werden und wird nicht importiert.',
    );
    return '$_temp0';
  }

  @override
  String importIssueArchiveCustomFieldKeyConflict(String label, String key) {
    return 'Dein benutzerdefiniertes Feld „$label“ hat in dieser Datei einen anderen Typ oder andere Auswahlwerte, daher kommen die Werte der Datei dafür stattdessen in das Feld mit dem Schlüssel „$key“, das angelegt wird, falls du es noch nicht hast. Dein Feld bleibt unverändert.';
  }

  @override
  String get importIssueArchiveCustomFieldKeyConflictGeneric =>
      'Ein benutzerdefiniertes Feld in dieser Datei konnte seinen Schlüssel nicht verwenden, weil er bereits belegt ist, daher kommen seine Werte stattdessen in ein Feld mit einem nummerierten Schlüssel.';

  @override
  String get importIssueUsrFileTruncated =>
      'Diese Datei wirkt unvollständig – nur ein Teil konnte gelesen werden. Kopiere sie erneut vom Original und importiere sie noch einmal.';

  @override
  String get importIssueUsrFiguresFromDanceRows =>
      'Die Figuren konnten aus dieser Datei nicht gelesen werden, daher kommen Tänze möglicherweise ohne Figuren an. Prüfe die Originaldatei oder exportiere sie erneut aus Caller\'s Companion.';

  @override
  String get importIssueUsrPhraseGroupsOrphaned =>
      'Einige Figuren konnten keinem Tanz zugeordnet werden und wurden weggelassen. Prüfe, ob deine Tänze vollständig angekommen sind, oder kopiere die Datei erneut vom Original.';

  @override
  String get importIssueUsrLinesDropped =>
      'Einige sehr lange Figurenzeilen wurden weggelassen. Der Rest jedes Tanzes wurde importiert.';

  @override
  String get importIssueUsrSetsSkipped =>
      'Programme konnten aus dieser Datei nicht vollständig gelesen werden, daher fehlen möglicherweise einige oder sie kommen ohne ihre Tänze an. Prüfe sie nach dem Import.';

  @override
  String get importIssueUsrRelatedRowsSkipped =>
      'Einige Verknüpfungen zu verwandten Tänzen in dieser Datei waren ungültig und wurden übersprungen.';

  @override
  String get importIssueUsrTermsSkipped =>
      'Einige Glossarbegriffe dieser Datei waren zu lang zum Speichern oder ließen sich nicht lesen und wurden ausgelassen.';

  @override
  String get importIssueDirectionUnmapped =>
      'Eine Becket-Richtung wurde nicht erkannt; Standard ist im Uhrzeigersinn.';

  @override
  String get importIssueBecketAssumedClockwise =>
      'Eine Becket-Formation nannte keine Drehrichtung; als im Uhrzeigersinn (CW) gelesen.';

  @override
  String get importIssueCsvValueKeptInNotes =>
      'Ein Wert passte nicht in sein Feld; er wurde in den Calling-Notizen behalten.';

  @override
  String importIssueCsvValueKeptInNotesColumn(int column) {
    return 'Der Wert in Spalte $column passte nicht in sein Feld; er wurde in den Calling-Notizen behalten.';
  }

  @override
  String get importIssueFormationUnclassified =>
      'Eine Formation konnte nicht erkannt werden; als Detail bei „Sonstige“ beibehalten.';

  @override
  String get importIssuePhraseStructureUnreadable =>
      'Eine Phrasierungsstruktur konnte nicht gelesen werden; es wurde eine Standardstruktur verwendet.';

  @override
  String get importIssueProgressionUnmapped =>
      'Eine Progression wurde nicht erkannt; als „Sonstige“ erfasst.';

  @override
  String get importIssueMetadataOnlyStub =>
      'Nur die Angaben zum Tanz waren verfügbar (keine Figuren), daher wurde er ohne Figuren importiert.';

  @override
  String importIssueDateAssumedMdy(String field) {
    return 'Ein mehrdeutiges Datum ($field) wurde als Monat/Tag (US-Reihenfolge) gelesen; prüfe es, falls die Quelle die Tag-zuerst-Reihenfolge verwendet hat.';
  }

  @override
  String importIssueDateReducedPrecision(int year, String field) {
    return 'Aus dem Datum ($field) konnte nur das Jahr $year gelesen werden; es war kein Monat oder Tag vorhanden.';
  }

  @override
  String get importIssueMissingTitle =>
      'Der Tanz hatte keinen Titel; ein Platzhaltertitel wurde verwendet. Bearbeite ihn vor dem Übernehmen.';

  @override
  String get importIssueProgramUnparsedDate =>
      'Ein Veranstaltungsdatum konnte nicht gelesen werden; nicht gesetzt.';

  @override
  String get importIssueRatingOutOfRange =>
      'Eine Bewertung lag außerhalb der Skala 1–5; nicht bewertet.';

  @override
  String get importIssueUnmappedFormation =>
      'Eine Formation wurde nicht erkannt; als Freitext-Detail beibehalten.';

  @override
  String get importIssueUnmappedLevel =>
      'Ein Niveau wurde nicht erkannt; nicht angegeben.';

  @override
  String importIssueNewLevel(String level) {
    return 'Das Niveau „$level“ wird zu deinen Schwierigkeitsgraden hinzugefügt.';
  }

  @override
  String get importIssueUnmappedProgression =>
      'Eine Progression wurde nicht erkannt; Standard ist einfach.';

  @override
  String get importIssueBarsMeterUnstated =>
      'Dieser Tanz zählt in Takten, nennt aber keine Taktart, daher wurde jeder Takt als 2 Schläge gezählt. Prüfe die Zählungen.';

  @override
  String get importIssueBarsMeterMixed =>
      'Dieser Tanz zählt in Takten, nennt aber Taktarten mit unterschiedlicher Taktlänge, daher wurde jeder Takt als 2 Schläge gezählt. Prüfe die Zählungen.';

  @override
  String get importIssueUnmappedType =>
      'Ein Tanztyp wurde nicht erkannt; als Contra importiert und in den Notizen erhalten.';

  @override
  String get importIssueDanceOrganiserFormUndecided =>
      'Der Stil sagt nicht, ob es ein Contra, ein englischer Tanz oder ein Square ist. Der Tanz wird als Contra importiert, Stil und Format stehen in den Notizen; ändere den Typ beim Bearbeiten.';

  @override
  String get importIssueDanceOrganiserInstructionsIncomplete =>
      'Die Anleitung konnte nicht vollständig gelesen werden; was gelesen wurde, bleibt erhalten.';

  @override
  String get importIssueDanceOrganiserProgrammeIncomplete =>
      'Einige Veranstaltungsprogramme waren zu lang, um vollständig gelesen zu werden; was gelesen wurde, bleibt erhalten.';

  @override
  String get importIssueDanceOrganiserEventsSkipped =>
      'Die Datei enthält mehr Veranstaltungen, als auf einmal importiert werden können; der Rest wurde ausgelassen.';

  @override
  String get importIssueDanceOrganiserEventsUnreadable =>
      'Die Veranstaltungen in dieser Datei konnten nicht gelesen werden, daher können nur ihre Tänze importiert werden.';

  @override
  String importIssueUnparsedDate(String field) {
    return 'Das Datum ($field) konnte nicht gelesen werden; nicht gesetzt.';
  }

  @override
  String get importIssueCcUserFieldKeyAdjusted =>
      'Der Schlüssel eines Caller\'s-Companion-Felds wurde angepasst, damit er gültig und eindeutig ist; sein Name bleibt erhalten.';

  @override
  String get importIssueCcUserFieldLabelMissing =>
      'Ein Caller\'s-Companion-Feld hatte keinen Namen, daher wurde ein allgemeiner Name vergeben.';

  @override
  String get importIssueUnparsedRating =>
      'Eine Bewertung konnte nicht gelesen werden; nicht bewertet.';

  @override
  String get importIssueFiguresUnreadable =>
      'Die Figuren konnten nicht gelesen werden; es wurden keine Figuren importiert.';

  @override
  String get importIssueBeatsUnreadable =>
      'Eine Schlagzahl konnte nicht gelesen werden; 0 verwendet.';

  @override
  String get importIssueNoFiguresTable =>
      'Die Seite hatte keine Figuren, daher wurde der Tanz ohne Figuren importiert.';

  @override
  String get importIssueMoveFallback =>
      'Eine Figur konnte keiner bekannten Bewegung zugeordnet werden; als nicht erkannte Figur importiert.';

  @override
  String importIssueMoveFallbackAt(int position) {
    return 'Figur $position konnte keiner bekannten Bewegung zugeordnet werden; als nicht erkannte Figur importiert.';
  }

  @override
  String get importIssueParamUnmapped =>
      'Eine Einstellung einer Figur konnte nicht zugeordnet werden, daher wurde der Standardwert verwendet.';

  @override
  String importIssueParamValueUnmapped(String param) {
    return 'Die Einstellung $param konnte nicht umgewandelt werden, daher wurde der Standardwert verwendet.';
  }

  @override
  String importIssueParamCountUnmapped(int provided, int mapped) {
    return 'Eine Figur hatte $provided Einstellungen, aber nur $mapped konnten zugeordnet werden; die überzähligen wurden ignoriert.';
  }

  @override
  String get importIssueRelatedDanceUnresolved =>
      'Eine Verknüpfung zu einem verwandten Tanz verwies auf einen Tanz, der nicht importiert wurde; die Verknüpfung wurde übersprungen.';

  @override
  String get importIssueDuplicateExternalIdInBatch =>
      'Die Quelle führte diesen Tanz in einem Import zweimal auf; die wiederholte Kopie wurde ausgelassen.';

  @override
  String get importDateFieldComposed => 'komponiert';

  @override
  String get importDateFieldRevised => 'überarbeitet';

  @override
  String get importRecordErrorDiscover =>
      'Dieser Datensatz konnte nicht gefunden werden.';

  @override
  String get importRecordErrorEmptyFile =>
      'Diese Datei bzw. dieser Text ist leer. Wähle eine Datei mit Inhalt oder füge den Text erneut ein.';

  @override
  String get importRecordErrorNotJson =>
      'Das ist kein gültiges JSON. Wähle die .json-Datei, die die Quelle exportiert hat, oder füge ihr JSON erneut ein.';

  @override
  String get importRecordErrorNotCompendiumArchive =>
      'Das ist keine Freigabedatei. Wähle eine .json- oder .ccshare-Datei, die aus dieser App exportiert wurde.';

  @override
  String get importRecordErrorNotCallersBoxDance =>
      'Das ist kein Caller\'s-Box-Tanz. Prüfe, ob du einen Tanz aus The Caller\'s Box kopiert hast, und versuche es erneut.';

  @override
  String get importRecordErrorNotContraDbDance =>
      'Das ist kein ContraDB-Tanz. Prüfe, ob du eine Tanzseite aus ContraDB kopiert hast, und versuche es erneut.';

  @override
  String get importRecordErrorNotUsrDatabase =>
      'Das ist keine Caller\'s-Companion-Datendatei (.USR). Suche in Caller\'s Companion die .USR-Datei im zugehörigen Datenordner.';

  @override
  String get importRecordErrorNotAccessDatabase =>
      'Das ist keine Dance-Organiser-Datenbank. Wähle DanceOrg.mdb aus dem Dance-Organiser-Ordner.';

  @override
  String get importRecordErrorEncryptedDatabase =>
      'Diese Datenbank ist verschlüsselt, und Caller\'s Compendium kann keine verschlüsselte Datenbank lesen.';

  @override
  String get importRecordErrorNotDanceOrganiserDatabase =>
      'Diese Datenbank enthält keine Dance-Organiser-Tänze. Wähle DanceOrg.mdb aus dem Dance-Organiser-Ordner.';

  @override
  String get importRecordErrorFileTooLarge =>
      'Diese Datei ist zu groß für den Import. Wähle eine kleinere Datei oder teile sie in mehrere Teile auf.';

  @override
  String get importRecordErrorNoDanceAtId =>
      'Dort wurde kein Tanz gefunden. Prüfe die ID bzw. den Link des Caller\'s-Box-Tanzes und versuche es erneut.';

  @override
  String get importRecordErrorFetch =>
      'Dieser Datensatz konnte nicht abgerufen werden.';

  @override
  String get importRecordErrorParse =>
      'Dieser Datensatz konnte nicht gelesen werden.';

  @override
  String get importRecordErrorDedupe =>
      'Dieser Datensatz konnte nicht verarbeitet werden.';

  @override
  String get importRecordErrorCommit =>
      'Dieser Datensatz konnte nicht gespeichert werden.';

  @override
  String get importReviewUsrSubtitle =>
      'Wähle die Caller\'s Companion .USR-Datei aus, um deren Tänze und Programmverlauf zu migrieren. Deiner Bibliothek wird nichts hinzugefügt, bis du alles geprüft und bestätigt hast.';

  @override
  String get importReviewChooseUsr => '.USR-Datei auswählen…';

  @override
  String get importDanceOrganiserHint =>
      'Wähle deine Dance-Organiser-Datenbank DanceOrg.mdb aus, um ihre Tänze und Veranstaltungen zu übernehmen. Die Datenbank enthält neben deinen Tänzen auch das Repertoire von Colin Hume. Anfangs sind keine Tänze ausgewählt. Wähle die Tänze bei der Prüfung aus. Vorhandene Veranstaltungen sind ausgewählt; entferne das Häkchen, wenn du sie schon importiert hast. Deiner Bibliothek wird nichts hinzugefügt, bis du bestätigst.';

  @override
  String get importDanceOrganiserPickFile => 'DanceOrg.mdb auswählen …';

  @override
  String get importDanceOrganiserFiltersTitle => 'Tänze auswählen';

  @override
  String get importDanceOrganiserFiltersHint =>
      'Noch ist nichts ausgewählt. Lege einen dieser Filter fest und wähle die passenden Tänze aus, oder wähle unten einzelne Tänze.';

  @override
  String get importDanceOrganiserFilterHasInstructions =>
      'Nur Tänze mit Anleitung';

  @override
  String get importDanceOrganiserFilterMinCalled => 'Mindestens so oft gecallt';

  @override
  String get importDanceOrganiserFilterMinCalledHelp =>
      'Wie oft gecallt, nach der Zählung von Dance Organiser';

  @override
  String get importDanceOrganiserFilterFormat => 'Format';

  @override
  String get importDanceOrganiserFilterStyle => 'Stil';

  @override
  String get importDanceOrganiserFilterAny => 'Alle';

  @override
  String get importDanceOrganiserSelectMatching => 'Passende Tänze auswählen';

  @override
  String get importDanceOrganiserSelectNone => 'Keine auswählen';

  @override
  String importDanceOrganiserSelectedCount(int selected, int total) {
    return '$selected von $total ausgewählt';
  }

  @override
  String get importDanceOrganiserEventsTitle => 'Veranstaltungen';

  @override
  String importDanceOrganiserEventsImport(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Die $count Veranstaltungen als Programme übernehmen',
      one: 'Die 1 Veranstaltung als Programm übernehmen',
    );
    return '$_temp0';
  }

  @override
  String importDanceOrganiserEventsSummary(int performed, int drafts) {
    return 'Bereits stattgefunden, als aufgeführt markiert: $performed. Noch bevorstehend, als Entwürfe: $drafts.';
  }

  @override
  String importDanceOrganiserVenuesNew(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count neue Veranstaltungsorte: $names',
      one: 'Neuer Veranstaltungsort: $names',
    );
    return '$_temp0';
  }

  @override
  String importDanceOrganiserVenuesMatched(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vorhandene Veranstaltungsorte: $names',
      one: 'Vorhandener Veranstaltungsort: $names',
    );
    return '$_temp0';
  }

  @override
  String get importDanceOrganiserVenuesAsText =>
      'Veranstaltungsorte als Einträge sind ausgeschaltet, daher behält jedes Programm seinen Ort als Text, und Kontakte der Orte werden nicht übernommen.';

  @override
  String get importDanceOrganiserEventsNotes =>
      'Notizen zu diesen Veranstaltungen sowie Zeit- oder Honorarangaben, die sich nicht als solche lesen lassen, werden zu Programmnotizen, die mit deinen Geräten synchronisiert werden und in Setlisten und Dateien erscheinen können, die du teilst.';

  @override
  String get importDanceOrganiserEventTimeLabel => 'Zeit';

  @override
  String get importDanceOrganiserEventFeeLabel => 'Honorar';

  @override
  String get importDanceOrganiserEventUntitled =>
      'Dance-Organiser-Veranstaltung';

  @override
  String importReviewChosenFileKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'share': 'Caller\'s-Compendium-Freigabedatei',
      'json': 'JSON-Datei',
      'usr': 'Caller\'s-Companion-Datei',
      'mdb': 'Dance-Organiser-Datenbank',
      'csv': 'Tabelle (CSV)',
      'text': 'Text- oder Markdown-Datei',
      'other': 'Datei',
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
      other: '$dances Tänze',
      one: '1 Tanz',
    );
    return '$_temp0';
  }

  @override
  String importReviewChosenFileDancesAndPrograms(int dances, int programs) {
    String _temp0 = intl.Intl.pluralLogic(
      dances,
      locale: localeName,
      other: '$dances Tänze',
      one: '1 Tanz',
    );
    String _temp1 = intl.Intl.pluralLogic(
      programs,
      locale: localeName,
      other: '$programs Programme',
      one: '1 Programm',
    );
    return '$_temp0, $_temp1';
  }

  @override
  String get importReviewChosenFileClear => 'Entfernen';

  @override
  String get importReviewGenericSubtitle =>
      'Wähle eine Datei aus, füge deren Inhalt ein oder rufe sie von einer URL ab. Deiner Sammlung wird nichts hinzugefügt, bis du überprüfst und bestätigst.';

  @override
  String get importReviewChooseFile => 'Datei auswählen…';

  @override
  String get importReviewUrlLabel => 'Tanz-URL oder -ID';

  @override
  String get importReviewUrlLabelGeneric => 'Von URL importieren';

  @override
  String get importReviewUrlHint =>
      'https://www.ibiblio.org/contradance/thecallersbox/dance.php?id=1  · oder · 1';

  @override
  String get importReviewUrlHintGeneric => 'https://…';

  @override
  String get importReviewFetch => 'Abrufen';

  @override
  String get importReviewPasteJson => 'Oder JSON einfügen';

  @override
  String get importReviewReviewButton => 'Import prüfen';

  @override
  String importReviewWillImport(int importable, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      importable,
      locale: localeName,
      other: '$importable Tänze',
      one: '1 Tanz',
    );
    return 'Wird importiert: $_temp0 (von $total)';
  }

  @override
  String importReviewWillImportPrograms(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Programme',
      one: '1 Programm',
    );
    return 'Zu importierende Programme: $_temp0';
  }

  @override
  String get importReviewCouldNotRead => 'Import konnte nicht gelesen werden';

  @override
  String get importReviewPlanFailedBody =>
      'Dieser Import konnte nicht gelesen werden. Es wurde nichts hinzugefügt. Versuche es erneut; falls das weiterhin passiert, ist die Datei möglicherweise beschädigt.';

  @override
  String get importReviewNoDancesTitle => 'Keine Tänze gefunden';

  @override
  String get importReviewNoDancesBody =>
      'Die Datei enthielt keine Tänze zum Importieren.';

  @override
  String get importReviewTryAnother => 'Andere Datei versuchen';

  @override
  String get importReviewImported => 'Importiert';

  @override
  String get importReviewImportAndEdit => 'Importieren und bearbeiten';

  @override
  String importReviewStructured(int structured, int total) {
    return '$structured/$total strukturiert';
  }

  @override
  String get importReviewCustom => 'Nicht erkannt';

  @override
  String get importReviewNoFigures => 'Keine Figuren';

  @override
  String get importReviewOptionNewDance => 'Neuer Tanz';

  @override
  String get importReviewBulkSetAllLabel =>
      'Alle übereinstimmenden Tänze festlegen auf:';

  @override
  String get importReviewBulkReimport => 'Neu importieren';

  @override
  String get importReviewBulkSkip => 'Überspringen';

  @override
  String get importReviewBulkSkipAmbiguous =>
      'Alle möglichen Übereinstimmungen überspringen';

  @override
  String get importReviewOptionSkip => 'Überspringen';

  @override
  String importReviewOptionReimport(String title) {
    return 'Auf „$title“ neu importieren';
  }

  @override
  String get importReviewReimportTitleAndCredit =>
      'Auch Titel und Autorenangabe aktualisieren';

  @override
  String importReviewReimportTitleAndCreditHint(String title) {
    return 'Übernimmt Titel und Autorenangabe aus dieser Datei für „$title“. Deine Bewertung, Tags, Notizen und Links bleiben, wie sie sind.';
  }

  @override
  String importReviewLeaveOutPassage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Diese $count Figuren',
      one: 'Diese Figur',
    );
    return '$_temp0 nicht mitzählen';
  }

  @override
  String importReviewLeaveOutPassageHint(String heading, String label) {
    return '„$heading“ verwendet $label noch einmal. Ankreuzen, wenn es anstelle von Figuren darüber getanzt wird, etwa als anderer Schluss. Wenn der Tanz damit weitergeht, nicht ankreuzen.';
  }

  @override
  String importReviewPassagesNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Tänze haben Figuren, die vielleicht nicht mitzählen. Ohne Häkchen beim jeweiligen Tanz zählen sie mit.',
      one:
          '1 Tanz hat Figuren, die vielleicht nicht mitzählen. Ohne Häkchen beim Tanz zählen sie mit.',
    );
    return '$_temp0';
  }

  @override
  String get importReviewOptionDuplicate =>
      'Als neuen (doppelten) Tanz importieren';

  @override
  String get importReviewPossibleMatch =>
      'Mögliche Übereinstimmung – wähle, wie importiert werden soll:';

  @override
  String get importReviewPossibleTitleMatch =>
      'Möglicherweise ein Tanz, den du bereits unter einem anderen Titel hast – wähle, wie importiert werden soll:';

  @override
  String get importReviewUncheckedTitle => 'Konnte nicht auf Duplikate prüfen';

  @override
  String importReviewCandidateFigures(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Figuren',
      one: '1 Figur',
    );
    return '$_temp0';
  }

  @override
  String get importReviewCompareChoose =>
      'Wähle unten einen deiner Tänze, um ihn mit diesem zu vergleichen.';

  @override
  String get importReviewCandidatesIndistinguishable =>
      'Einige Tänze in deiner Sammlung sehen genau gleich aus, daher wird hier keiner davon zum Ersetzen oder Verknüpfen angeboten. Du kannst diesen trotzdem als neuen Tanz importieren oder überspringen.';

  @override
  String importReviewOptionPossibleTitle(String title) {
    return 'Derselbe Tanz unter anderem Titel – „$title“ durch diese Version ersetzen';
  }

  @override
  String importReviewOptionLink(String title, int percent) {
    return 'Derselbe Tanz – „$title“ durch diese Version ersetzen ($percent % Übereinstimmung)';
  }

  @override
  String importReviewOverwriteWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vorhandene Tänze werden überschrieben',
      one: '1 vorhandener Tanz wird überschrieben',
    );
    return '$_temp0';
  }

  @override
  String importReviewReimportWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Neu importieren ersetzt Figuren, Formation und Progression von $count vorhandenen Tänzen und kann ihre Tanzform ändern. Ihre Bewertungen, Tags und Notizen bleiben.',
      one:
          'Neu importieren ersetzt Figuren, Formation und Progression von 1 vorhandenen Tanz und kann seine Tanzform ändern. Seine Bewertung, Tags und Notizen bleiben.',
    );
    return '$_temp0';
  }

  @override
  String importReviewReimportTitleWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Bei $count davon werden auch Titel und Autorenangabe aus der Datei übernommen.',
      one:
          'Bei 1 davon werden auch Titel und Autorenangabe aus der Datei übernommen.',
    );
    return '$_temp0';
  }

  @override
  String importReviewReimportRemovesWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count davon erhalten eine andere Tanzform und verlieren ihren Barnes-Verweis, ihre Markierung „Beginnt improper“, ihr Tempo oder ihre Schläge pro Takt, wie ihre Zeilen angeben.',
      one:
          '1 davon erhält eine andere Tanzform und verliert seinen Barnes-Verweis, seine Markierung „Beginnt improper“, sein Tempo oder seine Schläge pro Takt, wie seine Zeile angibt.',
    );
    return '$_temp0';
  }

  @override
  String importReviewWarningPrefix(String message) {
    return 'Warnung: $message';
  }

  @override
  String get importReviewComplete => 'Import abgeschlossen';

  @override
  String sharedImportSoftCapWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Dieser Import enthält $count Einträge – mehr als für eine normale Freigabe erwartet.',
      one:
          'Dieser Import enthält 1 Eintrag – mehr als für eine normale Freigabe erwartet.',
    );
    return '$_temp0';
  }

  @override
  String sharedImportFileContents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Einträge',
      one: '1 Eintrag',
    );
    return 'In dieser Datei · $_temp0';
  }

  @override
  String sharedImportChoreographerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Autoren',
      one: '1 Autor',
    );
    return '$_temp0';
  }

  @override
  String sharedImportDeletedTagCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gelöschte Tags',
      one: '1 gelöschtes Tag',
    );
    return '$_temp0';
  }

  @override
  String importReviewSkippedDances(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tänze übersprungen',
      one: '1 Tanz übersprungen',
    );
    return '$_temp0';
  }

  @override
  String get sharedImportSaving => 'Die geteilte Sammlung wird gespeichert…';

  @override
  String sharedImportProgramsOnly(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Diese Freigabe enthält $count Programme und keine Tänze.',
      one: 'Diese Freigabe enthält 1 Programm und keine Tänze.',
    );
    return '$_temp0';
  }

  @override
  String importReviewSummaryCreated(int count) {
    return 'Erstellt: $count';
  }

  @override
  String importReviewSummaryReimported(int count) {
    return 'Neu importiert: $count';
  }

  @override
  String importReviewSummaryLinked(int count) {
    return 'Verknüpft: $count';
  }

  @override
  String importReviewSummaryDuplicated(int count) {
    return 'Dupliziert: $count';
  }

  @override
  String importReviewSummaryVariation(int count) {
    return 'Als Variante importiert: $count';
  }

  @override
  String importReviewSummarySkipped(int count) {
    return 'Übersprungen: $count';
  }

  @override
  String importReviewSummaryUnreadable(int count) {
    return 'Nicht lesbar: $count';
  }

  @override
  String importReviewSummaryPrograms(int count) {
    return 'Programme: $count';
  }

  @override
  String importReviewSummaryFigures(int count) {
    return 'Figuren in deinem Glossar hinzugefügt oder aktualisiert: $count';
  }

  @override
  String importReviewProgramsUpdated(int count) {
    return '$count aktualisiert (neu importiert)';
  }

  @override
  String importReviewProgramNotes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Programmhinweise:',
      one: '$count Programmhinweis:',
    );
    return '$_temp0';
  }

  @override
  String importReviewNotes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Hinweise:',
      one: '1 Hinweis:',
    );
    return '$_temp0';
  }

  @override
  String importReviewRecordsFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Einträge konnten nicht importiert werden:',
      one: '$count Eintrag konnte nicht importiert werden:',
    );
    return '$_temp0';
  }

  @override
  String importReviewDancesUnreadableProgramsRemain(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Tänze konnten nicht gelesen werden; die Programme können trotzdem importiert werden:',
      one:
          '$count Tanz konnte nicht gelesen werden; die Programme können trotzdem importiert werden:',
    );
    return '$_temp0';
  }

  @override
  String importReviewUsrProgramsOnly(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Diese Datei enthält $count Programme und keine Tänze zum Importieren.',
      one: 'Diese Datei enthält 1 Programm und keine Tänze zum Importieren.',
    );
    return '$_temp0';
  }

  @override
  String importReviewBatchErrors(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Einträge konnten nicht gelesen werden (der Rest kann noch importiert werden):',
      one:
          '$count Eintrag konnte nicht gelesen werden (der Rest kann noch importiert werden):',
    );
    return '$_temp0';
  }

  @override
  String get importReviewUntitledProgram => 'Unbenanntes Programm';

  @override
  String get importReviewUndoWithPrograms =>
      'Rückgängig (entfernt die importierten Tänze und Programme)';

  @override
  String get importReviewUndone => 'Import rückgängig gemacht.';

  @override
  String get importReviewEditError =>
      'Dieser Tanz konnte nicht zum Bearbeiten importiert werden. Versuche es erneut.';

  @override
  String get importUsrEnglishTitle => 'Sind das English Country Dances?';

  @override
  String get importUsrEnglishBody =>
      'Caller\'s Companion führt English Country Dances oft als Contra. Enthält diese Datei englische Tänze, werden sie mit englischen Figuren, Formationen und Taktzählungen gelesen, und ein als Square geführter Tanz wird zu einem englischen Tanz in einem Square-Set.';

  @override
  String get importUsrEnglishNo => 'Nein, nach Typ lesen';

  @override
  String get importUsrEnglishYes => 'Ja, englische Tänze';

  @override
  String get importReviewEditOverwriteTitle =>
      'Vorhandenen Tanz jetzt ersetzen?';

  @override
  String importReviewEditOverwriteBody(String title) {
    return 'Beim Importieren zum Bearbeiten wird „$title“ in deiner Sammlung sofort ersetzt. „Rückgängig“ für den gesamten Import stellt ihn nicht wieder her.';
  }

  @override
  String get importReviewEditOverwriteConfirm => 'Ersetzen';

  @override
  String get importReviewEditReimportTitle =>
      'Jetzt auf den vorhandenen Tanz neu importieren?';

  @override
  String importReviewEditReimportBody(String title) {
    return 'Beim Importieren zum Bearbeiten werden Figuren, Formation und Progression von „$title“ in deiner Sammlung sofort ersetzt, und seine Tanzform kann sich ändern. „Rückgängig“ für den gesamten Import stellt nichts davon wieder her.';
  }

  @override
  String importReviewEditReimportTitleAndCreditBody(String title) {
    return 'Beim Importieren zum Bearbeiten werden Figuren, Formation, Progression, Titel und Autorenangabe von „$title“ in deiner Sammlung sofort ersetzt, und seine Tanzform kann sich ändern. „Rückgängig“ für den gesamten Import stellt nichts davon wieder her.';
  }

  @override
  String get importReviewImportError =>
      'Der Import konnte nicht abgeschlossen werden. Versuche es erneut.';

  @override
  String get importFileNotText =>
      'Die Datei konnte nicht gelesen werden: Sie ist weder eine Freigabedatei noch Text, den die App lesen kann. Wenn eine andere App sie als Text gespeichert hat, speichere sie dort erneut als UTF-8 und versuche es noch einmal.';

  @override
  String get importFileUnreadable =>
      'Die Datei konnte nicht geöffnet werden. Vielleicht verwendet eine andere App sie gerade, oder sie liegt auf einem Laufwerk, das nicht verbunden ist.';

  @override
  String importReviewVariationTitle(String title) {
    return 'Variante von „$title“?';
  }

  @override
  String importReviewVariationBody(String title) {
    return 'Titel und Autor dieses Tanzes stimmen mit „$title“ überein, aber die Figuren unterscheiden sich. Sieh dir an, wie sie sich unterscheiden, und entscheide dann, wie er importiert werden soll.';
  }

  @override
  String importReviewOptionVariation(String title) {
    return 'Als Variante von „$title“ importieren';
  }

  @override
  String importReviewOptionSameDance(String title) {
    return 'Derselbe Tanz – „$title“ durch diese Version ersetzen';
  }

  @override
  String importReviewOptionLinkBack(String title) {
    return 'Auch mit „$title“ als verwandtem Tanz zurückverknüpfen';
  }

  @override
  String get importReviewVariationAdded => 'Hinzugefügt';

  @override
  String get importReviewVariationRemoved => 'Entfernt';

  @override
  String get importReviewVariationShowNote => 'Notiz zeigen';

  @override
  String get importReviewVariationHideNote => 'Notiz ausblenden';

  @override
  String importReviewVariationNote(String note) {
    return 'Notiz: $note';
  }

  @override
  String importReviewVariationMoreDifferences(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weitere Unterschiede nicht angezeigt',
      one: '1 weiterer Unterschied nicht angezeigt',
    );
    return '$_temp0';
  }

  @override
  String get danceEditorDetailsSection => 'Details';

  @override
  String get danceEditorTitleRequiredLabel => 'Titel';

  @override
  String get danceEditorTitleRequired => 'Titel ist erforderlich';

  @override
  String get danceEditorAuthorsLabel => 'Autoren';

  @override
  String get danceEditorFormLabel => 'Typ';

  @override
  String get danceEditorFormationLabel => 'Formation';

  @override
  String get danceEditorFormationDetailLabel => 'Formationsdetail (optional)';

  @override
  String get danceEditorPhraseStructureLabel => 'Phrasierungsstruktur';

  @override
  String get danceEditorPhraseStructureHint =>
      'Leer = Standard A1 A2 B1 B2; sonst z. B. 6*8*2';

  @override
  String get danceEditorPhrasesNameThem => 'Phrasen benennen';

  @override
  String get danceEditorPhrasesTitle => 'Phrasen';

  @override
  String get danceEditorPhrasesHelp =>
      'Benenne jeden Teil der Melodie mit A, B oder C, gib seine Takte und die Schläge pro Takt an und wähle, ob er einmal oder zweimal gespielt wird. Eine zweimal gespielte Phrase heißt A1 und A2.';

  @override
  String get danceEditorPhrasesAdd => 'Phrase hinzufügen';

  @override
  String danceEditorPhrasesInvalid(int maxBars, int maxBeats) {
    return 'Gib jeder Phrase 1 bis $maxBars Takte und 1 bis $maxBeats Schläge pro Takt. Bis dahin behält der Tanz seine letzten gültigen Phrasen, und Speichern speichert diese.';
  }

  @override
  String danceEditorPhraseBarsLabel(String name) {
    return 'Takte in $name';
  }

  @override
  String danceEditorPhraseBarsRange(int max) {
    return '1 bis $max';
  }

  @override
  String danceEditorPhraseBeatsPerBarLabel(String name) {
    return 'Schläge pro Takt in $name';
  }

  @override
  String danceEditorPhraseBeatsPerBarRange(int max) {
    return '1 bis $max';
  }

  @override
  String get danceEditorPhraseNameLabel => 'Name der Phrase';

  @override
  String danceEditorPhrasePlaysLabel(String name) {
    return 'Wie oft $name gespielt wird';
  }

  @override
  String get danceEditorPhrasePlaysOnce => 'Einmal';

  @override
  String get danceEditorPhrasePlaysTwice => 'Zweimal';

  @override
  String danceEditorPhraseRemove(String name) {
    return 'Phrase $name entfernen';
  }

  @override
  String get danceEditorPhraseRowsHelp =>
      'Jede Zeile ist eine Folge gleicher Phrasen: wie viele es sind, die Takte in jeder und die Schläge in einem Takt. Die Phrasierungsstruktur darunter ändert sich mit den Zeilen.';

  @override
  String get danceEditorPhraseRowsPhrasesLabel => 'Phrasen';

  @override
  String get danceEditorPhraseRowsBarsLabel => 'Takte pro Phrase';

  @override
  String get danceEditorPhraseRowsBeatsLabel => 'Schläge pro Takt';

  @override
  String danceEditorPhraseRowsRange(int max) {
    return '1 bis $max';
  }

  @override
  String get danceEditorPhraseRowsAdd => 'Zeile hinzufügen';

  @override
  String danceEditorPhraseRowsRemove(int number) {
    return 'Zeile $number entfernen';
  }

  @override
  String danceEditorPhraseRowsRow(int number) {
    return 'Zeile $number';
  }

  @override
  String danceEditorPhraseRowsInvalid(int max) {
    return 'Gib in jedes Feld eine ganze Zahl von 1 bis $max ein, in einer Struktur, die nicht zu lang ist. Bis dahin bleibt die letzte gültige Phrasierungsstruktur erhalten.';
  }

  @override
  String danceEditorPhraseRowsSummary(String labels, int beats) {
    String _temp0 = intl.Intl.pluralLogic(
      beats,
      locale: localeName,
      other: '$beats Schläge',
      one: '1 Schlag',
    );
    return '$labels · $_temp0';
  }

  @override
  String get danceEditorPhraseRowsDisabledNote =>
      'Diese Zeilen zeigen die letzte gültige Phrasierungsstruktur. Korrigiere die Phrasierungsstruktur darunter, um sie wieder zu bearbeiten.';

  @override
  String get danceEditorFiguresSection => 'Figuren';

  @override
  String get danceEditorFiguresHelp =>
      'Gib eine Bewegung ein und wähle sie aus den Vorschlägen, oder gib eine ganze Zeile ein (z. B. „neighbor balance & swing“) und drücke die Eingabetaste. Eine in die Bewegung einer bestehenden Figur eingegebene Zeile ersetzt diese Figur. Text, den die App nicht lesen kann, wird eine nicht erkannte Figur.';

  @override
  String get danceEditorNotesSection => 'Notizen';

  @override
  String get danceEditorCallingNotesLabel => 'Calling-Notizen';

  @override
  String get danceEditorHookLabel => 'Hook';

  @override
  String get danceEditorHookHint => 'Einzeiliges „Warum diesen Tanz callen“';

  @override
  String get danceEditorHookHelper =>
      'Warum du diesen Tanz callen würdest, in einer Zeile. Das kann auf Calling-Karten und in dem erscheinen, was du teilst.';

  @override
  String get danceEditorWalkthroughLabel => 'Ablauf';

  @override
  String get danceEditorWalkthroughHelper =>
      'Schritt-für-Schritt-Beschreibung des Tanzes und seiner Übergänge';

  @override
  String get danceEditorAddWalkthroughStep => 'Ablaufschritt hinzufügen';

  @override
  String get danceEditorWalkthroughStepLabel => 'Ablaufschritt (optional)';

  @override
  String danceEditorWalkthroughStepHelper(String managerPath) {
    return 'Gib einen Schritt ein und verlasse das Feld, um eine wiederverwendbare Vorgabe für passende Figuren zu speichern – auch ohne diesen Tanz zu speichern. Verwalte Vorgaben unter $managerPath.';
  }

  @override
  String danceEditorWalkthroughStepDefaultHelper(String managerPath) {
    return 'Passende Figuren verwenden deine wiederverwendbare Vorgabe. Wenn du sie änderst, wirst du beim Verlassen des Felds gefragt, ob du die Vorgabe aktualisieren oder die Änderung nur für diesen Tanz behalten möchtest. Verwalte Vorgaben unter $managerPath.';
  }

  @override
  String danceEditorWalkthroughStepOverrideHelper(String managerPath) {
    return 'Dieser Text weicht von deiner wiederverwendbaren Vorgabe ab. Beim Verlassen des Felds wirst du gefragt, ob du die Vorgabe aktualisieren oder die Änderung nur für diesen Tanz behalten möchtest. Beim Schließen des Dialogs bleibt sie lokal. Verwalte Vorgaben unter $managerPath.';
  }

  @override
  String get danceEditorWalkthroughStepLocalHelper =>
      'Dieser Schritt gehört nur zu diesem Tanz; beim Verlassen des Felds wird keine wiederverwendbare Vorgabe gespeichert.';

  @override
  String get danceEditorAddWordingOverride =>
      'Wortlaut für diesen Tanz anpassen';

  @override
  String get danceEditorGroupTitleLabel => 'Gruppentitel (optional)';

  @override
  String get danceEditorGroupTitleHelper =>
      'Ein Name für die ganze Gruppe, etwa Flutterwheel. Er steht vor den Figuren der Gruppe, gefolgt von einem Gedankenstrich.';

  @override
  String get danceEditorWordingOverrideLabel =>
      'Figurenwortlaut für diesen Tanz';

  @override
  String get danceEditorWordingOverrideHelper =>
      'Ersetzt die gerenderte Zeile für diese Figur in diesem Tanz. Die kanonische Figur bleibt durchsuchbar.';

  @override
  String get danceEditorResetWordingOverride => 'Standardwortlaut verwenden';

  @override
  String danceEditorWordingOverridePreview(Object text) {
    return 'Vorschau: $text';
  }

  @override
  String get danceEditorSnippetDivergenceTitle =>
      'Gespeicherten Ausschnitt aktualisieren?';

  @override
  String get danceEditorSnippetDivergenceBody =>
      'Dieser Text weicht von dem für diese Figur gespeicherten Ablauf-Ausschnitt ab. Neuen Text überall verwenden oder nur in diesem Tanz?';

  @override
  String get danceEditorSnippetUseEverywhere => 'Überall verwenden';

  @override
  String get danceEditorSnippetJustThisDance => 'Nur dieser Tanz';

  @override
  String get danceEditorFillWalkthroughFromSnippets =>
      'Aus Ausschnitten füllen';

  @override
  String get danceEditorFillWalkthroughReplaceTitle => 'Ablauf ersetzen?';

  @override
  String get danceEditorFillWalkthroughReplaceBody =>
      'Dies ersetzt den aktuellen Ablauf durch einen aus deinen Figur-Ausschnitten zusammengesetzten Text.';

  @override
  String get danceEditorFillWalkthroughReplaceConfirm => 'Ersetzen';

  @override
  String get danceEditorFillWalkthroughEmpty =>
      'Keine dieser Figuren hat bisher einen gespeicherten Ablauf-Ausschnitt.';

  @override
  String get settingsWalkthroughSnippetsTitle => 'Ablauf-Ausschnitte';

  @override
  String get settingsWalkthroughSnippetsSubtitle =>
      'Deine gespeicherten Schrittbeschreibungen pro Figur';

  @override
  String get settingsWalkthroughSnippetsHeader =>
      'Gespeicherte Ablauf-Ausschnitte';

  @override
  String get settingsWalkthroughSnippetsDescription =>
      'Diese Schrittbeschreibungen pro Figur füllen Abläufe vor, wenn du einen Tanz bearbeitest. Eine hier zu bearbeiten aktualisiert den überall verwendeten Standard.';

  @override
  String get settingsWalkthroughSnippetsEmptyTitle =>
      'Noch keine gespeicherten Ausschnitte';

  @override
  String get settingsWalkthroughSnippetsEmptyBody =>
      'Füge Beschreibungen für Ablaufschritte hinzu, während du die Figuren eines Tanzes bearbeitest.';

  @override
  String settingsWalkthroughSnippetsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Ausschnitte',
      one: '1 Ausschnitt',
    );
    return '$_temp0';
  }

  @override
  String get settingsWalkthroughSnippetEditTitle => 'Ausschnitt bearbeiten';

  @override
  String get danceEditorSetupTitle => 'Urheber, Formation und Musik';

  @override
  String get danceEditorMoreDetailsTitle => 'Weitere Details';

  @override
  String get danceEditorStatusLabel => 'Status';

  @override
  String get danceEditorMixedLevelSubtitle =>
      'Umfasst die gesamte Schwierigkeitsskala';

  @override
  String get danceEditorMixerSubtitle =>
      'Tanzende wechseln bei jedem Durchgang den Partner';

  @override
  String danceDetailSquareField(String field, String value) {
    return '$field: $value';
  }

  @override
  String get danceEditorSquareKindLabel => 'Art des Squares';

  @override
  String get squareKindMain => 'Hauptteil';

  @override
  String get squareKindBreak => 'Break';

  @override
  String get squareKindPatter => 'Patter';

  @override
  String get danceEditorRepeatOrderLabel => 'Wiederholungsfolge';

  @override
  String get squareRepeatOrderUnstated => 'Nicht angegeben';

  @override
  String get squareRepeatOrderHeadsHeadsSidesSides =>
      'Zweimal Heads, dann zweimal Sides';

  @override
  String get squareRepeatOrderHeadsSidesHeadsSides =>
      'Heads und Sides abwechselnd';

  @override
  String get squareRepeatOrderAllFour => 'Viermal, alle aktiv';

  @override
  String get squareRepeatOrderOther => 'Sonstige';

  @override
  String get danceEditorRepeatOrderOtherLabel =>
      'Wiederholungsfolge in eigenen Worten';

  @override
  String get danceEditorNewPartnerLabel => 'Neuer Partner';

  @override
  String get squareNewPartnerUnstated => 'Nicht angegeben';

  @override
  String get squareNewPartnerNone => 'Partner bleiben gleich';

  @override
  String get squareNewPartnerCorner => 'Corner';

  @override
  String squareNewPartnerRightHand(String role) {
    return '$role rechts';
  }

  @override
  String get squareNewPartnerOpposite => 'Opposite';

  @override
  String get squareNewPartnerOther => 'Sonstige';

  @override
  String get danceEditorNewPartnerOtherLabel =>
      'Neuer Partner in eigenen Worten';

  @override
  String get danceEditorSingingLabel => 'Singing Call';

  @override
  String get danceEditorSingingSubtitle => 'Das Lied gehört unter Melodien';

  @override
  String get danceEditorFreeFormLabel => 'Freie Form';

  @override
  String get danceEditorFreeFormSubtitle =>
      'Folgt keiner Phrasierung: keine Phrasenbezeichnungen und keine Phrasenprüfung';

  @override
  String get danceEditorImproperLabel => 'Beginnt improper';

  @override
  String get danceEditorImproperSubtitle =>
      'Ausgeschaltet lassen für einen Tanz, der proper beginnt.';

  @override
  String get danceEditorSetTitle => 'Mehr zum Set';

  @override
  String get danceEditorSetNotStated => 'Nicht angegeben';

  @override
  String get danceEditorSetSize => 'Größe des Sets';

  @override
  String get danceEditorSetSizeMany => 'Beliebig viele';

  @override
  String get danceEditorSetUnit => 'Getanzt in';

  @override
  String get danceEditorSetUnitCouples => 'Paare';

  @override
  String get danceEditorSetUnitTrios => 'Trios';

  @override
  String get danceEditorSetUnitPeople => 'Einzelne Tanzende';

  @override
  String get danceEditorMinorSet => 'Paare in einem Minor Set';

  @override
  String get danceEditorMinorSetNone => 'Keine Minor Sets';

  @override
  String get danceEditorBecket => 'Becket';

  @override
  String get danceEditorBecketNone => 'Kein Becket';

  @override
  String get danceEditorBecketClockwise => 'Im Uhrzeigersinn';

  @override
  String get danceEditorBecketCounterclockwise => 'Gegen den Uhrzeigersinn';

  @override
  String get danceEditorBecketDirectionNotStated => 'Richtung nicht angegeben';

  @override
  String get danceEditorImproperCouples => 'Paare, die improper beginnen';

  @override
  String get danceEditorImproperCouplesNotStated =>
      'Der Tanz beginnt improper, aber es ist nicht angegeben, welche Paare.';

  @override
  String danceEditorCouplesBeyondSet(int count, String couples) {
    return 'Nicht in einem Set mit $count: $couples.';
  }

  @override
  String get danceEditorFinishingOrder => 'Endreihenfolge';

  @override
  String get danceEditorFinishingOrderHelper =>
      'Die Nummern der Paare von oben im Set nach einem Durchgang.';

  @override
  String get danceEditorFinishingOrderInvalid =>
      'Verwende die Nummer jedes Paars einmal, ab 1, z. B. 3142.';

  @override
  String get danceEditorComposedLabel => 'Komponiert';

  @override
  String get danceEditorComposedHelper =>
      'Wann der Tanz komponiert wurde (Jahr, bei Bedarf auch Monat/Tag)';

  @override
  String get danceEditorInterpretedByLabel => 'Interpretiert von';

  @override
  String get danceEditorInterpretedOnLabel => 'Interpretiert';

  @override
  String get danceEditorInterpretedOnHelper =>
      'Wann der Tanz interpretiert wurde (Jahr, bei Bedarf auch Monat/Tag)';

  @override
  String get danceEditorRevisedLabel => 'Überarbeitet';

  @override
  String get danceEditorRevisedHelper =>
      'Wann der Tanz zuletzt vom Autor überarbeitet wurde';

  @override
  String get danceEditorTagsLabel => 'Tags';

  @override
  String get danceEditorTunesLabel => 'Melodien';

  @override
  String get danceEditorLinksLabel => 'Links';

  @override
  String get danceEditorPublishedSourcesLabel => 'Veröffentlichte Quellen';

  @override
  String get danceEditorRelatedDancesLabel => 'Verwandte Tänze';

  @override
  String get danceEditorCustomFieldsLabel => 'Benutzerdefinierte Felder';

  @override
  String get danceEditorRatingLabel => 'Bewertung';

  @override
  String get danceEditorRatingUnrated => 'nicht bewertet';

  @override
  String danceEditorRatingValue(int rating, int max) {
    return '$rating von $max Sternen';
  }

  @override
  String danceEditorSetRatingTooltip(int rating, int max) {
    return 'Bewertung auf $rating von $max Sternen setzen';
  }

  @override
  String get danceEditorClearRating => 'Bewertung löschen';

  @override
  String get danceEditorLevelLabel => 'Niveau';

  @override
  String get danceEditorLevelUnspecified => 'Nicht angegeben';

  @override
  String get danceEditorYearLabel => 'Jahr';

  @override
  String get danceEditorYearHint => 'z. B. 1989';

  @override
  String get danceEditorYearRangeError => '1–9999';

  @override
  String get danceEditorMonthLabel => 'Monat';

  @override
  String get danceEditorDayLabel => 'Tag';

  @override
  String get danceEditorMonthJan => 'Jan.';

  @override
  String get danceEditorMonthFeb => 'Feb.';

  @override
  String get danceEditorMonthMar => 'Mär.';

  @override
  String get danceEditorMonthApr => 'Apr.';

  @override
  String get danceEditorMonthMay => 'Mai';

  @override
  String get danceEditorMonthJun => 'Jun.';

  @override
  String get danceEditorMonthJul => 'Jul.';

  @override
  String get danceEditorMonthAug => 'Aug.';

  @override
  String get danceEditorMonthSep => 'Sep.';

  @override
  String get danceEditorMonthOct => 'Okt.';

  @override
  String get danceEditorMonthNov => 'Nov.';

  @override
  String get danceEditorMonthDec => 'Dez.';

  @override
  String get monthFullJanuary => 'Januar';

  @override
  String get monthFullFebruary => 'Februar';

  @override
  String get monthFullMarch => 'März';

  @override
  String get monthFullApril => 'April';

  @override
  String get monthFullMay => 'Mai';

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
  String get monthFullDecember => 'Dezember';

  @override
  String get danceEditorAddTuneHint => 'Vorgeschlagene Melodie hinzufügen…';

  @override
  String get danceEditorAddTuneTooltip => 'Melodie hinzufügen';

  @override
  String get danceEditorWarningsTitle => 'Warnungen';

  @override
  String validationPhraseBeatMismatch(int actual, int expected) {
    return 'Die Figuren ergeben insgesamt $actual Schläge; die Phrasierungsstruktur erwartet $expected.';
  }

  @override
  String validationSequenceExceedsPhrase(int position, int actual, int limit) {
    return 'Eine Sequenz in Figur $position hat $actual Schläge und ist länger als ihre Phrase ($limit Schläge).';
  }

  @override
  String validationSequenceSpanMismatch(
    int position,
    int actual,
    int expected,
  ) {
    return 'Die Schritte der Sequenz in Figur $position dauern $actual Schläge; die Sequenz dauert $expected.';
  }

  @override
  String validationPhraseCountMismatch(String actual, String expected) {
    return 'Die Figuren ergeben insgesamt $actual; die Phrasierungsstruktur erwartet $expected.';
  }

  @override
  String validationSequenceExceedsPhraseCount(
    int position,
    String actual,
    String limit,
  ) {
    return 'Eine Sequenz in Figur $position dauert $actual und ist länger als ihre Phrase ($limit).';
  }

  @override
  String validationSequenceSpanNoRoomCount(
    int position,
    String actual,
    String expected,
  ) {
    return 'Die Schritte mit Zeitangabe in der Sequenz in Figur $position dauern $actual, sodass von der Länge der Sequenz ($expected) für die übrigen nichts bleibt.';
  }

  @override
  String validationSequenceSpanMismatchCount(
    int position,
    String actual,
    String expected,
  ) {
    return 'Die Schritte der Sequenz in Figur $position dauern $actual; die Sequenz dauert $expected.';
  }

  @override
  String validationSequenceSpanNoRoom(int position, int actual, int expected) {
    return 'Die Schritte mit Zeitangabe in der Sequenz in Figur $position dauern $actual Schläge, sodass von ihren $expected für die übrigen nichts bleibt.';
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
      other: '$count Figuren stammen',
      one: '1 Figur stammt',
    );
    return 'Dies ist ein Tanz der Art $danceForm, aber $_temp0 aus $figureForm, und $danceForm hat für jede eine eigene Figur. Sie bleiben, wie sie sind.';
  }

  @override
  String validationFigureCrossesPhrase(int position, String label) {
    return 'Figur $position reicht über das Ende von $label hinaus. In einem Square Dance sollten die Calls jeder Phrase sie genau füllen.';
  }

  @override
  String validationIncompleteFigure(int position) {
    return 'Figur $position ist nicht vollständig, daher lässt Speichern sie weg.';
  }

  @override
  String get validationPhraseInvalid =>
      'Diese Phrasierungsstruktur ist ungültig.';

  @override
  String get validationPhraseNamedEnglishOnly =>
      'Phrasennamen (A:, B:, C:) gibt es nur für englische Tänze.';

  @override
  String validationOrphanedAlt(int position) {
    return 'Die Alternative an Position $position hat keinen vorangehenden Haupt-Slot.';
  }

  @override
  String validationOrphanedAltNamed(int position, String text) {
    return 'Die Alternative an Position $position („$text“) hat keinen vorangehenden Haupt-Slot.';
  }

  @override
  String validationEmptySubstitution(String term) {
    return 'Die Ersetzung für „$term“ ist leer.';
  }

  @override
  String validationDialectCollision(
    String source,
    String existing,
    String substitution,
  ) {
    return '„$source“ und „$existing“ werden beide auf „$substitution“ abgebildet – die Umkehrung wäre mehrdeutig.';
  }

  @override
  String get validationGeneric => 'Dieser Eintrag hat ein Validierungsproblem.';

  @override
  String danceEditorDiscouragedTermSemantic(String term) {
    return 'Unerwünschter Begriff: $term';
  }

  @override
  String danceEditorDiscouragedTermText(String term) {
    return 'Unerwünscht: $term';
  }

  @override
  String get danceEditorLinkKindSource => 'Quelle';

  @override
  String get danceEditorLinkKindVideo => 'Video';

  @override
  String get danceEditorLinkKindOther => 'Sonstige';

  @override
  String get danceEditorUrlLabel => 'URL';

  @override
  String get danceEditorLabelOptional => 'Bezeichnung (optional)';

  @override
  String get danceEditorRemoveLinkTooltip => 'Link entfernen';

  @override
  String get danceEditorAddLink => 'Link hinzufügen';

  @override
  String get danceEditorMissingDance => '(fehlender Tanz)';

  @override
  String get danceEditorNoteOptionalLabel => 'Notiz (optional)';

  @override
  String get danceEditorRemoveRelatedDanceTooltip =>
      'Verwandten Tanz entfernen';

  @override
  String get danceEditorAddRelatedDance => 'Verwandten Tanz hinzufügen';

  @override
  String get danceEditorRelatedDanceLabel => 'Verwandter Tanz';

  @override
  String get danceEditorRelatedDanceUnresolved =>
      'Wähle einen Tanz aus der Liste oder entferne diese Zeile';

  @override
  String get danceEditorRelatedDanceUnresolvedBanner =>
      'Verwandte Tänze: In einer Zeile ist kein Tanz gewählt. Wähle einen aus der Liste oder entferne die Zeile.';

  @override
  String danceEditorCustomNumberInvalidNamed(String field) {
    return '$field: Gib eine Zahl ein';
  }

  @override
  String get danceEditorTypeToSearchHint => 'Zum Suchen eingeben…';

  @override
  String get danceEditorTransitiveGroup =>
      'In Gruppe verwandter Tänze aufnehmen';

  @override
  String get danceEditorTransitiveGroupHint =>
      'Alle Tänze in dieser Gruppe werden miteinander verknüpft.';

  @override
  String danceEditorEditItemTooltip(String item) {
    return '$item bearbeiten';
  }

  @override
  String get danceEditorTypeToAddOrCreateHint =>
      'Zum Hinzufügen oder Erstellen eingeben…';

  @override
  String get danceEditorChooseHint => 'Auswählen…';

  @override
  String danceEditorCreateQuotedName(String name) {
    return '„$name“ erstellen';
  }

  @override
  String get danceEditorUnknownSource => '(unbekannte Quelle)';

  @override
  String get danceEditorPageOptionalLabel => 'Seite (optional)';

  @override
  String get danceEditorNumberOptionalLabel => 'Nummer (optional)';

  @override
  String get danceEditorCiteSourceHint =>
      'Quelle zitieren: Zum Hinzufügen oder Erstellen eingeben…';

  @override
  String get danceEditorSaveError =>
      'Der Tanz konnte nicht gespeichert werden. Deine Änderungen sind noch da. Versuche es erneut.';

  @override
  String danceEditorChoreographerDuplicate(String name) {
    return 'Ein Autor namens „$name“ existiert bereits. Der Name wurde nicht geändert.';
  }

  @override
  String danceEditorChoreographerCreateDuplicate(String name) {
    return 'Ein Autor namens „$name“ existiert bereits. Der neue Autor wurde nicht erstellt – wähle stattdessen den vorhandenen aus.';
  }

  @override
  String get danceEditorFallbackDanceTitle => 'Tanz';

  @override
  String get danceEditorUnsavedDraftTitle => 'Nicht gespeicherter Entwurf';

  @override
  String get danceEditorUnsavedDraftMessage =>
      'Du hast einen nicht gespeicherten Entwurf für diesen Tanz. Möchtest du ihn wiederherstellen?';

  @override
  String danceEditorUnsavedNewDanceDraftMessage(String title) {
    return 'Du hast einen nicht gespeicherten Entwurf eines anderen neuen Tanzes, „$title“. Möchtest du ihn wiederherstellen, statt einen neuen zu beginnen?';
  }

  @override
  String get danceEditorUnsavedNewDanceDraftUntitledMessage =>
      'Du hast einen nicht gespeicherten Entwurf eines anderen neuen Tanzes, noch ohne Titel. Möchtest du ihn wiederherstellen, statt einen neuen zu beginnen?';

  @override
  String danceEditorUnsavedDraftSavedAt(String when) {
    return 'Entwurf gespeichert: $when.';
  }

  @override
  String get danceEditorUnsavedDraftChangedSince =>
      'Dieser Tanz wurde geändert, seit der Entwurf gespeichert wurde. Wenn du den Entwurf wiederherstellst, werden diese Änderungen ersetzt.';

  @override
  String get danceEditorDiscard => 'Verwerfen';

  @override
  String get danceEditorDraftRollAwayMessage =>
      'Dieser Entwurf wurde gespeichert, bevor Roll-away-Figuren ihre Bedeutung zuverlässig festhielten. Wähle vor dem Wiederherstellen für jede Figur die beabsichtigte Bewegung. Abbrechen bewahrt den Entwurf für später auf.';

  @override
  String danceEditorDraftRollAwayFigure(String path) {
    return 'Roll away bei Figur $path';
  }

  @override
  String get danceEditorRestore => 'Wiederherstellen';

  @override
  String get danceEditorDiscardChangesTitle => 'Änderungen verwerfen?';

  @override
  String get danceEditorDiscardChangesMessage =>
      'Du hast nicht gespeicherte Änderungen an diesem Tanz.';

  @override
  String get danceEditorKeepEditing => 'Weiter bearbeiten';

  @override
  String get danceEditorNewDanceTitle => 'Neuer Tanz';

  @override
  String get danceEditorEditDanceTitle => 'Tanz bearbeiten';

  @override
  String get danceEditorRedoLabel => 'Wiederholen';

  @override
  String get editorDraftNotSaved =>
      'Entwurf nicht gespeichert – deine letzten Änderungen werden noch nicht gesichert';

  @override
  String danceEditorUndoShortcutTooltip(String platform) {
    String _temp0 = intl.Intl.selectLogic(platform, {
      'apple': 'Rückgängig (⌘Z)',
      'other': 'Rückgängig (Strg+Z)',
    });
    return '$_temp0';
  }

  @override
  String danceEditorRedoShortcutTooltip(String platform) {
    String _temp0 = intl.Intl.selectLogic(platform, {
      'apple': 'Wiederholen (⇧⌘Z)',
      'other': 'Wiederholen (Strg+Umschalt+Z)',
    });
    return '$_temp0';
  }

  @override
  String get danceEditorDeleteDanceTooltip => 'Tanz löschen';

  @override
  String get danceEditorLoadError =>
      'Der Tanz konnte nicht geladen werden. Es wurde nichts geändert. Versuche es erneut.';

  @override
  String get danceEditorChoreographerDetailsTitle => 'Details zum Autor';

  @override
  String get danceEditorChoreographerDetailsIntro =>
      'Diese Details werden für alle Tänze geteilt, die diesem Autor zugeschrieben werden. E-Mail, Standort und die Markierung „verstorben“ sind privat: weder in dem enthalten, was du teilst, noch in der Gerätesynchronisierung. Deine eigene Sicherung enthält sie.';

  @override
  String get danceEditorNameRequiredLabel => 'Name';

  @override
  String get danceEditorNameRequired => 'Name ist erforderlich';

  @override
  String get danceEditorWebsiteLabel => 'Website';

  @override
  String get danceEditorEmailPrivateLabel => 'E-Mail (privat)';

  @override
  String get danceEditorLocationPrivateLabel => 'Standort (privat)';

  @override
  String get danceEditorNotesLabel => 'Notizen';

  @override
  String get danceEditorDeceasedLabel => 'Verstorben';

  @override
  String get danceEditorSourceDetailsTitle => 'Quellen-Details';

  @override
  String get danceEditorSourceDetailsIntro =>
      'Diese Details werden für alle Tänze geteilt, die diese Quelle zitieren. Das Bearbeiten hier aktualisiert die Quelle überall, wo sie referenziert wird.';

  @override
  String get danceEditorSourceAuthorEditorLabel => 'Autor / Herausgeber';

  @override
  String get danceEditorEnterWholeNumber => 'Gib eine ganze Zahl ein';

  @override
  String get danceEditorEnterPositiveYear => 'Gib ein positives Jahr ein';

  @override
  String danceEditorAddedFigureChooseMove(int count) {
    return 'Figur $count hinzugefügt. Wähle eine Bewegung.';
  }

  @override
  String danceEditorFigurePastedAnnouncement(int position) {
    return 'Figur an Position $position eingefügt.';
  }

  @override
  String danceEditorFigureMovedAnnouncement(int position, int total) {
    return 'Auf Position $position von $total verschoben.';
  }

  @override
  String danceEditorEditingFigureAnnouncement(int position, String name) {
    return 'Figur $position wird bearbeitet, $name.';
  }

  @override
  String danceEditorCollapsedFigureAnnouncement(int position) {
    return 'Figur $position eingeklappt.';
  }

  @override
  String danceEditorFreeTextFinishedAnnouncement(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Figuren hinzugefügt.',
      one: '1 Figur hinzugefügt.',
    );
    return '$_temp0';
  }

  @override
  String danceEditorFreeTextRowReplacedAnnouncement(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Figur durch $count Figuren ersetzt.',
      one: 'Figur ersetzt.',
    );
    return '$_temp0';
  }

  @override
  String danceEditorDeletedFigureAnnouncement(int position) {
    return 'Figur $position gelöscht. Rückgängig verfügbar.';
  }

  @override
  String danceEditorDuplicatedFigureAnnouncement(int position) {
    return 'Figur $position dupliziert.';
  }

  @override
  String get danceEditorAddFirstFigure => 'Erste Figur hinzufügen';

  @override
  String danceEditorCutBanner(String figure) {
    return '„$figure“ wurde ausgeschnitten – tippe auf Einfügen, um sie zu platzieren.';
  }

  @override
  String get danceEditorPasteBeforeFirstFigure =>
      'Vor der ersten Figur einfügen';

  @override
  String danceEditorPasteAfterFigure(String figure) {
    return 'Nach $figure einfügen';
  }

  @override
  String get danceEditorAddFigure => 'Figur hinzufügen';

  @override
  String get danceEditorAddMeanwhile => 'Meanwhile hinzufügen';

  @override
  String get danceEditorAddModifier => 'Modifier hinzufügen';

  @override
  String get danceEditorAddSequence => 'Sequenz hinzufügen';

  @override
  String get danceEditorAddFiguresFromText => 'Figuren aus Text hinzufügen…';

  @override
  String get figureTextSheetTitle => 'Figuren aus Text hinzufügen';

  @override
  String get figureTextSheetHelp =>
      'Gib eine Figur pro Zeile ein oder füge sie ein, z. B. „(8) neighbor balance & swing“. Zeilen, die die App nicht erkennt, bleiben so erhalten, wie du sie eingegeben hast. Nichts wird gespeichert, bevor du den Tanz speicherst.';

  @override
  String get figureTextSheetHelpDropsLabels =>
      'Gib eine Figur pro Zeile ein oder füge sie ein, z. B. „A1 (8) neighbor balance & swing“. Eine Phrasenbezeichnung wie A1 am Zeilenanfang wird weggelassen. Zeilen, die die App nicht erkennt, bleiben so erhalten, wie du sie eingegeben hast. Nichts wird gespeichert, bevor du den Tanz speicherst.';

  @override
  String get figureTextSheetFieldLabel => 'Figuren, eine pro Zeile';

  @override
  String figureTextSheetSummary(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString Figuren zum Hinzufügen',
      one: '1 Figur zum Hinzufügen',
      zero: 'Noch keine Figuren zum Hinzufügen',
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
      other:
          '$countString Überschriften, Kommentare und Diagramme zum Hinzufügen',
      one: '1 Überschrift, Kommentar oder Diagramm zum Hinzufügen',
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
          '$countString Zeilen werden nicht erkannt. Sie werden als nicht erkannte Figuren mit ihrem Text hinzugefügt, damit du sie korrigieren kannst.',
      one:
          '1 Zeile wird nicht erkannt. Sie wird als nicht erkannte Figur mit ihrem Text hinzugefügt, damit du sie korrigieren kannst.',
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
      other: '$countString Figuren',
      one: '1 Figur',
      zero: 'Keine Figur',
    );
    return '$_temp0';
  }

  @override
  String get figureTextSheetLineUnrecognized =>
      'Nicht erkannt: wird als nicht erkannte Figur hinzugefügt';

  @override
  String get figureTextSheetLineJoinsAbove =>
      'Wird zur Figur darüber hinzugefügt';

  @override
  String figureTextSheetTooLong(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Das sind mehr als $maxString Zeichen, mehr als auf einmal gelesen werden kann. Es wird nichts hinzugefügt. Füge den Text in Teilen hinzu.';
  }

  @override
  String figureTextSheetTooManyLines(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Das sind mehr als $maxString Zeilen, mehr als auf einmal gelesen werden kann. Es wird nichts hinzugefügt. Füge den Text in Teilen hinzu.';
  }

  @override
  String figureTextSheetLineTooLong(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Eine Zeile ist länger als $maxString Zeichen, mehr als als eine Figurenzeile gelesen werden kann. Es wird nichts hinzugefügt. Teile sie in mehrere Zeilen auf.';
  }

  @override
  String get figureTextSheetAdd => 'Figuren hinzufügen';

  @override
  String get figureTextSheetFromImage => 'Aus einem Bild…';

  @override
  String get figureTextSheetTakePhoto => 'Foto aufnehmen';

  @override
  String get figureTextSheetCameraOff =>
      'Der Kamerazugriff ist für Caller\'s Compendium ausgeschaltet. Um ein Foto aufzunehmen, schalte ihn in der App „Einstellungen“ ein.';

  @override
  String get figureTextSheetReadingImage => 'Bild wird gelesen…';

  @override
  String get figureTextSheetImageUnavailable =>
      'Dieses Gerät kann Text in Bildern weder in der Sprache der App noch auf Englisch lesen.';

  @override
  String get figureTextSheetImageEnglishOnly =>
      'Dieses Gerät liest Bilder auf Englisch, nicht in der Sprache der App.';

  @override
  String figureTextSheetImageTooLarge(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'Dieses Bild ist größer als $limitString MB und wurde deshalb nicht gelesen. Wähle ein kleineres.';
  }

  @override
  String get figureTextSheetImageTooManyPixels =>
      'Dieses Bild hat zu viele Pixel, um gelesen zu werden. Wähle ein kleineres oder schneide es zu.';

  @override
  String get figureTextSheetImageUnreadable =>
      'Diese Datei ist kein Bild, das dieses Gerät öffnen kann.';

  @override
  String get figureTextSheetImageNoText =>
      'In diesem Bild wurde kein Text gefunden.';

  @override
  String get figureTextSheetImageFailed =>
      'Der Text des Bildes konnte nicht gelesen werden.';

  @override
  String get danceEditorPasteAtEndOfFigureList =>
      'Am Ende der Figurenliste einfügen';

  @override
  String get danceEditorPasteHere => 'Hier einfügen';

  @override
  String get danceEditorEmptyFigureName => 'Leere Figur';

  @override
  String get danceEditorCustomFigureName => 'Nicht erkannte Figur';

  @override
  String danceFigureDiagram(String words) {
    return 'Diagramm: $words';
  }

  @override
  String danceLineNamed(String kind, String words) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Überschrift: $words',
      'comment': 'Kommentar: $words',
      'other': 'Diagramm: $words',
    });
    return '$_temp0';
  }

  @override
  String danceLineKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Überschrift',
      'comment': 'Kommentar',
      'other': 'Diagramm',
    });
    return '$_temp0';
  }

  @override
  String get danceEditorAddHeading => 'Überschrift hinzufügen';

  @override
  String get danceEditorAddComment => 'Kommentar hinzufügen';

  @override
  String get danceEditorAddDiagram => 'Diagramm hinzufügen';

  @override
  String get danceEditorMakeHeading => 'In Überschrift umwandeln';

  @override
  String get danceEditorMakeComment => 'In Kommentar umwandeln';

  @override
  String get danceEditorLeaveOutFigure => 'Diese Figur nicht mitzählen';

  @override
  String get danceEditorCountFigure => 'Diese Figur wieder mitzählen';

  @override
  String get danceEditorLeaveOutPassage => 'Figuren darunter nicht mitzählen';

  @override
  String get danceEditorCountPassage => 'Figuren darunter wieder mitzählen';

  @override
  String danceEditorLeftOutAnnouncement(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Figuren werden nicht mitgezählt.',
      one: '1 Figur wird nicht mitgezählt.',
    );
    return '$_temp0';
  }

  @override
  String danceEditorCountedAnnouncement(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Figuren werden wieder mitgezählt.',
      one: '1 Figur wird wieder mitgezählt.',
    );
    return '$_temp0';
  }

  @override
  String get danceEditorNotCounted => 'nicht mitgezählt';

  @override
  String get danceEditorNotCountedSemantic => 'Nicht mitgezählt.';

  @override
  String get danceEditorPhraseLabelField => 'Phrasenbezeichnung';

  @override
  String get danceEditorPhraseLabelHelper =>
      'Nur für eine Bezeichnung, die die App nicht selbst ermittelt, etwa A3 oder Tag. Sonst leer lassen.';

  @override
  String danceEditorMadeLineAnnouncement(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'comment': 'In einen Kommentar umgewandelt.',
      'other': 'In eine Überschrift umgewandelt.',
    });
    return '$_temp0';
  }

  @override
  String danceEditorEmptyLine(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': '(leere Überschrift)',
      'comment': '(leerer Kommentar)',
      'other': '(leeres Diagramm)',
    });
    return '$_temp0';
  }

  @override
  String danceEditorLineHelper(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading':
          'Benennt einen Teil des Tanzes, z. B. „Part 2“. Braucht keine Zeit.',
      'other': 'Eine Bemerkung in einer eigenen Zeile. Braucht keine Zeit.',
    });
    return '$_temp0';
  }

  @override
  String get danceEditorDiagramCaptionLabel => 'Bildunterschrift (optional)';

  @override
  String get danceEditorDiagramPictureLabel => 'Zeichnung';

  @override
  String get danceEditorDiagramPictureHelper =>
      'Alle Zeichen sind gleich breit, sodass du die Tanzenden mit Leerzeichen ausrichten kannst.';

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
      'heading': 'Überschrift: $words',
      'comment': 'Kommentar: $words',
      'other': 'Diagramm: $words',
    });
    String _temp1 = intl.Intl.selectLogic(hasNote, {
      'yes': ', Notiz: $note',
      'other': '',
    });
    return '$_temp0$_temp1. Zeile $position von $total.';
  }

  @override
  String danceEditorAddedLineAnnouncement(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Überschrift hinzugefügt.',
      'comment': 'Kommentar hinzugefügt.',
      'other': 'Diagramm hinzugefügt.',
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
      other:
          '$countString Überschriften, Kommentare und Diagramme hinzugefügt.',
      one: '1 Überschrift, Kommentar oder Diagramm hinzugefügt.',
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
      'heading': 'Überschrift wird bearbeitet',
      'comment': 'Kommentar wird bearbeitet',
      'other': 'Diagramm wird bearbeitet',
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
      'heading': 'Überschrift eingeklappt.',
      'comment': 'Kommentar eingeklappt.',
      'other': 'Diagramm eingeklappt.',
    });
    return '$_temp0';
  }

  @override
  String danceEditorDeletedLineAnnouncement(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Überschrift gelöscht. Rückgängig verfügbar.',
      'comment': 'Kommentar gelöscht. Rückgängig verfügbar.',
      'other': 'Diagramm gelöscht. Rückgängig verfügbar.',
    });
    return '$_temp0';
  }

  @override
  String danceEditorDuplicatedLineAnnouncement(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'heading': 'Überschrift dupliziert.',
      'comment': 'Kommentar dupliziert.',
      'other': 'Diagramm dupliziert.',
    });
    return '$_temp0';
  }

  @override
  String get danceEditorEmptyFigureSummary => '(leer – Bewegung auswählen)';

  @override
  String get danceEditorEmptyFigureSemantic =>
      'leere Figur, Bewegung auswählen';

  @override
  String danceEditorCompoundSummary(String name, String values) {
    return '$name: $values';
  }

  @override
  String danceEditorCompoundSemantic(String summary, String unavailable) {
    String _temp0 = intl.Intl.selectLogic(unavailable, {
      'yes': ', kann nicht erweitert werden',
      'other': '',
    });
    return '$summary, deine Figur$_temp0';
  }

  @override
  String danceEditorCompoundExpandsTo(int count, String timing) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Figuren',
      one: '1 Figur',
    );
    return 'Wird beim Speichern des Tanzes zu $_temp0 ($timing).';
  }

  @override
  String get danceEditorCompoundUnavailable =>
      'Deine Figur kann nicht erweitert werden: Sie wurde gelöscht oder geändert, oder sie akzeptiert diese Werte nicht. Beim Speichern bleiben nur Name, Schläge, Notiz und Progressionsmarkierung erhalten.';

  @override
  String get danceEditorIncompleteFigure =>
      'Nicht vollständig, daher lässt Speichern sie weg.';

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
      'yes': ', Progression',
      'other': '',
    });
    String _temp2 = intl.Intl.selectLogic(hasMove, {
      'yes': ', $timing',
      'other': '',
    });
    String _temp3 = intl.Intl.selectLogic(hasNote, {
      'yes': ', Notiz: $note',
      'other': '',
    });
    return '$main$_temp0$_temp1$_temp2$_temp3. Figur $position von $total.';
  }

  @override
  String get danceEditorActivateToEditHint => 'Aktivieren zum Bearbeiten';

  @override
  String danceEditorDragToReorderFigure(String figure) {
    return '$figure zum Neuordnen ziehen';
  }

  @override
  String danceEditorFigureActionsTooltip(String figure) {
    return 'Aktionen für $figure';
  }

  @override
  String get danceEditorMoveUp => 'Nach oben';

  @override
  String get danceEditorMoveDown => 'Nach unten';

  @override
  String commonMoveItemUp(String name) {
    return '$name nach oben verschieben';
  }

  @override
  String commonMoveItemDown(String name) {
    return '$name nach unten verschieben';
  }

  @override
  String commonMovedItemPosition(String name, int position, int count) {
    return '$name an Position $position von $count verschoben';
  }

  @override
  String get danceEditorFigureCutState => 'Ausgeschnitten';

  @override
  String get danceEditorCut => 'Ausschneiden';

  @override
  String get danceEditorClearProgression => 'Progression löschen';

  @override
  String get danceEditorMarkProgression => 'Progression markieren';

  @override
  String get danceEditorGroupWithNext =>
      'Mit der nächsten Figur als Meanwhile gruppieren';

  @override
  String get danceEditorGroupWithNextAsModifier =>
      'Mit der nächsten Figur als Modifier gruppieren';

  @override
  String get danceEditorGroupWithNextAsSequence =>
      'Mit der nächsten Figur als Sequenz gruppieren';

  @override
  String get danceEditorConvertToMeanwhile => 'In Meanwhile umwandeln';

  @override
  String get danceEditorConvertToModifier => 'In Modifier umwandeln';

  @override
  String get danceEditorConvertToSequence => 'In Sequenz umwandeln';

  @override
  String get danceEditorUngroupMeanwhile => 'Meanwhile auflösen';

  @override
  String get danceEditorUngroupModifier => 'Modifier auflösen';

  @override
  String get danceEditorUngroupSequence => 'Sequenz auflösen';

  @override
  String get danceEditorSequenceOptionLabel => 'Sequenz';

  @override
  String danceEditorSequenceGroupLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sequenz ($count Figuren)',
    );
    return '$_temp0';
  }

  @override
  String danceEditorSequenceGroupSemantic(int count, String timing) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Figuren',
      one: '1 Figur',
    );
    return 'Sequenz-Gruppe, $_temp0 nacheinander, insgesamt $timing.';
  }

  @override
  String danceEditorSequenceTotalBeats(int beats) {
    String _temp0 = intl.Intl.pluralLogic(
      beats,
      locale: localeName,
      other: 'Insgesamt $beats Schläge',
      one: 'Insgesamt 1 Schlag',
    );
    return '$_temp0';
  }

  @override
  String danceEditorSequenceOverPhrase(int beats, int limit) {
    return 'Diese Sequenz hat $beats Schläge und ist länger als ihre Phrase ($limit Schläge).';
  }

  @override
  String danceEditorSequencePhraseFull(int limit) {
    return 'Diese Figuren füllen ihre Phrase ($limit Schläge).';
  }

  @override
  String danceEditorSequenceStepsCapReached(int max) {
    return 'Maximal $max Figuren in einer Sequenz.';
  }

  @override
  String danceEditorSequenceStepLabel(int number) {
    return 'Figur $number';
  }

  @override
  String danceEditorSequenceStepSemantic(int number, int total) {
    return 'Figur $number von $total in der Sequenz.';
  }

  @override
  String get danceEditorAddSequenceStep => 'Nächste Figur hinzufügen';

  @override
  String get danceEditorRemoveSequenceStep => 'Diese Figur entfernen';

  @override
  String danceEditorModifierGroupLabel(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Modifier ($count Figuren)',
    );
    return '$_temp0';
  }

  @override
  String danceEditorModifierGroupSemantic(String timing, num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Figuren',
      one: '1 Figur',
    );
    return 'Modifier-Gruppe, $_temp0, $timing.';
  }

  @override
  String get danceEditorAddModifierChild => 'Modifier hinzufügen';

  @override
  String get danceEditorModifierCoreLabel => 'Kern';

  @override
  String get danceEditorModifierChildLabel => 'Modifier';

  @override
  String get danceEditorModifierCoreSemantic =>
      'Kernfigur in der Modifier-Gruppe.';

  @override
  String danceEditorModifierChildSemantic(int number, int total) {
    return 'Modifier-Figur $number von $total.';
  }

  @override
  String get danceEditorRemoveModifierCore => 'Kernfigur entfernen';

  @override
  String get danceEditorRemoveModifierChild => 'Modifier-Figur entfernen';

  @override
  String danceEditorMeanwhileGroupLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Meanwhile ($count Seiten)',
    );
    return '$_temp0';
  }

  @override
  String danceEditorMeanwhileGroupSemantic(int count, String timing) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gleichzeitige Figuren',
      one: '1 gleichzeitige Figur',
    );
    return 'Meanwhile-Gruppe, $_temp0, gemeinsam $timing.';
  }

  @override
  String danceEditorMeanwhileSideLabel(int number) {
    return 'Seite $number';
  }

  @override
  String danceEditorMeanwhileSideSemantic(int number, int total) {
    return 'Seite $number von $total.';
  }

  @override
  String get danceEditorAddMeanwhileSide => 'Seite hinzufügen';

  @override
  String get danceEditorRemoveMeanwhileSide => 'Diese Seite entfernen';

  @override
  String danceEditorMeanwhileSidesCapReached(int max) {
    return 'Maximal $max gleichzeitige Figuren.';
  }

  @override
  String danceEditorModifierChildrenCapReached(int max) {
    return 'Maximal $max geordnete Modifier-Figuren.';
  }

  @override
  String danceEditorUnrecognizedMoveReadOnly(String move) {
    return 'Nicht erkannte Bewegung „$move“: Diese Version der App kennt sie nicht. Sie wird schreibgeschützt angezeigt, damit ihre Daten erhalten bleiben, und lässt sich wieder normal bearbeiten, sobald die Bewegung bekannt ist. Du kannst sie weiterhin verschieben oder löschen.';
  }

  @override
  String get danceEditorFewerOptions => 'Weniger Optionen';

  @override
  String danceEditorMoreOptions(int count) {
    return 'Mehr Optionen ($count)';
  }

  @override
  String get danceEditorAddNote => 'Notiz hinzufügen';

  @override
  String get danceEditorBoldTooltip => 'Fett (*text*)';

  @override
  String get danceEditorUnderlineTooltip => 'Unterstrichen (_text_)';

  @override
  String get danceEditorCustomFigureTextLabel =>
      'Text der nicht erkannten Figur';

  @override
  String get danceEditorLingoStylingHelper =>
      'Bewegungsnamen werden punktiert unterstrichen, Rollenbegriffe unterstrichen und unerwünschte Begriffe durchgestrichen';

  @override
  String danceCountTimesThrough(String structure, String count, int times) {
    final intl.NumberFormat timesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String timesString = timesNumberFormat.format(times);

    String _temp0 = intl.Intl.pluralLogic(
      times,
      locale: localeName,
      other: '$timesString-mal',
      two: 'zweimal',
      one: 'einmal',
    );
    String _temp1 = intl.Intl.selectLogic(structure, {
      'tune': 'die Melodie',
      'other': 'die Phrasierungsstruktur',
    });
    return '$count, $_temp0 durch $_temp1';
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
      other: '$timesString-mal',
      two: 'zweimal',
      one: 'einmal',
    );
    String _temp1 = intl.Intl.selectLogic(structure, {
      'tune': 'die Melodie',
      'other': 'die Phrasierungsstruktur',
    });
    return '$count, $extra mehr als $_temp0 durch $_temp1';
  }

  @override
  String danceCountUnderOnce(String structure, String count, String missing) {
    String _temp0 = intl.Intl.selectLogic(structure, {
      'tune': 'die Melodie',
      'other': 'die Phrasierungsstruktur',
    });
    return '$count, $missing weniger als einmal durch $_temp0';
  }

  @override
  String danceCountLeftOut(String total, String count) {
    return '$total; $count nicht mitgezählt';
  }

  @override
  String danceEditorBeatTotalFreeForm(int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'Gesamt: $total Schläge',
      one: 'Gesamt: 1 Schlag',
    );
    return '$_temp0';
  }

  @override
  String danceEditorBeatTotal(int total, int expected) {
    return 'Gesamt: $total / $expected Schläge';
  }

  @override
  String danceEditorOverByBeats(int beats) {
    return 'Um $beats Schläge zu lang';
  }

  @override
  String danceEditorUnderByBeats(int beats) {
    return 'Um $beats Schläge zu kurz';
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
      other: 'Takte',
      two: 'Takt',
      one: 'Takt',
    );
    return 'Gesamt: $total / $expected $_temp0';
  }

  @override
  String danceEditorOverByBars(String count) {
    return 'Um $count zu lang';
  }

  @override
  String danceEditorUnderByBars(String count) {
    return 'Um $count zu kurz';
  }

  @override
  String get danceEditorLessTooltip => 'Weniger';

  @override
  String get danceEditorParamNotStated => 'nicht angegeben';

  @override
  String get figureParamFacingStarBackingUp => 'rückwärts';

  @override
  String get figureParamHeyShoulderToStart => 'Schulter zum Start';

  @override
  String get figureParamHeyFirstPass => 'erstes Passieren';

  @override
  String get figureParamHeySecondPass => 'zweites Passieren';

  @override
  String get figureParamHeyUntilMeeting => 'bis zum Treffen';

  @override
  String get figureParamHeyEndsFacing => 'endet mit Blick auf';

  @override
  String figureParamHeyRicochetFirstTime(String dancers) {
    return '$dancers mit Ricochet, 1. Mal';
  }

  @override
  String figureParamHeyRicochetSecondTime(String dancers) {
    return '$dancers mit Ricochet, 2. Mal';
  }

  @override
  String get figureParamHeyRicochetFirstPairFirstTime =>
      'erste Zweiergruppe mit Ricochet, 1. Mal';

  @override
  String get figureParamHeyRicochetFirstPairSecondTime =>
      'erste Zweiergruppe mit Ricochet, 2. Mal';

  @override
  String get figureParamHeyRicochetSecondPairFirstTime =>
      'zweite Zweiergruppe mit Ricochet, 1. Mal';

  @override
  String get figureParamHeyRicochetSecondPairSecondTime =>
      'zweite Zweiergruppe mit Ricochet, 2. Mal';

  @override
  String get figureParamHeyStarts => 'beginnt';

  @override
  String get figureParamHeyDolphin => 'Delfin';

  @override
  String get figureParamHeyPassedFirst => 'wird zuerst passiert';

  @override
  String get figureParamSetAndRight => 'und rechts';

  @override
  String get figureParamSetAndLeft => 'und links';

  @override
  String get figureParamSetBothSides => 'beide Seiten';

  @override
  String get figureParamFormationText => 'Formation oder Tanzende';

  @override
  String get danceEditorParamChooseValue => 'einen Wert wählen';

  @override
  String get danceEditorParamClearTooltip => 'Löschen (nicht angegeben)';

  @override
  String danceEditorIntParamRangeError(int min, int max) {
    return 'Gib eine ganze Zahl von $min bis $max ein';
  }

  @override
  String get danceEditorMoreTooltip => 'Mehr';

  @override
  String danceEditorTurnCount(num count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted Drehungen',
      one: '$formatted Drehung',
    );
    return '$_temp0';
  }

  @override
  String danceEditorFractionAmountValue(String amount) {
    return '$amount×';
  }

  @override
  String get figureParamFractionOther => 'andere Menge';

  @override
  String get figureParamFractionOtherPick => 'andere Menge…';

  @override
  String get commonBack => 'Zurück';

  @override
  String get commonRemove => 'Entfernen';

  @override
  String updateBannerDownloading(String appName, String version) {
    return '$appName $version wird heruntergeladen…';
  }

  @override
  String updateBannerDownloadingPct(String appName, String version, int pct) {
    return '$appName $version wird heruntergeladen… $pct%';
  }

  @override
  String updateBannerVerifying(String appName, String version) {
    return '$appName $version wird verifiziert…';
  }

  @override
  String get updateBannerPreparingInstaller =>
      'Installationsprogramm wird vorbereitet…';

  @override
  String updateBannerCompletedRevealed(String appName, String version) {
    return '$appName $version heruntergeladen und verifiziert – das Installationsprogramm wurde in deinem Dateimanager angezeigt. Führe es aus, um die Aktualisierung abzuschließen.';
  }

  @override
  String updateBannerCompletedManual(String appName, String version) {
    return '$appName $version heruntergeladen – folge dem Installationsprogramm, um die Aktualisierung abzuschließen.';
  }

  @override
  String updateBannerMacosReady(String appName, String version) {
    return '$appName $version kann installiert werden.';
  }

  @override
  String get updateBannerDownloadFailed =>
      'Das Update konnte nicht heruntergeladen werden. Versuche es erneut.';

  @override
  String get updateDownloadFailureDestination =>
      'Es konnte kein Speicherort für den Download des Updates gewählt werden. Versuche es erneut oder nutze „Release ansehen“.';

  @override
  String get updateDownloadFailureDestinationOccupied =>
      'An diesem Ort befindet sich bereits etwas. Wähle einen anderen Namen oder Ordner oder verwende „Release ansehen“.';

  @override
  String get updateDownloadFailureIncomplete =>
      'Der Download konnte nicht abgeschlossen werden, und die unvollständige Datei wurde gelöscht. Versuche es erneut oder nutze „Release ansehen“.';

  @override
  String get updateDownloadFailureRefusedHost =>
      'Der Update-Download wurde abgelehnt, weil er auf einen unerwarteten Speicherort verwies. Verwende „Release ansehen“, um das Update manuell herunterzuladen.';

  @override
  String get updateDownloadFailureUnreachable =>
      'Das Update konnte nicht heruntergeladen werden. Prüfe deine Verbindung und versuche es erneut oder nutze „Release ansehen“.';

  @override
  String get updateDownloadFailureServerError =>
      'Der Update-Server konnte die Datei nicht bereitstellen. Versuche es später erneut oder nutze „Release ansehen“.';

  @override
  String get updateDownloadFailureDiskFull =>
      'Es ist nicht genug freier Speicherplatz vorhanden, um das Update zu speichern. Schaffe Platz und versuche es erneut oder nutze „Release ansehen“.';

  @override
  String get updateDownloadFailureUnwritable =>
      'Das Update konnte nicht gespeichert werden, weil der Download-Ort nicht beschreibbar ist. Prüfe die Berechtigungen und versuche es erneut oder nutze „Release ansehen“.';

  @override
  String get updateDownloadFailureChecksumMismatch =>
      'Das heruntergeladene Update hat die Sicherheitsprüfung nicht bestanden und wurde gelöscht. Versuche es erneut oder verwende „Release ansehen“, um es manuell herunterzuladen.';

  @override
  String get updateDownloadFailureHandoffFailed =>
      'Das Update wurde heruntergeladen und verifiziert, konnte aber nicht automatisch geöffnet werden. Nutze „Release ansehen“, um die Installation abzuschließen.';

  @override
  String get updateDownloadFailureInstallFailed =>
      'Das Update konnte nicht installiert werden. Versuche es erneut oder nutze „Release ansehen“, um es manuell herunterzuladen.';

  @override
  String get startupIntegrityCheckIncomplete =>
      'Die Prüfung deiner Daten konnte diesmal nicht abgeschlossen werden, daher ließen sie sich nicht verifizieren. Falls die Probleme weiterhin bestehen, stelle am besten eine Sicherung wieder her. Technische Details wurden unter Einstellungen ▸ Diagnose gespeichert.';

  @override
  String get startupIntegrityCheckFailed =>
      'Deine Daten haben die Sicherheitsprüfung nicht bestanden und sind möglicherweise beschädigt. Stelle am besten eine Sicherung wieder her.';

  @override
  String get appClosingMessage => 'Wird geschlossen…';

  @override
  String updateBannerAvailable(String appName, String version) {
    return 'Eine neuere Version von $appName ($version) ist verfügbar.';
  }

  @override
  String updateBannerPortable(String appName, String version) {
    return 'Eine neuere Version von $appName ($version) ist verfügbar. Dies ist eine portable Kopie – lade das neue zip oder tar.gz vom Release herunter.';
  }

  @override
  String retirementNoticeUpcoming(String appName, String version, String date) {
    return 'Der Support für diese Version von $appName ($version) endet am $date. Aktualisiere bis dahin auf eine neuere Version.';
  }

  @override
  String retirementNoticePast(String appName, String version, String date) {
    return 'Der Support für diese Version von $appName ($version) endete am $date. Aktualisiere jetzt auf eine neuere Version.';
  }

  @override
  String get retirementBannerGetUpdate => 'Update holen';

  @override
  String get retirementBannerLater => 'Schließen';

  @override
  String installLocationBannerMessage(String appName) {
    return '$appName ist möglicherweise nicht installiert. Die App läuft aus dem heruntergeladenen Disk-Image oder Archiv oder von einem temporären, schreibgeschützten Speicherort, den macOS dafür eingerichtet hat. Beende sie, ziehe sie im Finder in den Ordner „Programme“ oder kopiere sie dorthin und öffne sie dann von dort. Wenn sie sich bereits im Ordner „Programme“ befindet, kannst du diesen Hinweis schließen.';
  }

  @override
  String get installLocationBannerDismiss => 'Schließen';

  @override
  String get settingsUpdatesRetirementTitle => 'Ende des Supports';

  @override
  String get updateBannerViewRelease => 'Release ansehen';

  @override
  String get updateBannerDismiss => 'Schließen';

  @override
  String get updateBannerDownloadInstall => 'Herunterladen & installieren';

  @override
  String get updateBannerUpdateRestart => 'Aktualisieren und neu starten';

  @override
  String get updateMacosReadyTitle => 'Bereit für das Update?';

  @override
  String get updateMacosReadyBody =>
      'Das Update wurde überprüft. „Jetzt aktualisieren“ öffnet das Disk-Image und schließt Caller\'s Compendium, damit du die App im Ordner „Programme“ ersetzen kannst.';

  @override
  String get updateMacosNotNow => 'Nicht jetzt';

  @override
  String get updateMacosUpdateNow => 'Jetzt aktualisieren';

  @override
  String get commandPaletteBarrierLabel => 'Globale Suche';

  @override
  String get commandPaletteSearchHint => 'Tänze und Programme suchen…';

  @override
  String get commandPaletteProgramSubtitle => 'Programm';

  @override
  String get commandPaletteEmptyInitial => 'Noch nichts zum Durchsuchen.';

  @override
  String get commandPaletteNoMatches =>
      'Keine Übereinstimmungen für diese Suche.';

  @override
  String commandPaletteDanceFigureCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Figuren',
      one: '1 Figur',
      zero: 'Keine Figuren',
    );
    return '$_temp0';
  }

  @override
  String get commandPaletteGroupDances => 'Tänze';

  @override
  String get commandPaletteGroupPrograms => 'Programme';

  @override
  String commandPaletteHighlightedResult(String name, int index, int count) {
    return '$name, $index von $count';
  }

  @override
  String commandPaletteResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Ergebnisse',
      one: '1 Ergebnis',
    );
    return '$_temp0';
  }

  @override
  String commandPaletteResultCountCapped(int shown, int total) {
    return '$shown von $total Ergebnissen werden angezeigt';
  }

  @override
  String get collectionPickerSearchLabel => 'Tanz suchen';

  @override
  String collectionPickerFilters(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Filter ($count aktiv)',
      zero: 'Filter',
    );
    return '$_temp0';
  }

  @override
  String collectionPickerByPhrase(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Nach Phrase ($count aktiv)',
      zero: 'Nach Phrase',
    );
    return '$_temp0';
  }

  @override
  String get collectionPickerAdvanced => 'Erweitert';

  @override
  String collectionPickerAddSemantic(String title) {
    return '$title zum Programm hinzufügen';
  }

  @override
  String collectionPickerAddTooltip(String title) {
    return '$title hinzufügen';
  }

  @override
  String collectionPickerAddedTooltip(String title) {
    return '$title hinzugefügt';
  }

  @override
  String collectionPickerReplaceSemantic(String title) {
    return 'Durch $title ersetzen';
  }

  @override
  String collectionPickerReplaceTooltip(String title) {
    return 'Durch $title ersetzen';
  }

  @override
  String collectionPickerInProgramSemantic(String title) {
    return '$title ist bereits im Programm';
  }

  @override
  String collectionPickerInProgramCountSemantic(String title, int count) {
    return '$title ist $count-mal im Programm';
  }

  @override
  String get userGuideTitle => 'Benutzerhandbuch';

  @override
  String userGuideMissing(String label) {
    return 'Der Leitfaden „$label“ ist noch nicht verfügbar.';
  }

  @override
  String get userGuideLoadError =>
      'Das Benutzerhandbuch konnte nicht geladen werden. Versuche es erneut.';

  @override
  String get userGuideOpenOnline => 'Leitfaden online öffnen';

  @override
  String get userGuideEnglishOnly => 'Der Leitfaden ist auf Englisch.';

  @override
  String get userGuideFind => 'In diesem Leitfaden suchen';

  @override
  String get userGuideFindClose => 'Suche schließen';

  @override
  String get userGuideFindHintThisGuide => 'In diesem Leitfaden suchen';

  @override
  String get userGuideFindHintAllGuides => 'Überschrift suchen';

  @override
  String get userGuideFindClear => 'Suche löschen';

  @override
  String get userGuideFindThisGuide => 'Dieser Leitfaden';

  @override
  String get userGuideFindAllGuides => 'Alle Leitfäden';

  @override
  String userGuideFindMatches(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Treffer',
      one: '1 Treffer',
    );
    return '$_temp0';
  }

  @override
  String userGuideFindSections(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Abschnitten',
      one: '1 Abschnitt',
    );
    return '$_temp0';
  }

  @override
  String userGuideFindMatchCount(String matches, String sections) {
    return '$matches in $sections';
  }

  @override
  String get userGuideFindNoMatches => 'Keine Treffer in diesem Leitfaden';

  @override
  String userGuideFindHeadingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Überschriften passen',
      one: '1 Überschrift passt',
    );
    return '$_temp0';
  }

  @override
  String get userGuideFindNoHeadings => 'Keine Überschrift passt';

  @override
  String get userGuideFindSearchText =>
      'Den Text dieses Leitfadens durchsuchen';

  @override
  String userGuideFindOpened(String heading, String guide) {
    return '$heading, $guide';
  }

  @override
  String get shorthandMappingsTitle => 'Figur-Abkürzungen';

  @override
  String get shorthandMappingsIntro =>
      'Abkürzungen ermöglichen es dir, bei der Freitexteingabe ein kurzes Token einzugeben, das zu einer oder mehreren hier eingerichteten Figuren erweitert wird.';

  @override
  String get shorthandMappingsNew => 'Neue Abkürzung';

  @override
  String get shorthandMappingsEmptyTitle => 'Noch keine Abkürzungen';

  @override
  String get shorthandMappingsEmptyBody =>
      'Wähle „Neue Abkürzung“, um eine hinzuzufügen.';

  @override
  String shorthandMappingsLimitReached(int max) {
    return 'Du hast das Limit von $max Abkürzungen erreicht. Lösche eine, um eine weitere hinzuzufügen.';
  }

  @override
  String get shorthandMappingsActionsTooltip => 'Abkürzungs-Aktionen';

  @override
  String get shorthandsCompoundTitle => 'Abkürzungen für deine eigenen Figuren';

  @override
  String get shorthandsUserFigureSyncLabel => 'Abkürzungen für neue Figuren';

  @override
  String get syncSavedSearchLabel => 'Gespeicherte Suche';

  @override
  String get syncWordingLessonLabel => 'Gelernte Figur';

  @override
  String get wordingLessonLine => 'Figurentext';

  @override
  String get wordingLessonOnlyThisLine => 'Nur bei genau dieser Zeile';

  @override
  String get explainLineTitle => 'Regel erstellen';

  @override
  String get explainLineEditTitle => 'Regel bearbeiten';

  @override
  String get explainLineHelp =>
      'Lege die Figur oder die Figuren fest, die diese Zeile beschreibt.';

  @override
  String get explainLineGuessHelp =>
      'Ein vorgeschlagener Treffer ist eingetragen. Korrigiere, was nicht stimmt, und speichere.';

  @override
  String explainLineLeftOpen(String options) {
    return 'In der Zeile nicht angegeben: $options. Prüfe das vor dem Speichern.';
  }

  @override
  String get explainLineNoteOption => 'Notiz';

  @override
  String get explainLineErrorNoFigures => 'Füge mindestens eine Figur hinzu.';

  @override
  String get explainLineErrorIncomplete =>
      'Bei mindestens einer Figur fehlen nötige Angaben. Vervollständige jede Figur und speichere.';

  @override
  String get explainLineErrorSide =>
      'Diese Zeile ist eine Seite eines Meanwhile. Wähle eine Figur oder mehrere ohne Gruppe.';

  @override
  String get explainLineOnlyThisLineHelp =>
      'Zeilen mit ähnlichem Wortlaut werden dieser Figur nicht zugeordnet.';

  @override
  String get explainLineLearnsLine =>
      'Nach dem Speichern liest die App diese Zeile wie oben gezeigt.';

  @override
  String explainLineLearnsPattern(String words) {
    return 'Nach dem Speichern liest die App diese Zeile wie oben gezeigt, und ähnliche ebenso. Diese Wörter können sich ändern: $words.';
  }

  @override
  String explainLineWord(String words) {
    return '„$words“';
  }

  @override
  String get unreadLineNotice => 'Diese Zeile wurde nicht erkannt.';

  @override
  String get unreadLineGuessNotice =>
      'Für diese Zeile gibt es einen möglichen Treffer.';

  @override
  String unreadSideNotice(String line) {
    return '„$line“ wurde nicht erkannt.';
  }

  @override
  String unreadSideGuessNotice(String line) {
    return 'Für „$line“ gibt es einen möglichen Treffer.';
  }

  @override
  String get unreadLineChoose => 'Regel erstellen';

  @override
  String get unreadLineCheckGuess => 'Treffer prüfen';

  @override
  String get unreadLineSkip => 'Als Text behalten';

  @override
  String explainLineRemembered(String line) {
    return 'Gespeichert. „$line“ wird ab jetzt erkannt.';
  }

  @override
  String get explainLineNotRemembered =>
      'Die Figur wurde hinzugefügt, aber diese Zeile konnte nicht für später gespeichert werden.';

  @override
  String explainLineLimitReached(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Die Figur wurde hinzugefügt, aber diese Zeile konnte nicht gespeichert werden: Du hast das Limit von $countString gelernten Figuren erreicht. Lösche in den Einstellungen unter „Gelernte Figuren“ einige, um Platz zu schaffen.';
  }

  @override
  String explainLineRuleLimitReached(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Die Regel konnte nicht gespeichert werden: Du hast das Limit von $countString gelernten Figuren erreicht. Lösche in den Einstellungen unter „Gelernte Figuren“ einige, um Platz zu schaffen.';
  }

  @override
  String explainLineTotalLimitReached(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Die Figur wurde hinzugefügt, aber diese Zeile konnte nicht gespeichert werden: Du hast das Limit von $countString Zeilen erreicht. Lösche in den Einstellungen unter „Gelernte Figuren“ einige, um Platz zu schaffen.';
  }

  @override
  String explainLineRuleTotalLimitReached(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Die Regel konnte nicht gespeichert werden: Du hast das Limit von $countString Zeilen erreicht. Lösche in den Einstellungen unter „Gelernte Figuren“ einige, um Platz zu schaffen.';
  }

  @override
  String get explainLineKeepRemarks =>
      'Wörter in Klammern immer als Notiz behalten';

  @override
  String get explainLineKeepRemarksHelp =>
      'Die App fragt am Ende einer Zeile nicht mehr danach, auch wenn sie die Figur verändern, wie „(no balance)“. Du kannst das in den Einstellungen unter „Gelernte Figuren“ ausschalten.';

  @override
  String get keepRemarksTitle => 'Wörter in Klammern als Notiz behalten';

  @override
  String get keepRemarksHelp =>
      'Endet eine Zeile mit Wörtern in Klammern, wie „hey for four (to a new neighbor)“, liest die App den Rest und behält diese Wörter ohne Rückfrage als Notiz der Figur, auch wenn sie die Figur verändern, wie „(no balance)“.';

  @override
  String get explainLineOwnFigures =>
      'Deine eigenen Figuren sind hier nicht verfügbar. Um eine davon einzutippen, lege in den Einstellungen eine Abkürzung für sie an.';

  @override
  String explainLineCountDiffers(int count, int beats) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Schläge',
      one: '1 Schlag',
    );
    return 'Die Zeile nennt $_temp0, die Figuren ergeben aber zusammen $beats.';
  }

  @override
  String unreadLinesAlsoRead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weitere Zeilen wurden ebenfalls erkannt.',
      one: '1 weitere Zeile wurde ebenfalls erkannt.',
    );
    return '$_temp0';
  }

  @override
  String get importLinesReadAgainFailed =>
      'Deine Auswahl wurde gespeichert, aber die importierten Tänze konnten nicht aktualisiert werden.';

  @override
  String unreadLinesAskTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Zeilen wurden nicht erkannt',
      one: '1 Zeile wurde nicht erkannt',
    );
    return '$_temp0';
  }

  @override
  String unreadLinesAskBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Wähle jetzt Figuren dafür, oder behalte sie als Text.',
      one: 'Wähle jetzt eine Figur dafür, oder behalte sie als Text.',
    );
    return '$_temp0';
  }

  @override
  String get unreadLinesAskNotNow => 'Nicht jetzt';

  @override
  String get unreadLinesAskReview => 'Zeilen prüfen';

  @override
  String get unreadLinesTitle => 'Nicht erkannte Figuren';

  @override
  String get unreadLinesIntro =>
      'Wähle eine Zeile aus, um ihre Figur zu wählen. Die häufigsten Zeilen stehen oben. Zeilen, denen du keine Figur zuordnest, bleiben als Text erhalten.';

  @override
  String unreadLinesTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Kommt $count-mal vor',
      one: 'Kommt 1-mal vor',
    );
    return '$_temp0';
  }

  @override
  String get explainLineCorrectHelp =>
      'So wurde die Zeile gelesen. Korrigiere, was nicht stimmt, und speichere.';

  @override
  String get lineReadingTitle => 'Warum diese Figur gewählt wurde';

  @override
  String lineReadingBuiltIn(String line) {
    return '„$line“ entspricht den eingebauten Regeln der App. Keine deiner gelernten Figuren wurde verwendet.';
  }

  @override
  String lineReadingExact(String line) {
    return '„$line“ entsprach einer Regel, die du früher gespeichert hast.';
  }

  @override
  String lineReadingPattern(String line, String lessons) {
    return '„$line“ passte zu einer Regel, die du früher für $lessons gespeichert hast.';
  }

  @override
  String lineReadingWords(String line, String lessons) {
    return '„$line“ entsprach den eingebauten Regeln der App, mit Wörtern, die du in $lessons erklärt hast.';
  }

  @override
  String lineReadingParts(String line, String lessons) {
    return '„$line“ enthält mehrere Figuren, die einzeln gelesen wurden. Verwendete gelernte Figuren: $lessons.';
  }

  @override
  String get lineReadingChanged => 'Du hast die Figur seitdem geändert.';

  @override
  String get lineReadingReadAs => 'Ergebnis';

  @override
  String lineReadingOption(String option, String value) {
    return '$option: $value';
  }

  @override
  String get lineReadingName => 'Name der Figur';

  @override
  String get lineReadingNote => 'zur Notiz der Figur hinzugefügt';

  @override
  String get lineReadingUnused => 'kein Treffer gefunden';

  @override
  String get lineReadingCorrect => 'Korrigieren…';

  @override
  String get explainLineLessonHelp =>
      'Das ist die gespeicherte Regel für diese Figur. Ändere, was du möchtest, und speichere.';

  @override
  String get explainedLinesTitle => 'Gelernte Figuren';

  @override
  String get explainedLinesSettingsEmpty =>
      'Figuren, die du der App beigebracht hast';

  @override
  String explainedLinesSettingsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gelernte Figuren',
      one: '1 gelernte Figur',
    );
    return '$_temp0';
  }

  @override
  String get explainedLinesIntro =>
      'Diese Zeilen und ähnliche werden als die Figuren erkannt, die du gewählt hast.';

  @override
  String get explainedLinesEmptyTitle => 'Keine gelernten Figuren';

  @override
  String get explainedLinesEmptyBody =>
      'Wenn du eine Figur eingibst, die die App nicht erkennt, kannst du der App beibringen, sie künftig zu verstehen. Die Regel steht dann hier.';

  @override
  String get explainedLinesActionsTooltip => 'Weitere Optionen';

  @override
  String explainedLinesUnreadable(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Diese Version der App kann $count definierte Figuren oder Regeln nicht lesen. Eine neuere Version kann es vielleicht.',
      one:
          'Diese Version der App kann 1 definierte Figur oder Regel nicht lesen. Eine neuere Version kann es vielleicht.',
    );
    return '$_temp0';
  }

  @override
  String get explainedLinesWordsTitle => 'Gelernte Abkürzungen';

  @override
  String get explainedLinesWordsHelp =>
      'Diese Abkürzungen wurden automatisch aus den Regeln oben ermittelt. Um eine zu korrigieren, bearbeite die Regel, aus der sie stammt.';

  @override
  String explainedLinesWordsFrom(String lessons) {
    return 'Quelle: $lessons';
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
      other: 'Quelle: $lessons und $count weitere Zeilen',
      one: 'Quelle: $lessons und 1 weitere Zeile',
    );
    return '$_temp0';
  }

  @override
  String get explainedLinesNotChanged =>
      'Deine Änderungen konnten nicht gespeichert werden. Versuche es noch einmal.';

  @override
  String explainedLinesAdded(String words) {
    return '+ $words';
  }

  @override
  String explainedLinesDeleteReadAs(String figures) {
    return 'Die App liest diese Zeile dann als: $figures.';
  }

  @override
  String explainedLinesDeleteRules(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Die Regeln für $lines gelten dann für andere Zeilen als jetzt.',
      one: 'Die Regel für $lines gilt dann für andere Zeilen als jetzt.',
    );
    return '$_temp0';
  }

  @override
  String explainedLinesDeleteWord(String word, String meaning) {
    return '„$word“ steht dann nicht mehr für „$meaning“.';
  }

  @override
  String explainedLinesDeleteLineReadAs(String line, String figures) {
    return 'Die App liest $line dann als: $figures.';
  }

  @override
  String explainedLinesNearlyFull(int count, int max) {
    return 'Du hast $count von höchstens $max gelernten Figuren.';
  }

  @override
  String explainedLinesNearlyFullOfLines(int count, int max) {
    return 'Deine gelernten Figuren haben $count von höchstens $max Zeilen.';
  }

  @override
  String explainedLinesUnused(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count wurden in letzter Zeit nicht verwendet.',
      one: '1 wurde in letzter Zeit nicht verwendet.',
    );
    return '$_temp0';
  }

  @override
  String explainedLinesUnusedLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Zeilen wurden in letzter Zeit nicht verwendet.',
      one: '1 Zeile wurde in letzter Zeit nicht verwendet.',
    );
    return '$_temp0';
  }

  @override
  String get explainedLinesReviewUnused => 'Unbenutzte ansehen';

  @override
  String get unusedLinesTitle => 'Unbenutzte gelernte Figuren';

  @override
  String get unusedLinesIntro =>
      'Diese wurden von keiner Zeile verwendet, seit du sie der App beigebracht hast, oder seit über einem Jahr. Die am längsten unbenutzten stehen zuerst. Wähle aus, welche du löschen möchtest.';

  @override
  String get unusedLinesNone =>
      'Alle deine gelernten Figuren wurden in letzter Zeit verwendet.';

  @override
  String unusedLinesNeverUsed(String date) {
    return 'Gelernt am $date, seitdem nicht verwendet';
  }

  @override
  String unusedLinesLastUsed(String date) {
    return 'Zuletzt verwendet am $date';
  }

  @override
  String get unusedLinesFigureInUse =>
      'Eine andere Zeile für diese Figur wird verwendet';

  @override
  String get unusedLinesSelectAll => 'Alle auswählen';

  @override
  String get unusedLinesSelectNone => 'Auswahl aufheben';

  @override
  String unusedLinesDelete(int count) {
    return 'Löschen ($count)';
  }

  @override
  String unusedLinesDeleteBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count gelernte Figuren werden gelöscht. Du kannst das rückgängig machen.',
      one: '1 gelernte Figur wird gelöscht. Du kannst das rückgängig machen.',
    );
    return '$_temp0';
  }

  @override
  String unusedLinesDeleteLinesBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Zeilen werden gelöscht. Du kannst das rückgängig machen.',
      one: '1 Zeile wird gelöscht. Du kannst das rückgängig machen.',
    );
    return '$_temp0';
  }

  @override
  String unusedLinesDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gelernte Figuren gelöscht.',
      one: '1 gelernte Figur gelöscht.',
    );
    return '$_temp0';
  }

  @override
  String unusedLinesDeletedLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Zeilen gelöscht.',
      one: '1 Zeile gelöscht.',
    );
    return '$_temp0';
  }

  @override
  String get unusedLinesFailed =>
      'Die gelernten Figuren konnten nicht gelöscht werden. Versuche es noch einmal.';

  @override
  String get shorthandsCompoundIntro =>
      'Das Eintippen einer dieser Abkürzungen als ganze Zeile beim Bearbeiten eines Tanzes fügt eine deiner eigenen Figuren mit den hier gewählten Werten ein.';

  @override
  String get shorthandsCompoundNew => 'Neue Abkürzung für eine deiner Figuren';

  @override
  String get shorthandsCompoundEmpty =>
      'Noch keine Abkürzungen für deine eigenen Figuren.';

  @override
  String get shorthandsCompoundUnavailable =>
      'Nicht verwendbar: Die Figur wurde gelöscht oder geändert oder akzeptiert diese Werte nicht. Eingetippt wird die Abkürzung als gewöhnliche Zeile gelesen.';

  @override
  String get shorthandsCompoundShadowed =>
      'Nicht verwendet: Eine Figur-Abkürzung hat denselben Text.';

  @override
  String get shorthandsUserFigureShadowedByCompound =>
      'Nicht verwendet: Eine Abkürzung für eine Kombination hat denselben Text.';

  @override
  String get compoundShorthandEditorFigureLabel => 'Deine Figur';

  @override
  String get compoundShorthandEditorNoFigure => 'Wähle eine deiner Figuren.';

  @override
  String get compoundShorthandEditorNoCompounds =>
      'Du hast noch keine eigenen Figuren. Füge zuerst eine im Glossar hinzu.';

  @override
  String get compoundShorthandEditorInvalidValues =>
      'Diese Werte passen nicht zu dieser Figur. Wähle andere.';

  @override
  String get shorthandEditorTitleNew => 'Neue Abkürzung';

  @override
  String get shorthandEditorTitleEdit => 'Abkürzung bearbeiten';

  @override
  String get shorthandEditorTokenLabel => 'Abkürzung';

  @override
  String get shorthandEditorTokenHelper =>
      'Gib diese exakte Zeile bei der Freitexteingabe ein, um die untenstehenden Figuren einzufügen. Groß-/Kleinschreibung wird nicht berücksichtigt.';

  @override
  String shorthandEditorTokenShadowsFigure(String token) {
    return 'Die Eingabe von „$token“ fügt bereits von selbst eine Figur ein. Wenn du diese Abkürzung speicherst, fügt die Eingabe stattdessen das ein, was du hier festgelegt hast. Du kannst sie trotzdem speichern.';
  }

  @override
  String get shorthandEditorExpandsTo => 'Wird erweitert zu';

  @override
  String get shorthandEditorExpandsToHelp =>
      'Die Figur(en), die diese Abkürzung einfügt, der Reihe nach. Genau wie eine normale Figur aufgebaut, sodass Parameter und Validierung identisch sind.';

  @override
  String get shorthandEditorErrorEmpty => 'Gib ein Abkürzungs-Token ein.';

  @override
  String shorthandEditorErrorTooLong(int max) {
    return 'Abkürzung ist zu lang (max. $max Zeichen).';
  }

  @override
  String shorthandEditorErrorDuplicate(String token) {
    return 'Eine andere Abkürzung verwendet bereits „$token“ (Abkürzungen werden ohne Berücksichtigung der Groß-/Kleinschreibung abgeglichen).';
  }

  @override
  String shorthandEditorErrorDuplicateHidden(String token) {
    return '„$token“ ist bereits eine Abkürzung für eine deiner eigenen Figuren. Diese werden hier aufgeführt, solange „Eigene Figuren“ an ist.';
  }

  @override
  String get shorthandEditorErrorNoFigures =>
      'Füge mindestens eine Figur hinzu, zu der diese Abkürzung erweitert werden soll.';

  @override
  String get importShorthandSeedTitle => 'Figur-Abkürzungen anlegen';

  @override
  String get importShorthandSeedIntro =>
      'Die Call-Schaltflächen deiner Caller\'s Companion-Datei können zu Figur-Abkürzungen werden. Wähle die gewünschten aus; jede wird zu den gezeigten Figuren erweitert. Nichts wird hinzugefügt, bevor du bestätigst, und deine vorhandenen Abkürzungen werden nie überschrieben.';

  @override
  String get importShorthandSeedAvailableHeader =>
      'Aus deinen Call-Schaltflächen';

  @override
  String get importShorthandSeedUsePrimary => 'Primär';

  @override
  String get importShorthandSeedUseAlt => 'Alternative';

  @override
  String get importShorthandSeedConflictHeader =>
      'Bereits definiert – übersprungen';

  @override
  String importShorthandSeedConflictNote(String token) {
    return 'Eine Abkürzung namens „$token“ existiert bereits, daher wurde diese Schaltfläche unverändert gelassen.';
  }

  @override
  String get importShorthandSeedSkip => 'Überspringen';

  @override
  String importShorthandSeedConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Abkürzungen anlegen',
      one: '1 Abkürzung anlegen',
      zero: 'Abkürzungen anlegen',
    );
    return '$_temp0';
  }

  @override
  String get importUserFiguresTitle => 'Figuren in dieser Datei';

  @override
  String get importUserFiguresIntro =>
      'Die importierten Tänze verwenden Figuren, die der Absender erstellt hat. Wähle, was du deinem Glossar hinzufügen möchtest. Ein Tanz, dessen Figur du nicht hinzufügst, zeigt die Zeile, mit der er geteilt wurde.';

  @override
  String get importUserFiguresNewHeader => 'Neu für dich';

  @override
  String get importUserFiguresDiffersHeader => 'Anders als deine';

  @override
  String get importUserFiguresCopyHeader => 'Als Kopie hinzugefügt';

  @override
  String get importUserFiguresCopyNote =>
      'Dieses Gerät hat ihre ID schon verwendet, daher wird sie unter einer neuen hinzugefügt. Die importierten Tänze verwenden die Kopie.';

  @override
  String get importUserFiguresSameHeader => 'Bereits in deinem Glossar';

  @override
  String get importUserFiguresNameTaken =>
      'Der Name dieser Figur ist hier schon vergeben, daher markiert dein Glossar sie mit „Umbenennung nötig“.';

  @override
  String get importUserFiguresKeepMine => 'Meine behalten';

  @override
  String get importUserFiguresUseTheirs => 'Die aus der Datei verwenden';

  @override
  String get importUserFiguresSkip => 'Überspringen';

  @override
  String importUserFiguresConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Änderungen übernehmen',
      one: '1 Änderung übernehmen',
      zero: 'Fertig',
    );
    return '$_temp0';
  }

  @override
  String importUserFiguresFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Figuren konnten nicht in deinem Glossar gespeichert werden.',
      one: '1 Figur konnte nicht in deinem Glossar gespeichert werden.',
    );
    return '$_temp0';
  }

  @override
  String importShorthandSeedComplete(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Abkürzungen angelegt',
      one: '1 Abkürzung angelegt',
    );
    return '$_temp0';
  }

  @override
  String importShorthandSeedUnreadableNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Call-Schaltflächen wurden ausgelassen, weil ihr Text nicht als Figuren gelesen werden kann.',
      one:
          '1 Call-Schaltfläche wurde ausgelassen, weil ihr Text nicht als Figuren gelesen werden kann.',
    );
    return '$_temp0';
  }

  @override
  String importShorthandSeedRoomHint(int free, int max) {
    String _temp0 = intl.Intl.pluralLogic(
      free,
      locale: localeName,
      other:
          'Es ist Platz für $free weitere Abkürzungen (Limit $max). Nur die ersten $free ausgewählten werden angelegt.',
      one:
          'Es ist Platz für 1 weitere Abkürzung (Limit $max). Nur die erste ausgewählte wird angelegt.',
      zero:
          'Deine Abkürzungsliste ist voll ($max); es kann nichts mehr hinzugefügt werden.',
    );
    return '$_temp0';
  }

  @override
  String importShorthandSeedLimitSkipped(int skipped, int max) {
    String _temp0 = intl.Intl.pluralLogic(
      skipped,
      locale: localeName,
      other:
          '$skipped Abkürzungen wurden nicht angelegt, weil die Liste voll ist (Limit $max). Lösche eine, um eine weitere hinzuzufügen.',
      one:
          '1 Abkürzung wurde nicht angelegt, weil die Liste voll ist (Limit $max). Lösche eine, um eine weitere hinzuzufügen.',
    );
    return '$_temp0';
  }

  @override
  String get themeEditorTitle => 'Design bearbeiten';

  @override
  String get themeEditorNameLabel => 'Designname';

  @override
  String get themeEditorContrastAllPass =>
      'Alle geprüften Paare bestehen den WCAG-AA-Kontrast.';

  @override
  String themeEditorContrastFailing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Kontrastpaare unterhalb von WCAG AA. Du kannst trotzdem speichern, aber einiger Text könnte schwer lesbar sein.',
      one:
          '1 Kontrastpaar unterhalb von WCAG AA. Du kannst trotzdem speichern, aber einiger Text könnte schwer lesbar sein.',
    );
    return '$_temp0';
  }

  @override
  String themeEditorRatioPass(String ratio) {
    return '$ratio:1 AA';
  }

  @override
  String themeEditorRatioFail(String ratio) {
    return '$ratio:1 zu gering';
  }

  @override
  String get themeEditorPreviewHeading => 'Aa Vorschau';

  @override
  String get themeEditorBodySample => 'Beispiel für Fließtext';

  @override
  String get themeEditorSwatchPrimary => 'Primär';

  @override
  String get themeEditorSwatchSecondary => 'Sekundär';

  @override
  String get themeEditorSwatchTertiary => 'Tertiär';

  @override
  String get themeEditorSwatchError => 'Fehler';

  @override
  String get reparseConfirmTitle => 'Nicht erkannte Figuren aktualisieren?';

  @override
  String reparseConfirmBody(int figureCount, int danceCount) {
    String _temp0 = intl.Intl.pluralLogic(
      figureCount,
      locale: localeName,
      other: '$figureCount Figuren',
      one: '1 Figur',
    );
    String _temp1 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount Tänzen',
      one: '1 Tanz',
    );
    return 'Dadurch werden $_temp0 in $_temp1 erneut geprüft. Deine Tags, Bewertungen, Notizen und alles andere bei jedem Tanz bleiben exakt erhalten. Dies ersetzt nur Figuren, die jetzt eine bekannte Bewegung erkennen.';
  }

  @override
  String get reparseConfirmUpgrade => 'Aktualisieren';

  @override
  String get reparseFailed =>
      'Die Figuren konnten nicht aktualisiert werden. Versuche es erneut.';

  @override
  String get reparseNothingUpgradedSnack => 'Nichts zu aktualisieren.';

  @override
  String reparseUpgradedSnack(int danceCount) {
    String _temp0 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount Tänzen',
      one: '1 Tanz',
    );
    return 'Nicht erkannte Figuren in $_temp0 aktualisiert.';
  }

  @override
  String get reparseScreenTitle => 'Nicht erkannte Figuren erneut prüfen';

  @override
  String reparseIntro(int figureCount, int danceCount) {
    String _temp0 = intl.Intl.pluralLogic(
      figureCount,
      locale: localeName,
      other: '$figureCount Figuren',
      one: '1 Figur',
    );
    String _temp1 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount Tänzen',
      one: '1 Tanz',
    );
    String _temp2 = intl.Intl.pluralLogic(
      figureCount,
      locale: localeName,
      other: 'können',
      one: 'kann',
    );
    return '$_temp0 in $_temp1 $_temp2 jetzt erkannt werden. Prüfe unten, dann bestätige – nichts ändert sich, bis du es tust, und alle deine Tags, Bewertungen und Notizen bleiben erhalten.';
  }

  @override
  String reparsePreviewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Figuren',
      one: '1 Figur',
    );
    return '$_temp0 zum Aktualisieren';
  }

  @override
  String reparseUpgradeButton(int danceCount) {
    String _temp0 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount Tänze',
      one: '1 Tanz',
    );
    return '$_temp0 aktualisieren';
  }

  @override
  String get reparseHeadingsTitle => 'Zeilen, die wie Überschriften aussehen';

  @override
  String get reparseHeadingsBody =>
      'Jede ausgewählte Zeile wird in ihrem Tanz zu einer Überschrift, braucht dann keine Zeit und bleibt bei einer erneuten Prüfung unverändert. Entferne das Häkchen bei Zeilen, die getanzt werden. Eine Zeile mit Schlägen ist anfangs nicht ausgewählt, weil eine Überschrift keine hat.';

  @override
  String get reparseMakeChanges => 'Änderungen vornehmen';

  @override
  String get reparseConfirmChangesTitle => 'Diese Änderungen vornehmen?';

  @override
  String reparseConfirmHeadings(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString Zeilen werden zu Überschriften.',
      one: '1 Zeile wird zu einer Überschrift.',
    );
    return '$_temp0';
  }

  @override
  String get reparseHeadingsCheckAll => 'Alle auswählen';

  @override
  String get reparseHeadingsUncheckAll => 'Keine auswählen';

  @override
  String reparseConfirmUpgrades(int figureCount, int danceCount) {
    String _temp0 = intl.Intl.pluralLogic(
      figureCount,
      locale: localeName,
      other: '$figureCount Figuren',
      one: '1 Figur',
    );
    String _temp1 = intl.Intl.pluralLogic(
      danceCount,
      locale: localeName,
      other: '$danceCount Tänzen',
      one: '1 Tanz',
    );
    String _temp2 = intl.Intl.pluralLogic(
      figureCount,
      locale: localeName,
      other: 'werden',
      one: 'wird',
    );
    return '$_temp0 in $_temp1 $_temp2 aktualisiert.';
  }

  @override
  String get reparseConfirmRest =>
      'Alles andere in deinen Tänzen bleibt unverändert.';

  @override
  String get reparseNothingChangedSnack => 'Es wurde nichts geändert.';

  @override
  String reparseHeadingsSnack(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString Zeilen sind jetzt Überschriften.',
      one: '1 Zeile ist jetzt eine Überschrift.',
    );
    return '$_temp0';
  }

  @override
  String get reparseChangesFailed =>
      'Die Änderungen konnten nicht vorgenommen werden. Versuche es erneut.';

  @override
  String get reparseEmptyTitle => 'Nichts zu aktualisieren';

  @override
  String get reparseEmptyBody =>
      'Keine deiner nicht erkannten Figuren aus Importen kann derzeit als bekannte Bewegung erkannt werden. Schau nach einem Update der App wieder nach oder wenn du eine Regel für eine ähnliche Zeile hinzugefügt hast.';

  @override
  String get reparseErrorTitle => 'Deine Figuren konnten nicht geprüft werden';

  @override
  String get reparseErrorBody =>
      'Deine Sammlung konnte nicht durchsucht werden. Es wurde nichts geändert. Versuche es erneut.';

  @override
  String customFieldsDeleteInUse(String label, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tänzen',
      one: '1 Tanz',
    );
    return '„$label“ kann nicht gelöscht werden: noch in $_temp0 verwendet. Entferne zuerst den Wert aus allen Tänzen.';
  }

  @override
  String customFieldsDeleteFailed(String label) {
    return '„$label“ konnte nicht gelöscht werden. Versuche es erneut.';
  }

  @override
  String customFieldsKeyDuplicate(String key) {
    return 'Ein Feld mit dem Schlüssel „$key“ existiert bereits. Der Schlüssel wurde nicht geändert.';
  }

  @override
  String customFieldsKeyDuplicateNew(String key) {
    return 'Ein Feld mit dem Schlüssel „$key“ existiert bereits. Das neue Feld wurde nicht erstellt.';
  }

  @override
  String get customFieldsTitle => 'Benutzerdefinierte Felder';

  @override
  String get customFieldsNewField => 'Neues Feld';

  @override
  String get customFieldsLoadError =>
      'Benutzerdefinierte Felder konnten nicht geladen werden. Es wurde nichts geändert. Versuche es erneut.';

  @override
  String get customFieldsEmptyTitle => 'Noch keine benutzerdefinierten Felder';

  @override
  String get customFieldsEmptyBody =>
      'Wähle „Neues Feld“, um eines hinzuzufügen.';

  @override
  String get customFieldsFlagInList => 'In Liste';

  @override
  String get customFieldsSearchable => 'Suchbar';

  @override
  String get customFieldsTypeText => 'Text';

  @override
  String get customFieldsTypeNumber => 'Zahl';

  @override
  String get customFieldsTypeBoolean => 'Ja/Nein';

  @override
  String get customFieldsTypeChoice => 'Auswahl';

  @override
  String get customFieldsValidatorMinChoice =>
      'Füge mindestens eine Auswahl hinzu';

  @override
  String customFieldsRemoveValueError(String value) {
    return '„$value“ kann nicht entfernt werden: Es ist bei mindestens einem Tanz gesetzt.';
  }

  @override
  String get customFieldsEditorNewTitle => 'Neues benutzerdefiniertes Feld';

  @override
  String get customFieldsEditorEditTitle =>
      'Benutzerdefiniertes Feld bearbeiten';

  @override
  String get customFieldsLabelLabel => 'Bezeichnung';

  @override
  String get customFieldsLabelRequired => 'Bezeichnung ist erforderlich';

  @override
  String get customFieldsKeyLabel => 'Schlüssel';

  @override
  String get customFieldsKeyHelper =>
      'Eine kurze Kennung für dieses Feld. Nur Buchstaben, Ziffern und Unterstriche; muss mit einem Buchstaben oder Unterstrich beginnen. Lässt sich nicht mehr ändern, sobald das Feld bei Tänzen verwendet wird.';

  @override
  String get customFieldsKeyLocked =>
      'Schlüssel ist gesperrt – Feld wird in Tänzen verwendet';

  @override
  String get customFieldsKeyRequired => 'Schlüssel ist erforderlich';

  @override
  String get customFieldsKeyInvalid =>
      'Schlüssel muss mit einem Buchstaben oder Unterstrich beginnen und nur Buchstaben, Ziffern und Unterstriche enthalten';

  @override
  String get customFieldsSaveFailed =>
      'Das Feld konnte nicht gespeichert werden. Prüfe Schlüssel und Auswahlmöglichkeiten und versuche es dann erneut.';

  @override
  String get customFieldsTypeFieldLabel => 'Typ';

  @override
  String get customFieldsTypeLocked =>
      'Typ ist gesperrt – Feld hat Werte in Tänzen';

  @override
  String get customFieldsShowInList => 'In Liste anzeigen';

  @override
  String get customFieldsShowInListSubtitle =>
      'Diesen Feldwert im Tanzlisten-Eintrag anzeigen';

  @override
  String get customFieldsSearchableSubtitle =>
      'Dieses Feld im Bereich „Filter“ anbieten und seine Werte über die Suchleiste finden lassen';

  @override
  String get customFieldsSearchableSubtitleYesNo =>
      'Dieses Feld im Bereich „Filter“ anbieten';

  @override
  String get customFieldsChoicesLabel => 'Auswahlmöglichkeiten';

  @override
  String get customFieldsChoiceInUseTooltip =>
      'In Verwendung – kann nicht entfernt werden';

  @override
  String get customFieldsNewChoiceHint => 'Neue Auswahl…';

  @override
  String get customFieldsAddChoiceTooltip => 'Auswahl hinzufügen';

  @override
  String get customFieldsChoiceDuplicate => 'Diese Option existiert bereits.';

  @override
  String get customFieldsChoiceEmpty => 'Bitte eine Option eingeben.';

  @override
  String customFieldsAddOptionTooltip(String label) {
    return 'Option zu $label hinzufügen';
  }

  @override
  String customFieldsAddOptionTitle(String label) {
    return 'Option zu $label hinzufügen';
  }

  @override
  String get customFieldsShareable => 'Beim Teilen einschließen';

  @override
  String get customFieldsShareableSubtitle =>
      'Die Werte dieses Feldes werden beim Teilen mit deiner Sammlung übertragen; Sicherungen enthalten sie immer';

  @override
  String get customFieldsSharingNoticeTitle =>
      'Benutzerdefinierte Felder werden mit deiner Sammlung übertragen';

  @override
  String get customFieldsSharingNoticeBody =>
      'Die Inhalte aller benutzerdefinierten Felder, die du erstellst, sind in deinen Sicherungen enthalten. Wenn du deine Sammlung teilst, deaktiviere „Beim Teilen einschließen“ in den Einstellungen des Feldes, um es privat zu halten.';

  @override
  String get customFieldsSharingNoticeOk => 'Verstanden';

  @override
  String dialectEditorTitle(String name) {
    return '$name bearbeiten';
  }

  @override
  String get dialectEditorSectionRoleTerms => 'Rollenbegriffe';

  @override
  String get dialectEditorSectionMoveSubs => 'Bewegungsersetzungen';

  @override
  String get dialectEditorSectionDancerSubs => 'Ersetzungen für Tanzende';

  @override
  String get dialectEditorSectionDiscouraged => 'Unerwünschte Begriffe';

  @override
  String get dialectEditorSectionPreview => 'Vorschau';

  @override
  String get dialectEditorRole1 => 'Rolle 1';

  @override
  String get dialectEditorRole2 => 'Rolle 2';

  @override
  String get dialectEditorRolesHelp =>
      'Lass eine Rolle leer, um den kanonischen Begriff zu verwenden. Der Plural wird abgeleitet, wenn er weggelassen wird.';

  @override
  String get dialectEditorSingular => 'Singular';

  @override
  String get dialectEditorPlural => 'Plural';

  @override
  String get dialectEditorMoveSubHint =>
      'Ersetzung (verwende %S für die Händigkeit)';

  @override
  String get dialectEditorAddMove => 'Bewegung hinzufügen…';

  @override
  String get dialectEditorDancerSubHint => 'Ersetzung';

  @override
  String get dialectEditorAddDancerTerm => 'Begriff für Tanzende hinzufügen…';

  @override
  String get dialectEditorDiscouragedHelp =>
      'Begriffe, die der Editor markiert (durchgestrichen) – nie blockiert.';

  @override
  String get dialectEditorDiscouragedEmpty => 'Keine unerwünschten Begriffe.';

  @override
  String get dialectEditorAddTermLabel => 'Begriff hinzufügen';

  @override
  String get dialectEditorAddTermTooltip => 'Begriff hinzufügen';

  @override
  String get dialectEditorRestoreDefaults => 'Standardwerte wiederherstellen';

  @override
  String get dialectEditorDiscouragedResetTitle =>
      'Standardbegriffe für unerwünschte Begriffe wiederherstellen?';

  @override
  String get dialectEditorDiscouragedResetBody =>
      'Die aktuellen unerwünschten Begriffe werden durch die Standardbegriffe ersetzt.';

  @override
  String get dialectEditorExitTitle => 'Änderungen speichern?';

  @override
  String get dialectEditorExitBody =>
      'Du hast ungespeicherte Änderungen an diesem Dialekt.';

  @override
  String get dialectEditorSaveAndExit => 'Speichern und beenden';

  @override
  String get dialectEditorExitWithoutSaving => 'Beenden, ohne zu speichern';

  @override
  String get dialectEditorPreviewHelp =>
      'Beispielfiguren, die mit diesem Dialekt gerendert werden. Wird beim Bearbeiten aktualisiert.';

  @override
  String get recentlyDeletedTitle => 'Zuletzt gelöscht';

  @override
  String get recentlyDeletedLoadError =>
      'Deine zuletzt gelöschten Einträge konnten nicht geladen werden. Es wurde nichts entfernt. Versuche es erneut.';

  @override
  String get recentlyDeletedDeleteTitle => 'Dauerhaft löschen?';

  @override
  String recentlyDeletedDeleteBody(String title) {
    return '„$title“ wird jetzt gelöscht.';
  }

  @override
  String get recentlyDeletedDeleteConfirm => 'Dauerhaft löschen';

  @override
  String recentlyDeletedDeletedSnack(String title) {
    return '„$title“ dauerhaft gelöscht.';
  }

  @override
  String recentlyDeletedDeletedSyncedSnack(String title) {
    return '„$title“ dauerhaft gelöscht. Ein kleiner Löschvermerk bleibt erhalten, damit deine anderen Geräte es ebenfalls löschen.';
  }

  @override
  String get recentlyDeletedRestore => 'Wiederherstellen';

  @override
  String get recentlyDeletedPurgeKept => 'Aufbewahrt, bis du es löschst';

  @override
  String recentlyDeletedPurgeCountdown(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days Tagen',
      one: '1 Tag',
    );
    return 'Wird automatisch gelöscht in $_temp0';
  }

  @override
  String get recentlyDeletedPurgeScheduled => 'Zum Löschen vorgemerkt';

  @override
  String get recentlyDeletedLoadingDances =>
      'Zuletzt gelöschte Tänze werden geladen';

  @override
  String get recentlyDeletedLoadingPrograms =>
      'Zuletzt gelöschte Programme werden geladen';

  @override
  String get recentlyDeletedEmptyDancesKept =>
      'Keine zuletzt gelöschten Tänze. Gelöschte Tänze werden hier aufbewahrt, bis du sie entfernst.';

  @override
  String recentlyDeletedKeptDays(int days) {
    return '$days Tage lang aufbewahrt';
  }

  @override
  String recentlyDeletedKeptDaysAllDevices(int days) {
    return '$days Tage lang auf allen deinen Geräten aufbewahrt';
  }

  @override
  String get recentlyDeletedKeptUntilRemoved =>
      'Aufbewahrt, bis du sie entfernst';

  @override
  String get recentlyDeletedChangeRetention => 'Dauer ändern';

  @override
  String get recentlyDeletedEmptyTitle => 'Nichts gelöscht';

  @override
  String recentlyDeletedEmptyDancesRetention(int days) {
    return 'Keine zuletzt gelöschten Tänze. Gelöschte Tänze erscheinen hier für $days Tage, bevor sie entfernt werden.';
  }

  @override
  String get recentlyDeletedEmptyProgramsKept =>
      'Keine zuletzt gelöschten Programme. Gelöschte Programme werden hier aufbewahrt, bis du sie entfernst.';

  @override
  String recentlyDeletedEmptyProgramsRetention(int days) {
    return 'Keine zuletzt gelöschten Programme. Gelöschte Programme erscheinen hier für $days Tage, bevor sie entfernt werden.';
  }

  @override
  String recentlyDeletedRestoredDance(String title) {
    return '„$title“ in deiner Sammlung wiederhergestellt.';
  }

  @override
  String recentlyDeletedRestoredProgram(String title) {
    return '„$title“ wiederhergestellt.';
  }

  @override
  String get venueNew => 'Neuer Veranstaltungsort';

  @override
  String get venueLoadError =>
      'Veranstaltungsorte konnten nicht geladen werden. Es wurde nichts geändert. Versuche es erneut.';

  @override
  String get venueManagerTitle => 'Veranstaltungsorte';

  @override
  String get venueManagerSearchHint => 'Veranstaltungsorte suchen…';

  @override
  String get venueManagerClearSearchTooltip => 'Suche löschen';

  @override
  String get venueManagerEmptyBody =>
      'Füge hier einen hinzu oder über ein Programm, wenn wiederverwendbare Veranstaltungsorte aktiviert sind.';

  @override
  String get venueManagerEmptyTitle => 'Noch keine Veranstaltungsorte';

  @override
  String get venueManagerNoMatches =>
      'Keine Veranstaltungsorte entsprechen deiner Suche.';

  @override
  String get venueLinkOfferTitle => 'Frühere Programme verknüpfen?';

  @override
  String get venueLinkOfferBody =>
      'Bei einigen Programmen ist ein Veranstaltungsort als Text eingetragen, der zu einem Veranstaltungsort-Eintrag passt. Wenn du sie verknüpfst, zählt der Calling-Verlauf sie als einen Ort. Der eingetragene Text bleibt erhalten.';

  @override
  String venueLinkOfferRow(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Programme',
      one: '1 Programm',
    );
    return '„$name“: $_temp0';
  }

  @override
  String get venueLinkOfferConfirm => 'Verknüpfen';

  @override
  String get venueLinkOfferDecline => 'Nicht jetzt';

  @override
  String venueLinkOfferDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Programme verknüpft.',
      one: '1 Programm verknüpft.',
    );
    return '$_temp0';
  }

  @override
  String venueManagerDeleteBlocked(String name) {
    return '„$name“ kann nicht gelöscht werden, solange er noch mit einem Programm verknüpft ist. Ändere oder entferne zuerst den Veranstaltungsort bei diesen Programmen.';
  }

  @override
  String venueManagerDeleteTooltip(String name) {
    return '$name löschen';
  }

  @override
  String get venueEditTitle => 'Veranstaltungsort bearbeiten';

  @override
  String get venueEditorSaveError =>
      'Der Veranstaltungsort konnte nicht gespeichert werden. Deine Änderungen sind noch da. Versuche es erneut.';

  @override
  String get venueEditorSharedNote =>
      'Ein Veranstaltungsort wird für alle hier stattfindenden Programme geteilt, sodass Änderungen an Adresse, Kontakten oder Zeitplan bei allen angezeigt werden.';

  @override
  String get venueEditorPartialSyncHint =>
      'Die Adress- und Kontaktfelder dieses Veranstaltungsorts unten bleiben auf diesem Gerät – die Gerätesynchronisierung überträgt sie nicht auf deine anderen Geräte, daher können sie dort leer sein. Das Notizfeld wird synchronisiert. Vermeide dort also Kontaktdaten, wenn du sie lieber privat auf diesem Gerät behalten möchtest.';

  @override
  String get venueEditorNameLabel => 'Name';

  @override
  String get venueEditorNameRequired => 'Name ist erforderlich';

  @override
  String get venueEditorWebsiteLabel => 'Website';

  @override
  String get venueEditorSponsorLabel => 'Sponsor / ausrichtende Organisation';

  @override
  String get venueEditorAddressSection => 'Adresse';

  @override
  String get venueEditorAddress1Label => 'Adresszeile 1';

  @override
  String get venueEditorAddress2Label => 'Adresszeile 2';

  @override
  String get venueEditorCityLabel => 'Stadt';

  @override
  String get venueEditorStateLabel => 'Bundesland / Provinz';

  @override
  String get venueEditorCountryLabel => 'Land';

  @override
  String get venueEditorPostalLabel => 'Postleitzahl';

  @override
  String get venueEditorPlus4Label => 'ZIP+4';

  @override
  String get venueEditorScheduleSection => 'Zeitplan';

  @override
  String get venueEditorEventNameLabel => 'Veranstaltungsname';

  @override
  String get venueEditorTimeLabel => 'Uhrzeit';

  @override
  String get venueEditorScheduleLabel =>
      'Zeitplan (z. B. „2. Samstag im Monat“)';

  @override
  String get venueEditorPriceLabel => 'Preis';

  @override
  String get venueEditorContactsSection => 'Kontakte';

  @override
  String get venueEditorContact1NameLabel => 'Kontaktperson 1 Name';

  @override
  String get venueEditorContact1PhoneLabel => 'Kontaktperson 1 Telefon';

  @override
  String get venueEditorContact1EmailLabel => 'Kontaktperson 1 E-Mail';

  @override
  String get venueEditorContact2NameLabel => 'Kontaktperson 2 Name';

  @override
  String get venueEditorContact2PhoneLabel => 'Kontaktperson 2 Telefon';

  @override
  String get venueEditorContact2EmailLabel => 'Kontaktperson 2 E-Mail';

  @override
  String get venueEditorNotesSection => 'Notizen';

  @override
  String get venuePickerLoading => 'Veranstaltungsorte werden geladen…';

  @override
  String get venuePickerUnlinkTooltip => 'Veranstaltungsort trennen';

  @override
  String get venuePickerUnresolvedTitle =>
      'Verknüpfter Veranstaltungsort nicht gefunden';

  @override
  String get venuePickerUnresolvedSubtitle =>
      'Er wurde möglicherweise gelöscht.';

  @override
  String get venuePickerClearLinkTooltip => 'Verknüpfung löschen';

  @override
  String get venuePickerSearchHint =>
      'Veranstaltungsort suchen oder hinzufügen…';

  @override
  String get venuePickerChangeHint => 'Veranstaltungsort ändern…';

  @override
  String venuePickerCreateOption(String name) {
    return 'Neuen Veranstaltungsort „$name“ hinzufügen';
  }

  @override
  String get danceReimport => 'Choreografie erneut importieren';

  @override
  String get danceReimportJson => 'Caller\'s Compendium JSON';

  @override
  String get danceReimportLinkOrId => 'Link oder ID';

  @override
  String get danceReimportNoResults =>
      'Keine passenden Tänze gefunden. Versuche es mit einem Link oder einer ID, wähle eine andere Quelle oder versuche es später erneut.';

  @override
  String get danceReimportFiguresUnavailable =>
      'Diese Quelle hat die Figuren dieses Tanzes nicht geliefert, daher kann deine Choreografie nicht aktualisiert werden. Dein Tanz wurde nicht geändert.';

  @override
  String get danceReimportChooseResult =>
      'Wähle den Tanz zum erneuten Importieren';

  @override
  String get danceReimportProgramArchive =>
      'Diese Datei enthält ein Programm und kann nicht zum erneuten Importieren eines einzelnen Tanzes verwendet werden.';

  @override
  String get danceReimportInvalidJson =>
      'Wähle eine gültige Datei mit genau einem Tanz.';

  @override
  String get danceReimportSourceFailed =>
      'Ein Tanz konnte aus dieser Quelle nicht geladen werden. Dein Tanz wurde nicht geändert. Versuche es erneut.';

  @override
  String get danceReimportApplyFailed =>
      'Der Tanz konnte aus dieser Quelle nicht aktualisiert werden. Dein Tanz wurde nicht geändert. Versuche es erneut.';

  @override
  String get danceReimported => 'Choreografie aktualisiert.';

  @override
  String get danceReimportTargetMissing =>
      'Dieser Tanz wurde gelöscht, bevor er aktualisiert werden konnte.';

  @override
  String get danceReimportTargetChanged =>
      'Dieser Tanz wurde geändert, bevor er aktualisiert werden konnte. Überprüfe ihn und versuche es erneut.';

  @override
  String danceReimportFormChangeNotice(String dropped, String form) {
    String _temp0 = intl.Intl.selectLogic(dropped, {
      'both':
          'Der Import ändert die Tanzform dieses Tanzes in $form, daher werden sein Barnes-Verweis und seine Markierung „Beginnt improper“ entfernt.',
      'barnes':
          'Der Import ändert die Tanzform dieses Tanzes in $form, daher wird sein Barnes-Verweis entfernt.',
      'improper':
          'Der Import ändert die Tanzform dieses Tanzes in $form, daher wird seine Markierung „Beginnt improper“ entfernt.',
      'other': 'Der Import ändert die Tanzform dieses Tanzes in $form.',
    });
    return '$_temp0';
  }

  @override
  String get danceReimportFormChangeTempoNotice => 'Sein Tempo wird entfernt.';

  @override
  String get danceReimportFormChangeBeatsPerBarNotice =>
      'Die Schläge pro Takt, in denen er gezählt wird, werden entfernt.';

  @override
  String get publishedCollectionsTitle => 'Veröffentlichte Sammlungen';

  @override
  String get importSourceLabelPublishedCollection =>
      'einer veröffentlichten Sammlung';

  @override
  String get publishedCollectionsDescription =>
      'Signierte, unveränderliche Tanzsammlungen aus Compendium Analect importieren.';

  @override
  String get publishedCollectionsLoading =>
      'Veröffentlichte Sammlungen werden geladen…';

  @override
  String get publishedCollectionsUnavailable =>
      'Veröffentlichte Sammlungen sind vorübergehend nicht verfügbar.';

  @override
  String get publishedCollectionsUnverified =>
      'Die veröffentlichten Sammlungen konnten nicht verifiziert werden, daher wurde nichts geladen. Aktualisiere die App, falls das weiterhin passiert.';

  @override
  String get publishedCollectionsOffline =>
      'Die veröffentlichten Sammlungen waren nicht erreichbar. Prüfe deine Verbindung und versuche es erneut.';

  @override
  String get publishedCollectionsNeedsNewerApp =>
      'Diese veröffentlichten Sammlungen benötigen eine neuere App-Version. Aktualisiere die App, um sie zu sehen.';

  @override
  String get publishedCollectionImport => 'Sammlung importieren';

  @override
  String get publishedCollectionUnsupported =>
      'Diese Sammlung benötigt eine neuere App-Version.';

  @override
  String get publishedCollectionNoCoveredFields => 'keine';

  @override
  String publishedCollectionSummary(int count, String version) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tänze',
      one: '$count Tanz',
    );
    return '$_temp0 · Version $version';
  }

  @override
  String publishedCollectionRightsLine(String label, String value) {
    return '$label: $value';
  }

  @override
  String get publishedCollectionLicenseLabel => 'Lizenz';

  @override
  String get licenseNone => 'Keine Lizenz';

  @override
  String get publishedCollectionGrantorLabel => 'Genehmigung von';

  @override
  String get publishedCollectionHolderLabel => 'Erteilt an';

  @override
  String get publishedCollectionBasisLabel => 'Grundlage';

  @override
  String get publishedCollectionCoversLabel => 'Umfasst';

  @override
  String get publishedCollectionNotImported =>
      'Noch nicht in deiner Bibliothek';

  @override
  String publishedCollectionInLibrary(int held, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$held von $total Tänzen in deiner Bibliothek',
      one: '$held von $total Tanz in deiner Bibliothek',
    );
    return '$_temp0';
  }

  @override
  String publishedCollectionUpdateAvailable(String version) {
    return 'Update verfügbar: Du hast Version $version';
  }

  @override
  String publishedCollectionNewerImported(String version) {
    return 'Du hast bereits eine neuere Version ($version), daher kann diese nicht importiert werden';
  }

  @override
  String get dialectEditorSectionMoveWordings => 'Wortlautvorlagen';

  @override
  String get dialectEditorMoveWordingsHelp =>
      'Optionale Vorlagen nur für die Anzeige ersetzen den normalen Satz einer Bewegung. Kanonischer Text und Suche bleiben unverändert.';

  @override
  String get dialectEditorMoveWordingsConditionalHelp =>
      'Bedingte Bewegungsvorlagen werden anhand der Parameter der Figur ausgewählt. Fülle alle aufgeführten Platzhalter aus; unvollständige bedingte Vorlagen werden ignoriert.';

  @override
  String dialectEditorMoveWordingsForceHelp(String example) {
    return 'Manche Platzhalter entfallen, wenn sie nichts beitragen, etwa die Hand bei einer Kette, wenn die Rolle sie bereits vorgibt. Setze ein ! vor einen Platzhalter, wie $example, um ihn immer anzuzeigen.';
  }

  @override
  String dialectEditorMoveWordingsConditionalLabel(String move) {
    return '$move (bedingt)';
  }

  @override
  String get dialectEditorMoveWordingBranchInOnly => 'Nur hinein';

  @override
  String get dialectEditorMoveWordingBranchOutOnly => 'Nur hinaus';

  @override
  String get dialectEditorMoveWordingBranchInAndOut => 'Hinein und hinaus';

  @override
  String get dialectEditorMoveWordingBranchNeither => 'Weder noch';

  @override
  String get dialectEditorMoveWordingBranchOrdinary => 'Gewöhnlich';

  @override
  String get dialectEditorMoveWordingBranchSingleFile => 'Hintereinander';

  @override
  String get dialectEditorAddMoveWording => 'Wortlautvorlage hinzufügen…';

  @override
  String get dialectEditorMoveWordingLabel => 'Anzeigevorlage';

  @override
  String dialectEditorMoveWordingSlots(String slots) {
    return 'Verfügbare Platzhalter: $slots';
  }

  @override
  String get dialectEditorMoveWordingInvalid =>
      'Diese Vorlage ist ungültig; daher wird der normale Wortlaut verwendet.';

  @override
  String dialectEditorMoveWordingSaveError(String figures) {
    return 'Behebe ungültige Wortlautvorlagen, bevor du speicherst: $figures';
  }

  @override
  String dialectEditorMoveWordingUnknownSlots(String slots) {
    return 'Unbekannte Platzhalter bleiben leer: $slots';
  }

  @override
  String dialectEditorMoveWordingMissingSlots(String slots) {
    return 'Diese Vorlage lässt verfügbare Platzhalter aus: $slots';
  }

  @override
  String get dialectEditorUserFigureGone =>
      'Eine deiner Figuren, nicht auf diesem Gerät';

  @override
  String get dialectEditorUserFigureNameHint =>
      'Wie dieser Dialekt deine Figur nennt';

  @override
  String get dialectEditorUserFigureNameSide =>
      'Deine Figur hat keine Seite, die %S füllen könnte, daher behält sie ihren eigenen Namen.';

  @override
  String dialectEditorUserFigureWordingUnknownSlots(String slots) {
    return 'Deine Figur hat kein $slots, daher wird sie mit ihrem eigenen Wortlaut gelesen, bis du diese Platzhalter entfernst.';
  }

  @override
  String dialectEditorMoveWordingOptionalSlots(String slots) {
    return 'Diese Vorlage lässt optionale Platzhalter aus: $slots';
  }

  @override
  String dialectEditorMoveWordingPreview(String preview) {
    return 'Vorschau: $preview';
  }

  @override
  String get gerundWordingHelp =>
      '„Nach einer anderen Figur“ zeigt, wie eine Figur lautet, wenn sie sagt, wie eine andere getanzt wird, zum Beispiel „ones lead up, neighbor turning single“.';

  @override
  String gerundWordingLine(String line) {
    return 'Nach einer anderen Figur: $line';
  }

  @override
  String get gerundWordingOpen => 'Selbst formulieren';

  @override
  String get gerundWordingLabel => 'Nach einer anderen Figur';

  @override
  String get gerundWordingRemove => 'Wortlaut der App verwenden';

  @override
  String gerundWordingOf(String move) {
    return '$move, nach einer anderen Figur';
  }

  @override
  String get dialectEditorMoveWordingsReset => 'Wortlautvorlagen zurücksetzen';

  @override
  String get dialectEditorMoveWordingsResetTitle =>
      'Wortlautvorlagen zurücksetzen?';

  @override
  String get dialectEditorMoveWordingsResetBody =>
      'Alle benutzerdefinierten Wortlautvorlagen werden entfernt.';

  @override
  String get dialectEditorMoveWordingConfirmTitle =>
      'Unvollständige Wortlautvorlagen speichern?';

  @override
  String dialectEditorMoveWordingConfirmBody(String figures) {
    return 'Diese Vorlagen lassen verfügbare Platzhalter aus und können Figurdetails verbergen:\n$figures\n\nTrotzdem speichern?';
  }

  @override
  String get settingsExperimentalShowCustomFiguresTitle => 'Eigene Figuren';

  @override
  String get settingsExperimentalShowCustomFiguresSubtitle =>
      'Lässt dich deine eigenen Figuren hinzufügen und bearbeiten und bietet sie beim Bearbeiten eines Tanzes an. Das Glossar ist dafür nicht nötig. Ausschalten blendet sie aus, löscht sie aber nicht.';

  @override
  String get settingsExperimentalCustomFiguresManageTitle => 'Eigene Figuren';

  @override
  String get settingsExperimentalCustomFiguresManageSubtitle =>
      'Eigene Figuren hinzufügen, bearbeiten und löschen.';

  @override
  String get customFiguresTitle => 'Eigene Figuren';

  @override
  String get customFiguresEmpty =>
      'Du hast noch keine eigenen Figuren erstellt. Wähle +, um eine hinzuzufügen.';

  @override
  String get customFiguresEmptyTitle => 'Noch keine eigenen Figuren';

  @override
  String get glossaryAddCustomFigure => 'Figur hinzufügen';

  @override
  String get customFiguresNewFigure => 'Figur hinzufügen';

  @override
  String get glossaryCustomMarker => 'Eigene';

  @override
  String get glossaryCustomNeedsRepair => 'Reparatur nötig';

  @override
  String get glossaryCustomNeedsRepairBody =>
      'Diese Figur kann so nicht verwendet werden: Eine ihrer Figuren oder einer ihrer Parameter ist nicht mehr gültig. Bearbeite sie, um sie zu reparieren.';

  @override
  String get glossaryCustomRenameNeeded => 'Umbenennung nötig';

  @override
  String get glossaryCustomRenameNeededBody =>
      'Eine andere Figur oder Abkürzung hat bereits diesen Namen. Benenne diese um, damit sich die beiden unterscheiden lassen.';

  @override
  String get glossaryCustomUnsupported => 'Neuere Version';

  @override
  String get glossaryCustomUnsupportedBody =>
      'Dieser Eintrag wurde mit einer neueren Version der App erstellt. Aktualisiere die App auf diesem Gerät, um ihn zu bearbeiten oder zu verwenden.';

  @override
  String glossaryCustomExpandsTo(int beats) {
    return 'Wird erweitert zu ($beats Schläge)';
  }

  @override
  String get glossaryCustomGone => 'Diese Figur wurde gelöscht.';

  @override
  String glossaryCustomDeleteTitle(String name) {
    return '„$name“ löschen?';
  }

  @override
  String get glossaryCustomDeleteBody =>
      'Sie wird aus deinem Glossar entfernt. Tänze, die du bereits damit gespeichert hast, behalten ihre Figuren.';

  @override
  String get glossaryNotes => 'Deine Notizen';

  @override
  String get glossaryNotesEmpty => 'Noch keine Notizen.';

  @override
  String get glossaryNotesAdd => 'Notizen hinzufügen';

  @override
  String get glossaryNotesEdit => 'Notizen bearbeiten';

  @override
  String get glossaryNotesEditTitle => 'Deine Notizen';

  @override
  String get glossaryNotesHint => 'Wie du sie callst, worauf zu achten ist…';

  @override
  String get glossaryNotesTooLong =>
      'Deine Notizen sind zu lang zum Speichern. Kürze sie und versuche es erneut.';

  @override
  String get glossaryOverBudget =>
      'Dein Glossar hat seine Größengrenze erreicht, daher konnte dies nicht gespeichert werden. Schaffe Platz, indem du andere Figuren oder Notizen löschst oder kürzt, und versuche es dann erneut.';

  @override
  String get compoundEditorTitleNew => 'Figur hinzufügen';

  @override
  String get compoundEditorTitleEdit => 'Figur bearbeiten';

  @override
  String get compoundEditorName => 'Name';

  @override
  String get compoundEditorDefinition => 'Definition';

  @override
  String get compoundEditorDefinitionHelper =>
      'Ein Satz, der in der Glossarliste angezeigt wird.';

  @override
  String get compoundEditorDescription => 'Weitere Details';

  @override
  String get compoundEditorKeywords => 'Andere Namen';

  @override
  String get compoundEditorKeywordsHelper => 'Optional. Mit Kommas trennen.';

  @override
  String get compoundEditorNotes => 'Notizen';

  @override
  String get compoundEditorOptional => 'Optional.';

  @override
  String get compoundEditorFieldRequired => 'Erforderlich';

  @override
  String get compoundEditorRequired =>
      'Gib der Figur einen Namen und eine Definition.';

  @override
  String get compoundEditorParams => 'Parameter';

  @override
  String get compoundEditorParamsHelp =>
      'Was du bei jeder Verwendung der Figur auswählst, etwa wer und welche Hand.';

  @override
  String get compoundEditorParamName => 'Parametername';

  @override
  String get compoundEditorParamKind => 'Typ';

  @override
  String get compoundEditorAddParam => 'Parameter hinzufügen';

  @override
  String get compoundEditorRemoveParam => 'Parameter entfernen';

  @override
  String get compoundEditorParamNames =>
      'Gib jedem Parameter einen eigenen Namen.';

  @override
  String get compoundEditorFigures => 'Figuren';

  @override
  String get compoundEditorFiguresHelp =>
      'Die Figuren, zu denen sie beim Speichern eines Tanzes wird, der Reihe nach.';

  @override
  String get compoundEditorBindings => 'Von Parametern ausgefüllt';

  @override
  String get compoundEditorBindingsHelp =>
      'Wähle für jede Figur, welche Einstellungen aus einem Parameter kommen. Die übrigen bleiben so, wie du sie eingestellt hast.';

  @override
  String compoundEditorFigureN(int number, String figure) {
    return 'Figur $number: $figure';
  }

  @override
  String get compoundBindingFixed => 'Wie in der Figur eingestellt';

  @override
  String compoundBindingOpposite(String param) {
    return 'Gegenteil von $param';
  }

  @override
  String compoundBindingUnavailable(String option, String reason) {
    return '$option (nicht verfügbar: $reason)';
  }

  @override
  String get compoundBindingNoName => 'hat noch keinen Namen';

  @override
  String compoundBindingWrongKind(String paramKind, String slotKind) {
    return 'ist vom Typ $paramKind, diese Einstellung vom Typ $slotKind';
  }

  @override
  String get compoundBindingNoOpposite => 'dieser Typ hat kein Gegenteil';

  @override
  String get compoundBindingNoSharedValues =>
      'kein Wert passt zu allen Einstellungen, die er ausfüllt';

  @override
  String compoundEditorNameTaken(String name) {
    return '„$name“ ist bereits der Name einer Figur oder Abkürzung. Wähle einen anderen Namen.';
  }

  @override
  String compoundEditorNameTakenHidden(String name) {
    return '„$name“ ist bereits der Name einer deiner eigenen Figuren. Diese stehen im Glossar, wenn Eigene Figuren eingeschaltet ist. Wähle einen anderen Namen.';
  }

  @override
  String compoundEditorNameTakenHiddenTerm(String name) {
    return '„$name“ ist bereits der Name eines deiner eigenen Begriffe. Diese stehen im Glossar, solange „Glossar anzeigen“ eingeschaltet ist. Wähle einen anderen Namen.';
  }

  @override
  String get compoundEditorNoFigures => 'Füge mindestens eine Figur hinzu.';

  @override
  String compoundEditorEmptyDomain(String param) {
    return 'Kein Wert von $param passt zu allen Einstellungen, die er ausfüllt.';
  }

  @override
  String get compoundEditorTooLarge =>
      'Diese Figur hat mehr Figuren oder Parameter, als sie aufnehmen kann.';

  @override
  String get compoundEditorBindingInvalid =>
      'Eine Einstellung einer Figur wird von einem Parameter ausgefüllt, der nicht mehr dazu passt. Prüfe „Von Parametern ausgefüllt“.';

  @override
  String get compoundEditorInvalidFigures =>
      'Eine der Figuren ist noch nicht vollständig oder gültig.';

  @override
  String compoundEditorOtherFormFigures(
    int count,
    String figureForm,
    String entryForm,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Figuren stammen',
      one: '1 Figur stammt',
    );
    return '$_temp0 aus $figureForm, nicht aus $entryForm. Stelle den Tanztyp zurück oder entferne sie.';
  }

  @override
  String get compoundEditorTooLong => 'Eines der Felder ist zu lang.';

  @override
  String get compoundEditorUnusedTitle =>
      'Einige Parameter werden nicht verwendet';

  @override
  String compoundEditorUnusedBody(String params) {
    return '$params füllt keine Einstellung einer Figur aus, daher ändert eine Auswahl nichts.';
  }

  @override
  String get compoundEditorUnusedBack => 'Zurück zum Editor';

  @override
  String get compoundEditorUnusedSave => 'Trotzdem speichern';

  @override
  String get glossaryEntryKindHeading => 'Was es ist';

  @override
  String get glossaryEntryKindHelp =>
      'Eine Kombination wird beim Speichern eines Tanzes zu eingebauten Figuren. Eine neue Figur bleibt eine einzelne Figur, mit deinem eigenen Wortlaut. Ein Begriff ist ein Wort, das du selbst definierst, ohne Figur; du kannst ihm später eine geben.';

  @override
  String get glossaryEntryKindHelpFiguresOnly =>
      'Eine Kombination wird beim Speichern eines Tanzes zu eingebauten Figuren. Eine neue Figur bleibt eine einzelne Figur, mit deinem eigenen Wortlaut.';

  @override
  String get glossaryEntryKindCombination => 'Kombination';

  @override
  String get glossaryEntryKindNewFigure => 'Neue Figur';

  @override
  String get glossaryEntryKindTerm => 'Begriff';

  @override
  String get glossaryAddTerm => 'Begriff hinzufügen';

  @override
  String get glossaryTermTitleNew => 'Neuer Begriff';

  @override
  String get glossaryTermMakeFigure => 'Zur Figur machen';

  @override
  String get glossaryTermMakeFigureTitle => 'Zur Figur machen';

  @override
  String get glossaryEntryFormLabel => 'Tanzform';

  @override
  String get glossaryEntryFormHelper =>
      'Die Art von Tanz, für die der Eintrag gedacht ist.';

  @override
  String get userFigureEditorParamNames =>
      'Beginne jeden Parameternamen mit einem Buchstaben, verwende nur Buchstaben, Ziffern und _ und gib jedem einen eigenen Namen. Ein Name darf nicht move, beats, text, eine Rolle, das Gegenstück eines anderen Parameters wie otherHand oder ein Wort sein, aus dem Bedingungen bestehen: if, then, else, not, and, or, is.';

  @override
  String userFigureEditorChoiceLabel(int number) {
    return 'Option $number';
  }

  @override
  String get userFigureEditorAddChoice => 'Option hinzufügen';

  @override
  String get userFigureEditorRemoveChoice => 'Option entfernen';

  @override
  String get userFigureEditorDefault => 'Standard';

  @override
  String get userFigureEditorNoDefault => 'Kein Standard';

  @override
  String get userFigureEditorFlagOff => 'Aus';

  @override
  String get userFigureEditorFlagLabel => 'Wortlaut, wenn an';

  @override
  String get userFigureEditorFlagLabelHelper =>
      'Erscheint im Wortlaut, wenn dies an ist, etwa „mit Schwung“.';

  @override
  String get userFigureEditorWording => 'Wortlaut';

  @override
  String userFigureEditorWordingHelp(String example) {
    return 'So liest sich die Figur in einem Tanz. Setze einen Parameter in geschweifte Klammern, wie $example; ein Teil in eckigen Klammern entfällt, wenn seine Parameter leer sind.';
  }

  @override
  String userFigureEditorWordingSlots(String slots) {
    return 'Du kannst verwenden: $slots';
  }

  @override
  String get userFigureEditorDefaultBeats => 'Standard-Schläge';

  @override
  String get userFigureEditorDefaultBeatsHelper =>
      'Ein Tanz kann sie bei jeder Verwendung der Figur ändern.';

  @override
  String userFigureEditorPreview(String text) {
    return 'Liest sich als: $text';
  }

  @override
  String get userFigureEditorPreviewUnavailable =>
      'Vervollständige den Wortlaut, um zu sehen, wie er sich liest.';

  @override
  String get userFigureEditorBadWording =>
      'Der Wortlaut ist unvollständig: Prüfe seine geschweiften und eckigen Klammern.';

  @override
  String userFigureEditorUnknownSlot(String slot) {
    return 'Der Wortlaut verwendet $slot, das kein Parameter dieser Figur ist.';
  }

  @override
  String userFigureEditorBadChoices(String param) {
    return 'Gib $param mindestens eine Option, jede mit einem eigenen Namen.';
  }

  @override
  String get userFigureEditorBadBeats =>
      'Standard-Schläge müssen zwischen 0 und 64 liegen.';

  @override
  String userFigureEditorUnusedBody(String params) {
    return 'Nicht im Wortlaut enthalten, daher ändert eine Auswahl nichts: $params.';
  }

  @override
  String get glossaryCustomWording => 'Wortlaut';

  @override
  String get glossaryCustomExample => 'Beispiel';

  @override
  String glossaryCustomDeleteTrash(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Tänze unter „Zuletzt gelöscht“ verwenden sie und behalten die zuletzt gespeicherten Zeilen.',
      one:
          '1 Tanz unter „Zuletzt gelöscht“ verwendet sie und behält die zuletzt gespeicherte Zeile.',
    );
    return '$_temp0';
  }

  @override
  String get glossaryCustomDeleteDefaults =>
      'Deine Standardfiguren in den Einstellungen verwenden sie und behalten ihren aktuellen Wortlaut als einfachen Text.';

  @override
  String glossaryCustomDeleteShorthands(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Deine $count Abkürzungen dafür bleiben, und wenn du sie eingibst, werden sie als gewöhnliche Zeilen gelesen.',
      one:
          'Deine Abkürzung dafür bleibt, und wenn du sie eingibst, wird sie als gewöhnliche Zeile gelesen.',
    );
    return '$_temp0';
  }

  @override
  String glossaryCustomDeleteUses(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Tänze verwenden sie. Sie wird aus deinem Glossar entfernt, und diese Tänze behalten ihren aktuellen Wortlaut als einfachen Text.',
      one:
          '1 Tanz verwendet sie. Sie wird aus deinem Glossar entfernt, und dieser Tanz behält seinen aktuellen Wortlaut als einfachen Text.',
      zero:
          'Kein Tanz in deiner Sammlung verwendet sie. Sie wird aus deinem Glossar entfernt.',
    );
    return '$_temp0';
  }

  @override
  String get danceEditorUserFigureUnavailable =>
      'Deine Figur ist nicht verfügbar, daher behält diese Zeile ihren jetzigen Wortlaut.';

  @override
  String get compoundEditorDiscardBody =>
      'Du hast nicht gespeicherte Änderungen an dieser Figur.';

  @override
  String compoundParamWithKind(String param, String kind) {
    return '$param ($kind)';
  }

  @override
  String get compoundParamKindDancers => 'Tanzende';

  @override
  String get compoundParamKindDancerList => 'Liste von Tanzenden';

  @override
  String get compoundParamKindDancerPair => 'Paar von Tanzenden';

  @override
  String get compoundParamKindHand => 'Hand';

  @override
  String get compoundParamKindShoulder => 'Schulter';

  @override
  String get compoundParamKindSpin => 'Drehrichtung';

  @override
  String get compoundParamKindDirection => 'Richtung';

  @override
  String get compoundParamKindFraction => 'Bruchteil';

  @override
  String get compoundParamKindRotation => 'Drehumfang';

  @override
  String get compoundParamKindPlaces => 'Plätze';

  @override
  String get compoundParamKindNumber => 'Zahl';

  @override
  String get compoundParamKindBeats => 'Schläge';

  @override
  String get compoundParamKindFlag => 'Ein/Aus';

  @override
  String get compoundParamKindChoice => 'Option';

  @override
  String get compoundParamKindText => 'Text';

  @override
  String wordingConditionsHelp(String example) {
    return 'Um es in manchen Fällen anders zu formulieren, verwende eckige Klammern mit if, then und else, wie $example';
  }

  @override
  String wordingConditionsNames(String names) {
    return 'Eine Bedingung kann prüfen: $names';
  }

  @override
  String wordingIssueUnclosedGroup(String context) {
    return 'Eine „[“ ist nicht geschlossen: „$context“. Füge „]“ dort ein, wo dieser Teil endet.';
  }

  @override
  String wordingIssueStrayCloseBracket(String context) {
    return 'Hier steht eine „]“ ohne „[“ davor, bei „$context“. Entferne sie oder füge „[“ dort ein, wo dieser Teil beginnt.';
  }

  @override
  String wordingIssueUnclosedSlot(
    String brace,
    String closeBrace,
    String context,
    String example,
  ) {
    return 'Die „$brace“ in „$context“ ist nicht geschlossen. Füge „$closeBrace“ nach dem Namen ein, wie $example.';
  }

  @override
  String wordingIssueStrayCloseBrace(
    String brace,
    String closeBrace,
    String context,
  ) {
    return 'Hier steht eine „$closeBrace“ ohne „$brace“ davor, bei „$context“. Entferne sie oder füge „$brace“ vor dem Namen ein.';
  }

  @override
  String wordingIssueBadSlot(String found, String fix) {
    return '„$found“ ist kein Platzhalter: Setze genau einen Namen in geschweifte Klammern, wie $fix.';
  }

  @override
  String wordingIssueConditionInBraces(String found, String fix) {
    return 'Geschweifte Klammern enthalten einen Namen, keine Bedingung: „$found“. Um einen Wortlaut nur in manchen Fällen zu zeigen, verwende eckige Klammern: $fix';
  }

  @override
  String wordingIssueTooLongStored(String max) {
    return 'Dieser Wortlaut ist zu lang zum Speichern: Gespeichert hat er mehr als $max Zeichen (eine Bedingung braucht gespeichert etwas mehr Platz als getippt). Kürze ihn oder verwende weniger Bedingungen.';
  }

  @override
  String wordingIssueMissingCondition(String word, String example) {
    return 'Schreibe nach „$word“, was geprüft werden soll, zum Beispiel „$example“.';
  }

  @override
  String wordingIssueMissingThen(String condition) {
    return 'Schreibe nach der Bedingung „$condition“ das Wort „then“ und den Wortlaut, der in diesem Fall gezeigt wird.';
  }

  @override
  String wordingIssueColonForThen(String condition) {
    return 'Schreibe „then“ statt „:“ nach „$condition“.';
  }

  @override
  String wordingIssueUnknownName(String found, String names) {
    return '„$found“ kann dieser Wortlaut nicht prüfen. Du kannst prüfen: $names.';
  }

  @override
  String wordingIssueUnknownNameSuggest(
    String found,
    String suggestion,
    String names,
  ) {
    return '„$found“ kann dieser Wortlaut nicht prüfen. Meintest du „$suggestion“? Du kannst prüfen: $names.';
  }

  @override
  String wordingIssueUnknownNameAfterIf(String found, String names) {
    return 'Eckige Klammern, die mit „if“ beginnen, enthalten eine Bedingung, und „$found“ kann dieser Wortlaut nicht prüfen. Du kannst prüfen: $names.';
  }

  @override
  String wordingIssueUnknownNameAfterIfSuggest(
    String found,
    String suggestion,
    String names,
  ) {
    return 'Eckige Klammern, die mit „if“ beginnen, enthalten eine Bedingung, und „$found“ kann dieser Wortlaut nicht prüfen. Meintest du „$suggestion“? Du kannst prüfen: $names.';
  }

  @override
  String wordingIssueNameInBraces(String name, String found) {
    return 'Schreibe den Namen in einer Bedingung ohne geschweifte Klammern: „$name“, nicht „$found“.';
  }

  @override
  String wordingIssueIsntForIsNot(String found, String fix) {
    return 'Schreibe „is not“ statt „$found“: „$fix“.';
  }

  @override
  String wordingIssueSymbolForWord(String word, String found, String fix) {
    return 'Schreibe „$word“ statt „$found“: „$fix“.';
  }

  @override
  String wordingIssueQuotedValue(String fix) {
    return 'Lass die Anführungszeichen weg: „$fix“.';
  }

  @override
  String wordingIssueUnknownValue(String found, String name, String values) {
    return '„$found“ ist keiner der Werte, die $name haben kann. $name kann sein: $values.';
  }

  @override
  String wordingIssueUnknownValueSuggest(
    String found,
    String name,
    String suggestion,
    String values,
  ) {
    return '„$found“ ist keiner der Werte, die $name haben kann. Meintest du „$suggestion“? $name kann sein: $values.';
  }

  @override
  String wordingIssueExpectedValue(
    String before,
    String name,
    String example,
    String values,
  ) {
    return 'Schreibe nach „$before“ einen Wert, den $name haben kann, wie „$example“. $name kann sein: $values.';
  }

  @override
  String wordingIssueListNeedsParens(String fix) {
    return 'Setze die Werte nach „is in“ in runde Klammern: „$fix“.';
  }

  @override
  String wordingIssueOneOfForIsIn(String word, String found, String fix) {
    return 'Schreibe „$word“ statt „$found“: „$fix“.';
  }

  @override
  String wordingIssueEmptyList(String example) {
    return 'Die Klammern nach „is in“ sind leer. Gib mindestens einen Wert an, wie „$example“.';
  }

  @override
  String wordingIssueUnclosedParen(String context, String before) {
    return 'Eine „(“ ist nicht geschlossen: „$context“. Füge „)“ nach „$before“ ein.';
  }

  @override
  String wordingIssueStrayCloseParen(String context) {
    return 'Hier steht eine „)“ ohne „(“ davor, bei „$context“. Entferne sie oder füge die „(“ dort ein, wo sie beginnt.';
  }

  @override
  String get wordingIssueEmptyParens =>
      'Zwischen „(“ und „)“ steht nichts. Setze eine Bedingung hinein oder entferne die Klammern.';

  @override
  String wordingIssueExpectedConnective(String before, String found) {
    return 'Schreibe nach „$before“ eines von „and“, „or“ oder „then“: „$found“ kann dort nicht stehen.';
  }

  @override
  String wordingIssueExpectedConnectiveInParens(String before, String found) {
    return 'Schreibe nach „$before“ eines von „and“, „or“ oder „)“: „$found“ kann dort nicht stehen.';
  }

  @override
  String wordingIssueExpectedConnectiveList(String before, String fix) {
    return 'Schreibe nach „$before“ eines von „and“, „or“ oder „then“. Um auf mehr als einen Wert zu prüfen, liste sie auf: „$fix“.';
  }

  @override
  String wordingIssueExpectedListSeparator(String before, String found) {
    return 'Setze in der Liste „$before“ ein Komma vor „$found“ oder beende die Liste mit „)“.';
  }

  @override
  String wordingIssueMixedAndOr(String found, String fixA, String fixB) {
    return '„$found“ mischt „and“ und „or“, daher ist unklar, was zuerst gilt. Füge Klammern hinzu: „$fixA“ oder „$fixB“.';
  }

  @override
  String wordingIssueFlagCompare(String name) {
    return '$name ist entweder ein oder aus und wird daher nicht mit einem Wert verglichen. Schreibe „if $name“ für ein oder „if not $name“ für aus.';
  }

  @override
  String wordingIssuePresenceOnly(String name) {
    return 'Bei $name lässt sich nur prüfen, ob es ausgefüllt ist. Schreibe „$name is empty“, „$name is not empty“ oder einfach „$name“.';
  }

  @override
  String wordingIssueNotANumber(String name, String op) {
    return '$name ist keine Zahl und kann daher nicht „$op“ etwas sein. Verwende „$name is …“ oder „$name is in (…)“.';
  }

  @override
  String wordingIssueExpectedNumber(String op, String example, String found) {
    return 'Schreibe nach „$op“ eine Zahl, wie $example: „$found“ ist keine.';
  }

  @override
  String wordingIssueNumberOutOfRange(
    String name,
    String min,
    String max,
    String found,
  ) {
    return '$name reicht von $min bis $max, daher liegt $found außerhalb des Bereichs.';
  }

  @override
  String wordingIssueNumberNotWhole(String name, String found) {
    return '$name zählt in ganzen Zahlen, daher kann $found keiner seiner Werte sein.';
  }

  @override
  String wordingIssueNumberNotQuarter(String name, String found) {
    return '$name geht in Vierteldrehungen, wie 0.25, 0.5, ¾ oder 1½, daher kann $found keiner seiner Werte sein.';
  }

  @override
  String wordingIssueNegatedComparison(String fix, String found) {
    return 'Schreibe „$fix“ statt „$found“.';
  }

  @override
  String wordingIssueAmbiguous(String found, String readingA, String readingB) {
    return '„$found“ lässt sich auf zwei Arten lesen: „$readingA“ oder „$readingB“. Schreibe die, die du meinst.';
  }

  @override
  String get wordingIssueSecondElse =>
      'Dieser Teil hat schon ein „else“, ein zweites kann nicht folgen. Gehört „else“ hier zum Wortlaut, setze diese Wörter in eigene eckige Klammern, wie „[everyone else]“.';

  @override
  String wordingIssueElseAfterWord(String phrase) {
    return '„else“ beginnt hier den Wortlaut für alle anderen Fälle. Meintest du die Wörter „$phrase“, setze sie in eigene eckige Klammern: „[$phrase]“.';
  }

  @override
  String wordingIssueOtherwiseWord(String found) {
    return '„$found“ wird hier als Wortlaut gezeigt. Um einen Wortlaut für alle anderen Fälle anzugeben, schreibe „else“.';
  }

  @override
  String wordingIssueEmptyMeansNoValue(String name, String fix) {
    return '„$name is empty“ prüft, ob $name keinen Wert hat, nicht auf seine Option „empty“. Um auf diese Option zu prüfen, schreibe „$fix“.';
  }

  @override
  String wordingIssueValueAfterConnective(
    String found,
    String word,
    String fixA,
    String fixB,
  ) {
    return '„$found“ nach „$word“ ist ein Wert, nichts, was geprüft wird. Wiederhole, was du prüfst, „$fixA“, oder liste die Werte auf: „$fixB“.';
  }

  @override
  String get wordingIssueNothingToTest =>
      'Dieser Wortlaut kann hier nichts prüfen: Die Figur, zu der er gehört, ist nicht auf diesem Gerät, oder diese Version der App kennt sie nicht, daher lassen sich seine Bedingungen nicht prüfen. Ändere ihn auf einem Gerät, das die Figur hat, oder entferne die Bedingung.';

  @override
  String wordingIssueTooLongTyped(String max) {
    return 'Dieser Wortlaut ist zu lang zum Lesen: Getippt hat er mehr als $max Zeichen. Kürze ihn.';
  }

  @override
  String wordingIssueTooDeep(String max) {
    return 'Dieser Wortlaut verschachtelt zu viele eckige oder runde Klammern ineinander: Höchstens $max lassen sich verschachteln. Entferne einige.';
  }

  @override
  String wordingIssueTooManyNots(String max) {
    return 'Diese Bedingung verschachtelt zu viele „not“ ineinander: höchstens $max. Entferne einige: Zwei „not“ hintereinander heben sich auf.';
  }

  @override
  String get settingsCallingCardsHeader => 'Calling-Karten';

  @override
  String get settingsCallingCardsEnableTitle => 'Calling-Karten drucken';

  @override
  String get settingsCallingCardsEnableSubtitle =>
      'Fügt dem Exportmenü eines Tanzes „Calling-Karte drucken“ hinzu und dem eines Programms „Calling-Karten drucken“: eine kleine Karte pro Tanz, gestaltet wie unten festgelegt.';

  @override
  String get settingsCallingCardsSizeTitle => 'Kartengröße';

  @override
  String settingsCallingCardsSizeIndexCard(String size) {
    return 'Karteikarte, $size';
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
  String get settingsCallingCardsSizeCustom => 'Eigene Größe';

  @override
  String get settingsCallingCardsWidthLabel => 'Breite';

  @override
  String get settingsCallingCardsHeightLabel => 'Höhe';

  @override
  String get settingsCallingCardsUnitLabel => 'Einheit';

  @override
  String get settingsCallingCardsUnitInches => 'Zoll';

  @override
  String get settingsCallingCardsUnitMillimetres => 'Millimeter';

  @override
  String get settingsCallingCardsSizeInvalid =>
      'Jede Seite muss zwischen 1 und 14 Zoll (26 bis 355 mm) liegen.';

  @override
  String get settingsCallingCardsLandscapeTitle => 'Querformat';

  @override
  String get settingsCallingCardsLandscapeSubtitle =>
      'Mit der langen Seite oben drucken.';

  @override
  String get settingsCallingCardsLayoutTitle => 'Kartenlayout';

  @override
  String get settingsCallingCardsLayoutSubtitle =>
      'Wähle, was auf jede Karte kommt und wohin.';

  @override
  String get callingCardEditorTitle => 'Layout der Calling-Karte';

  @override
  String get callingCardEditorFieldLabel => 'Layout';

  @override
  String get callingCardEditorAutosaveHint =>
      'Änderungen werden beim Tippen gespeichert.';

  @override
  String get callingCardEditorReset => 'Auf Standard zurücksetzen';

  @override
  String get callingCardEditorResetConfirmTitle => 'Layout zurücksetzen?';

  @override
  String get callingCardEditorResetConfirmBody =>
      'Dein Layout wird durch das Standardlayout ersetzt.';

  @override
  String get callingCardEditorReplaced => 'Layout ersetzt.';

  @override
  String get callingCardEditorPreviewTitle => 'Vorschau';

  @override
  String callingCardEditorPreviewCaption(String size) {
    return 'Ein Beispieltanz auf einer Karte von $size.';
  }

  @override
  String get callingCardEditorPreviewError =>
      'Die Vorschau konnte nicht gezeichnet werden. Versuche es erneut.';

  @override
  String callingCardEditorPreviewShrunk(int percent) {
    return 'Der Text wird auf $percent % verkleinert, damit er auf diese Karte passt.';
  }

  @override
  String get callingCardEditorPreviewOverflow =>
      'Diese Karte passt nicht einmal in halber Größe, daher ist ihr unteres Ende abgeschnitten. Nimm einen Block heraus oder ergänze lines= bei einem langen.';

  @override
  String get callingCardEditorIssuesTitle =>
      'Zeilen, die nicht gelesen werden konnten';

  @override
  String callingCardIssueUnknownBlock(int line, String name) {
    return 'Zeile $line: „$name“ ist kein Block. Die Blöcke stehen unter „So schreibst du ein Layout“.';
  }

  @override
  String callingCardIssueUnknownOption(int line, String name) {
    return 'Zeile $line: Dieser Block hat keine Option „$name“.';
  }

  @override
  String callingCardIssueBadValue(int line, String option, String value) {
    return 'Zeile $line: „$value“ passt nicht zu $option.';
  }

  @override
  String callingCardIssueUnclosedQuote(int line) {
    return 'Zeile $line: Ein Anführungszeichen wird nie geschlossen, daher wird die ganze Zeile übersprungen.';
  }

  @override
  String callingCardIssueMissingText(int line) {
    return 'Zeile $line: text braucht Wörter in Anführungszeichen, etwa text \"Called by me\".';
  }

  @override
  String callingCardIssueCardNotAlone(int line) {
    return 'Zeile $line: card legt die ganze Karte fest und braucht daher eine eigene Zeile.';
  }

  @override
  String callingCardIssueEmptyBlock(int line) {
    return 'Zeile $line: Auf einer Seite eines | steht nichts.';
  }

  @override
  String get callingCardHelpTitle => 'So schreibst du ein Layout';

  @override
  String get callingCardHelpIntro =>
      'Jede Zeile ist eine Reihe der Karte, von oben nach unten. Beginne die Zeile mit dem Namen eines Blocks und füge danach Optionen hinzu. Setze | zwischen Blöcke, um sie nebeneinander zu stellen. Eine Zeile, die mit # beginnt, ist eine Notiz für dich und wird nicht gedruckt.';

  @override
  String get callingCardHelpFields =>
      'Ein Block druckt nur, was der Tanz hat, und nur Felder, die unter Einstellungen ▸ Sammlung ▸ Geteilte Tanzfelder eingeschaltet sind. Eine Reihe ohne Inhalt nimmt keinen Platz ein. Ist eine Karte zu voll, wird alles darauf gleichmäßig verkleinert, bis zur halben Größe.';

  @override
  String get callingCardHelpTapToInsert =>
      'Tippe auf einen Namen, um ihn deinem Layout hinzuzufügen.';

  @override
  String get callingCardHelpBlocksTitle => 'Blöcke';

  @override
  String get callingCardHelpOptionsTitle => 'Optionen';

  @override
  String get callingCardHelpExamplesTitle => 'Beispiele';

  @override
  String get callingCardHelpExampleUse => 'Dieses Layout verwenden';

  @override
  String get callingCardHelpBlockTitle => 'Der Titel des Tanzes.';

  @override
  String get callingCardHelpBlockAuthors =>
      'Wer den Tanz geschrieben hat und wann, dann wer ihn interpretiert hat und wann.';

  @override
  String get callingCardHelpBlockFormation =>
      'Die Formation, etwa Improper oder Becket.';

  @override
  String get callingCardHelpBlockLevel => 'Das Niveau des Tanzes.';

  @override
  String get callingCardHelpBlockMeta =>
      'Formation, Niveau, Mixer, Status und Phrase in einer Zeile, jeweils mit Bezeichnung.';

  @override
  String get callingCardHelpBlockMusic =>
      'Taktart und Tonart der Melodie sowie der Barnes-Verweis in einer Zeile.';

  @override
  String get callingCardHelpBlockFigures =>
      'Die Figuren, nach Phrasen gruppiert (A1, A2, B1, B2), mit ihrer Länge: in Schlägen, bei einem englischen Tanz in Takten.';

  @override
  String get callingCardHelpBlockNotes => 'Deine Calling-Notizen.';

  @override
  String get callingCardHelpBlockWalkthrough => 'Der Ablauf.';

  @override
  String get callingCardHelpBlockHook => 'Der Hook des Tanzes.';

  @override
  String get callingCardHelpBlockTunes => 'Vorgeschlagene Melodien.';

  @override
  String get callingCardHelpBlockSources => 'Veröffentlichte Quellen.';

  @override
  String get callingCardHelpBlockProgram =>
      'Der Titel des Programms, wenn du ein Programm druckst.';

  @override
  String get callingCardHelpBlockNumber =>
      'Die Stelle des Tanzes im Programm (1, 2, 3 oder Alternative), wenn du ein Programm druckst.';

  @override
  String get callingCardHelpBlockText => 'Eigene Wörter, in Anführungszeichen.';

  @override
  String get callingCardHelpBlockRule => 'Eine Linie quer über die Karte.';

  @override
  String get callingCardHelpBlockSpace =>
      'Ein Abstand, in Punkt (72 pro Zoll).';

  @override
  String get callingCardHelpBlockCard =>
      'Einstellungen für die ganze Karte: margin ist der Abstand zum Rand, in Punkt.';

  @override
  String get callingCardHelpOptionSize => 'Textgröße, in Punkt.';

  @override
  String get callingCardHelpOptionStyle => 'Fetter oder schräger Text.';

  @override
  String get callingCardHelpOptionAlign =>
      'Wo der Text in seinem Bereich steht.';

  @override
  String get callingCardHelpOptionColor =>
      'Text- oder Linienfarbe, als Hex-Code.';

  @override
  String get callingCardHelpOptionLines =>
      'Höchstens so viele Zeilen eines langen Blocks drucken.';

  @override
  String get callingCardHelpOptionLabel =>
      'Wörter vor dem Text. label=\"\" druckt keine.';

  @override
  String get callingCardHelpOptionWidth =>
      'In einer Reihe nimmt ein Block mit width=2 doppelt so viel Platz ein wie einer mit width=1.';

  @override
  String get callingCardHelpOptionFigures =>
      'Für figures: die Längen, die eigenen Notizen der Figuren, die Phrasennamen oder die Linien zwischen den Phrasen weglassen.';

  @override
  String get callingCardHelpOptionThickness =>
      'Wie dick eine Linie ist, in Punkt.';

  @override
  String get callingCardExampleClassic => 'Klassisch';

  @override
  String get callingCardExampleBigPrint => 'Große Schrift';

  @override
  String get callingCardExampleProgram => 'Programmabend';

  @override
  String get callingCardExampleTeaching => 'Lernkarte';

  @override
  String get callingCardSampleTitle => 'Beispiel-Contra';

  @override
  String get callingCardSampleAuthor => 'A. Caller';

  @override
  String get callingCardSampleNotes =>
      'Zum Weiterrücken entlang der Reihe nach links gleiten.';

  @override
  String get callingCardSampleFigureNote => 'Für die ganze Drehung festhalten.';

  @override
  String get callingCardSampleProgram => 'Tanzabend am Freitag';

  @override
  String get exportPrintCallingCard => 'Calling-Karte drucken';

  @override
  String get exportPrintCallingCards => 'Calling-Karten drucken';

  @override
  String exportCallingCardsCutOff(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Karten haben nicht gepasst und sind unten abgeschnitten.',
      one: '1 Karte hat nicht gepasst und ist unten abgeschnitten.',
    );
    return '$_temp0';
  }

  @override
  String get callingCardHelpOptionHighlight =>
      'Für figures: Bewegungen fett in Dunkelrot, Tanzende fett und Mengen wie ½ oder 3 places in Blaugrau.';

  @override
  String get settingsCallingCardsSheetsTitle => 'Mehrere Karten pro Seite';

  @override
  String get settingsCallingCardsSheetsSubtitle =>
      'Auf normales Papier drucken, so viele Karten pro Seite wie passen, mit Markierungen zum Zuschneiden. Das Papier wählst du beim Drucken. Ein einzelner Tanz wird so gedruckt; bei einem Programm oder ausgewählten Tänzen wählst du jedes Mal neu, ausgehend von dieser Einstellung.';

  @override
  String get exportCallingCardsBiggerThanPaper =>
      'Diese Karten sind größer als das Papier, daher wurde jede verkleinert und einzeln auf eine Seite gedruckt.';

  @override
  String get callingCardsPrintPromptTitle => 'Calling-Karten drucken';

  @override
  String get callingCardsPrintPromptSheets => 'Mehrere Karten pro Seite';

  @override
  String get callingCardsPrintPromptSheetsDetail =>
      'Auf normalem Papier, mit Markierungen zum Zuschneiden';

  @override
  String get callingCardsPrintPromptOnePerPage => 'Eine Karte pro Seite';

  @override
  String get callingCardsPrintPromptOnePerPageDetail =>
      'Jede Seite hat die Größe der Karte, für Karteikarten';

  @override
  String get callingCardsPrintPromptConfirm => 'Drucken';

  @override
  String get collectionPrintCallingCards => 'Calling-Karten drucken';

  @override
  String get callingCardsPrintJobName => 'Calling-Karten';

  @override
  String get collectionPrintCallingCardsNoneLeft =>
      'Keiner dieser Tänze ist mehr in deiner Sammlung, daher gibt es nichts zu drucken.';

  @override
  String get collectionPrintCallingCardsError =>
      'Diese Calling-Karten konnten nicht gedruckt werden. Deine Tänze sind unverändert. Versuche es erneut.';

  @override
  String get settingsProgramTemplatesTitle => 'Programmvorlagen';

  @override
  String settingsProgramTemplatesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Vorlagen',
      one: '1 Vorlage',
      zero: 'Noch keine Vorlagen',
    );
    return '$_temp0';
  }

  @override
  String get settingsProgramTemplateDefaultTitle => 'Standardvorlage';

  @override
  String get settingsProgramTemplateDefaultSubtitle =>
      'Womit ein neues Programm beginnt, wenn du nicht gefragt wirst.';

  @override
  String get settingsProgramTemplatesMigratedName => 'Startprogramm';

  @override
  String get programTemplateBlankProgram => 'Leeres Programm';

  @override
  String get programTemplateDefaultBadge => 'Standard';

  @override
  String get programTemplateChooserTitle => 'Mit einer Vorlage beginnen';

  @override
  String get programTemplateNew => 'Neue Vorlage';

  @override
  String get programTemplatesEmptyTitle => 'Noch keine Vorlagen';

  @override
  String get programTemplatesEmptyBody =>
      'Eine Vorlage ist eine Startliste mit Tänzen, Notizen und Pausen für eine Art von Abend. Ab zwei Vorlagen fragt „Neues Programm“, womit du beginnen möchtest.';

  @override
  String get programTemplateNameLabel => 'Name der Vorlage';

  @override
  String get programTemplateRename => 'Umbenennen';

  @override
  String get programTemplateRenameTitle => 'Vorlage umbenennen';

  @override
  String programTemplateCopyName(String name) {
    return '$name (Kopie)';
  }

  @override
  String get programTemplateUntitled => 'Unbenannte Vorlage';

  @override
  String programTemplateSlotCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Slots',
      one: '1 Slot',
      zero: 'Leer',
    );
    return '$_temp0';
  }

  @override
  String programTemplateDefaultWithSlots(String slots) {
    return 'Standard · $slots';
  }

  @override
  String programTemplateActionsTooltip(String name) {
    return 'Aktionen für $name';
  }

  @override
  String get programTemplateEditorTitle => 'Vorlage bearbeiten';

  @override
  String get programTemplateSlotsHeader => 'Slots';

  @override
  String get programTemplateSlotsSubtitle =>
      'Tänze, Notizen und Pausen, mit denen ein Programm aus dieser Vorlage beginnt.';

  @override
  String get programTemplatesLoadError =>
      'Deine Programmvorlagen konnten nicht geladen werden.';

  @override
  String get programTemplateSaveError =>
      'Die Änderung an deinen Vorlagen konnte nicht gespeichert werden. Versuche es noch einmal.';

  @override
  String get settingsSuggestionsHeader => 'Vorschläge';

  @override
  String get settingsSuggestionsEnabledTitle => 'Den nächsten Tanz vorschlagen';

  @override
  String get settingsSuggestionsEnabledSubtitle =>
      'Fügt den Menüs „Sortieren“ der Tanzlisten im Programmeditor „Vorgeschlagen“ hinzu. Es ordnet die Tänze für die Stelle, an die der neue Tanz kommt, und sagt, warum.';

  @override
  String get settingsSuggestionsInPerformSwapTitle =>
      'In „Diesen Tanz tauschen“ im Perform-Modus verwenden';

  @override
  String get settingsSuggestionsInPerformSwapSubtitle =>
      'Wenn du im Perform-Modus einen Tanz tauschst, stehen die Tänze unter „Deine Alternativen“ in der Reihenfolge, die am besten zu dieser Stelle im Programm passt, mit Begründung. Nichts wird ausgelassen.';

  @override
  String get settingsSuggestionsEditorTitle => 'Worauf Vorschläge achten';

  @override
  String get settingsSuggestionsEditorSubtitle =>
      'Wähle, wie stark jeder Punkt zählt, wenn Tänze vorgeschlagen werden.';

  @override
  String get suggestionFactorMatrixVarietyTitle => 'Abwechslung in der Matrix';

  @override
  String get suggestionFactorMatrixVarietyHelp =>
      'Bevorzugt Tänze mit Bewegungen, die das Programm noch nicht verwendet. Meidet Bewegungen auf denselben Schlägen wie im Tanz davor.';

  @override
  String get suggestionFactorFormationBalanceTitle => 'Ausgewogene Formationen';

  @override
  String get suggestionFactorFormationBalanceHelp =>
      'Hält einen Contra-Abend nahe der üblichen Mischung: etwa zwei Drittel Improper, ein Drittel Becket und jede andere Formation höchstens ein- oder zweimal.';

  @override
  String get suggestionFactorDifficultyCurveTitle => 'Schwierigkeitsverlauf';

  @override
  String get suggestionFactorDifficultyCurveHelp =>
      'Passt die Schwierigkeit des Abends an einen Verlauf an.';

  @override
  String get suggestionFactorVenueRecencyTitle =>
      'Kürzlich an diesem Veranstaltungsort gecallt';

  @override
  String get suggestionFactorVenueRecencyHelp =>
      'Meidet Tänze, die kürzlich am Veranstaltungsort des Programms gecallt wurden. Ein Programm ohne Veranstaltungsort überspringt diesen Punkt.';

  @override
  String get suggestionWeightOff => 'Aus';

  @override
  String get suggestionWeightALittle => 'Ein wenig';

  @override
  String get suggestionWeightALot => 'Stark';

  @override
  String suggestionWeightSemantic(String factor) {
    return 'Wie stark $factor zählt';
  }

  @override
  String get suggestionCurveShapeLabel => 'Verlauf';

  @override
  String get suggestionCurveBuildThenEase => 'Steigern, dann ausklingen lassen';

  @override
  String get suggestionCurveEven => 'Gleichmäßig';

  @override
  String get suggestionsResetDefaults => 'Auf Standard zurücksetzen';

  @override
  String get suggestionsResetDone =>
      'Vorschläge achten wieder auf die Standardpunkte.';

  @override
  String get suggestionsNewerVersion =>
      'Diese Auswahl wurde von einer neueren App-Version gespeichert und kann hier nicht geändert werden. Aktualisiere die App, um sie zu ändern.';

  @override
  String get collectionSortSuggested => 'Vorgeschlagen';

  @override
  String suggestionReasonNewMoves(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count neue Bewegungen für heute Abend',
      one: 'Eine neue Bewegung für heute Abend',
    );
    return '$_temp0';
  }

  @override
  String suggestionReasonBeatOverlapPrevious(String move) {
    return '$move auf denselben Schlägen wie im Tanz davor';
  }

  @override
  String suggestionReasonBeatOverlapNext(String move) {
    return '$move auf denselben Schlägen wie im Tanz danach';
  }

  @override
  String suggestionReasonSameFormationPrevious(String formation) {
    return '$formation wie der Tanz davor';
  }

  @override
  String suggestionReasonSameFormationNext(String formation) {
    return '$formation wie der Tanz danach';
  }

  @override
  String suggestionReasonFormationCommon(int count, String formation) {
    return 'Heute Abend schon $count Tänze in $formation';
  }

  @override
  String suggestionReasonFirstFormation(String formation) {
    return '$formation: der erste heute Abend';
  }

  @override
  String suggestionReasonFormationBelowShare(String formation) {
    return 'Heute Abend weniger Tänze in $formation als üblich';
  }

  @override
  String suggestionReasonUncommonFormations(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Heute Abend schon $count Tänze in selteneren Formationen',
      one: 'Heute Abend schon ein Tanz in einer selteneren Formation',
    );
    return '$_temp0';
  }

  @override
  String suggestionReasonFormationRun(int count, String formation) {
    return 'Wären $count Tänze in $formation hintereinander';
  }

  @override
  String get suggestionReasonFitsCurve =>
      'Passt hier zum Schwierigkeitsverlauf';

  @override
  String get suggestionReasonHarderThanCurve =>
      'Schwerer, als der Schwierigkeitsverlauf hier vorsieht';

  @override
  String get suggestionReasonEasierThanCurve =>
      'Leichter, als der Schwierigkeitsverlauf hier vorsieht';

  @override
  String suggestionReasonCalledHereRecently(String venue, String date) {
    return 'Am $date in $venue gecallt';
  }

  @override
  String suggestionReasonNotCalledHereSince(String venue, String date) {
    return 'Seit $date nicht in $venue gecallt';
  }

  @override
  String suggestionReasonNeverCalledHere(String venue) {
    return 'Noch nie in $venue gecallt';
  }

  @override
  String get suggestionReasonVenueSkipped =>
      'Kürzlich an diesem Veranstaltungsort gecallt: übersprungen, weil das Programm keinen Veranstaltungsort hat';

  @override
  String get suggestionReasonNoFactor =>
      'Keiner der Punkte hat diesen Tanz verschoben';

  @override
  String get suggestionReasonEnglishNotCovered =>
      'Vorschläge berücksichtigen englische Tänze noch nicht';

  @override
  String suggestionReasonPhraseOverlapPrevious(String move) {
    return '$move in derselben Phrase wie im Tanz davor';
  }

  @override
  String suggestionReasonPhraseOverlapNext(String move) {
    return '$move in derselben Phrase wie im Tanz danach';
  }

  @override
  String suggestionReasonBeatOverlapAfterDance(String move, String dance) {
    return '$move auf denselben Schlägen wie in $dance direkt davor';
  }

  @override
  String suggestionReasonBeatOverlapBeforeDance(String move, String dance) {
    return '$move auf denselben Schlägen wie in $dance direkt danach';
  }

  @override
  String suggestionReasonPhraseOverlapAfterDance(String move, String dance) {
    return '$move in derselben Phrase wie in $dance direkt davor';
  }

  @override
  String suggestionReasonPhraseOverlapBeforeDance(String move, String dance) {
    return '$move in derselben Phrase wie in $dance direkt danach';
  }

  @override
  String suggestionReasonSameFormationAfterDance(
    String formation,
    String dance,
  ) {
    return '$formation wie $dance direkt davor';
  }

  @override
  String suggestionReasonSameFormationBeforeDance(
    String formation,
    String dance,
  ) {
    return '$formation wie $dance direkt danach';
  }

  @override
  String get suggestionReasonAlreadyInProgram => 'Schon in diesem Programm';

  @override
  String get suggestionRankingFailed =>
      'Die Tänze konnten nicht gereiht werden, daher stehen sie in der üblichen Reihenfolge.';

  @override
  String suggestionWhyTooltip(String title) {
    return 'Warum $title hier vorgeschlagen wird';
  }

  @override
  String suggestionWhyTitle(String title) {
    return 'Warum $title';
  }

  @override
  String suggestionWhyRaises(String reason) {
    return 'Hebt ihn an: $reason';
  }

  @override
  String suggestionWhyLowers(String reason) {
    return 'Senkt ihn: $reason';
  }

  @override
  String suggestionWouldBreak(int count, String rules) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Würde $count Regeln verletzen: $rules',
      one: 'Würde verletzen: $rules',
    );
    return '$_temp0';
  }

  @override
  String suggestionWouldBreakSemantic(int count, String rules) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Würde $count Abendregeln verletzen: $rules',
      one: 'Würde die Abendregel verletzen: $rules',
    );
    return '$_temp0';
  }

  @override
  String get figureParamSearchDancersHint => 'Tanzende suchen';

  @override
  String get exportAddToCalendar => 'Zum Kalender hinzufügen (.ics)';

  @override
  String get programsExportCalendar => 'Kalender exportieren (.ics)';

  @override
  String get exportCalendarPickTitle => 'Kalender exportieren';

  @override
  String get exportCalendarPickBody =>
      'Wähle die Programme für die Kalenderdatei aus.';

  @override
  String get exportCalendarShowPast => 'Vergangene Programme anzeigen';

  @override
  String get exportCalendarNoUpcoming =>
      'Keine kommenden Programme zum Auflisten. Archivierte Programme werden hier nicht aufgelistet. Schalte „Vergangene Programme anzeigen“ ein, um ein früheres auszuwählen.';

  @override
  String get exportCalendarNoDated =>
      'Noch kein Programm hat ein Veranstaltungsdatum. Gib einem Programm ein Datum, um es zu einem Kalender hinzuzufügen.';

  @override
  String get exportCalendarPickConfirm => 'Exportieren';

  @override
  String get exportCalendarAddressTitle =>
      'Adresse des Veranstaltungsorts einschließen?';

  @override
  String get exportCalendarAddressBody =>
      'Die Kalenderdatei nennt den Veranstaltungsort. Seine Adresse wird weggelassen, außer du schließt sie ein. Kalender werden oft synchronisiert oder mit anderen geteilt.';

  @override
  String get exportCalendarAddressInclude =>
      'Adresse des Veranstaltungsorts einschließen';

  @override
  String get exportCalendarDialogTitle => 'Kalenderdatei exportieren';

  @override
  String get exportCalendarDialogMessage =>
      'Wähle, wie diese Kalenderdatei übergeben werden soll.';

  @override
  String get exportCalendarSavedGeneric => 'Kalenderdatei gespeichert.';

  @override
  String get exportCalendarSaveError =>
      'Diese Kalenderdatei konnte nicht gespeichert werden. Versuche es erneut.';

  @override
  String get exportCalendarShareError =>
      'Diese Kalenderdatei konnte nicht geteilt werden. Versuche es erneut.';

  @override
  String get importErrorNotACalendar =>
      'Diese Adresse hat keinen Kalender geliefert. Nutze bei einem Google Kalender seine Adresse im iCal-Format (Einstellungen und Freigabe ▸ Kalender integrieren), nicht den normalen Link.';

  @override
  String get importFromCalendar => 'Aus Kalender';

  @override
  String get importProgramFromCalendar => 'Aus Kalender importieren';

  @override
  String get calendarImportTitle => 'Aus Kalender importieren';

  @override
  String get calendarImportImport => 'Importieren';

  @override
  String get calendarAddressLabel => 'Kalenderadresse';

  @override
  String get calendarAddressHelper =>
      'Die iCal-Adresse des Kalenders, beginnend mit https:// oder webcal://. Die geheime Adresse eines privaten Kalenders funktioniert auch; behalte sie für dich.';

  @override
  String get calendarImportFetch => 'Termine abrufen';

  @override
  String get calendarImportFailed =>
      'Import aus dem Kalender fehlgeschlagen. Versuche es erneut.';

  @override
  String get calendarImportUntitled => 'Unbenannter Termin';

  @override
  String calendarImportCommitted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Programmentwürfe aus deinem Kalender hinzugefügt.',
      one: '1 Programmentwurf aus deinem Kalender hinzugefügt.',
    );
    return '$_temp0';
  }

  @override
  String get calendarImportNothingFound => 'Keine Termine im Zeitraum.';

  @override
  String calendarImportSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count neue Termine.',
      one: '1 neuer Termin.',
      zero: 'Keine neuen Termine.',
    );
    return '$_temp0';
  }

  @override
  String get calendarImportNewHeader => 'Neu in deinem Kalender';

  @override
  String get calendarImportDeletedHeader => 'Diese Programme hast du gelöscht';

  @override
  String get calendarImportDeletedNote =>
      'Du hast das Programm zu diesem Termin gelöscht. Hake es an, um es erneut zu importieren.';

  @override
  String get calendarImportAlreadyHeader => 'Bereits importiert';

  @override
  String get calendarImportFromThisAppHeader => 'Aus dieser App';

  @override
  String get calendarImportUnreadableHeader =>
      'Wiederkehrende Termine, die die App nicht lesen kann';

  @override
  String get calendarImportUnreadableBody =>
      'Diese wiederholen sich auf eine Weise, die die App nicht versteht, daher werden sie nicht importiert.';

  @override
  String calendarImportSkippedNoUid(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Termine haben keine Kennung und wurden übersprungen.',
      one: '1 Termin hat keine Kennung und wurde übersprungen.',
    );
    return '$_temp0';
  }

  @override
  String calendarImportTruncated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Der Kalender hat mehr als $count anstehende oder wiederkehrende Termine. Nur die ersten $count wurden gelesen.',
    );
    return '$_temp0';
  }

  @override
  String get calendarImportDeviceTimeZoneNote =>
      'Zeiten, die dein Kalender in UTC speichert, werden in der Zeitzone dieses Geräts angezeigt. Wenn du in einer anderen Zeitzone importierst, behalten diese Termine die Zeiten jener Zeitzone.';

  @override
  String get calendarSettingsHeader => 'Kalender';

  @override
  String get calendarSettingsSaveError =>
      'Diese Einstellung konnte nicht gespeichert werden. Versuche es erneut.';

  @override
  String get calendarAddressSet => 'Festgelegt. Tippe, um sie zu ändern.';

  @override
  String get calendarAddressNotSet => 'Nicht festgelegt';

  @override
  String get calendarWindowTitle => 'Welche Termine';

  @override
  String get calendarWindowSubtitle =>
      'Termine ab heute bis so weit voraus. Wiederkehrende Termine werden nur 30 Tage voraus gelesen.';

  @override
  String calendarWindowOption(int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: '$months Monate',
      one: '1 Monat',
    );
    return '$_temp0';
  }

  @override
  String get calendarTitleFilterTitle => 'Nur Termine, deren Titel enthält';

  @override
  String get calendarTitleFilterHelper =>
      'Für einen Kalender, der auch andere Termine enthält. Leer lassen für alle Termine.';

  @override
  String get calendarTitleFilterNone => 'Alle Termine';

  @override
  String calendarTitleFilterValue(String filter) {
    return '„$filter“';
  }

  @override
  String get calendarPullNowTitle => 'Jetzt abrufen';

  @override
  String get calendarPullNowSubtitle =>
      'Den Kalender lesen und Termine auswählen, die als Programmentwürfe hinzugefügt werden.';

  @override
  String get collectionExportCsv => 'Als CSV exportieren';

  @override
  String get settingsExportDancesCsvTitle => 'Tänze als Tabelle exportieren';

  @override
  String get settingsExportDancesCsvSubtitle =>
      'Alle Tänze deiner Sammlung als CSV-Datei für Excel, Numbers oder Google Sheets. Es gelten die Regeln fürs Teilen, dazu kommen deine Sternbewertungen. Das ist keine Sicherung und lässt sich nicht wiederherstellen.';

  @override
  String get settingsExportDancesCsvAction => 'Exportieren';

  @override
  String get exportCsvDialogTitle => 'Tabelle exportieren (CSV)';

  @override
  String get exportCsvDialogMessage =>
      'Wähle, wie diese Tabellendatei bereitgestellt werden soll. Sie lässt sich in Excel, Numbers, LibreOffice oder Google Sheets öffnen.';

  @override
  String get exportCsvSavedGeneric => 'Tabelle gespeichert.';

  @override
  String get exportCsvSaveError =>
      'Diese Tabelle konnte nicht gespeichert werden. Versuche es erneut.';

  @override
  String get exportCsvShareError =>
      'Diese Tabelle konnte nicht geteilt werden. Versuche es erneut.';

  @override
  String get exportCsvError =>
      'Diese Tabelle konnte nicht erstellt werden. Versuche es erneut.';

  @override
  String get exportCsvInProgress => 'Tabelle wird vorbereitet…';

  @override
  String get csvDancesFileStem => 'tänze';

  @override
  String get csvColumnTitle => 'Titel';

  @override
  String get csvColumnAuthors => 'Autoren';

  @override
  String get csvColumnInterpreters => 'Interpretiert von';

  @override
  String get csvColumnForm => 'Typ';

  @override
  String get csvColumnFormation => 'Formation';

  @override
  String get csvColumnProgression => 'Progression';

  @override
  String get csvColumnLevel => 'Niveau';

  @override
  String get csvColumnMixedLevel => 'Gemischtes Niveau';

  @override
  String get csvColumnMixer => 'Mixer';

  @override
  String get csvColumnStatus => 'Status';

  @override
  String get csvColumnRating => 'Bewertung';

  @override
  String get csvColumnTags => 'Tags';

  @override
  String get csvColumnTunes => 'Melodien';

  @override
  String get csvColumnMeter => 'Taktart';

  @override
  String get csvColumnKey => 'Tonart';

  @override
  String get csvColumnSources => 'Veröffentlichte Quellen';

  @override
  String get csvColumnHook => 'Hook';

  @override
  String get csvColumnCallingNotes => 'Calling-Notizen';

  @override
  String get csvColumnWalkthrough => 'Ablauf';

  @override
  String get csvColumnFigures => 'Figuren';

  @override
  String get csvColumnComposed => 'Komponiert';

  @override
  String get csvColumnInterpreted => 'Interpretiert';

  @override
  String get csvColumnBarnes => 'Barnes-Verweis';

  @override
  String get csvColumnTempo => 'Tempo';

  @override
  String get csvColumnBeatsPerBar => 'Schläge pro Takt';

  @override
  String get programsExportCsv => 'Programme als CSV exportieren';

  @override
  String get csvProgramsFileStem => 'programme';

  @override
  String get csvColumnEventDate => 'Veranstaltungsdatum';

  @override
  String get csvColumnVenue => 'Veranstaltungsort';

  @override
  String get csvColumnCaller => 'Caller';

  @override
  String get csvColumnBand => 'Band';

  @override
  String get csvColumnDancerLevel => 'Niveau der Tanzenden';

  @override
  String get csvColumnPayAmount => 'Gage';

  @override
  String get csvColumnPayCurrency => 'Währung';

  @override
  String get csvColumnNotes => 'Notizen';

  @override
  String get csvColumnDanceCount => 'Anzahl der Tänze';

  @override
  String get csvColumnDances => 'Tänze';

  @override
  String get exportCsvPayHiddenNotice =>
      'Die Gage ist in den Einstellungen ausgeblendet und fehlt daher. Schalte „Gage anzeigen“ unter Einstellungen ▸ Programm ein, um sie aufzunehmen.';

  @override
  String exportProgramsCsvSummaryPrograms(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Die Datei enthält $count Programme in der Reihenfolge der Liste.',
      one: 'Die Datei enthält 1 Programm.',
      zero: 'Die Datei enthält keine Programme.',
    );
    return '$_temp0';
  }

  @override
  String exportProgramsCsvSummaryArchived(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count davon sind archiviert.',
      one: '1 davon ist archiviert.',
      zero: 'Keines davon ist archiviert.',
    );
    return '$_temp0';
  }

  @override
  String get exportProgramsCsvSummaryNotes =>
      'Die Datei enthält die Notizen jedes Programms.';

  @override
  String get exportProgramsCsvIncludePay => 'Gage in diese Datei aufnehmen';

  @override
  String exportProgramsCsvPayRecorded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Bei $count Programmen ist eine Gage eingetragen.',
      one: 'Bei 1 Programm ist eine Gage eingetragen.',
      zero: 'Bei keinem Programm in der Datei ist eine Gage eingetragen.',
    );
    return '$_temp0';
  }

  @override
  String get performSwapThisDance => 'Diesen Tanz tauschen';

  @override
  String performSwapDanceNamed(String title) {
    return '$title tauschen';
  }

  @override
  String performSwappedAnnounce(String title) {
    return '$title eingetauscht';
  }

  @override
  String get performSwapKeepHeader => 'Beibehalten';

  @override
  String performSwapKeepFormation(String formation) {
    return 'Gleiche Formation: $formation';
  }

  @override
  String performSwapKeepLevel(String level) {
    return 'Gleiches Niveau oder leichter: $level';
  }

  @override
  String performSwapKeepType(String type) {
    return 'Gleicher Typ: $type';
  }

  @override
  String get performSwapKeepNotInProgram => 'Nicht schon im heutigen Programm';

  @override
  String get performSwapKeepTypeShort => 'Gleicher Typ';

  @override
  String get performSwapKeepLevelShort => 'Gleiches Niveau oder leichter';

  @override
  String get performSwapKeepFormationShort => 'Gleiche Formation';

  @override
  String get performSwapKeepNoRepeats => 'Keine Wiederholungen';

  @override
  String get performSwapKeepNoRepeatsSemantic =>
      'Keine Wiederholungen: nicht schon im heutigen Programm';

  @override
  String get performSwapFiguresHeader => 'Figuren beibehalten';

  @override
  String performSwapFigureInPhrase(String figure, String phrase) {
    return '$figure in $phrase';
  }

  @override
  String performSwapKeepFigureSemantic(String figure) {
    return '$figure beibehalten';
  }

  @override
  String performSwapSamePhrase(String phrase) {
    return 'In derselben Phrase ($phrase)';
  }

  @override
  String performSwapSamePhraseSemantic(String figure, String phrase) {
    return '$figure in derselben Phrase beibehalten, $phrase';
  }

  @override
  String performSwapWithBefore(String figure) {
    return 'Mit der Figur davor ($figure)';
  }

  @override
  String performSwapWithBeforeSemantic(String figure, String before) {
    return '$figure direkt nach $before beibehalten';
  }

  @override
  String get performSwapMoreFilters => 'Weitere Filter';

  @override
  String get performSwapKeepInPanels =>
      'Die übrigen Beibehalten-Optionen stehen jetzt unter „Filter“ und „Erweitert“.';

  @override
  String get performSwapEnglishNote =>
      'Für englische Tänze gibt es die gleiche Formation und die Figur-Verfeinerungen noch nicht.';

  @override
  String get performSwapAlternatesHeading => 'Deine Alternativen';

  @override
  String get performSwapResultsHeading => 'Passende Tänze';

  @override
  String get performSwapRefused =>
      'Dieses Programm wurde auf einem anderen Gerät geändert, daher wurde eine deiner Änderungen nicht gespeichert. Prüfe das Programm und nimm sie erneut vor, wenn du sie noch möchtest.';

  @override
  String get settingsPerformSwapTitle => 'Tanz tauschen';

  @override
  String get settingsPerformSwapSubtitle =>
      'Wähle, welche Beibehalten-Optionen eingeschaltet sind, wenn du im Perform-Modus einen Tanz tauschst.';

  @override
  String get settingsPerformSwapTypeSubtitle =>
      'Nur in einem Programm, das Typen mischt, etwa Contras und englische Tänze.';

  @override
  String get settingsPerformSwapNewerVersion =>
      'Diese Auswahl wurde von einer neueren App-Version gespeichert. Diese Version verwendet ihre Startauswahl, bei der alles eingeschaltet ist, und überschreibt deine Auswahl nicht. Aktualisiere die App, um sie zu ändern.';

  @override
  String get settingsPerformSwapReadError =>
      'Deine Auswahl für „Tanz tauschen“ konnte nicht gelesen werden und lässt sich gerade nicht ändern. Schließe diesen Bildschirm und versuche es erneut.';

  @override
  String get collectionRepertoireMenuItem => 'Repertoire';

  @override
  String get repertoireTitle => 'Repertoire';

  @override
  String get repertoireLoadError =>
      'Dein Repertoire konnte nicht ermittelt werden';

  @override
  String get repertoirePeriodLabel => 'Zeitraum';

  @override
  String get repertoirePeriodAllTime => 'Gesamter Zeitraum';

  @override
  String repertoirePeriodMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Letzte $count Monate',
      one: 'Letzter Monat',
    );
    return '$_temp0';
  }

  @override
  String get repertoirePeriodSinceDate => 'Seit einem Datum…';

  @override
  String repertoirePeriodSince(String date) {
    return 'Seit $date';
  }

  @override
  String get repertoireTypeLabel => 'Typ';

  @override
  String get repertoireTypeAll => 'Alle Typen';

  @override
  String repertoireSummary(int calls, int called, int total) {
    return 'In diesem Zeitraum gecallt: $calls-mal. Gecallte Tänze: $called von $total.';
  }

  @override
  String get repertoireMostCalledHeader => 'Am häufigsten gecallt';

  @override
  String get repertoireLeastCalledHeader =>
      'Am seltensten gecallt (unter den gecallten)';

  @override
  String get repertoireLeastCalledAllShown =>
      'Jeder Tanz, den du in diesem Zeitraum gecallt hast, steht schon unter „Am häufigsten gecallt“.';

  @override
  String get repertoireNoCalls => 'In diesem Zeitraum nichts gecallt.';

  @override
  String repertoireDanceCalls(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count-mal gecallt',
      one: 'einmal gecallt',
    );
    return '$_temp0';
  }

  @override
  String repertoireDanceSemantics(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count-mal gecallt',
      one: 'einmal gecallt',
    );
    return '$title: $_temp0';
  }

  @override
  String get repertoireNeverCalledHeader => 'Nie gecallt';

  @override
  String get repertoireNeverCalledLabel => 'Nie gecallt';

  @override
  String repertoireOfDances(int count, int total) {
    return '$count von $total Tänzen';
  }

  @override
  String repertoireNeverCalledSemantics(int count, int total) {
    return 'Nie gecallt: $count von $total Tänzen';
  }

  @override
  String repertoireNeverCalledDanceSemantics(String title) {
    return '$title: nie gecallt';
  }

  @override
  String get repertoireNotCalledInPeriodLabel =>
      'In diesem Zeitraum nicht gecallt';

  @override
  String repertoireNotCalledInPeriodSemantics(int count, int total) {
    return 'In diesem Zeitraum nicht gecallt: $count von $total Tänzen';
  }

  @override
  String get repertoireFigureHeader => 'Häufigkeit der Figuren';

  @override
  String get repertoireNoFigures =>
      'Keiner dieser Tänze hat eingetragene Figuren.';

  @override
  String repertoireFigureValue(int dances, int total, int percent, int calls) {
    String _temp0 = intl.Intl.pluralLogic(
      calls,
      locale: localeName,
      other: '$calls-mal gecallt',
      one: 'einmal gecallt',
    );
    return 'in $dances von $total Tänzen ($percent %) · $_temp0';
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
      other: '$calls-mal gecallt',
      one: 'einmal gecallt',
    );
    return '$move: in $dances von $total Tänzen, $percent Prozent; $_temp0 in diesem Zeitraum';
  }

  @override
  String repertoireShowAll(int count) {
    return 'Alle $count anzeigen';
  }

  @override
  String get repertoireShowFewer => 'Weniger anzeigen';

  @override
  String get repertoireAuthorsHeader => 'Autoren, deren Tänze du callst';

  @override
  String repertoireAuthorsSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Autoren in diesem Zeitraum gecallt.',
      one: '1 Autor in diesem Zeitraum gecallt.',
      zero: 'Kein Autor in diesem Zeitraum gecallt.',
    );
    return '$_temp0';
  }

  @override
  String repertoireShareValue(int calls, int percent) {
    String _temp0 = intl.Intl.pluralLogic(
      calls,
      locale: localeName,
      other: '$calls-mal gecallt',
      one: 'einmal gecallt',
    );
    return '$_temp0 ($percent %)';
  }

  @override
  String repertoireShareSemantics(String label, int calls, int percent) {
    String _temp0 = intl.Intl.pluralLogic(
      calls,
      locale: localeName,
      other: '$calls-mal gecallt',
      one: 'einmal gecallt',
    );
    return '$label: $_temp0, $percent Prozent aller Calls in diesem Zeitraum';
  }

  @override
  String get repertoireFormationHeader => 'Formationen';

  @override
  String get repertoireVenuesHeader => 'Wiederholungen je Veranstaltungsort';

  @override
  String get repertoireNoRepeats =>
      'In diesem Zeitraum wurde kein Tanz an einem Veranstaltungsort mehr als einmal gecallt.';

  @override
  String get repertoireVenueUnnamed => 'Unbenannter Veranstaltungsort';

  @override
  String repertoireVenueRepeats(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tänze wiederholt',
      one: '1 Tanz wiederholt',
    );
    return '$_temp0';
  }

  @override
  String repertoireVenueSemantics(String venue, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tänze mehr als einmal gecallt',
      one: '1 Tanz mehr als einmal gecallt',
    );
    return '$venue: $_temp0';
  }

  @override
  String get settingsExperimentalRepertoireHeader => 'Repertoire';

  @override
  String get settingsExperimentalShowRepertoireTitle => 'Repertoire';

  @override
  String get settingsExperimentalShowRepertoireSubtitle =>
      'Fügt dem Menü „Weitere Aktionen“ der Sammlung „Repertoire“ hinzu: deine am häufigsten und seltensten gecallten Tänze, was du nie gecallt hast, Häufigkeit der Figuren, Autoren, Formationen und Wiederholungen je Veranstaltungsort.';

  @override
  String get importSourceLabelCsv => 'deiner eigenen Tabelle (CSV)';

  @override
  String get importCsvPickFile => 'CSV-Datei wählen …';

  @override
  String get importSourceLabelTextDocument =>
      'deiner eigenen Text- oder Markdown-Datei';

  @override
  String get importTextHint =>
      'Wähle eine .txt- oder .md-Datei. Beginne jeden Tanz mit einer Überschrift (## Title) oder mit seinem Titel nach einer Leerzeile. Schreibe Angaben in „Bezeichnung: Wert“-Zeilen (Formation: Improper) und eine Figur pro Zeile (A1 (8) Neighbor swing).';

  @override
  String get importTextPickFile => 'Text- oder Markdown-Datei wählen…';

  @override
  String get importTextMapTitle => 'Bezeichnungen zuordnen';

  @override
  String get importTextMapIntro =>
      'Wähle, was jede Bezeichnung im Text enthält. Eine Bezeichnung, die kein Feld übernimmt, bleibt mit ihrem Namen in den Calling-Notizen; wähle Ignorieren, um sie wegzulassen. Nichts wird hinzugefügt, bevor du prüfst und bestätigst.';

  @override
  String get importTextDanceStartLabel => 'Wo jeder Tanz beginnt';

  @override
  String importTextDanceStartHeading(String marks) {
    return 'Eine $marks-Überschrift';
  }

  @override
  String get importTextDanceStartBlankLine => 'Ein Titel nach einer Leerzeile';

  @override
  String get importTextTargetLabelledNotes =>
      'Calling-Notizen, mit der Bezeichnung';

  @override
  String get importTextNotUtf8 =>
      'Diese Datei ist nicht als UTF-8-Text gespeichert, daher würden Umlaute und Akzente falsch ankommen. Speichere sie erneut als UTF-8-Text und wähle diese Datei.';

  @override
  String importTextTooManyDances(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'Diese Datei enthält mehr als $limitString Tänze. Teile sie in kleinere Dateien auf.';
  }

  @override
  String importTextLineTooLong(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'Eine Zeile in dieser Datei ist länger als $limitString Zeichen.';
  }

  @override
  String importTextDanceTooLong(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'Ein Tanz in dieser Datei hat mehr als $limitString Zeichen an Figuren, Notizen oder einer Angabe.';
  }

  @override
  String importTextTooManyLabels(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'Diese Datei verwendet mehr als $limitString verschiedene Bezeichnungen.';
  }

  @override
  String get importCsvSaveAsHint =>
      'Wähle in deinem Tabellenprogramm Datei ▸ Speichern unter (oder Herunterladen) und „CSV UTF-8“, und wähle dann diese Datei hier.';

  @override
  String get importCsvMapTitle => 'Spalten zuordnen';

  @override
  String get importCsvMapIntro =>
      'Wähle, was jede Spalte enthält. Spalten auf „Ignorieren“ werden ausgelassen. Nichts wird hinzugefügt, bevor du prüfst und bestätigst.';

  @override
  String get importCsvSeparatorLabel => 'Trennzeichen';

  @override
  String get importCsvSeparatorComma => 'Komma (,)';

  @override
  String get importCsvSeparatorSemicolon => 'Semikolon (;)';

  @override
  String get importCsvSeparatorTab => 'Tabulator';

  @override
  String get importCsvFirstRowHeader => 'Die erste Zeile benennt die Spalten';

  @override
  String importCsvColumnFallback(int number) {
    return 'Spalte $number';
  }

  @override
  String get importCsvTargetIgnore => 'Ignorieren';

  @override
  String importCsvTargetPhrase(String phrase) {
    return 'Figuren, $phrase';
  }

  @override
  String importCsvTargetNewField(String type) {
    return 'Neues benutzerdefiniertes Feld ($type)';
  }

  @override
  String importCsvTargetExistingField(String name) {
    return 'Benutzerdefiniertes Feld: $name';
  }

  @override
  String get importCsvNeedsTitle =>
      'Wähle die Spalte, die den Titel jedes Tanzes enthält.';

  @override
  String get importCsvDefaultFormLabel => 'Typ von Tänzen ohne Angabe';

  @override
  String get importCsvDefaultFormHint => 'Wähle einen Typ';

  @override
  String get importCsvNeedsDefaultForm =>
      'Wähle den Typ für Tänze ohne Angabe.';

  @override
  String get importCsvContinue => 'Weiter';

  @override
  String get importCsvPreviewHeading => 'Erste Zeilen';

  @override
  String get importCsvNotUtf8 =>
      'Diese Datei ist nicht als UTF-8-Text gespeichert, daher kämen Umlaute und Akzente falsch an. Speichere sie in deinem Tabellenprogramm erneut als „CSV UTF-8“ und wähle diese Datei.';

  @override
  String get importCsvTooLarge =>
      'Diese Datei ist zu groß zum Importieren. Teile sie in kleinere Dateien auf.';

  @override
  String importCsvTooManyRows(int limit) {
    return 'Diese Datei hat mehr als $limit Zeilen. Teile sie in kleinere Dateien auf.';
  }

  @override
  String importCsvTooManyColumns(int limit) {
    return 'Eine Zeile dieser Datei hat mehr als $limit Spalten.';
  }

  @override
  String importCsvCellTooLong(int limit) {
    return 'Eine Zelle dieser Datei ist länger als $limit Zeichen.';
  }

  @override
  String get importCsvUnterminatedQuote =>
      'Diese Datei hat eine Zelle in Anführungszeichen, die nie endet, daher kann sie nicht gelesen werden.';

  @override
  String importCsvLargeBatch(int count) {
    return 'Diese Datei hat $count Zeilen. Das Prüfen kann eine Weile dauern.';
  }

  @override
  String get importCsvNoRows =>
      'Diese Datei hat keine Zeilen mit Tänzen, nur die Spaltennamen.';

  @override
  String calendarImportUpdated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Programme aus deinem Kalender aktualisiert.',
      one: '1 Programm aus deinem Kalender aktualisiert.',
    );
    return '$_temp0';
  }

  @override
  String get calendarImportReviewed =>
      'Kalender geprüft. Nichts wurde hinzugefügt oder geändert.';

  @override
  String calendarChangeDate(String before, String after) {
    return 'Datum: $before → $after';
  }

  @override
  String calendarChangeTitle(String before, String after) {
    return 'Titel: $before → $after';
  }

  @override
  String calendarChangeTime(String before, String after) {
    return 'Uhrzeit: $before → $after';
  }

  @override
  String calendarChangeVenue(String before, String after) {
    return 'Veranstaltungsort: $before → $after';
  }

  @override
  String get calendarImportUpdatedHeader => 'In deinem Kalender aktualisiert';

  @override
  String get calendarImportChangedHeader => 'In deinem Kalender geändert';

  @override
  String get calendarImportChangedBody =>
      'Du hast diese Programme bearbeitet, daher ändert sich nichts, außer du hakst es an.';

  @override
  String get calendarImportFlaggedHeader =>
      'Abgesagt oder nicht mehr in deinem Kalender';

  @override
  String get calendarImportFlaggedBody =>
      'Diese Programme bleiben, wie sie sind, und werden gekennzeichnet. Archiviere oder lösche sie selbst, wenn du sie nicht mehr brauchst.';

  @override
  String get calendarFlagCancelled => 'In deinem Kalender abgesagt';

  @override
  String get calendarFlagMissing => 'Nicht mehr in deinem Kalender';

  @override
  String get calendarFlagOther => 'Von deinem Kalender markiert';

  @override
  String get calendarFlagFieldLabel => 'Kalendermarkierung';

  @override
  String get calendarClearFlag => 'Kalendermarkierung entfernen';

  @override
  String get calendarClearFlagError =>
      'Die Kalendermarkierung konnte nicht entfernt werden. Versuche es erneut.';

  @override
  String get calendarOnStartupTitle =>
      'Kalender beim Start der App importieren';

  @override
  String get calendarOnStartupSubtitle =>
      'Standardmäßig aus. Wenn an, liest die App deinen Kalender bei jedem Start einmal und meldet nichts, wenn es nicht klappt.';

  @override
  String get calendarStartupModeTitle => 'Beim Start';

  @override
  String get calendarStartupModeReport => 'Neue Termine melden';

  @override
  String get calendarStartupModeAdd => 'Als Entwürfe hinzufügen';

  @override
  String get calendarStartupModeReportSubtitle =>
      'Meldet neue Termine; nichts wird hinzugefügt, bevor du sie prüfst.';

  @override
  String get calendarStartupModeAddSubtitle =>
      'Fügt neue Termine als Programmentwürfe hinzu, mit Rückgängig. Geänderte oder abgesagte Termine werden nur gemeldet.';

  @override
  String calendarLastResultFailed(String when) {
    return 'Kalender beim Start nicht erreichbar ($when)';
  }

  @override
  String calendarLastResultAdded(String when, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Entwürfe hinzugefügt',
      one: '1 Entwurf hinzugefügt',
    );
    return 'Beim Start geprüft am $when: $_temp0';
  }

  @override
  String calendarLastResultNew(String when, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count neue Termine',
      one: '1 neuer Termin',
      zero: 'keine neuen Termine',
    );
    return 'Beim Start geprüft am $when: $_temp0';
  }

  @override
  String calendarStartupFailureNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Der Kalender war bei den letzten $count Starts der App nicht erreichbar.',
    );
    return '$_temp0';
  }

  @override
  String get calendarStartupFailureHint =>
      'Prüfe die Kalenderadresse oder deine Verbindung.';

  @override
  String calendarStartupNewEvents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count neue Termine in deinem Kalender.',
      one: '1 neuer Termin in deinem Kalender.',
    );
    return '$_temp0';
  }

  @override
  String calendarStartupChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Änderungen warten auf dich.',
      one: '1 Änderung wartet auf dich.',
    );
    return '$_temp0';
  }

  @override
  String get calendarStartupShow => 'Zeigen';

  @override
  String get calendarStartupReview => 'Prüfen';

  @override
  String calendarLastResultError(String when) {
    return 'Import aus dem Kalender beim Start fehlgeschlagen ($when)';
  }

  @override
  String get savedSearchSaveThis => 'Diese Suche speichern…';

  @override
  String savedSearchUpdate(String name) {
    return '„$name“ aktualisieren';
  }

  @override
  String savedSearchRename(String name) {
    return '„$name“ umbenennen…';
  }

  @override
  String savedSearchDelete(String name) {
    return '„$name“ löschen';
  }

  @override
  String get savedSearchNeedsAttention => 'Braucht Aufmerksamkeit';

  @override
  String get savedSearchUnreadableItem =>
      'Eine gespeicherte Suche, die sich nicht öffnen lässt';

  @override
  String get savedSearchUnreadableTitle =>
      'Diese gespeicherte Suche lässt sich nicht öffnen';

  @override
  String get savedSearchUnreadableBody =>
      'Sie wurde von einer neueren Version der App gespeichert oder ist beschädigt und wird daher nicht verwendet. Du kannst sie löschen und das rückgängig machen.';

  @override
  String get savedSearchSaveDialogTitle => 'Diese Suche speichern';

  @override
  String get savedSearchRenameDialogTitle => 'Gespeicherte Suche umbenennen';

  @override
  String get savedSearchNameLabel => 'Name';

  @override
  String savedSearchWindowNotCalled(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'In den letzten $count Monaten nicht gecallt',
      one: 'Im letzten Monat nicht gecallt',
    );
    return '$_temp0';
  }

  @override
  String savedSearchWindowCalled(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'In den letzten $count Monaten gecallt',
      one: 'Im letzten Monat gecallt',
    );
    return '$_temp0';
  }

  @override
  String savedSearchWindowInert(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Gespeicherter Zeitraum im Calling-Verlauf: die letzten $count Monate',
      one: 'Gespeicherter Zeitraum im Calling-Verlauf: der letzte Monat',
    );
    return '$_temp0';
  }

  @override
  String get savedSearchTooLargeTitle => 'Suche zu groß';

  @override
  String get savedSearchTooLargeBody =>
      'Diese Suche hat zu viele Filter oder Zeilen, um sie zu speichern. Entferne einige und speichere sie dann erneut.';

  @override
  String get savedSearchLimitTitle => 'Zu viele gespeicherte Suchen';

  @override
  String savedSearchLimitBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Du kannst bis zu $count gespeicherte Suchen behalten. Lösche eine, um eine weitere zu speichern.',
      one:
          'Du kannst 1 gespeicherte Suche behalten. Lösche sie, um eine weitere zu speichern.',
    );
    return '$_temp0';
  }

  @override
  String get savedSearchNameRefused =>
      'Dieser Name geht nicht. Versuche einen anderen.';

  @override
  String get savedSearchFailed =>
      'Das hat mit deinen gespeicherten Suchen nicht geklappt. Versuche es erneut.';

  @override
  String savedSearchSavedSnack(String name) {
    return '„$name“ gespeichert';
  }

  @override
  String savedSearchUpdatedSnack(String name) {
    return '„$name“ aktualisiert';
  }

  @override
  String savedSearchDeletedSnack(String name) {
    return '„$name“ gelöscht';
  }

  @override
  String savedSearchInUseTitle(String name) {
    return '„$name“ kann nicht gelöscht werden';
  }

  @override
  String get savedSearchInUseBody =>
      'Sie wird noch hiervon verwendet. Ändere oder entferne diese zuerst und lösche sie dann.';

  @override
  String savedSearchNoticeTitle(String name) {
    return '„$name“ verwendet Dinge, die es nicht mehr gibt:';
  }

  @override
  String get savedSearchNoticeRest =>
      'Der Rest der Suche wird angezeigt. Entferne diese selbst, um sie zu aktualisieren.';

  @override
  String get savedSearchNoticeFieldSkipped =>
      'Ein Filter auf ein gelöschtes benutzerdefiniertes Feld wird bei den Ergebnissen weggelassen.';

  @override
  String get savedSearchNoticeClose => 'Hinweis schließen';

  @override
  String savedSearchMissingTag(String name) {
    return 'Das Tag $name, das gelöscht wurde';
  }

  @override
  String get savedSearchMissingTagUnnamed => 'Ein Tag, das gelöscht wurde';

  @override
  String savedSearchMissingAuthor(String name) {
    return 'Der Autor $name, der gelöscht wurde';
  }

  @override
  String get savedSearchMissingAuthorUnnamed => 'Ein Autor, der gelöscht wurde';

  @override
  String savedSearchMissingSource(String name) {
    return 'Die Quelle $name, die gelöscht wurde';
  }

  @override
  String get savedSearchMissingSourceUnnamed =>
      'Eine Quelle, die gelöscht wurde';

  @override
  String savedSearchMissingLevel(String name) {
    return 'Das Niveau $name, das gelöscht wurde';
  }

  @override
  String get savedSearchMissingLevelUnnamed => 'Ein Niveau, das gelöscht wurde';

  @override
  String savedSearchMissingVenue(String name) {
    return 'Der Veranstaltungsort $name, der gelöscht wurde';
  }

  @override
  String get savedSearchMissingVenueUnnamed =>
      'Ein Veranstaltungsort, der gelöscht wurde';

  @override
  String savedSearchMissingField(String name) {
    return 'Das benutzerdefinierte Feld $name, das gelöscht wurde';
  }

  @override
  String get savedSearchMissingFieldUnnamed =>
      'Ein benutzerdefiniertes Feld, das gelöscht wurde';

  @override
  String savedSearchMissingFieldType(String name) {
    return 'Das benutzerdefinierte Feld $name, dessen Typ sich geändert hat';
  }

  @override
  String savedSearchMissingFieldChoice(String choice, String name) {
    return 'Die Auswahl $choice von $name, die entfernt wurde';
  }

  @override
  String get savedSearchMissingFigureDetail =>
      'Ein Figurdetail in Erweitert, das sich nicht anzeigen lässt';

  @override
  String get savedSearchMissingUserFigure =>
      'Eine eigene Figur, die gelöscht wurde';

  @override
  String get savedSearchMissingInvalid =>
      'Etwas, das diese Version nicht lesen kann';

  @override
  String savedSearchSearchFor(String text) {
    return 'Nach „$text“ suchen';
  }

  @override
  String savedSearchHighlightedRow(String name, int index, int count) {
    return '$name, $index von $count';
  }

  @override
  String get savedSearchSaveAsNewSearch => 'Als neue Suche speichern…';

  @override
  String get settingsCollectionTitle => 'Sammlung';

  @override
  String get settingsSavedSearchesHeader => 'Gespeicherte Suchen';

  @override
  String get settingsSavedSearchesLoadError =>
      'Deine gespeicherten Suchen konnten nicht geladen werden. Es wurde nichts geändert. Versuche es erneut.';

  @override
  String get settingsSavedSearchesEmpty =>
      'Noch keine gespeicherten Suchen. Speichere eine in der Sammlung: Richte eine Suche ein und wähle dann im Menü Weitere Aktionen „Diese Suche speichern…“.';

  @override
  String settingsSavedSearchRenameTooltip(String name) {
    return '„$name“ umbenennen';
  }

  @override
  String settingsSavedSearchDeleteTooltip(String name) {
    return '„$name“ löschen';
  }

  @override
  String savedSearchGone(String name) {
    return '„$name“ wurde gelöscht, hier oder auf einem anderen Gerät, daher wurde nichts geändert.';
  }

  @override
  String get settingsExperimentalEventRulesHeader => 'Abendregeln';

  @override
  String get settingsExperimentalEventRulesTitle =>
      'Programme anhand deiner Regeln prüfen';

  @override
  String get settingsExperimentalEventRulesSubtitle =>
      'Füge einem Programm Regeln hinzu, etwa keine zwei Becket-Tänze hintereinander, und der Editor warnt dich, wenn das Programm eine davon verletzt. Warnungen hindern dich nie am Speichern oder Callen.';

  @override
  String get settingsEventRulesCheckPerformSwapTitle =>
      '„Diesen Tanz tauschen“ im Perform-Modus prüfen';

  @override
  String get settingsEventRulesCheckPerformSwapSubtitle =>
      'Wenn du im Perform-Modus einen Tanz tauschst, wird jeder Tanz markiert, der eine der Regeln des Programms verletzen würde, und ans Ende der Liste gestellt. Nichts wird ausgelassen.';

  @override
  String get eventRulesManageTitle => 'Regeln verwalten';

  @override
  String get eventRulesManageSubtitle =>
      'Deine Regeln ansehen, hinzufügen, bearbeiten, neu anordnen und löschen.';

  @override
  String get eventRulesEmptyTitle => 'Noch keine Regeln';

  @override
  String get eventRulesEmptyBody =>
      'Eine Regel verwendet eine deiner gespeicherten Suchen, um zu sagen, welche Tänze sie meint. Wähle „Neue Regel…“, um eine hinzuzufügen.';

  @override
  String get eventRulesLoadError =>
      'Deine Regeln konnten nicht geladen werden. Es wurde nichts geändert. Versuche es erneut.';

  @override
  String get eventRuleDeleteFailed =>
      'Die Regel konnte nicht gelöscht werden. Versuche es erneut.';

  @override
  String get eventRuleMoveFailed =>
      'Die Regel konnte nicht verschoben werden. Versuche es erneut.';

  @override
  String get eventRulesNewRule => 'Neue Regel…';

  @override
  String get eventRuleEditorNewTitle => 'Neue Regel';

  @override
  String get eventRuleEditorEditTitle => 'Regel bearbeiten';

  @override
  String get eventRuleSearchLabel => 'Welche Tänze';

  @override
  String get eventRuleNoSavedSearches =>
      'Speichere zuerst eine Suche in der Sammlung: Eine Regel verwendet eine gespeicherte Suche, um zu sagen, welche Tänze sie meint.';

  @override
  String get eventRuleSavedSearchGone =>
      'Diese gespeicherte Suche wurde gerade gelöscht, deshalb wurde die Regel nicht gespeichert. Wähle eine andere.';

  @override
  String get eventRuleSaveFailed =>
      'Die Regel konnte nicht gespeichert werden. Versuche es noch einmal.';

  @override
  String eventRuleSaveLimit(int max) {
    return 'Dieses Gerät hat $max Regeln, mehr geht nicht. Lösche eine, um eine andere hinzuzufügen.';
  }

  @override
  String get eventRuleSearchesUnreadable =>
      'Deine gespeicherten Suchen können gerade nicht gelesen werden, daher kann hier keine gewählt werden.';

  @override
  String get eventRuleQuantifierLabel => 'Wie viele';

  @override
  String get eventRuleQuantifierAtMost => 'Höchstens';

  @override
  String get eventRuleQuantifierAtLeast => 'Mindestens';

  @override
  String get eventRuleQuantifierNone => 'Keiner';

  @override
  String get eventRuleCountLabel => 'Anzahl der Tänze';

  @override
  String eventRuleCountInvalid(int max) {
    return 'Gib eine ganze Zahl von 1 bis $max ein.';
  }

  @override
  String get eventRuleCountOnlyOne =>
      'Gib 1 ein, die einzige hier erlaubte Zahl.';

  @override
  String get eventRuleScopeLabel => 'Wo';

  @override
  String get eventRuleScopeWholeProgram => 'Das ganze Programm';

  @override
  String get eventRuleScopeBeforeFirstBreak => 'Vor der ersten Pause';

  @override
  String get eventRuleScopeAfterFirstBreak => 'Nach der ersten Pause';

  @override
  String get eventRuleScopeNeighbouring => 'Je zwei benachbarte Tänze';

  @override
  String get eventRuleNicknameLabel => 'Spitzname (optional)';

  @override
  String get eventRuleNicknameHelp =>
      'Wird über dem Satz der Regel angezeigt und von der Suche der Regelauswahl gefunden.';

  @override
  String eventRuleSpokenTitle(String nickname, String sentence) {
    return '$nickname ($sentence)';
  }

  @override
  String get eventRulesOrderTitle => 'Reihenfolge der Regeln';

  @override
  String get eventRulesOrderManual => 'Meine Reihenfolge';

  @override
  String get eventRulesOrderManualSubtitle =>
      'Die Regelauswahl zeigt deine Regeln in der Reihenfolge, die du ihnen unter „Regeln verwalten“ gegeben hast.';

  @override
  String get eventRulesOrderMostUsed => 'Am häufigsten verwendet';

  @override
  String get eventRulesOrderMostUsedSubtitle =>
      'Die Regelauswahl zeigt zuerst die Regeln, die deine Programme am häufigsten verwenden; Programme unter „Zuletzt gelöscht“ zählen nicht.';

  @override
  String eventRulesDragToReorder(String rule) {
    return 'Ziehen, um $rule neu anzuordnen';
  }

  @override
  String eventRuleSentenceAtMostWhole(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Höchstens $count Tänze passend zu „$search“ im ganzen Programm',
      one: 'Höchstens 1 Tanz passend zu „$search“ im ganzen Programm',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtMostBefore(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Höchstens $count Tänze passend zu „$search“ vor der ersten Pause',
      one: 'Höchstens 1 Tanz passend zu „$search“ vor der ersten Pause',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtMostAfter(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Höchstens $count Tänze passend zu „$search“ nach der ersten Pause',
      one: 'Höchstens 1 Tanz passend zu „$search“ nach der ersten Pause',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtMostNeighbouring(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Höchstens $count Tänze passend zu „$search“ in je zwei benachbarten Tänzen',
      one:
          'Höchstens 1 Tanz passend zu „$search“ in je zwei benachbarten Tänzen',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtLeastWhole(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mindestens $count Tänze passend zu „$search“ im ganzen Programm',
      one: 'Mindestens 1 Tanz passend zu „$search“ im ganzen Programm',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtLeastBefore(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Mindestens $count Tänze passend zu „$search“ vor der ersten Pause',
      one: 'Mindestens 1 Tanz passend zu „$search“ vor der ersten Pause',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtLeastAfter(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Mindestens $count Tänze passend zu „$search“ nach der ersten Pause',
      one: 'Mindestens 1 Tanz passend zu „$search“ nach der ersten Pause',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceAtLeastNeighbouring(int count, String search) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Mindestens $count Tänze passend zu „$search“ in je zwei benachbarten Tänzen',
      one:
          'Mindestens 1 Tanz passend zu „$search“ in je zwei benachbarten Tänzen',
    );
    return '$_temp0';
  }

  @override
  String eventRuleSentenceNoneWhole(String search) {
    return 'Kein Tanz passend zu „$search“ im ganzen Programm';
  }

  @override
  String eventRuleSentenceNoneBefore(String search) {
    return 'Kein Tanz passend zu „$search“ vor der ersten Pause';
  }

  @override
  String eventRuleSentenceNoneAfter(String search) {
    return 'Kein Tanz passend zu „$search“ nach der ersten Pause';
  }

  @override
  String eventRuleSentenceNoneNeighbouring(String search) {
    return 'Kein Tanz passend zu „$search“ in je zwei benachbarten Tänzen';
  }

  @override
  String get eventRuleSentenceUnreadable =>
      'Eine Regel aus einer neueren Version der App';

  @override
  String get eventRuleSearchUnknown => '…';

  @override
  String get eventRuleAttentionUnreadable =>
      'Von einer neueren Version der App erstellt und wird daher nicht geprüft.';

  @override
  String get eventRuleAttentionSearchGone =>
      'Die gespeicherte Suche dieser Regel wurde gelöscht oder kann nicht gelesen werden, daher wird sie nicht geprüft.';

  @override
  String get eventRuleAttentionUnresolvable =>
      'Die gespeicherte Suche dieser Regel verwendet Dinge, die es nicht mehr gibt, daher wird sie nicht geprüft:';

  @override
  String programsRulesButton(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Regeln ($count)',
      zero: 'Regeln',
    );
    return '$_temp0';
  }

  @override
  String get programsRulesLabel => 'Regeln';

  @override
  String get programsRulesPickerTitle => 'Regeln für dieses Programm';

  @override
  String get programsRulesPickerEmpty => 'Du hast noch keine Regeln.';

  @override
  String get programsRulesPickerSearchHint => 'Regeln durchsuchen';

  @override
  String get programsRulesPickerSearchClear => 'Suche löschen';

  @override
  String programsRulesPickerNoMatches(String query) {
    return 'Keine Regel passt zu „$query“.';
  }

  @override
  String programsRulesPickerNewNamed(String nickname) {
    return 'Neue Regel „$nickname“…';
  }

  @override
  String programsRulesStripBroken(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Regeln nicht erfüllt',
      one: '1 Regel nicht erfüllt',
    );
    return '$_temp0';
  }

  @override
  String programsRulesStripAttention(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Regeln brauchen Aufmerksamkeit',
      one: '1 Regel braucht Aufmerksamkeit',
    );
    return '$_temp0';
  }

  @override
  String programsRuleBreachMatching(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count passende Tänze',
      one: '1 passender Tanz',
      zero: 'Keine passenden Tänze',
    );
    return '$_temp0';
  }

  @override
  String programsRuleBreachPairs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Paare benachbarter Tänze',
      one: '1 Paar benachbarter Tänze',
    );
    return '$_temp0';
  }

  @override
  String programsRuleBreachDances(String titles) {
    return 'Tänze: $titles';
  }

  @override
  String programsRuleBreachIfCalled(String title) {
    return 'Wenn du $title callst';
  }

  @override
  String get programsSlotRuleMarker => 'Verletzt eine Regel';

  @override
  String get programsSlotRuleMarkerAlternate =>
      'Verletzt eine Regel, wenn gecallt';

  @override
  String programsSlotRuleMarkerSemantic(int count, String rules) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Verletzt $count Regeln: $rules',
      one: 'Verletzt die Regel: $rules',
    );
    return '$_temp0';
  }

  @override
  String programsSlotRuleMarkerAlternateSemantic(int count, String rules) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Verletzt $count Regeln, wenn gecallt: $rules',
      one: 'Verletzt die Regel, wenn gecallt: $rules',
    );
    return '$_temp0';
  }

  @override
  String get savedSearchInUseRulesOff =>
      'Abendregeln sind ausgeschaltet, aber mit „Regeln verwalten“ kannst du deine Regeln jetzt ändern. Um Programme anhand deiner Regeln zu prüfen, schalte „Programme anhand deiner Regeln prüfen“ unter Einstellungen ▸ Experimentell ▸ Abendregeln ein.';

  @override
  String programsRulesPickerFull(int max) {
    return 'Dieses Programm nutzt $max Regeln, mehr geht nicht. Entferne einen Haken, um eine andere hinzuzufügen.';
  }

  @override
  String get programTemplateRulesLabel => 'Regeln';

  @override
  String get programTemplateRulesNone => 'Keine';

  @override
  String programTemplateDuplicateSearchGone(String label) {
    return 'Duplizieren nicht möglich: Die gespeicherte Suche der Slot-Regel „$label“ wurde gelöscht. Bearbeite oder entferne diese Regel und versuche es dann erneut.';
  }

  @override
  String get programTemplateSlotRuleNotSavedSearchGone =>
      'Diese gespeicherte Suche wurde gerade gelöscht, deshalb wurde die Slot-Regel nicht gespeichert.';

  @override
  String get programTemplateRulesHelp =>
      'Werden jedem neuen Programm hinzugefügt, das aus dieser Vorlage erstellt wird.';

  @override
  String programTemplateRuleRemoved(String rule) {
    return 'Entfernt: $rule';
  }

  @override
  String get programTemplateRuleRemovedUnknown =>
      'Eine Regel, die nicht auf diesem Gerät ist';

  @override
  String get programTemplateRulesPickerTitle => 'Regeln für diese Vorlage';

  @override
  String programTemplateRulesPickerFull(int max) {
    return 'Diese Vorlage nutzt $max Regeln, mehr geht nicht. Entferne einen Haken, um eine andere hinzuzufügen.';
  }

  @override
  String programsRulesPickerNotHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Regeln nicht auf diesem Gerät',
      one: '1 Regel nicht auf diesem Gerät',
    );
    return '$_temp0';
  }

  @override
  String get programsRulesPickerNotHereHelp =>
      'Auf einem anderen Gerät hinzugefügt und noch unterwegs, oder endgültig weg. Entfernen nimmt sie aus diesem Programm.';

  @override
  String get programTemplateRulesPickerNotHereHelp =>
      'Auf einem anderen Gerät hinzugefügt und noch unterwegs, oder endgültig weg. Entfernen nimmt sie aus dieser Vorlage.';

  @override
  String get programsRulesPickerUnreadable =>
      'Deine Regeln können gerade nicht gelesen werden.';

  @override
  String get programsRulesChangeFailed =>
      'Die Regeln dieses Programms konnten nicht geändert werden. Versuche es noch einmal.';

  @override
  String get eventRuleCountNeighbouringHelp =>
      'Zwei benachbarte Tänze enthalten höchstens 2 passende Tänze.';

  @override
  String settingsSyncNoticeCountEventRule(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Abendregeln',
      one: '1 Abendregel',
    );
    return '$_temp0';
  }

  @override
  String get syncReviewKindEventRule => 'Abendregel';

  @override
  String get danceEditorFigureNeedsValues =>
      'Fülle vor dem Speichern jedes Feld dieser Figur aus.';

  @override
  String get danceEditorSaveNeedsFigureValues =>
      'Einige Figuren haben noch leere Felder. Fülle sie aus, um zu speichern.';

  @override
  String get programTemplateAddSlotRule => 'Slot-Regel hinzufügen';

  @override
  String get programTemplateSlotRuleBadge => 'Slot-Regel';

  @override
  String programTemplateSlotEditTooltip(int position, String name) {
    return 'Slot $position, $name: bearbeiten';
  }

  @override
  String programTemplateSlotDeleteTooltip(int position, String name) {
    return 'Slot $position, $name: löschen';
  }

  @override
  String programTemplateSlotMoveUpTooltip(int position, String name) {
    return 'Slot $position, $name: nach oben verschieben';
  }

  @override
  String programTemplateSlotMoveDownTooltip(int position, String name) {
    return 'Slot $position, $name: nach unten verschieben';
  }

  @override
  String programTemplateSlotRuleSubtitle(String name) {
    return 'Gefüllt aus der gespeicherten Suche „$name“';
  }

  @override
  String get programTemplateSlotRuleSearchGone =>
      'Die gespeicherte Suche dieser Regel wurde gelöscht';

  @override
  String get programTemplateSlotRuleDialogTitle => 'Slot-Regel hinzufügen';

  @override
  String get programTemplateSlotRuleDialogBody =>
      'Beschreibe eine Art von Tanz, statt einen zu nennen. Ein Programm aus dieser Vorlage zeigt sie als Platzhalter, den du aus der gespeicherten Suche füllst.';

  @override
  String get programTemplateSlotRuleLabel => 'Bezeichnung';

  @override
  String get programTemplateSlotRuleLabelHint => 'Leichter Improper-Auftakt';

  @override
  String get programTemplateSlotRuleSearch => 'Gespeicherte Suche';

  @override
  String get programTemplateSlotRuleNoSearches =>
      'Eine Slot-Regel verwendet eine gespeicherte Suche. Speichere zuerst eine Suche in der Sammlung und wähle sie dann hier.';

  @override
  String get programsPlaceholderSubtitle => 'Platzhalter';

  @override
  String get programsFillPlaceholderButton => 'Füllen';

  @override
  String programsFillPlaceholderSemantics(String label) {
    return '„$label“ mit einem Tanz füllen';
  }

  @override
  String programsFillSheetTitle(String label) {
    return '„$label“ füllen';
  }

  @override
  String programsFillSearchGone(String label) {
    return 'Die gespeicherte Suche für „$label“ wurde gelöscht, daher werden alle Tänze angezeigt.';
  }

  @override
  String programsFillSearchUnresolvable(String label, String name) {
    return '„$label“ kann seine gespeicherte Suche „$name“ nicht verwenden, da sie Dinge verwendet, die es nicht mehr gibt; daher werden alle Tänze angezeigt:';
  }

  @override
  String savedSearchUsedBySlotRule(String rule, String template) {
    return 'Die Slot-Regel „$rule“ in der Vorlage $template';
  }

  @override
  String get programTemplateSlotRuleSearchUnreadable =>
      'Die gespeicherte Suche dieser Regel lässt sich nicht öffnen';

  @override
  String get programTemplateSlotRuleEditTitle => 'Slot-Regel bearbeiten';

  @override
  String get programTemplateSlotRuleLabelBreak =>
      '„Break“ markiert eine Pause im Programm, daher kann eine Slot-Regel es nicht als Bezeichnung verwenden.';

  @override
  String programsFillSearchUnreadable(String label) {
    return 'Die gespeicherte Suche für „$label“ lässt sich nicht öffnen: Sie wurde von einer neueren Version der App gespeichert oder ist beschädigt. Alle Tänze werden angezeigt.';
  }

  @override
  String get settingsExperimentalSeriesHeader => 'Wochenenden und Reihen';

  @override
  String get settingsExperimentalSeriesTitle =>
      'Mehrere Programme gemeinsam prüfen';

  @override
  String get settingsExperimentalSeriesSubtitle =>
      'Wähle in der Programmliste unter Weitere Aktionen „Programme auswählen“, wähle zwei oder mehr aus und sieh eine Matrix über alle und die Tänze, die sich wiederholen. Es wird nichts Neues gespeichert.';

  @override
  String get programsSelectPrograms => 'Programme auswählen';

  @override
  String programsSelectProgramLabel(String title) {
    return '$title auswählen';
  }

  @override
  String get programsCombinedView => 'Gesamtansicht';

  @override
  String get programsCombinedViewNeedsTwo =>
      'Wähle mindestens zwei Programme aus';

  @override
  String get programsCombinedRepeatsTab => 'Wiederholungen';

  @override
  String get programsCombinedLoadError =>
      'Die Programme konnten nicht geladen werden. Es wurde nichts geändert. Versuche es erneut.';

  @override
  String get programsCombinedGoneTitle => 'Diese Programme gibt es nicht mehr';

  @override
  String get programsCombinedGoneBody =>
      'Die ausgewählten Programme wurden gelöscht. Geh zurück zur Programmliste, um andere auszuwählen.';

  @override
  String programsCombinedBlockLabel(String title, String date) {
    return '$title · $date';
  }

  @override
  String programsCombinedRowInProgram(String title, String program) {
    return '$title, in $program';
  }

  @override
  String get programsCombinedPdfTitle => 'Gesamtmatrix';

  @override
  String get programsCombinedRepeatsEmptyTitle => 'Keine wiederholten Tänze';

  @override
  String get programsCombinedRepeatsEmptyBody =>
      'Kein Tanz kommt in mehr als einem dieser Programme vor.';

  @override
  String programsCombinedRepeatsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tänze kommen in mehr als einem Programm vor',
      one: '1 Tanz kommt in mehr als einem Programm vor',
    );
    return '$_temp0';
  }

  @override
  String programsCombinedRepeatProgramCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'In $count Programmen',
      one: 'In 1 Programm',
    );
    return '$_temp0';
  }

  @override
  String get programsCombinedRepeatAlternateChip => 'Teils nur Alternative';

  @override
  String programsCombinedRepeatUse(String program, String position) {
    return '$program: $position';
  }

  @override
  String programsCombinedPositionDance(int number) {
    return 'Tanz $number';
  }

  @override
  String programsCombinedPositionAlternateFor(int number) {
    return 'Alternative für Tanz $number';
  }

  @override
  String get programsCombinedPositionAlternate => 'Alternative';

  @override
  String get programsCombinedRepeatAlternateEverywhereChip => 'Nur Alternative';

  @override
  String get danceCheckTooltip => 'Choreografie-Prüfung (experimentell)';

  @override
  String get danceCheckRunning => 'Choreografie wird geprüft…';

  @override
  String get danceCheckWorks => 'Verifiziert';

  @override
  String get danceCheckWorksIfProgressionAssumed =>
      'Verifiziert, Progression angenommen';

  @override
  String get danceCheckDoesNotProgress => 'Progressiert nicht';

  @override
  String get danceCheckFigureDidNotFit => 'Eine Figur passte nicht';

  @override
  String get danceCheckCannotCheckYet => 'Noch nicht prüfbar';

  @override
  String get danceCheckWorksBody =>
      'Jede Figur lässt sich von dort tanzen, wo die Tanzenden stehen, und das Set progressiert so, wie der Tanz es angibt.';

  @override
  String get danceCheckWorksIfProgressionAssumedBody =>
      'Jede Figur lässt sich tanzen, und das Set progressiert, wenn der Tanz dort progressiert, wo die Prüfung es angenommen hat.';

  @override
  String get danceCheckAssumedNote =>
      'Der Tanz gibt nicht an, wo er progressiert, daher hat die Prüfung angenommen, dass es hier geschieht:';

  @override
  String get danceCheckAssumedHint =>
      'Wenn der Tanz an anderer Stelle progressiert, markiere diese Figur beim Bearbeiten des Tanzes als Progression.';

  @override
  String get danceCheckDoesNotProgressBody =>
      'Jede Figur lässt sich tanzen, aber die Tanzenden landen nicht dort, wo die Progression des Tanzes sie hinführen sollte.';

  @override
  String get danceCheckFigureDidNotFitBody =>
      'Diese Figur ließ sich nicht von dort tanzen, wo die Tanzenden standen:';

  @override
  String get danceCheckNoFigurePerformsProgression =>
      'Keine Figur führt die Progression aus, die der Tanz beschreibt.';

  @override
  String get danceCheckFreeTextBody =>
      'Eine Figur ist als Freitext geschrieben, den die Prüfung nicht lesen kann.';

  @override
  String get danceCheckFreeTextFigureBody =>
      'Diese Figur besteht ganz oder teilweise aus Freitext, den die Prüfung nicht lesen kann:';

  @override
  String get danceCheckNoFiguresBody =>
      'Dieser Tanz hat keine Figuren, die sich prüfen lassen.';

  @override
  String get danceCheckNotYetFigureBody =>
      'Die Prüfung kann diese Figur oder eine ihrer Optionen noch nicht verarbeiten:';

  @override
  String get danceCheckNotYetDanceBody =>
      'Die Prüfung kann eine der Figuren dieses Tanzes, seine Formation oder seine Progression noch nicht verarbeiten.';

  @override
  String danceCheckProgressionNoneBody(String progression) {
    return 'Die Progression dieses Tanzes ist „$progression“, und die Prüfung verarbeitet nur Tänze, die progressieren.';
  }

  @override
  String get danceCheckUnreadableBody =>
      'Die Figuren konnten nicht gelesen werden.';

  @override
  String get danceCheckInternalErrorBody =>
      'Bei diesem Tanz ist in der Prüfung selbst ein Fehler aufgetreten.';

  @override
  String get danceCheckExperimentalNote =>
      'Diese Prüfung ist experimentell. Die Prüfung tanzt die Figuren der Reihe nach und berichtet, was dabei herauskam, kein Urteil über den Tanz: Möglicherweise kennt die Prüfung noch nicht die übliche Lesart jeder Figur.';

  @override
  String danceCheckFigureInPart(String part, String figure) {
    return '$part: $figure';
  }

  @override
  String danceCheckFigureNumbered(int number, String figure) {
    return 'Figur $number: $figure';
  }

  @override
  String get settingsExperimentalCheckChoreographyHeader => 'Tanzvalidierung';

  @override
  String get settingsExperimentalCheckChoreographyTitle =>
      'Choreografie prüfen';

  @override
  String get settingsExperimentalCheckChoreographySubtitle =>
      'Zeigt in den Details eines Contra-Tanzes und im Editor, ob sich seine Figuren der Reihe nach tanzen lassen und das Set progressiert. Was die Prüfung meldet, kann eine Lücke der Prüfung sein, nicht des Tanzes.';

  @override
  String get danceCheckFigureDidNotFitUnnamedBody =>
      'Eine Figur ließ sich nicht von dort tanzen, wo die Tanzenden standen.';

  @override
  String get danceCheckAssumedUnnamedNote =>
      'Der Tanz gibt nicht an, wo er progressiert, daher hat die Prüfung eine Stelle angenommen.';

  @override
  String get danceCheckNoProgressionBody =>
      'Der Tanz gibt nicht an, welche Figur seine Progression ist, daher kann die Prüfung nicht erkennen, wo das Set landen soll.';

  @override
  String get danceCheckNoProgressionHint =>
      'Markiere beim Bearbeiten des Tanzes die Figur, an der er progressiert, dann kann die Prüfung laufen.';
}
