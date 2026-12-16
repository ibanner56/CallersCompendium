import 'package:compendium_app/src/widgets/program_matrix_table.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';

import '../support/l10n_harness.dart';
import '../support/real_fonts.dart';

/// The wide matrix at 1× and 2× text (WCAG 1.4.4 Resize Text, 1.4.10
/// Reflow): rows and the header strip grow with the text, the hide-column
/// button never covers a move name, and a clipped title or move name can be
/// read in full with a long-press.
void main() {
  final now = DateTime.utc(2026, 7, 13);

  Dance dance(String id, String title, List<Figure> figures) => Dance(
    id: id,
    title: title,
    figures: figures,
    createdAt: now,
    updatedAt: now,
    formation: const Formation(FormationShape.dupleImproper),
  );

  Future<void> pump(
    WidgetTester tester, {
    required double textScale,
    required String title,
    TextScaler? scaler,
  }) async {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.binding.setSurfaceSize(const Size(1400, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => scaler == null
            ? child!
            : MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: scaler),
                child: child!,
              ),
        home: Scaffold(
          body: ProgramMatrixTable(
            matrix: buildProgramMatrix([
              dance('d1', title, [
                testFigure(move: 'swing', params: {'beats': 16}),
                testFigure(move: 'balance', params: {'beats': 16}),
              ]),
            ]),
            taxonomy: contraTaxonomy,
            dialect: Dialect.canonical,
            onHideColumn: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Size heightOfBoxAround(WidgetTester tester, Finder text) => tester.getSize(
    find
        .ancestor(of: text, matching: find.byType(Container))
        .evaluate()
        .map((e) => find.byWidget(e.widget))
        .first,
  );

  for (final scale in [1.0, 2.0]) {
    for (final width in [360.0, 1400.0]) {
      testWidgets('phrase cue and full labels fit at $width and ${scale}x', (
        tester,
      ) async {
        await loadBundledFonts(tester);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.binding.setSurfaceSize(Size(width, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        const title = 'The Extremely Long Dance Title';
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: Scaffold(
              body: ProgramMatrixTable(
                matrix: buildProgramMatrix(
                  [
                    dance('d1', title, [
                      for (var i = 0; i < 4; i++)
                        testFigure(move: 'balance', params: {'beats': 16}),
                    ]).copyWith(
                      formation: const Formation(FormationShape.becketCw),
                    ),
                    dance('d2', 'B', [
                      testFigure(move: 'balance', params: {'beats': 16}),
                    ]),
                  ],
                  sections: [2, 2],
                ),
                taxonomy: contraTaxonomy,
                dialect: Dialect.canonical,
                showPhrases: true,
                altRowIndices: const {0},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final cell = find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              (w.properties.label?.startsWith(title) ?? false) &&
              (w.properties.label?.endsWith('phrase(s): A1, A2, B1, B2') ??
                  false),
        );
        expect(cell, findsOneWidget);
        final label = find.descendant(
          of: cell,
          matching: find.text('A1, A2, B1, B2'),
        );
        final icon = find.descendant(
          of: cell,
          matching: find.byIcon(Icons.report),
        );
        expect(label, findsOneWidget);
        expect(icon, findsOneWidget);
        final bounds = tester.getRect(cell);
        final labelBounds = tester.getRect(label);
        final iconBounds = tester.getRect(icon);
        expect(bounds.contains(labelBounds.topLeft), isTrue);
        expect(bounds.contains(labelBounds.bottomRight), isTrue);
        expect(bounds.contains(iconBounds.topLeft), isTrue);
        expect(bounds.contains(iconBounds.bottomRight), isTrue);
        expect(iconBounds.overlaps(labelBounds), isFalse);
        expect(labelBounds.left, greaterThanOrEqualTo(0));
        expect(labelBounds.right, lessThanOrEqualTo(width));
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(of: label, matching: find.byType(RichText)),
        );
        expect(paragraph.didExceedMaxLines, isFalse);
        expect(paragraph.text.toPlainText(), 'A1, A2, B1, B2');
        if (width > 600) {
          final row = find.byWidgetPredicate(
            (w) =>
                w is Semantics &&
                (w.properties.label?.startsWith('Alternate dance: $title') ??
                    false),
          );
          expect(row, findsOneWidget);
          expect(tester.getRect(row).top, bounds.top);
          expect(tester.getRect(row).bottom, bounds.bottom);
          final formation = find.byWidgetPredicate(
            (w) =>
                w is Semantics &&
                w.properties.label == '$title, formation: Becket (CW)',
          );
          expect(tester.getRect(formation).top, bounds.top);
          expect(tester.getRect(formation).bottom, bounds.bottom);
        } else {
          expect(
            find.descendant(of: cell, matching: find.byIcon(Icons.alt_route)),
            findsOneWidget,
          );
          expect(
            find.descendant(of: cell, matching: find.text('Becket (CW)')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: cell, matching: find.text('2nd')),
            findsOneWidget,
          );
        }
      });
    }

    testWidgets('rows and the header strip grow with the text at ${scale}x', (
      tester,
    ) async {
      await pump(tester, textScale: scale, title: 'Butterfly');
      expect(
        heightOfBoxAround(tester, find.text('Butterfly')).height,
        2 * ProgramMatrixTable.rowLineHeight * scale +
            ProgramMatrixTable.rowVerticalPadding,
      );
      // 48dp for the hide button, three scaled lines, and padding.
      expect(
        heightOfBoxAround(tester, find.text('partner swing')).height,
        kMinInteractiveDimension +
            ProgramMatrixTable.headerLineHeight *
                ProgramMatrixTable.headerMaxLines *
                scale +
            16,
      );
    });

    testWidgets(
      'the hide-column button does not cover a three-line move name at ${scale}x',
      (tester) async {
        await pump(tester, textScale: scale, title: 'Butterfly');
        final eye = tester.getRect(
          find.byKey(const ValueKey('program-matrix-hide-column-0')),
        );
        final label = tester.getRect(find.text('partner swing'));
        expect(
          eye.overlaps(label),
          isFalse,
          reason: 'eye $eye must sit clear of the label $label',
        );
      },
    );
  }

  testWidgets('a clipped dance title is shown in full on long-press', (
    tester,
  ) async {
    const title = 'The Extremely Long Dance Title';
    await pump(tester, textScale: 2.0, title: title);
    expect(find.byType(AlertDialog), findsNothing);
    await tester.longPress(find.textContaining('The Extremely'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(title, findRichText: true),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a clipped move name is shown in full on long-press', (
    tester,
  ) async {
    await pump(tester, textScale: 2.0, title: 'A');
    await tester.longPress(find.textContaining('partner'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('partner swing', findRichText: true),
      ),
      findsOneWidget,
    );
  });

  testWidgets('text that fits claims no long-press', (tester) async {
    await pump(tester, textScale: 1.0, title: 'A');
    await tester.longPress(find.text('A'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('a nonlinear text scaler still leaves room for two title lines', (
    tester,
  ) async {
    // Android 14+ scales a small font more than a large one. Scaling the 48dp
    // box as if it were a font would give 67dp here, less than two scaled
    // 20dp lines (80dp) and the padding.
    const scaler = _NonlinearScaler();
    await pump(tester, textScale: 1.0, title: 'Butterfly', scaler: scaler);
    final height = heightOfBoxAround(tester, find.text('Butterfly')).height;
    expect(height, greaterThanOrEqualTo(2 * scaler.scale(20) + 8));
    expect(height, greaterThan(scaler.scale(48)));
  });
}

/// 2× for small sizes, 1.4× once the size is large, like Android 14's curve.
class _NonlinearScaler extends TextScaler {
  const _NonlinearScaler();

  @override
  double scale(double fontSize) => fontSize * (fontSize >= 40 ? 1.4 : 2.0);

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => 2.0;

  @override
  TextScaler clamp({
    double minScaleFactor = 0,
    double maxScaleFactor = double.infinity,
  }) => this;

  @override
  bool operator ==(Object other) => other is _NonlinearScaler;

  @override
  int get hashCode => 7;
}
