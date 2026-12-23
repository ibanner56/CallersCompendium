import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/import_error_labels.dart';
import 'package:compendium_app/src/data/import_io.dart';
import 'package:compendium_app/src/data/import_target_facts.dart';
import 'package:compendium_app/src/widgets/provenance_labels.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Source names stand inside sentences, so each must read right there: no
/// capital mid-sentence in English, and the case each preposition takes in
/// German ("aus" and "via" differ).
void main() {
  test('import headings read as sentences', () {
    String heading(String locale, ImportSourceKind kind) {
      final l10n = lookupAppLocalizations(Locale(locale));
      final source = importSourceLabel(l10n, kind);
      // As the import screen has it: a file is "Import from", the rest
      // "Import dances from".
      return switch (kind) {
        ImportSourceKind.csv ||
        ImportSourceKind.textDocument => l10n.importReviewFromSource(source),
        _ => l10n.importReviewDancesFromSource(source),
      };
    }

    expect(
      heading('en', ImportSourceKind.csv),
      'Import from your own spreadsheet (CSV).',
    );
    expect(
      heading('en', ImportSourceKind.textDocument),
      'Import from your own text or Markdown file.',
    );
    expect(
      heading('en', ImportSourceKind.publishedCollection),
      'Import dances from a published collection.',
    );
    expect(
      heading('de', ImportSourceKind.publishedCollection),
      'Tänze aus einer veröffentlichten Sammlung importieren.',
    );
  });

  test('a provenance reads right after "From" and after "via"', () {
    (String, String) lines(String locale, ProvenanceSource source) {
      final l10n = lookupAppLocalizations(Locale(locale));
      return (
        l10n.importReviewMetadataSource(provenanceFromLabel(l10n, source)),
        l10n.danceProvenanceVia(provenanceViaLabel(l10n, source)),
      );
    }

    expect(lines('en', ProvenanceSource.publishedCollection), (
      'From a published collection',
      'via a published collection',
    ));
    expect(lines('de', ProvenanceSource.publishedCollection), (
      'Aus einer veröffentlichten Sammlung',
      'via eine veröffentlichte Sammlung',
    ));
    expect(lines('en', ProvenanceSource.manual), (
      'From manual entry',
      'via manual entry',
    ));
    expect(lines('de', ProvenanceSource.manual), (
      'Aus manueller Eingabe',
      'via manuelle Eingabe',
    ));
    expect(lines('fr', ProvenanceSource.publishedCollection), (
      'Depuis une collection publiée',
      'via une collection publiée',
    ));
    expect(lines('fr', ProvenanceSource.manual), (
      'Depuis une saisie manuelle',
      'via une saisie manuelle',
    ));
  });

  test('details of an import target take the case after "From"', () {
    expect(
      importTargetDetails(
        lookupAppLocalizations(const Locale('de')),
        const ImportTargetFacts(
          authorNames: [],
          figureCount: null,
          source: ProvenanceSource.publishedCollection,
        ),
      ),
      'Aus einer veröffentlichten Sammlung',
    );
  });

  test('pay examples use the decimal separator of the language', () {
    for (final (locale, separator) in [
      ('en', '.'),
      ('ja', '.'),
      ('da', ','),
      ('de', ','),
      ('fr', ','),
      ('nl', ','),
    ]) {
      final l10n = lookupAppLocalizations(Locale(locale));
      expect(l10n.programsPayHint, contains('250${separator}00'));
      expect(l10n.programsPayInvalid, contains('250${separator}50'));
    }
  });
}
