import 'package:compendium_app/src/widgets/program_matrix_table.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/l10n_harness.dart';

/// The matrix's vertical scroll (#3152 F-18): the legend scrolls away first,
/// then the matrix, and in the wide view the pinned dance column stays level
/// with the cells however the body is scrolled or resized.
void main() {
  final now = DateTime.utc(2026, 7, 13);

  final matrix = buildProgramMatrix([
    for (var i = 0; i < 12; i++)
      Dance(
        id: 'd$i',
        title: 'Dance $i',
        figures: [
          testFigure(move: 'swing', params: {'beats': 16}),
          testFigure(move: 'balance', params: {'beats': 16}),
        ],
        createdAt: now,
        updatedAt: now,
      ),
  ]);

  Future<void> pump(WidgetTester tester, Size size) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: ProgramMatrixTable(
            matrix: matrix,
            taxonomy: contraTaxonomy,
            dialect: Dialect.canonical,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The pinned row header of [title], and the row of cells beside it.
  (Rect, Rect) rowOf(WidgetTester tester, String title) {
    final header = find.byWidgetPredicate(
      (w) =>
          w is Semantics &&
          (w.properties.label?.startsWith('$title,') ?? false) &&
          (w.properties.label?.contains('formation') ?? false),
    );
    final cell = find.byWidgetPredicate(
      (w) =>
          w is Semantics &&
          (w.properties.label?.startsWith('$title, partner swing') ?? false),
    );
    return (tester.getRect(header), tester.getRect(cell));
  }

  final legend = find.text('Introduced here');
  final body = find.byKey(const ValueKey('program-matrix-body-h-scroll'));

  testWidgets('a drag on the matrix scrolls the legend away first', (
    tester,
  ) async {
    await pump(tester, const Size(1000, 500));
    final legendTop = tester.getRect(legend).top;
    final (_, cellBefore) = rowOf(tester, 'Dance 0');
    // Less than the legend's height: the legend moves, the rows move with
    // it, and the body itself has not scrolled.
    await tester.drag(body, const Offset(0, -20));
    await tester.pumpAndSettle();
    expect(tester.getRect(legend).top, legendTop - 20);
    final (headerAfter, cellAfter) = rowOf(tester, 'Dance 0');
    expect(cellAfter.top, cellBefore.top - 20);
    expect(headerAfter.top, cellAfter.top);
  });

  testWidgets('the pinned dance column follows the body to its end', (
    tester,
  ) async {
    await pump(tester, const Size(1000, 500));
    for (var i = 0; i < 20; i++) {
      await tester.drag(body, const Offset(0, -200));
      await tester.pumpAndSettle();
    }
    expect(legend.hitTestable(), findsNothing, reason: 'scrolled away');
    final (header, cell) = rowOf(tester, 'Dance 11');
    expect(header.top, cell.top);
    expect(header.bottom, cell.bottom);
  });

  testWidgets('and stays level when the window grows while at the end', (
    tester,
  ) async {
    await pump(tester, const Size(1000, 500));
    for (var i = 0; i < 20; i++) {
      await tester.drag(body, const Offset(0, -200));
      await tester.pumpAndSettle();
    }
    // Taller, but still too short for every row: the scroll position at
    // the end moves back with the end.
    await tester.binding.setSurfaceSize(const Size(1000, 560));
    await tester.pumpAndSettle();
    final (header, cell) = rowOf(tester, 'Dance 11');
    expect(header.top, cell.top);
    expect(header.bottom, cell.bottom);
  });
}
