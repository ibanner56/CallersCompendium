// The scannable row of #3095: a title line, one line of plain details and one
// line of chips you act on. These tests measure the laid-out tile with the
// bundled fonts, because what they guard is geometry.
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:compendium_app/src/models/dance_list_entry.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/widgets/dance_list_tile.dart';

import '../support/l10n_harness.dart';
import '../support/real_fonts.dart';
import '../support/screen_size.dart';

final _at = DateTime.utc(2026, 1, 1);

/// The issue's stress fixture, as the Collection builds its entry.
DanceListEntry stressEntry({String id = 'stress', bool unreadable = false}) =>
    DanceListEntry(
      dance: Dance(
        id: id,
        title: 'Harbour Lights',
        form: DanceForm.contra,
        formation: const Formation(FormationShape.dupleImproper),
        status: DanceStatus.draft,
        difficultyLevelId: DifficultyLevel.intermediateId,
        mixedLevel: true,
        mixer: true,
        rating: 5,
        figuresSource: unreadable ? const UnreadableFigures('[{') : null,
        createdAt: _at,
        updatedAt: _at,
      ),
      authorNames: const ['Ann Author'],
      tagNames: const ['Workshop', 'Gentle', 'Waltz-friendly'],
      tags: const [
        (id: 't-workshop', name: 'Workshop', color: null),
        (id: 't-gentle', name: 'Gentle', color: null),
        (id: 't-waltz', name: 'Waltz-friendly', color: null),
      ],
      listCustomFields: const [(label: 'Tempo', value: '116')],
      callCounts: const DanceCallCounts(all: 12, performed: 12),
    );

Future<void> _pumpTile(
  WidgetTester tester,
  DanceListEntry entry, {
  double width = 1024,
}) async {
  await loadBundledFonts(tester);
  await setScreenSize(tester, Size(width, 768));
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: Scaffold(
        body: ListView(
          children: [
            DanceListTile(entry: entry, onTap: () {}, onTagTap: (_) {}),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the stress row is shorter than before at 1024dp', (
    tester,
  ) async {
    await _pumpTile(tester, stressEntry());
    // 146dp on main 8a10a8f0a, measured with the bundled fonts: every value a
    // chip in one wrapping run, two runs of chips at this width.
    expect(tester.getSize(find.byType(DanceListTile)).height, lessThan(146));
  });

  testWidgets('the details you only read are one line of plain text', (
    tester,
  ) async {
    await _pumpTile(tester, stressEntry());
    expect(
      find.text(
        'Ann Author · Improper · Intermediate · Mixed level · Mixer · ★ 5',
      ),
      findsOneWidget,
    );
    for (final label in ['Improper', 'Intermediate', 'Mixed level', 'Mixer']) {
      expect(
        find.ancestor(of: find.text(label), matching: find.byType(Chip)),
        findsNothing,
        reason: '$label is read, not acted on: it is no chip',
      );
    }
  });

  testWidgets('the status and warning chips sit on the title line', (
    tester,
  ) async {
    await _pumpTile(tester, stressEntry(unreadable: true));
    final title = tester.getRect(find.text('Harbour Lights'));
    for (final label in ['Draft', "Can't be read"]) {
      final chip = tester.getRect(
        find.ancestor(of: find.text(label), matching: find.byType(Chip)),
      );
      expect(
        chip.top < title.bottom && chip.bottom > title.top,
        isTrue,
        reason: '$label chip $chip should share the title line $title',
      );
    }
  });

  testWidgets('at 1024dp the chips you act on share one line', (tester) async {
    await _pumpTile(tester, stressEntry());
    final tops = {
      for (final label in [
        '×12',
        'Workshop',
        'Gentle',
        'Waltz-friendly',
        'Tempo: 116',
      ])
        tester
            .getRect(
              find.ancestor(of: find.text(label), matching: find.byType(Chip)),
            )
            .top,
    };
    expect(tops, hasLength(1));
  });
}
