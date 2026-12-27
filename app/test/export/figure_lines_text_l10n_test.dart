import 'dart:ui';

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/csv_import_mapping.dart';
import 'package:compendium_app/src/export/export_labels_l10n.dart';
import 'package:compendium_app/src/search/facet_labels.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../figures_support.dart';
import '../support/figure_lines.dart';

/// A free-form square's figures have no phrase labels, so the text import knows
/// them by the label above them, in whichever language the app wrote it
/// (ADR-014).
void main() {
  /// The figures the spreadsheet import reads from a figures [cell].
  Future<List<Figure>> readCsvRow(
    String cell,
    DanceForm form,
    CsvValueVocabulary vocabulary,
  ) async {
    final adapter = CsvAdapter();
    final request = ImportRequest(
      payload: encodeCsv([
        ['Title', 'Type', 'Beats per bar', 'Figures'],
        ['The Paper Lantern', form.name, '2', cell],
      ]),
      options: {
        CsvAdapter.mappingOption: CsvImportMapping(
          separator: ',',
          hasHeader: true,
          columns: const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping(CsvColumnTarget.form),
            CsvColumnMapping(CsvColumnTarget.beatsPerBar),
            CsvColumnMapping(CsvColumnTarget.figures),
          ],
          vocabulary: vocabulary,
        ),
      },
    );
    final [record] = await adapter.discover(request);
    return figuresOf(adapter.parse(await adapter.fetch(record)).dance);
  }

  for (final locale in AppLocalizations.supportedLocales) {
    test('a free-form square keeps its lines in order: $locale', () {
      final text = danceToPlainText(
        Dance(
          id: 'd',
          title: 'The Paper Lantern',
          form: DanceForm.square,
          freeForm: true,
          figures: [
            Figure(move: 'swing', params: const {'beats': 8}),
            headingLine('Part 2'),
            Figure(move: 'circle', params: const {'beats': 8}),
          ],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
        dialect: Dialect.canonical,
        authorNames: const [],
        formationLabel: '',
        statusLabel: '',
        labels: danceExportLabels(lookupAppLocalizations(locale)),
      );
      final dance = readTextDocument(text).single;
      expect(dance.notes, isEmpty, reason: text);
      expect(dance.figureLines, hasLength(3), reason: text);
      expect(dance.figureLines[1], '— Part 2 —');
    });

    test('a dance\'s texts and notes come back with it: $locale', () {
      final l10n = lookupAppLocalizations(locale);
      final labels = danceExportLabels(l10n);
      String card(
        DanceForm form, {
        String title = 'The Paper Lantern',
        bool figures = true,
        Set<DanceShareField> without = const {},
      }) => danceToPlainText(
        Dance(
          id: 'd',
          title: title,
          form: form,
          freeForm: form == DanceForm.square,
          figures: [
            if (figures) ...[
              testFigure(
                move: 'custom',
                params: const {'text': 'lead up', 'beats': 6},
                note: 'Slowly',
              ),
              testFigure(
                move: 'custom',
                params: const {'text': 'cast off', 'beats': 2},
              ).withStepMarks(uncounted: true),
            ],
          ],
          callingNotes: 'Smile.\n\nAnd bow.',
          walkthrough: 'Walk it.\n\nTwice.',
          tunes: const ['Tin Kettle'],
          meter: '3/2',
          musicalKey: 'G',
          tempo: 110,
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
        dialect: Dialect.canonical,
        authorNames: const ['Pat Example'],
        formationLabel: formationLabel(
          l10n,
          const Formation(FormationShape.dupleImproper),
        ),
        statusLabel: '',
        labels: labels,
        fields: DanceShareField.values.toSet().difference(without),
        sourceLines: const ['A book, 12'],
      );
      for (final form in DanceForm.values) {
        final text = card(form);
        // Two exports under each other, as copied one after the other.
        final [first, second] = readTextDocument(
          '$text\n\n${card(form, title: 'Winter Reel')}',
        );
        expect(first.title, 'The Paper Lantern', reason: text);
        expect(second.title, 'Winter Reel', reason: text);
        expect(first.notes, ['Pat Example', 'Smile.', '', 'And bow.']);
        expect(first.figureLines, hasLength(3), reason: text);
        expect(first.figureLines[1], '    Slowly', reason: text);
        expect(
          {
            for (final (label, value) in first.labels)
              if (value.isNotEmpty)
                csvTargetForHeader(label, [l10n], const [])?.target: value,
          },
          allOf(
            containsPair(CsvColumnTarget.walkthrough, 'Walk it.\n\nTwice.'),
            containsPair(CsvColumnTarget.tunes, 'Tin Kettle'),
            containsPair(CsvColumnTarget.meter, '3/2'),
            containsPair(CsvColumnTarget.key, 'G'),
            // Only an English dance has one.
            form == DanceForm.ecd
                ? containsPair(CsvColumnTarget.tempo, startsWith('110'))
                : isNot(contains(CsvColumnTarget.tempo)),
            // No field of its own: kept in the notes, with its label.
            containsPair(null, 'A book, 12'),
          ),
          reason: text,
        );
        // Either of the details says that a dance starts there, not the notes
        // of the one above.
        final details = text.split('\n').sublist(2, 4);
        // With no blank line in them, the tunes would end above the next dance.
        final toNotes = card(
          form,
          without: const {
            DanceShareField.walkthrough,
            DanceShareField.tunes,
            DanceShareField.sources,
          },
        );
        expect(details, [
          startsWith(labels.form),
          startsWith(labels.formation),
        ]);
        for (final detail in details) {
          expect(
            readTextDocument('$toNotes\n\nWinter Reel\nBow.\n$detail'),
            hasLength(2),
            reason: detail,
          );
        }
        // One of the two shapes is enough to know an export by: its figures, or
        // how it starts.
        for (final text in [
          card(form, without: const {DanceShareField.formation}),
          card(form, figures: false),
        ]) {
          final dance = readTextDocument(text).single;
          expect(dance.notes, ['Pat Example', 'Smile.', '', 'And bow.']);
          expect(
            [for (final (_, value) in dance.labels) value],
            contains('Walk it.\n\nTwice.'),
            reason: text,
          );
          expect(
            dance.figureLines,
            text.contains(labels.heading(labels.figures))
                ? hasLength(3)
                : isEmpty,
            reason: text,
          );
        }
      }
    });

    test('each part of the line about the music is a detail: $locale', () {
      final l10n = lookupAppLocalizations(locale);
      final labels = danceExportLabels(l10n);
      final english = lookupAppLocalizations(const Locale('en'));
      for (final (part, target, value) in [
        (labels.meter('3/2'), CsvColumnTarget.meter, '3/2'),
        (labels.countedIn(12), CsvColumnTarget.beatsPerBar, '12'),
        (labels.musicalKey('G'), CsvColumnTarget.key, 'G'),
        (labels.tempo(110), CsvColumnTarget.tempo, '110 BPM'),
      ]) {
        // Beside another, or a line would be a detail like any other.
        final dance = readTextDocument(
          'The Paper Lantern\n$part · Counted in 5',
        ).single;
        expect(dance.labels.last, ('Beats per bar', '5'), reason: part);
        final (label, read) = dance.labels.first;
        // The app reads a file's labels in its own language and in English.
        final mapped = csvTargetForHeader(label, [l10n, english], const []);
        expect((mapped?.target, read), (target, value), reason: part);
        expect(dance.notes, isEmpty, reason: part);
      }
    });

    test('a printed count and a card say "not counted" in the app\'s language: '
        '$locale', () {
      final l10n = lookupAppLocalizations(locale);
      final labels = danceExportLabels(l10n);
      expect(labels.notCounted('8'), l10n.danceFigureNotCounted('8'));
      expect(labels.notCountedMark, l10n.danceEditorNotCounted);
    });

    test("the app's own labels are no part's name: $locale", () {
      final labels = danceExportLabels(lookupAppLocalizations(locale));
      for (final label in [labels.figures, labels.callingNotes]) {
        expect(
          readTextDocument(
            '# The Paper Lantern\n\n## $label\n- swing\n',
            danceLevel: 1,
          ).single.figureLines,
          ['swing'],
          reason: label,
        );
      }
    });

    test("a step's marks come back from a spreadsheet: $locale", () async {
      final l10n = lookupAppLocalizations(locale);
      final renderer = FigureRenderer(shippedTaxonomies.anyForm);
      for (final form in [DanceForm.contra, DanceForm.ecd]) {
        final step = form == DanceForm.ecd
            ? setStep(8)
            : testFigure(move: 'circle', params: const {'beats': 8});
        for (final figures in [
          [
            step.withStepMarks(uncounted: false, phraseLabel: 'A3'),
            step.withStepMarks(uncounted: true),
            step,
          ],
          // The one step of a dance with a heading.
          [
            headingLine('Part 2'),
            step.withStepMarks(uncounted: true, phraseLabel: 'A3'),
          ],
        ]) {
          final dance = Dance(
            id: 'd',
            title: 'The Paper Lantern',
            form: form,
            figures: figures,
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          );
          final cell = danceCardFigureLines(
            dance,
            DanceCardContent.build(
              dance,
              dialect: Dialect.canonical,
              authorNames: const [],
              formationLabel: '',
              statusLabel: '',
              renderer: renderer,
            ),
            renderer: renderer,
            labels: danceExportLabels(l10n),
          ).join('\n');
          final read = await readCsvRow(cell, form, csvValueVocabulary([l10n]));
          expect(
            [
              for (final figure in read)
                (figure.isUncounted, figure.phraseLabel, figure.beats),
            ],
            [
              for (final figure in figures)
                (figure.isUncounted, figure.phraseLabel, figure.beats),
            ],
            reason: cell,
          );
        }
      }
    });
  }
}
