import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/search/facet_labels.dart';
import 'package:compendium_app/src/widgets/program_status_labels.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/l10n_harness.dart';

/// Focused coverage that the Layer 3 Programs & Perform keys resolve through the
/// wired delegates and produce the expected English text — including the
/// app-side [ProgramStatus] label helper (ADR-001: core stays Flutter-free), an
/// ICU plural, and the two compound ICU messages that fold optional clauses via
/// `select` (the perform timing line and a figure's a11y label) so their shapes
/// can't silently drift. Guards against a key referenced in code but missing
/// from the ARB.
void main() {
  testWidgets('representative Programs & Perform keys render in English', (
    tester,
  ) async {
    late AppLocalizations l10n;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Builder(
          builder: (context) {
            l10n = AppLocalizations.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    // App-side ProgramStatus label helper (core stays Flutter-free).
    expect(programStatusLabel(l10n, ProgramStatus.draft), 'Draft');
    expect(programStatusLabel(l10n, ProgramStatus.finalized), 'Finalized');
    expect(programStatusLabel(l10n, ProgramStatus.performed), 'Performed');
    expect(danceStatusLabel(l10n, DanceStatus.draft), 'Draft');
    expect(danceStatusLabel(l10n, DanceStatus.variation), 'Variation');

    // ICU plural: singular vs. other.
    expect(l10n.performAlternatesCount(1), '1 alternate');
    expect(l10n.performAlternatesCount(3), '3 alternates');

    // Plain placeholder message.
    expect(l10n.performSlotPosition(2, 8), 'Slot 2 of 8');

    // moveCount is plural-aware (#669: hiding a column can bring it to 1).
    expect(
      l10n.programsMatrixSemanticLabel(2, 1),
      'Programming matrix: 2 dances by 1 move',
    );
    expect(
      l10n.programsMatrixSemanticLabel(1, 2),
      'Programming matrix: 1 dance by 2 moves',
    );

    // Unpluralised matrix "used in" label: stays "dances" even at total == 1
    // (byte-identical to the pre-l10n code — regression guard against the
    // earlier ICU plural that rendered "1 of 1 dance").
    expect(
      l10n.programsMatrixMoveUsedInSemantic('partner swing', 1, 1),
      'Move: partner swing, used in 1 of 1 dances',
    );
    expect(
      l10n.programsMatrixMoveUsedInSemantic('balance', 2, 4),
      'Move: balance, used in 2 of 4 dances',
    );

    // Compound perform timing line: optional split timing / walkthrough / over /
    // paused clauses fold in via ICU select, with a nested planned-minute plural.
    expect(
      l10n.performTimingSemantic(
        '12:34',
        '3:05',
        'no',
        0,
        0,
        0,
        'no',
        'no',
        'no',
        'no',
        '0:00',
        'on',
        '0:00',
      ),
      'Program time 12:34, slot time 3:05',
    );
    expect(
      l10n.performTimingSemantic(
        '1:00',
        '0:30',
        'yes',
        1,
        0,
        1,
        'no',
        'no',
        'no',
        'no',
        '0:00',
        'on',
        '0:00',
      ),
      'Program time 1:00, slot time 0:30, planned 1 minute: 0 walkthrough '
      'and 1 dance',
    );
    expect(
      l10n.performTimingSemantic(
        '12:34',
        '9:00',
        'yes',
        8,
        3,
        5,
        'yes',
        'yes',
        'yes',
        'no',
        '0:00',
        'on',
        '0:00',
      ),
      'Program time 12:34, slot time 9:00, planned 8 minutes: 3 walkthrough '
      'and 5 dance, walkthrough complete, over planned, paused',
    );
    // Manual walkthrough-end mark: each direction folds in its own clause.
    String marked(String direction, String delta) => l10n.performTimingSemantic(
      '5:00',
      '4:10',
      'yes',
      8,
      3,
      5,
      'yes',
      'no',
      'no',
      'yes',
      '4:10',
      direction,
      delta,
    );
    expect(
      marked('over', '1:10'),
      'Program time 5:00, slot time 4:10, planned 8 minutes: 3 walkthrough '
      'and 5 dance, walkthrough ended at 4:10, 1:10 over plan, walkthrough '
      'complete',
    );
    expect(marked('under', '0:50'), contains('0:50 under plan'));
    expect(
      marked('on', '0:00'),
      contains('walkthrough ended at 4:10, on plan'),
    );
    expect(
      l10n.performWalkthroughActual('4:10', 'over', '1:10'),
      'walkthrough 4:10 (+1:10)',
    );
    expect(
      l10n.performWalkthroughActual('2:00', 'under', '1:00'),
      'walkthrough 2:00 (−1:00)',
    );
    expect(
      l10n.performWalkthroughActual('3:00', 'on', '0:00'),
      'walkthrough 3:00 (on plan)',
    );

    // Compound figure a11y label: import-gap text, the count (in beats, or
    // bars for an English dance, as the row shows it) and note flow through
    // placeholders (the import-gap message itself stays owned by a later
    // layer) while progression is localised inline.
    expect(
      l10n.performFigureSemantic(
        'partners swing',
        'no',
        '',
        'no',
        l10n.danceFigureBeats(16),
        'no',
        '',
      ),
      'partners swing, 16 beats',
    );
    expect(
      l10n.performFigureSemantic(
        'balance',
        'no',
        '',
        'yes',
        l10n.danceFigureBars('4', 8, 4),
        'yes',
        'clap',
      ),
      'balance, progression, 4 bars, note: clap',
    );
    expect(
      l10n.performFigureSemantic(
        'x',
        'yes',
        'Custom figure',
        'no',
        l10n.danceFigureBeats(4),
        'no',
        '',
      ),
      'x, Custom figure, 4 beats',
    );
  });

  // Decision sheet question 69: French counts bars as singular below 2
  // ("1½ mesure"), from the whole bars, which English does not use.
  test('French bar counts are singular below 2, and English as before', () {
    final fr = lookupAppLocalizations(const Locale('fr'));
    final en = lookupAppLocalizations(const Locale('en'));
    String frBars(String text, int half) =>
        fr.danceFigureBars(text, half, half ~/ 2);
    String enBars(String text, int half) =>
        en.danceFigureBars(text, half, half ~/ 2);
    expect(frBars('½', 1), '½ mesure');
    expect(frBars('1', 2), '1 mesure');
    expect(frBars('1½', 3), '1½ mesure');
    expect(frBars('2', 4), '2 mesures');
    expect(frBars('2½', 5), '2½ mesures');
    expect(enBars('½', 1), '½ bar');
    expect(enBars('1', 2), '1 bar');
    expect(enBars('1½', 3), '1½ bars');
    expect(
      fr.danceEditorBarTotal('8', '1½', 3, 1),
      'Total\u00a0: 8 / 1½ mesure',
    );
    expect(
      fr.danceEditorBarTotal('8', '32', 64, 32),
      'Total\u00a0: 8 / 32 mesures',
    );
    expect(en.danceEditorBarTotal('8', '1½', 3, 1), 'Total: 8 / 1½ bars');
  });
}
