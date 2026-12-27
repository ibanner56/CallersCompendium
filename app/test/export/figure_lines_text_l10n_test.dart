import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/csv_import_mapping.dart';
import 'package:compendium_app/src/export/export_labels_l10n.dart';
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
