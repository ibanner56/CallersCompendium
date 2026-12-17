import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/programs_list_screen.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/widgets/program_list_tile.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/l10n_harness.dart';
import 'support/real_fonts.dart';
import 'support/test_repositories.dart';

/// #3089: at the largest text size the week strip grows, and wraps to two
/// rows when seven cells don't fit (as in a 320 dp iPad pane). The Programs
/// list must stay usable beside it in a short window (a phone in landscape,
/// where the strip is one taller row) and in a narrow iPad split pane.
void main() {
  final created = DateTime.utc(2026, 1, 1);

  // Landscape iPhone, and a 320 dp iPad split pane (a portrait iPad tall).
  const sizes = {
    'phone landscape 844x390': (Size(844, 390), false),
    'iPad split pane 320x1024': (Size(320, 1024), true),
  };

  for (final entry in sizes.entries) {
    final (size, wraps) = entry.value;
    testWidgets('${entry.key} at 3.12x: no overflow, list scrolls, a program '
        'row is reachable', (tester) async {
      await loadBundledFonts(tester);
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repos = openTestRepositories();
      for (var i = 0; i < 12; i++) {
        await repos.programs.create(
          Program(
            id: 'p$i',
            title: 'Program $i',
            status: ProgramStatus.draft,
            slots: const [],
            createdAt: created,
            updatedAt: created,
          ),
        );
      }
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(3.12)),
            child: RepositoriesScope(repositories: repos, child: child!),
          ),
          home: const ProgramsListScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // One row (a Row) when seven badges fit, two rows (a Column) when not.
      expect(
        tester.widget(find.byKey(const ValueKey('weekday-header-strip'))),
        wraps ? isA<Column>() : isA<Row>(),
      );

      final window = Rect.fromLTWH(0, 0, size.width, size.height);
      final tiles = find.byType(ProgramListTile);
      expect(tiles, findsWidgets, reason: 'a program row is built');
      // A row's top is on screen, so it can be seen and tapped. (A full row
      // never fits a landscape phone at this size, with or without the
      // wrapped strip: rows are 253 dp tall there, the viewport 137 dp.)
      final top = tester.getRect(tiles.first).top;
      expect(
        top,
        lessThan(window.bottom - 48),
        reason: 'the first row starts at $top, below the usable window',
      );

      // The list scrolls: dragging moves the first row.
      final scrollable = find
          .descendant(
            of: find.byType(ProgramsListScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      final before = tester.getTopLeft(tiles.first).dy;
      await tester.drag(scrollable, const Offset(0, -150));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getTopLeft(tiles.first).dy, lessThan(before));
    });
  }
}
