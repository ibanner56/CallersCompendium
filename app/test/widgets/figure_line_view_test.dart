import 'package:compendium_app/src/data/capitalize_figures_scope.dart';
import 'package:compendium_app/src/screens/perform_card.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/theme/color_schemes.dart';
import 'package:compendium_app/src/theme/wcag.dart';
import 'package:compendium_app/src/widgets/bar_timing.dart';
import 'package:compendium_app/src/widgets/figure_line_view.dart';
import 'package:compendium_app/src/widgets/figure_table.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/figure_lines.dart';
import '../support/l10n_harness.dart';
import '../support/real_fonts.dart';

/// How the dance page and Perform show a heading, a comment and a diagram
/// among a dance's figures (ADR-014 §3.1, §6).
final _renderer = FigureRenderer(shippedTaxonomies.anyForm);

/// A picture far wider than a phone.
final _wide = [for (var i = 1; i <= 60; i++) '$i'].join(' ');

Dance _danceOf(List<Figure> figures) =>
    paperLantern().copyWith(figures: figures);

/// Shows [figures] on the dance page ([perform] false) or in Perform.
Future<void> _pump(
  WidgetTester tester,
  List<Figure> figures, {
  required bool perform,
  Size size = const Size(390, 1600),
  double textScale = 1,
  double performScale = 1,
  ColorScheme? scheme,
  Dialect? dialect,
  bool capitalize = true,
}) async {
  await loadBundledFonts(tester);
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);
  final capitalizeFigures = ValueNotifier(capitalize);
  addTearDown(capitalizeFigures.dispose);
  final dance = _danceOf(figures);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      theme: AppTheme.fromScheme(scheme ?? AppColorSchemes.light),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: CapitalizeFiguresScope(
          notifier: capitalizeFigures,
          child: child!,
        ),
      ),
      home: Scaffold(
        body: perform
            ? PerformCard(
                dance: dance,
                renderer: _renderer,
                dialect: dialect ?? Dialect.larksRobins,
                textScale: performScale,
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: BarTimingScope.forDance(
                  dance,
                  child: FigureTable(
                    figures: figures,
                    phraseStructure: dance.phraseStructure,
                    renderer: _renderer,
                    dialect: dialect ?? Dialect.larksRobins,
                  ),
                ),
              ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// The picture's paragraph.
RenderParagraph _picture(WidgetTester tester) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.byType(DiagramPicture),
        matching: find.byType(RichText),
      ),
    );

/// The style the picture itself is drawn in: [Text] wraps it in the
/// surrounding one.
TextStyle _pictureStyle(RenderParagraph picture) =>
    (picture.text as TextSpan).children!.single.style!;

double _shownSize(RenderParagraph picture) =>
    picture.textScaler.scale(_pictureStyle(picture).fontSize!);

ScrollPosition _sideways(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(
        of: find.byType(DiagramPicture),
        matching: find.byType(Scrollable),
      ),
    )
    .position;

void main() {
  for (final perform in [false, true]) {
    group(perform ? 'Perform' : 'the dance page', () {
      testWidgets('shows each line with no count, and phrase labels only above '
          'steps', (tester) async {
        await _pump(
          tester,
          paperLantern().sectionedFigures.map((s) => s.figure).toList(),
          perform: perform,
        );
        double top(String text) => tester.getTopLeft(find.text(text)).dy;
        // A2 a second time: the rest of the phrase, under the new heading.
        final labels = [
          for (final element
              in find.textContaining(RegExp(r'^A\d$')).evaluate())
            (
              (element.widget as Text).data ??
                  (element.widget as Text).textSpan!.toPlainText(),
              tester.getTopLeft(find.byWidget(element.widget)).dy,
            ),
        ]..sort((a, b) => a.$2.compareTo(b.$2));
        expect(labels.map((l) => l.$1), ['A1', 'A2', 'A2']);
        final comment = tester
            .getTopLeft(find.textContaining('Everyone is home.'))
            .dy;
        final downThePage = [
          top('Part 1'),
          labels[0].$2,
          comment,
          labels[1].$2,
          top('Part 2'),
          top('slower'),
          top('Where the lines stand'),
          tester.getTopLeft(find.byType(DiagramPicture)).dy,
          labels[2].$2,
        ];
        expect(downThePage, [...downThePage]..sort());
        // Four steps, four counts; "0 bars" nowhere.
        expect(find.text('4 bars'), findsNWidgets(4));
        expect(find.textContaining(RegExp(r'^0 ')), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('shows a passage left out of the count in its place, under a '
          'label of its own (ADR-014 §5)', (tester) async {
        await _pump(tester, [
          leadStep(24),
          leadStep(),
          setStep().withStepMarks(uncounted: true),
          leadStep().withStepMarks(uncounted: true, phraseLabel: 'Tag'),
          setStep(),
        ], perform: perform);
        String wordsOf(Element element) =>
            (element.widget as Text).data ??
            (element.widget as Text).textSpan!.toPlainText();
        final shown = [
          for (final element
              in find.textContaining(RegExp(r'^(A\d|Tag|Lead|Set)')).evaluate())
            (
              wordsOf(element),
              tester.getTopLeft(find.byWidget(element.widget)).dy,
            ),
        ]..sort((a, b) => a.$2.compareTo(b.$2));
        expect(
          [for (final (words, _) in shown) words.split(' ').first],
          [
            'A1', 'Lead', //
            'A2', 'Lead',
            'A2', 'Set', 'Tag', 'Lead', // the passage
            'A2', 'Set', // the rest of A2
          ],
        );
      });

      testWidgets('says under a figure left out of the count that it is not '
          'counted, before its note (ADR-014 §5)', (tester) async {
        final semantics = tester.ensureSemantics();
        await _pump(tester, [
          leadStep(24),
          setStep()
              .copyWith(note: 'the second time')
              .withStepMarks(uncounted: true),
          setStep(),
        ], perform: perform);
        final mark = find.text('not counted');
        expect(mark, findsOneWidget);
        // Between the figure's words and its note, and starting where they do.
        final words = tester.getRect(find.text('Set').first);
        final note = tester.getRect(find.text('the second time'));
        final drawn = tester.getRect(mark);
        expect(drawn.top, greaterThanOrEqualTo(words.bottom));
        expect(drawn.bottom, lessThanOrEqualTo(note.top));
        expect(drawn.left, words.left);
        // A screen reader hears it beside the count, and on that figure alone.
        expect(
          find.bySemanticsLabel(
            'set, 4 bars, not counted, note: the second time',
          ),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel('set, 4 bars'), findsOneWidget);
        expect(find.bySemanticsLabel(RegExp(', not counted')), findsOneWidget);
        semantics.dispose();
      });

      testWidgets('shows the words as written, in the reader\'s role words', (
        tester,
      ) async {
        await _pump(
          tester,
          [
            headingLine('part 2'),
            commentLine('all *home*.\n\nthe role1s rest'),
          ],
          perform: perform,
          dialect: Dialect.leadsFollows,
        );
        // Kept as typed even with Capitalize figures on.
        expect(find.text('part 2'), findsOneWidget);
        final comment = tester.widget<Text>(
          find.textContaining('all home.', findRichText: false),
        );
        expect(comment.textSpan!.toPlainText(), 'all home.\n\nthe leads rest');
        FontWeight? weightOf(String words) {
          FontWeight? found;
          comment.textSpan!.visitChildren((span) {
            if (span is TextSpan && span.text == words) {
              found = span.style?.fontWeight;
            }
            return true;
          });
          return found;
        }

        expect(weightOf('home'), FontWeight.bold);
      });

      testWidgets('a picture keeps its letters and lines its columns up', (
        tester,
      ) async {
        await _pump(
          tester,
          // The letters of this picture are role words in this dialect.
          [diagramLine('lark  robin\n   x\ty\n')],
          perform: perform,
          dialect: Dialect.leadsFollows,
          size: const Size(800, 900),
        );
        final picture = _picture(tester);
        expect(picture.text.toPlainText(), 'lark  robin\n   x    y');
        double x(int offset) => picture
            .getOffsetForCaret(TextPosition(offset: offset), Rect.zero)
            .dx;
        // "x" stands under the "k" of "lark", three columns in, and "y" under
        // the "i" of "robin", eight in, though the font is no wider for one
        // than the other.
        expect(x(12 + 3), closeTo(x(3), 0.01));
        expect(x(12 + 8), closeTo(x(8), 0.01));
        expect(_pictureStyle(picture).fontFamily, 'DejaVuSansMono');
      });

      testWidgets('a picture that fits has no scrollbar', (tester) async {
        await _pump(tester, [diagramLine(samplePicture)], perform: perform);
        expect(find.byType(SidewaysScroll), findsNothing);
      });

      for (final scale in [1.0, 2.0]) {
        testWidgets('a wide picture scrolls sideways and is never wrapped, at '
            'text scale $scale', (tester) async {
          await _pump(
            tester,
            [leadStep(24), diagramLine('$_wide\n  x')],
            perform: perform,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          final picture = _picture(tester);
          // Two rows, whatever the width.
          expect(
            picture.getMaxIntrinsicWidth(double.infinity),
            closeTo(picture.size.width, 1),
          );
          expect(_sideways(tester).maxScrollExtent, greaterThan(0));
          await tester.drag(find.byType(DiagramPicture), const Offset(-200, 0));
          await tester.pumpAndSettle();
          expect(_sideways(tester).pixels, greaterThan(100));
        });
      }

      for (final MapEntry(key: name, value: scheme) in {
        'light': AppColorSchemes.light,
        'dark': AppColorSchemes.dark,
        'high contrast': AppColorSchemes.highContrast,
      }.entries) {
        testWidgets('the scrollbar that says there is more stands out in the '
            '$name theme', (tester) async {
          await _pump(
            tester,
            [diagramLine(_wide)],
            perform: perform,
            scheme: scheme,
          );
          final context = tester.element(
            find.descendant(
              of: find.byType(SidewaysScroll),
              matching: find.byType(Scrollbar),
            ),
          );
          final bar = tester.widget<Scrollbar>(
            find.descendant(
              of: find.byType(SidewaysScroll),
              matching: find.byType(Scrollbar),
            ),
          );
          expect(bar.thumbVisibility, isTrue);
          final thumb = ScrollbarTheme.of(context).thumbColor!.resolve({})!;
          expect(
            Wcag.contrastRatio(
              thumb,
              Theme.of(context).scaffoldBackgroundColor,
            ),
            greaterThanOrEqualTo(3),
          );
        });
      }

      testWidgets('is read out as what it is', (tester) async {
        final semantics = tester.ensureSemantics();
        await _pump(tester, [
          headingLine('*Part* 2', note: 'slower'),
          commentLine('Everyone is home.'),
          diagramLine('x o', caption: 'Where the lines stand'),
          diagramLine('a b\nc d'),
        ], perform: perform);
        expect(
          tester.getSemantics(find.bySemanticsLabel('Part 2, note: slower')),
          isSemantics(isHeader: true),
        );
        expect(
          tester.getSemantics(find.bySemanticsLabel('Everyone is home.')),
          isSemantics(isHeader: false),
        );
        // The caption stands for the picture; without one its characters do.
        expect(
          find.bySemanticsLabel('diagram: Where the lines stand'),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel(RegExp('x o')), findsNothing);
        expect(find.bySemanticsLabel('diagram: a b\nc d'), findsOneWidget);
        semantics.dispose();
      });
    });
  }

  testWidgets('Perform draws a wide picture smaller, down to the size of body '
      'text, before it scrolls', (tester) async {
    // At Perform's larger sizes the picture is too wide for the page, and at
    // the device's own size it isn't.
    final picture = [for (var i = 0; i < 4; i++) 'x' * 28].join('\n');
    await _pump(tester, [diagramLine(picture)], perform: true, performScale: 2);
    final shrunk = _shownSize(_picture(tester));
    expect(find.byType(SidewaysScroll), findsNothing);
    final context = tester.element(find.byType(DiagramPicture));
    final body = Theme.of(context).textTheme.bodyLarge!.fontSize!;
    expect(shrunk, greaterThanOrEqualTo(body));

    await _pump(tester, [diagramLine('x o')], perform: true, performScale: 2);
    expect(_shownSize(_picture(tester)), greaterThan(shrunk));

    // Too wide even at that size: it scrolls, and is no smaller.
    await _pump(tester, [diagramLine(_wide)], perform: true, performScale: 2);
    expect(find.byType(SidewaysScroll), findsOneWidget);
    expect(_shownSize(_picture(tester)), closeTo(body, 0.01));
  });

  testWidgets('a dance of headings alone has no count or phrase warning', (
    tester,
  ) async {
    await _pump(tester, [headingLine('Part 1')], perform: false);
    expect(find.text('Part 1'), findsOneWidget);
    expect(find.textContaining('beats'), findsNothing);
    expect(find.textContaining('A1'), findsNothing);
  });
}
