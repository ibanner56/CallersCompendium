import 'dart:ui' show Locale;

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/csv_import_mapping.dart';
import 'package:compendium_app/src/screens/import_csv_mapping.dart'
    show csvTargetLabel;
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// The spreadsheet import's map-columns choices (#2329).
void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final de = lookupAppLocalizations(const Locale('de'));
  final languages = [de, en];
  final season = CustomFieldDef(
    id: 'f-season',
    key: 'season',
    label: 'Saison',
    type: CustomFieldType.text,
  );

  test('headers in the UI language and in English are pre-mapped', () {
    final mapped = autoMapCsvColumns(
      [
        de.csvColumnTitle, // Titel
        en.csvColumnAuthors, // Authors
        de.csvColumnFigures, // Figuren
        'A2',
        'Saison',
        'Something else',
      ],
      6,
      languages,
      [season],
    );
    expect(mapped, [
      const CsvColumnMapping(CsvColumnTarget.title),
      const CsvColumnMapping(CsvColumnTarget.authors),
      const CsvColumnMapping(CsvColumnTarget.figures),
      const CsvColumnMapping.phrase('A2'),
      const CsvColumnMapping.customField('f-season'),
      CsvColumnMapping.ignore,
    ]);
  });

  test('a header in a language that is neither the UI language nor English '
      'is not guessed', () {
    final fr = lookupAppLocalizations(const Locale('fr'));
    expect(autoMapCsvColumns([fr.csvColumnTunes], 1, languages, const []), [
      CsvColumnMapping.ignore,
    ], reason: '"Airs" is French; the UI here is German');
  });

  test('a Tempo column maps to the tempo, in the UI language and in '
      'English (#2969)', () {
    expect(
      autoMapCsvColumns([de.csvColumnTempo, 'Title'], 2, languages, const []),
      [
        const CsvColumnMapping(CsvColumnTarget.tempo),
        const CsvColumnMapping(CsvColumnTarget.title),
      ],
    );
    expect(autoMapCsvColumns(['Tempo'], 1, [en], const []), [
      const CsvColumnMapping(CsvColumnTarget.tempo),
    ]);
  });

  test('a Beats per bar column maps to the stated beats per bar, in the UI '
      'language and in English (#2970)', () {
    expect(
      autoMapCsvColumns(
        [de.csvColumnBeatsPerBar, 'Title'],
        2,
        languages,
        const [],
      ),
      [
        const CsvColumnMapping(CsvColumnTarget.beatsPerBar),
        const CsvColumnMapping(CsvColumnTarget.title),
      ],
    );
    expect(autoMapCsvColumns(['Beats per bar'], 1, [en], const []), [
      const CsvColumnMapping(CsvColumnTarget.beatsPerBar),
    ]);
  });

  test('a second column naming the same field starts as Ignore', () {
    expect(autoMapCsvColumns(['Title', 'Titel'], 2, languages, const []), [
      const CsvColumnMapping(CsvColumnTarget.title),
      CsvColumnMapping.ignore,
    ]);
  });

  test('a first row that names a field reads as a header; one of values '
      'does not', () {
    expect(csvRowLooksLikeHeader(['Title', 'x'], languages, const []), isTrue);
    expect(
      csvRowLooksLikeHeader(['Petronella', 'Swing'], languages, const []),
      isFalse,
    );
  });

  test('values read in the UI language and in English', () {
    final vocab = csvValueVocabulary(languages);
    expect(vocab.statuses[csvFold(de.commonYes)], isNull);
    expect(vocab.yes, contains(csvFold(de.commonYes)));
    expect(vocab.yes, contains('yes'));
    expect(vocab.forms.values.toSet(), DanceForm.values.toSet());
    expect(vocab.statuses.values.toSet(), DanceStatus.values.toSet());
  });

  test('levels read by their own label and the localized one; bar counts '
      'read in each language', () {
    final custom = DifficultyLevel(id: 'lvl-x', label: 'Wizard', position: 9);
    final vocab = csvValueVocabulary(languages, levels: [custom]);
    expect(vocab.levels[csvFold('wizard')], 'lvl-x');
    // A built-in level is read by its stored name even in a German-only
    // vocabulary, and by its German name.
    final german = csvValueVocabulary(
      [de],
      levels: [DifficultyLevel.intermediate],
    );
    expect(
      german.levels[csvFold(DifficultyLevel.intermediate.label)],
      DifficultyLevel.intermediateId,
    );
    expect(
      german.levels[csvFold(de.commonDanceLevelIntermediate)],
      DifficultyLevel.intermediateId,
    );
    // The export's beat label, singular and plural (German `Schlag`).
    expect(vocab.beatWords, contains(csvFold('Schlag')));
    expect(vocab.beatWords, contains(csvFold('Schläge')));
    // Danish says "taktslag" for a beat elsewhere, but exports already write
    // "(8 slag)" and "Slag pr. takt": without these an older Danish CSV loses
    // its figure lengths.
    final da = lookupAppLocalizations(const Locale('da'));
    expect(csvValueVocabulary([da]).beatWords, contains(csvFold('slag')));
    expect(
      csvTargetHeaderNames(da)[CsvColumnTarget.beatsPerBar],
      contains('Slag pr. takt'),
    );
    for (final l10n in languages) {
      for (final halfBars in const [0, 1]) {
        final words = csvFold(
          l10n
              .danceFigureBars('8', halfBars, halfBars ~/ 2)
              .replaceAll(RegExp('[0-9]'), ''),
        );
        expect(words, isNotEmpty);
        expect(vocab.barWords, contains(words));
      }
    }
    // French counts 0 bars singular, so its plural is only read from a count
    // that is plural in French too (2 bars).
    final french = csvValueVocabulary([
      lookupAppLocalizations(const Locale('fr')),
    ]);
    expect(french.barWords, contains(csvFold('mesure')));
    expect(french.barWords, contains(csvFold('mesures')));
  });

  test('no target takes an author\'s email or location', () {
    // Third-party private details (registry `choreographers.email` and
    // `choreographers.location`, deviceLocal): never a mapping target.
    final private = RegExp(
      'email|e-mail|location|address',
      caseSensitive: false,
    );
    for (final target in CsvColumnTarget.values) {
      expect(target.name, isNot(matches(private)), reason: target.name);
    }
    for (final l10n in [en, de]) {
      for (final choice in csvTargetChoices([season])) {
        final label = csvTargetLabel(l10n, choice, {season.id: season});
        expect(label, isNot(matches(private)), reason: label);
      }
    }
  });

  test('a bare "Rating" column is the star rating, as any built-in name is, '
      'and the export\'s "Rating (2)" is the custom field named Rating', () {
    final rating = CustomFieldDef(
      id: 'f-rating',
      key: 'rating',
      label: 'Rating',
      type: CustomFieldType.text,
    );
    expect(autoMapCsvColumns(['Title', 'Rating'], 2, [en], [rating]), [
      const CsvColumnMapping(CsvColumnTarget.title),
      const CsvColumnMapping(CsvColumnTarget.rating),
    ]);
    expect(
      autoMapCsvColumns(['Title', 'Rating', 'Rating (2)'], 3, [en], [rating]),
      [
        const CsvColumnMapping(CsvColumnTarget.title),
        const CsvColumnMapping(CsvColumnTarget.rating),
        CsvColumnMapping.customField('f-rating'),
      ],
      reason: 'the exported pair: the bare one is the built-in column',
    );
  });

  test("the export's columns with no field of their own start in the calling "
      'notes with their names, every one of them', () {
    final header = [
      'Title',
      en.danceEditorSquareKindLabel,
      en.danceEditorRepeatOrderLabel,
      en.danceEditorNewPartnerLabel,
      en.danceEditorSingingLabel,
      en.csvColumnSources,
    ];
    expect(autoMapCsvColumns(header, header.length, [en], const []), [
      const CsvColumnMapping(CsvColumnTarget.title),
      for (var i = 1; i < header.length; i++) CsvColumnMapping.labelledNotes,
    ]);
  });
}
