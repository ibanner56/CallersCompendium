import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/export/export_labels_l10n.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/figure_lines.dart';

/// A free-form square's figures have no phrase labels, so the text import knows
/// them by the label above them, in whichever language the app wrote it
/// (ADR-014).
void main() {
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
  }
}
