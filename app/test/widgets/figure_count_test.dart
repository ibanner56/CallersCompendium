import 'package:compendium_app/src/data/figure_count_format.dart';
import 'package:compendium_app/src/editor/figure_draft.dart';
import 'package:compendium_app/src/screens/perform_card.dart';
import 'package:compendium_app/src/widgets/bar_timing.dart';
import 'package:compendium_app/src/widgets/figure_count.dart';
import 'package:compendium_app/src/widgets/figure_list_editor.dart';
import 'package:compendium_app/src/widgets/figure_table.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/l10n_harness.dart';

/// #2231: a figure's count leads its words in dance detail, the editor and
/// Perform, so it stays beside them on a wide window, and is written in the
/// format chosen for the dance's form (Settings › Collection › Figure counts).
final _now = DateTime.utc(2026);

Dance _dance(DanceForm form, List<Figure> figures, {String phrase = ''}) =>
    Dance(
      id: 'd',
      title: 'Dance',
      form: form,
      phraseStructure: phrase.isEmpty
          ? (form == DanceForm.ecd ? '2*8*4 + 2*8*4' : '')
          : phrase,
      figures: figures,
      createdAt: _now,
      updatedAt: _now,
    );

Figure _figure(DanceForm form, int beats) => testFigure(
  move: form == DanceForm.ecd ? 'ecd_lead' : 'swing',
  params: {'beats': beats},
);

/// The three forms' formats, live, as the app's scope holds them.
class _Formats {
  final contra = ValueNotifier(figureCountFormatDefault(DanceForm.contra));
  final square = ValueNotifier(figureCountFormatDefault(DanceForm.square));
  final ecd = ValueNotifier(figureCountFormatDefault(DanceForm.ecd));

  Widget wrap(Widget child) => FigureCountFormatScope(
    contra: contra,
    square: square,
    ecd: ecd,
    child: child,
  );

  void dispose() {
    contra.dispose();
    square.dispose();
    ecd.dispose();
  }
}

Future<void> _pumpApp(WidgetTester tester, _Formats formats, Widget body) =>
    tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: formats.wrap(Scaffold(body: SingleChildScrollView(child: body))),
      ),
    );

Future<void> _pumpTable(
  WidgetTester tester,
  _Formats formats,
  Dance dance,
) async {
  await _pumpApp(
    tester,
    formats,
    BarTimingScope.forDance(
      dance,
      child: FigureTable(
        figures: switch (dance.figuresSource) {
          DecodedFigures(:final figures) => figures,
          UnreadableFigures() => const <Figure>[],
        },
        phraseStructure: dance.phraseStructure,
        renderer: FigureRenderer(shippedTaxonomies.anyForm),
        dialect: Dialect.larksRobins,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _setWidth(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// The first on-screen [Text] whose words contain [words].
Finder _textContaining(String words) => find
    .byWidgetPredicate(
      (w) =>
          (w is Text && (w.data ?? w.textSpan?.toPlainText())!.contains(words)),
    )
    .first;

/// That [count] sits just before [words] on the same line: ends left of where
/// they start, at most [maxGap] before them.
void _expectLeads(
  WidgetTester tester,
  Finder count,
  Finder words, {
  double maxGap = 24,
}) {
  final countRect = tester.getRect(count);
  final wordsRect = tester.getRect(words);
  expect(
    countRect.right,
    lessThanOrEqualTo(wordsRect.left),
    reason: 'the count ($countRect) leads the words ($wordsRect)',
  );
  expect(
    wordsRect.left - countRect.right,
    lessThanOrEqualTo(maxGap),
    reason: 'the count ($countRect) is beside the words ($wordsRect)',
  );
}

void main() {
  late _Formats formats;
  setUp(() => formats = _Formats());
  tearDown(() => formats.dispose());

  group('dance detail', () {
    for (final width in [1280.0, 1920.0]) {
      testWidgets('at ${width.toInt()} px the count leads the words', (
        tester,
      ) async {
        _setWidth(tester, width);
        await _pumpTable(
          tester,
          formats,
          _dance(DanceForm.contra, [_figure(DanceForm.contra, 8)]),
        );
        _expectLeads(tester, find.text('8 beats'), _textContaining('swing'));
      });
    }

    testWidgets('a phone keeps the count before the words too', (tester) async {
      _setWidth(tester, 360);
      await _pumpTable(
        tester,
        formats,
        _dance(DanceForm.contra, [_figure(DanceForm.contra, 16)]),
      );
      _expectLeads(tester, find.text('16 beats'), _textContaining('swing'));
    });

    testWidgets('the words of every row start at the same place', (
      tester,
    ) async {
      _setWidth(tester, 1280);
      await _pumpTable(
        tester,
        formats,
        _dance(DanceForm.contra, [
          _figure(DanceForm.contra, 8),
          testFigure(move: 'circle', params: {'beats': 16}),
        ]),
      );
      expect(
        tester.getRect(_textContaining('swing')).left,
        tester.getRect(_textContaining('circle')).left,
      );
    });
  });

  group('contra and square formats', () {
    final cases = {
      FigureCountFormat.beats: ('8 beats', '8 beats'),
      FigureCountFormat.number: ('8', '8 beats'),
      FigureCountFormat.parenthesized: ('(8)', '8 beats'),
    };
    for (final form in [DanceForm.contra, DanceForm.square]) {
      for (final MapEntry(key: format, value: (shown, heard))
          in cases.entries) {
        testWidgets('${form.name} ${format.name} shows "$shown" and says '
            '"$heard"', (tester) async {
          (form == DanceForm.contra ? formats.contra : formats.square).value =
              format;
          final semantics = tester.ensureSemantics();
          await _pumpTable(tester, formats, _dance(form, [_figure(form, 8)]));
          expect(find.text(shown), findsOneWidget);
          expect(
            find.bySemanticsLabel(RegExp(', $heard\$')),
            findsOneWidget,
            reason: 'a screen reader hears the count in words',
          );
          semantics.dispose();
        });
      }
    }

    test('a contra dance defaults to beats and a square to "(8)" '
        '(maintainer, #2231)', () {
      expect(
        figureCountFormatDefault(DanceForm.contra),
        FigureCountFormat.beats,
      );
      expect(
        figureCountFormatDefault(DanceForm.square),
        FigureCountFormat.parenthesized,
      );
    });
  });

  group('English formats', () {
    // 8 bars of 4 beats a phrase: 4, 4, then 2 bars from bar 7 into A2.
    List<Figure> figures() => [
      _figure(DanceForm.ecd, 16),
      _figure(DanceForm.ecd, 8),
      _figure(DanceForm.ecd, 16),
      _figure(DanceForm.ecd, 8),
      // Half a bar: no range can say it.
      _figure(DanceForm.ecd, 2),
    ];

    testWidgets('bars by default, as before #2231', (tester) async {
      await _pumpTable(tester, formats, _dance(DanceForm.ecd, figures()));
      expect(find.text('4 bars'), findsNWidgets(2));
      expect(find.text('2 bars'), findsNWidgets(2));
      expect(find.text('½ bar'), findsOneWidget);
    });

    testWidgets('beats', (tester) async {
      formats.ecd.value = FigureCountFormat.beats;
      await _pumpTable(tester, formats, _dance(DanceForm.ecd, figures()));
      expect(find.text('16 beats'), findsNWidgets(2));
      expect(find.text('8 beats'), findsNWidgets(2));
      expect(find.text('2 beats'), findsOneWidget);
    });

    testWidgets('bar ranges count within the phrase, keep counting past its '
        'end, and fall back to bars where no range is exact', (tester) async {
      formats.ecd.value = FigureCountFormat.barRange;
      final semantics = tester.ensureSemantics();
      await _pumpTable(tester, formats, _dance(DanceForm.ecd, figures()));
      expect(find.text('1–4'), findsOneWidget);
      expect(find.text('5–6'), findsOneWidget);
      // From bar 7 of A1, four bars long: keeps counting into A2.
      expect(find.text('7–10'), findsOneWidget);
      // Bars 3-4 of A2.
      expect(find.text('3–4'), findsOneWidget);
      expect(find.text('½ bar'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(', bars 7 to 10\$')), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('a one-bar figure shows its bar number, and says "bar"', (
      tester,
    ) async {
      formats.ecd.value = FigureCountFormat.barRange;
      final semantics = tester.ensureSemantics();
      await _pumpTable(
        tester,
        formats,
        _dance(DanceForm.ecd, [
          _figure(DanceForm.ecd, 8),
          _figure(DanceForm.ecd, 4),
        ]),
      );
      expect(find.text('3'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(', bar 3\$')), findsOneWidget);
      semantics.dispose();
    });
  });

  testWidgets('a change of format shows at once', (tester) async {
    await _pumpTable(
      tester,
      formats,
      _dance(DanceForm.contra, [_figure(DanceForm.contra, 8)]),
    );
    expect(find.text('8 beats'), findsOneWidget);
    formats.contra.value = FigureCountFormat.parenthesized;
    await tester.pump();
    expect(find.text('(8)'), findsOneWidget);
  });

  testWidgets('outside a dance a count reads as before', (tester) async {
    await _pumpApp(
      tester,
      formats,
      Builder(builder: (context) => Text(figureCountLabel(context, 8))),
    );
    expect(find.text('8 beats'), findsOneWidget);
  });

  group('Perform', () {
    for (final width in [1280.0, 1920.0, 360.0]) {
      testWidgets('at ${width.toInt()} px the count leads the words', (
        tester,
      ) async {
        _setWidth(tester, width);
        formats.contra.value = FigureCountFormat.parenthesized;
        await _pumpApp(
          tester,
          formats,
          PerformCard(
            dance: _dance(DanceForm.contra, [_figure(DanceForm.contra, 8)]),
            renderer: FigureRenderer(shippedTaxonomies.anyForm),
            dialect: Dialect.larksRobins,
            textScale: 1.0,
          ),
        );
        await tester.pumpAndSettle();
        _expectLeads(tester, find.text('(8)'), _textContaining('swing'));
      });
    }
  });

  group('the editor', () {
    Future<void> pumpEditor(WidgetTester tester, List<FigureDraft> drafts) =>
        _pumpApp(
          tester,
          formats,
          FigureCountScope(
            form: DanceForm.contra,
            structure: PhraseStructure.standard,
            child: FigureListEditor(
              drafts: drafts,
              taxonomy: shippedTaxonomies.forForm(DanceForm.contra),
              phraseStructure: PhraseStructure.standard,
              onChanged: () {},
              onAdd: () {},
              onDelete: (_) {},
            ),
          ),
        );

    for (final width in [1280.0, 1920.0]) {
      testWidgets('at ${width.toInt()} px the count leads the words', (
        tester,
      ) async {
        _setWidth(tester, width);
        await pumpEditor(tester, [
          FigureDraft(move: 'swing', params: {'beats': 8}, beatsTouched: true),
        ]);
        await tester.pumpAndSettle();
        _expectLeads(
          tester,
          find.byKey(const ValueKey('figure-0-count')),
          _textContaining('swing'),
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('figure-0-count')),
            matching: find.text('8 beats'),
          ),
          findsOneWidget,
        );
      });
    }

    testWidgets('writes the count in the chosen format', (tester) async {
      _setWidth(tester, 1280);
      formats.contra.value = FigureCountFormat.number;
      await pumpEditor(tester, [
        FigureDraft(move: 'swing', params: {'beats': 8}, beatsTouched: true),
      ]);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('figure-0-count')),
          matching: find.text('8'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a row with no move keeps the column, so the sentences line '
        'up', (tester) async {
      _setWidth(tester, 1280);
      await pumpEditor(tester, [
        FigureDraft(move: 'swing', params: {'beats': 8}, beatsTouched: true),
        FigureDraft(),
      ]);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(_textContaining('choose a move')).left,
        tester.getRect(_textContaining('swing')).left,
      );
    });

    testWidgets('where the column leaves the sentence too little room, the '
        'count goes under the sentence (audit B-12)', (tester) async {
      tester.view.physicalSize = const Size(320, 1000);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpEditor(tester, [
        FigureDraft(move: 'swing', params: {'beats': 16}, beatsTouched: true),
      ]);
      await tester.pumpAndSettle();
      final count = find.byKey(const ValueKey('figure-0-count'));
      expect(count, findsOneWidget);
      expect(
        tester.getRect(count).top,
        greaterThanOrEqualTo(tester.getRect(_textContaining('swing')).bottom),
        reason: 'the count sits under the sentence, not before it',
      );
    });
  });
}
