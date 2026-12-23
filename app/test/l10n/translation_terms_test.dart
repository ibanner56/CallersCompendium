import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// One form of address, and one word per thing, in each translation.
///
/// The English template has its own guard (`one_name_each_test.dart`); this
/// one holds the translations to the choices recorded in
/// `tools/ci/i18n_glossary.json` (`register` and `terms`), so a later
/// translation can't bring back a retired wording unnoticed.
///
/// German addresses the user as "du" (the maintainer's answer to question 22
/// of the pre-release audit's decision sheet, 2026-11-27); Dutch
/// as "je", the majority voice before the audit that found three "u" strings.
void main() {
  Map<String, dynamic> load(String locale) =>
      jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync())
          as Map<String, dynamic>;

  // "Réglages" before a menu arrow (any space, ▸, › or >) or as "les
  // Réglages", and "Diagnostics" after one, in French.
  final frSettingsPath = RegExp(
    r'Réglages[\s\u00a0\u202f]*[▸›>]|\bles Réglages\b',
  );
  final frDiagnosticsPath = RegExp(r'[▸›>][\s\u00a0\u202f]*Diagnostics\b');
  // French keys that name the system's Settings, which Apple's French calls
  // Réglages: the macOS menu item and the iPhone's Settings app.
  const frSystemSettings = {
    'menuSettings',
    'importScanCameraOff',
    'figureTextSheetCameraOff',
  };

  // A straight " in Dutch prose; [nlTypedSyntax] shows syntax the user types.
  final nlStraightQuote = RegExp('"');
  const nlTypedSyntax = {
    'callingCardIssueMissingText',
    'callingCardHelpOptionLabel',
  };

  // Locale -> pattern -> the wording that replaces it. Matched,
  // case-sensitively, against every value.
  final retired = <String, Map<RegExp, String>>{
    'de': {
      // Formal address. Capitalised, so "sie" (they) and "ihr" (her, you
      // all) mid-sentence don't match; see [sentenceInitial] for the start.
      RegExp(r'\b(Sie|Ihnen|Ihr|Ihre|Ihrem|Ihren|Ihrer|Ihres)\b'):
          'du / dich / dir / dein',
      // To call a dance is "callen" (gecallt), as Settings already said;
      // "aufrufen" reads as opening a page.
      RegExp(r'[Aa]ufgerufen|[Aa]ufrufe?n?\b|aufrufst|[Aa]ufrufzahl|[Aa]nsag'):
          'callen / gecallt',
      RegExp(r'\bBeats?\b'): 'Schlag / Schläge',
      RegExp(r'Perform eines'): 'im Perform-Modus',
      // The calling history is the "Calling-Verlauf"; an "Anruf" is a phone
      // call, and an "Anrufverlauf" a phone's call log.
      RegExp(r'[Aa]nruf'): 'Calling-Verlauf / gecallt',
      // The gender-neutral word, by the maintainer's choice.
      RegExp(r'[Tt]änzer'): 'Tanzende',
    },
    'nl': {
      RegExp(r'\b[Uu]w?\b'): 'je / jouw',
      // Bellen is to telephone; a caller "callt" a dance.
      RegExp(r'[Gg]ebeld|\b[Bb]el(t|len)?\b'): 'callen / gecalld',
      RegExp(r'[Bb]elgeschiedenis'): 'callerhistorie',
      // Oproepen is to summon and aanroepen to invoke a function. Unanchored
      // on purpose: the app has no other use for either word.
      RegExp(r'[Oo]proep'): 'call / callerhistorie',
      RegExp(r'[Aa]anroep'): 'call',
      // Quotations are “…” and apostrophes straight (programma's): the
      // December 2026 review's call, the majority of each before it.
      RegExp(r'[„‘’]'): '“…” and a straight apostrophe',
      // A straight ' that opens or closes a quotation, not one inside a word.
      RegExp(r"""(^|[\s(])'|'(?=[\s.,;:!?)]|$)"""): '“…”',
      nlStraightQuote: '“…”',
      RegExp(r'\bgecald\b'): 'gecalld',
      RegExp(r'niet-herkend figuur'): 'niet-herkende figuur',
    },
    'da': {
      RegExp(r'Kaldsnotes'): 'Callingnoter',
      // Their English can say "count", which the beat rule below misses.
      RegExp(r'[Ss]lagantal'): 'antal taktslag',
      RegExp(r'[Ss]tandardslag'): 'Standardtaktslag',
    },
    'fr': {
      // One apostrophe: the typographic one most strings already used.
      RegExp(r"[A-Za-zÀ-ÿ]'[A-Za-zÀ-ÿ]"): '’',
      RegExp(r'[Ll]istes? de sets'): 'liste(s) de danses',
      // A product name keeps the straight apostrophe it is registered with.
      RegExp(r'Caller’s'): "Caller's",
      // French spacing is a no-break space (U+00A0) before ; : ? ! and
      // inside « »: an ordinary space lets the mark wrap onto its own line,
      // and no bundled font has a glyph for the narrow one (U+202F).
      RegExp(r'\u202f'): 'U+00A0, which the bundled fonts can draw',
      RegExp(r' [;:?!»]'): 'U+00A0 before ; : ? ! »',
      RegExp(r'« '): 'U+00A0 after «',
      RegExp(r'\b[Tt]ouchez\b'): 'Appuyez (sur)',
      RegExp(r'\(optionnel'): '(facultatif)',
      // A path into this app's Settings names the tab and section as the
      // app shows them: Paramètres (navSettings, settingsTitle) and
      // Diagnostic (settingsDiagnosticsTitle). The keys in
      // [frSystemSettings] name the system's own Réglages and are skipped.
      frSettingsPath: 'Paramètres ▸ …',
      frDiagnosticsPath: 'Paramètres ▸ Diagnostic',
    },
    'ja': {RegExp(r'休憩'): 'ブレイク'},
  };

  // German "Sie" or "Ihre" opening a sentence can mean "they", "it" or
  // "its"; each key where it does is named here, and must still have one.
  // A formal "Sie" opening a sentence in any other key still fails.
  const sentenceInitial = <String, String>{
    'figureTextSheetUnrecognizedSummary': 'Sie: they, it or its',
    'backupExportSubtitle': 'Sie: they, it or its',
    'danceEditorCompoundUnavailable': 'Sie: they, it or its',
    'danceEditorFiguresUnreadable': 'Sie: they, it or its',
    'danceEditorTunesUnreadable': 'Sie: they, it or its',
    'danceEditorUnrecognizedMoveReadOnly': 'Sie: they, it or its',
    'exportCsvDialogMessage': 'Sie: they, it or its',
    'exportVenueContactBody': 'Sie: they, it or its',
    'glossaryCustomDeleteBody': 'Sie: they, it or its',
    'glossaryCustomDeleteUses': 'Sie: they, it or its',
    'importCcTermsFailed': 'Sie: they, it or its',
    'importFileNotText': 'Sie: they, it or its',
    'importReviewReimportWarning': 'Ihre: they, it or its',
    'onlineImportVariationDialogLinkWarning': 'Sie: they, it or its',
    'programsFillSearchUnreadable': 'Sie: they, it or its',
    'savedSearchInUseBody': 'Sie: they, it or its',
    'savedSearchUnreadableBody': 'Sie: they, it or its',
    'settingsAboutFontsBody': 'Ihre: they, it or its',
    'settingsSyncNoticeAwaitingDevice': 'Sie: they, it or its',
    'settingsSyncNoticeKeptNewerItems': 'Sie: they, it or its',
    'settingsSyncNoticePeerNotTaking': 'Sie: they, it or its',
    'settingsSyncPairingCompleteFailed': 'Sie: they, it or its',
    'userFigureSwitchConfirmUses': 'Sie: they, it or its',
    'validationOtherFormFiguresShadowed': 'Sie: they, it or its',
  };

  // Locale -> the words that must not translate what the English names. A
  // "slot" in a move-wording template is a placeholder, not a program slot,
  // so those keys are left out of the slot rule.
  final notWordingSlot = RegExp(r'^(?!dialectEditorMoveWording|wordingIssue)');
  final slot = RegExp(r'\b[Ss]lots?\b');
  final programKey = RegExp(r'^program');
  final terms = <String, List<_Term>>{
    'de': [
      _Term(
        slot,
        RegExp(r'Eintr[aä]g|[Pp]l[aä]tz(?!halter)|Programmpunkt'),
        'Slot',
        keys: notWordingSlot,
      ),
      _Term(RegExp(r'\b[Ll]evels?\b'), RegExp(r'Stufe'), 'Niveau'),
      _Term(RegExp(r'[Ff]ormations?\b'), RegExp(r'Aufstellung'), 'Formation'),
      _Term(
        RegExp(r'custom field'),
        RegExp(r'eigene[sn]? Feld'),
        'benutzerdefiniertes Feld',
      ),
      _Term(RegExp(r'\b[Tt]ypes?\b'), RegExp(r'Tanzart'), 'Typ'),
    ],
    'da': [
      _Term(slot, RegExp(r'[Pp]lads(?!holder)'), 'slot', keys: notWordingSlot),
      _Term(RegExp(r'\b[Tt]ypes?\b'), RegExp(r'Danseform'), 'type'),
      // The maintainer's word for beat is "taktslag" (2026-10-30, H-2). The
      // two keys left out are written to and read back from a dances CSV, so
      // a new word there would stop older Danish exports importing whole.
      _Term(
        RegExp(r'\b[Bb]eats?\b'),
        RegExp(r'\b[Ss]lag(?!s)'),
        'taktslag',
        keys: RegExp(r'^(?!(exportBeatsLabel|csvColumnBeatsPerBar)$)'),
      ),
      // Danish callers write "at calle" (caller, callede, callet) and
      // "calling". The two keys left out use "call" for naming a thing,
      // which is kalde.
      _Term(
        RegExp(r'\b[Cc]all(s|ed|ing)?\b'),
        RegExp(r'[Kk]ald'),
        'calle / callet / calling / call',
        keys: RegExp(
          r'^(?!(libraryManagerMergeOfferOneRenamed|'
          r'dialectEditorUserFigureNameHint)$)',
        ),
      ),
    ],
    'fr': [
      _Term(slot, RegExp(r'[Ee]mplacement'), 'créneau', keys: notWordingSlot),
      // "Étiquette" stays where the English says label.
      _Term(RegExp(r'\b[Tt]ags?\b'), RegExp(r'[ÉéEe]tiquette'), 'tag'),
      _Term(
        RegExp(r'Custom Figures'),
        RegExp(r'vos figures'),
        'figures personnalisées',
      ),
      // "Supprimer" is for destroying data: wiping the sync store, and the
      // line for an event rule that was deleted.
      _Term(
        RegExp(r'^Removed?\b'),
        RegExp(r'^Supprim|supprimé'),
        'Retirer',
        keys: RegExp(
          r'^(?!(settingsSyncWipeSubtitle|programTemplateRuleRemoved)$)',
        ),
      ),
    ],
    'nl': [
      _Term(slot, RegExp(r'[Pp]lek'), 'slot', keys: notWordingSlot),
      // userFigureEditorParamNames lists reserved names typed in English.
      _Term(
        RegExp(r'\b[Bb]eats?\b'),
        RegExp(r'\b[Bb]eats?\b'),
        'tellen',
        keys: RegExp(r'^(?!userFigureEditorParamNames$)'),
      ),
      _Term(RegExp(r'custom field'), RegExp(r'eigen veld'), 'aangepast veld'),
      _Term(RegExp(r'\b[Tt]ypes?\b'), RegExp(r'Danssoort'), 'type'),
      // The English word "move" is "beweging", alone or in a compound.
      // userFigureEditorParamNames lists reserved names typed in English.
      _Term(
        RegExp(r'\b[Mm]oves?\b'),
        RegExp(r'(?<![Rr]e)[Mm]oves?\b|\b[Mm]ove[a-z]'),
        'beweging',
        keys: RegExp(r'^(?!userFigureEditorParamNames$)'),
      ),
      _Term(
        RegExp(r'[Cc]ollections?\b'),
        RegExp(r'[Vv]erzameling'),
        'collectie',
      ),
      _Term(
        RegExp(r'[Cc]alling history'),
        RegExp(r'geschiedenis'),
        'callerhistorie',
      ),
      // A tune is a "melodie" on the Dutch dance pages the review read;
      // "deuntje" (a ditty) is on none of them. The CSV column keeps the old
      // header: the import reads a column by the name the language gives it
      // now, so renaming it would stop earlier exports from mapping.
      _Term(
        RegExp(r'\b[Tt]unes?\b'),
        RegExp(r'[Dd]euntje'),
        'melodie',
        keys: RegExp(r'^(?!csvColumnTunes$)'),
      ),
    ],
    'ja': [
      _Term(slot, RegExp(r'枠'), 'スロット', keys: notWordingSlot),
      // In the program builder a note slot is a ノート, as its buttons say.
      _Term(RegExp(r'\b[Nn]otes?\b'), RegExp(r'メモ'), 'ノート', keys: programKey),
      _Term(RegExp(r'[Ff]ormations?\b'), RegExp(r'隊形'), 'フォーメーション'),
    ],
  };

  // A retired wording each pattern must catch, so none can rot into a
  // pattern that never fires.
  const retiredExamples = <String, List<String>>{
    'de': [
      'Wählen Sie die Tänze',
      'Am häufigsten aufgerufen',
      'Der Ansageverlauf',
      '{actual} Beats',
      'Timer beim Perform eines einzelnen Tanzes anzeigen',
      'Mehrfach genutzte Veranstaltungsorte im Anrufverlauf',
      'Tänzerniveau',
    ],
    'nl': [
      'Auteurs die u bij een dans vermeldt',
      'Vaakst gebeld',
      'Belgeschiedenis',
      '1 oproepknop is weggelaten',
      'Deze aanroep is niet herkend',
      'Programma’s zoeken',
      "Kolommen op 'Negeren' worden weggelaten",
      'Zet "Opnemen bij delen" uit',
      'als hij wordt gecald',
      '1 niet-herkend figuur nu gelezen',
    ],
    'da': ['Kaldsnotes', 'Slagantallet', 'Standardslag'],
    'fr': [
      "s'ajoutent",
      'Partager la liste de sets',
      'dans Réglages ▸ Collection',
      'Vos figures par défaut dans les Réglages',
      '(Paramètres ▸ Diagnostics)',
      'Réglages\u00a0▸ Général',
      'Créez des listes de sets',
      'Bienvenue dans Caller’s Compendium',
      'Format\u202f: {format}',
      'Format : {format}',
      '« Annuler »',
      '«\u00a0Annuler »',
      'Touchez un nom',
      'Note (optionnelle)',
    ],
    'ja': ['休憩を挿入'],
  };
  const termExamples = <String, List<String>>{
    'de': [
      'Einträge',
      'Die Stufe {name}',
      'Ausgewogene Aufstellungen',
      'Neues eigenes Feld',
      'Tanzart',
    ],
    'da': ['Pladser', 'Danseform', 'Aldrig kaldt', '{beats} slag'],
    'fr': [
      'Emplacements',
      '1 étiquette',
      'Copier dans vos figures',
      'Supprimer le tag',
    ],
    'nl': [
      'Plekken',
      '{beats} beats te veel',
      'Nieuw eigen veld',
      'Danssoort',
      'Herhaalde moves',
      'standaardmoves',
      'in je verzameling',
      'De callinggeschiedenis kon niet worden geladen',
      'Deuntjes wissen',
    ],
    'ja': ['枠', 'メモ', '隊形のバランス'],
  };

  // Each locale's slot rule must also catch the retired word inside a
  // compound; `termExamples` cannot show this, as any one example passes.
  const slotCompounds = <String, List<String>>{
    'de': ['Programmplatz', 'Hauptplatz', 'Programmpunkt'],
    'nl': ['hoofdplek'],
    'da': ['hovedplads'],
    'fr': ['emplacement principal'],
    'ja': ['主枠'],
  };

  test('each slot rule catches its retired word inside a compound', () {
    slotCompounds.forEach((locale, words) {
      final rule = terms[locale]!.singleWhere(
        (r) => identical(r.english, slot),
      );
      for (final word in words) {
        expect(
          rule.word.hasMatch(word),
          isTrue,
          reason: '[$locale] the slot rule misses "$word"',
        );
      }
    });
  });

  test('every retired pattern matches a known retired wording', () {
    retired.forEach((locale, patterns) {
      for (final pattern in patterns.keys) {
        expect(
          retiredExamples[locale]!.any(pattern.hasMatch),
          isTrue,
          reason: '[$locale] no example matches $pattern',
        );
      }
    });
    terms.forEach((locale, rules) {
      for (final rule in rules) {
        expect(
          termExamples[locale]!.any(rule.word.hasMatch),
          isTrue,
          reason: '[$locale] no example matches ${rule.word}',
        );
      }
    });
  });

  test('translations keep one form of address and retired wordings out', () {
    final offenders = <String>[];
    retired.forEach((locale, patterns) {
      load(locale).forEach((key, raw) {
        if (key.startsWith('@') || raw is! String) return;
        // Product names keep their straight apostrophe in every language.
        final value = _words(raw).replaceAll("Caller's", 'Caller');
        patterns.forEach((pattern, use) {
          if (locale == 'fr' &&
              frSystemSettings.contains(key) &&
              (identical(pattern, frSettingsPath) ||
                  identical(pattern, frDiagnosticsPath))) {
            return;
          }
          if (locale == 'nl' &&
              nlTypedSyntax.contains(key) &&
              identical(pattern, nlStraightQuote)) {
            return;
          }
          for (final m in pattern.allMatches(value)) {
            if (locale == 'de' &&
                sentenceInitial.containsKey(key) &&
                _opensSentence(value, m.start)) {
              continue;
            }
            offenders.add('[$locale] $key: "$value" — use "$use"');
            break;
          }
        });
      });
    });
    expect(offenders, isEmpty);
  });

  test('every sentenceInitial key still opens a sentence with Sie or Ihr', () {
    final de = load('de');
    final pattern = retired['de']!.keys.first;
    for (final key in sentenceInitial.keys) {
      final value = de[key] as String;
      expect(
        pattern.allMatches(value).any((m) => _opensSentence(value, m.start)),
        isTrue,
        reason: '$key no longer needs its exception: drop it',
      );
    }
  });

  test('translations use one word for each thing the English names', () {
    final en = load('en');
    final offenders = <String>[];
    terms.forEach((locale, rules) {
      load(locale).forEach((key, raw) {
        if (key.startsWith('@') || raw is! String) return;
        final value = _words(raw);
        final source = en[key];
        if (source is! String) return;
        for (final rule in rules) {
          if (rule.keys.hasMatch(key) &&
              rule.english.hasMatch(source) &&
              rule.word.hasMatch(value)) {
            offenders.add('[$locale] $key: "$value" — use "${rule.use}"');
          }
        }
      });
    });
    expect(offenders, isEmpty);
  });
}

/// [value] without ICU argument names and select or plural keywords
/// (`{beats}`, `beats{`), which are code, not words a person reads.
String _words(String value) =>
    value.replaceAll(RegExp(r'\{\s*\w+|\b\w+\{'), '{');

/// Whether [index] in [value] starts the text or follows a sentence end.
bool _opensSentence(String value, int index) {
  final before = value.substring(0, index).trimRight();
  return before.isEmpty || RegExp(r'[.!?:„"“{]$').hasMatch(before);
}

/// Where the English matches [english] (in a key matching [keys]), the
/// translation must not match [word]; [use] is the word that replaces it.
class _Term {
  _Term(this.english, this.word, this.use, {RegExp? keys})
    : keys = keys ?? RegExp('');

  final RegExp english;
  final RegExp word;
  final String use;
  final RegExp keys;
}
