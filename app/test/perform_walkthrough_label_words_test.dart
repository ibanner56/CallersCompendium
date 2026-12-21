// #3165: the Perform card's "Show walkthrough" label must never break inside a
// word at large text.
//
// The detector below works on the laid-out paragraph, not on pixel widths: for
// every space-separated word it asks the painter for the selection boxes of
// that word's characters and flags the word when those boxes sit on more than
// one line. It never compares a width to a threshold, so it does not depend on
// which font's metrics the host has. The detector's own checks use flutter_test's
// Ahem font (every glyph a fixed square, the same on every host); the card
// cases load the app's bundled font files, so their widths are real ones
// (Ahem doubles some overflows) and come from files in the repo, not the host.
// Both directions of the detector are checked in the first group.
import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/screens/perform_card.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/theme/color_schemes.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/l10n_harness.dart';
import 'support/real_fonts.dart';

/// The words of [paragraph]'s text that the painter splits across lines.
///
/// A word is a maximal run of non-space characters. It is split when its
/// character boxes do not all share one line, told apart by their vertical
/// centres: boxes on one line have the same centre (a line box is as tall as
/// the line), boxes on two lines differ by at least a line's height.
List<String> splitWords(RenderParagraph paragraph) {
  final text = paragraph.text.toPlainText();
  final split = <String>[];
  for (final match in RegExp(r'\S+').allMatches(text)) {
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: match.start, extentOffset: match.end),
    );
    expect(boxes, isNotEmpty, reason: 'no boxes for "${match.group(0)}"');
    final centres = {for (final b in boxes) b.toRect().center.dy.round()};
    if (centres.length > 1) split.add(match.group(0)!);
  }
  return split;
}

/// How many lines [paragraph] is laid out on, counted from its character boxes.
int lineCount(RenderParagraph paragraph) {
  final length = paragraph.text.toPlainText().length;
  final boxes = paragraph.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: length),
  );
  return {for (final b in boxes) b.toRect().center.dy.round()}.length;
}

Future<RenderParagraph> pumpPlainText(
  WidgetTester tester,
  String text,
  double width,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          child: Text(text, style: const TextStyle(fontSize: 10)),
        ),
      ),
    ),
  );
  return tester.renderObject<RenderParagraph>(find.text(text));
}

final _now = DateTime.utc(2026, 1, 1);

Dance _noFiguresDance() => Dance(
  id: 'd1',
  title: 'Test Dance',
  form: DanceForm.contra,
  formation: const Formation(FormationShape.becketCw),
  figures: const [],
  walkthrough: 'Slow circle left',
  createdAt: _now,
  updatedAt: _now,
);

void main() {
  group('detector', () {
    testWidgets('flags a long word in a box too narrow for it', (tester) async {
      // Ahem draws 10 px per character at size 10: 16 characters need 160 px.
      final paragraph = await pumpPlainText(
        tester,
        'Walkthrough_unbroken',
        100,
      );
      expect(lineCount(paragraph), greaterThan(1));
      expect(splitWords(paragraph), ['Walkthrough_unbroken']);
    });

    testWidgets('passes a label that wraps only at its spaces', (tester) async {
      final paragraph = await pumpPlainText(tester, 'Show walkthrough', 120);
      // Two lines, so the control is not a single-line label that passes
      // trivially: the break is at the space.
      expect(lineCount(paragraph), 2);
      expect(splitWords(paragraph), isEmpty);
    });

    testWidgets('passes a label that fits on one line', (tester) async {
      final paragraph = await pumpPlainText(tester, 'Show walkthrough', 400);
      expect(lineCount(paragraph), 1);
      expect(splitWords(paragraph), isEmpty);
    });
  });

  group('Show walkthrough label', () {
    // The maintainer's known limit (#3165, Decision section, 2026-12-21:
    // "accept the walkthrough break as a known limit"): at these English
    // sizes "walkthrough" at the OS body size is wider than the label, so it
    // wraps mid-word and the label stays at the OS body size. The list is
    // exact: a case that starts to fit (a font change, say) fails below and
    // must be removed from it. Nothing else is excused.
    final knownLimit = <(double width, double scale)>{
      (360, 2.35),
      (360, 2.76),
      (360, 3.12),
      (390, 2.76),
      (390, 3.12),
    };
    const sizes = <Size>[Size(360, 780), Size(390, 844)];
    const locales = <(Locale, String)>[
      (Locale('en'), 'Show walkthrough'),
      (Locale('fr'), 'Afficher le déroulé'),
      (Locale('de'), 'Ablauf anzeigen'),
    ];
    const scales = <double>[1.0, 2.0, 2.35, 2.76, 3.12];

    for (final bold in [false, true]) {
      for (final size in sizes) {
        for (final (locale, label) in locales) {
          for (final autoSize in [true, false]) {
            for (final scale in scales) {
              // Bold text is a second setting, checked where no limit applies.
              if (bold && scale > 2.0) continue;
              testWidgets(
                '${locale.languageCode} ${size.width.toInt()}x${size.height.toInt()} '
                '${bold ? 'bold ' : ''}autoSize=$autoSize text ${scale}x: ${knownLimit.contains((size.width, scale)) && locale.languageCode == 'en' ? 'known limit' : 'no word is split'}',
                (tester) async {
                  await loadBundledFonts(tester);
                  await tester.binding.setSurfaceSize(size);
                  addTearDown(() => tester.binding.setSurfaceSize(null));
                  await tester.pumpWidget(
                    MaterialApp(
                      locale: locale,
                      localizationsDelegates: testLocalizationsDelegates,
                      supportedLocales: testSupportedLocales,
                      theme: AppTheme.fromScheme(AppColorSchemes.light),
                      builder: (context, child) => MediaQuery(
                        data: MediaQuery.of(context).copyWith(
                          textScaler: TextScaler.linear(scale),
                          boldText: bold,
                        ),
                        child: child!,
                      ),
                      home: Scaffold(
                        body: PerformCard(
                          dance: _noFiguresDance(),
                          renderer: FigureRenderer(contraTaxonomy),
                          dialect: Dialect.larksRobins,
                          textScale: 1,
                          autoSize: autoSize,
                          // What program Perform passes in a middle slot.
                          edgeInset: kPerformEdgeZoneWidth,
                          onShowWalkthrough: () {},
                        ),
                      ),
                    ),
                  );
                  await tester.pumpAndSettle();
                  final button = find.byKey(
                    const ValueKey('perform-card-show-walkthrough'),
                  );
                  final labelFinder = find.descendant(
                    of: button,
                    matching: find.text(label),
                  );
                  expect(labelFinder, findsOneWidget);
                  final paragraph = tester.renderObject<RenderParagraph>(
                    labelFinder,
                  );
                  final where =
                      'label "$label" (button ${tester.getRect(button)}, '
                      'label ${tester.getRect(labelFinder)})';
                  final split = splitWords(paragraph);
                  final bodySize = Theme.of(
                    tester.element(labelFinder),
                  ).textTheme.bodyLarge!.fontSize!;
                  // Never below the OS body size, whatever the cap does.
                  expect(
                    paragraph.textScaler.scale(18),
                    greaterThanOrEqualTo(bodySize * scale - 0.01),
                    reason: 'below the OS body size. $where',
                  );
                  if (locale.languageCode == 'en' &&
                      knownLimit.contains((size.width, scale))) {
                    final body = Theme.of(
                      tester.element(labelFinder),
                    ).textTheme.bodyLarge!.fontSize!;
                    expect(
                      split,
                      ['walkthrough'],
                      reason:
                          'now fits: remove this case from knownLimit. $where',
                    );
                    expect(
                      paragraph.textScaler.scale(18),
                      closeTo(body * scale, 0.01),
                      reason: 'the limit holds at the OS body size. $where',
                    );
                  } else {
                    expect(split, isEmpty, reason: where);
                  }
                  // The label stays inside its button: it cannot overflow it.
                  final buttonRect = tester.getRect(button);
                  final labelRect = tester.getRect(labelFinder);
                  expect(labelRect.left, greaterThanOrEqualTo(buttonRect.left));
                  expect(labelRect.right, lessThanOrEqualTo(buttonRect.right));
                  expect(labelRect.top, greaterThanOrEqualTo(buttonRect.top));
                  expect(
                    labelRect.bottom,
                    lessThanOrEqualTo(buttonRect.bottom),
                  );
                  expect(tester.takeException(), isNull);
                },
              );
            }
          }
        }
      }
    }
  });
}
