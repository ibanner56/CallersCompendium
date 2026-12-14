import 'dart:ui' show Locale;

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/export/calling_card_layout.dart';
import 'package:compendium_app/src/export/calling_card_pdf.dart';
import 'package:compendium_app/src/export/dances_csv.dart';
import 'package:compendium_app/src/export/program_pdf.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

import '../support/pdf_probe.dart';

/// ADR-010 §4.7 in the exports: a figure a contra dance borrows from English
/// country dance is named and worded by the English dialect, with the contra
/// dialect's role terms. Each would read "herons set" and "mad robin" if it
/// took the contra dialect alone.
final _now = DateTime.utc(2026, 1, 1);

final _dialects = DialectsByForm({
  DanceForm.contra: Dialect(
    name: 'Contra words',
    roles: const {'role1': RoleTerm('heron'), 'role2': RoleTerm('egret')},
  ),
  DanceForm.ecd: Dialect(
    name: 'English words',
    roles: const {'role1': RoleTerm('gent'), 'role2': RoleTerm('lady')},
    moves: const {'ecd_mad_robin': 'crazy robin'},
    moveWordings: const {'ecd_set': '{who} set prettily'},
  ),
});

final _dance = Dance(
  id: 'd1',
  title: 'Borrowed Robin',
  figures: [
    Figure(
      move: 'ecd_set',
      params: {
        'who': ['role1s'],
        'beats': 4,
      },
    ),
    Figure(move: 'ecd_mad_robin', params: {'beats': 8}),
  ],
  status: DanceStatus.active,
  createdAt: _now,
  updatedAt: _now,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final renderer = FigureRenderer(shippedTaxonomies.anyForm);
  final theme = pw.ThemeData.base();

  void expectBorrowedWording(String text) {
    expect(text, contains('herons set prettily'));
    expect(text, contains('crazy robin'));
  }

  test('the dances CSV', () {
    expectBorrowedWording(
      buildDancesCsv(
        [_dance],
        l10n: lookupAppLocalizations(const Locale('en')),
        dialects: _dialects,
        renderer: renderer,
      ),
    );
  });

  test('calling cards', () async {
    expectBorrowedWording(
      pdfText(
        await buildCallingCardsPdf(
          [
            CallingCardEntry(
              dance: _dance,
              labels: (
                authorNames: const [],
                interpreterNames: const [],
                formationLabel: '',
                levelLabel: '',
                statusLabel: '',
                sourceLines: const [],
              ),
            ),
          ],
          layout: CallingCardLayout.parse(kDefaultCallingCardLayout),
          size: kDefaultCallingCardSize,
          dialects: _dialects,
          fields: DanceShareField.allExceptTunes,
          theme: theme,
        ),
      ),
    );
  });

  for (final withCards in [false, true]) {
    test('the program PDF\'s figures appendix '
        '(${withCards ? 'full cards' : 'figures only'})', () async {
      expectBorrowedWording(
        pdfText(
          await buildProgramPdf(
            Program(
              id: 'p1',
              title: 'Friday Dance',
              slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
              createdAt: _now,
              updatedAt: _now,
            ),
            titleFor: (_) => _dance.title,
            appendDances: [(dance: _dance, isAlternate: false)],
            danceLabels: const DanceExportLabels(),
            dialects: _dialects,
            cardLabelsFor: withCards
                ? (_) => (
                    authorNames: const <String>[],
                    interpreterNames: const <String>[],
                    formationLabel: '',
                    levelLabel: '',
                    statusLabel: '',
                    sourceLines: const <String>[],
                  )
                : null,
            theme: theme,
          ),
        ),
      );
    });
  }
}
