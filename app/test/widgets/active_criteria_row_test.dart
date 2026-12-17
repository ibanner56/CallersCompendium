// The row of active criteria (#3087) on its own: which chips fit on its one
// line, measured with the bundled fonts at 1x and 2x text.
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/widgets/active_criteria_row.dart';
import 'package:compendium_app/src/widgets/search_panel_bar.dart';

import '../support/l10n_harness.dart';
import '../support/real_fonts.dart';

class _Bar implements SearchPanelBarHandle {
  final opened = <Key>[];
  final focused = <Key>[];
  @override
  void open(Key panel) => opened.add(panel);
  @override
  void focusToggle(Key panel) => focused.add(panel);
}

const _filters = ValueKey('filters');
const _phrases = ValueKey('by-phrase');
const _advanced = ValueKey('advanced');

Future<_Bar> _pump(
  WidgetTester tester,
  List<String> labels, {
  double width = 360,
  double textScale = 1,
  bool advanced = true,
  List<Key>? panels,
}) async {
  final bar = _Bar();
  await tester.binding.setSurfaceSize(Size(width, 600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        // As the Collection and the picker give it: the full width, and no
        // bound on its height.
        body: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ActiveCriteriaRow(
                criteria: [
                  for (var i = 0; i < labels.length; i++)
                    SearchCriterion(
                      id: 'c$i',
                      label: labels[i],
                      panel: panels?[i] ?? _filters,
                      onRemove: () {},
                    ),
                ],
                bar: bar,
                fallbackPanel: _filters,
                advancedPanel: advanced ? _advanced : null,
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return bar;
}

/// The chips on the line, in order, by key.
List<Finder> _chips(WidgetTester tester) {
  final keys = [
    for (final e
        in find
            .descendant(
              of: find.byKey(const ValueKey('criteria-row')),
              matching: find.byWidgetPredicate(
                (w) =>
                    w.key is ValueKey<String> &&
                    ((w.key! as ValueKey<String>).value.startsWith(
                          'criterion-',
                        ) ||
                        (w.key! as ValueKey<String>).value.startsWith(
                          'criteria-',
                        )),
              ),
            )
            .evaluate())
      e.widget.key!,
  ];
  return [for (final k in keys) find.byKey(k)];
}

/// Whether [chip]'s label is laid out whole: its paragraph as wide as its
/// text needs, so not cut short with an ellipsis.
void _expectWhole(WidgetTester tester, Finder chip, {String? reason}) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(of: chip, matching: find.byType(RichText)).first,
  );
  expect(
    paragraph.size.width,
    greaterThanOrEqualTo(paragraph.getMaxIntrinsicWidth(double.infinity) - 0.5),
    reason: reason,
  );
  expect(tester.getSize(chip).height, kMinInteractiveDimension, reason: reason);
}

/// The width [chip] needs: its own chip's natural width.
double _needs(WidgetTester tester, Finder chip) => tester
    .renderObject<RenderBox>(
      find
          .descendant(
            of: chip,
            matching: find.byWidgetPredicate(
              (w) => w is InputChip || w is ActionChip,
            ),
          )
          .first,
    )
    .getMaxIntrinsicWidth(double.infinity);

const _labels = [
  'Tag: Workshop',
  'Meter: 6/8',
  'Formation: Becket (CW)',
  'Level: Intermediate',
  'Type: Contra',
  'Author: Mary Wesley',
  'Tune: Petronella',
];

void main() {
  setUpAll(registerBundledFonts);

  for (final count in [1, 2, 3, 5, 7]) {
    testWidgets('1x text, $count criteria at 360dp: one line, filled, no chip '
        'given less than it needs, and none folded that would fit', (
      tester,
    ) async {
      final labels = _labels.take(count).toList();
      await _pump(tester, labels);
      final row = find.byKey(const ValueKey('criteria-row'));
      expect(row, findsOneWidget);
      final chips = _chips(tester);
      final rects = [for (final c in chips) tester.getRect(c)];
      expect({for (final r in rects) r.top}, hasLength(1));
      expect(rects.first.left, 16);
      expect(rects.last.right, closeTo(360 - 16, 0.5));

      final shown = [
        for (var i = 0; i < count; i++)
          if (find.byKey(ValueKey('criterion-c$i')).evaluate().isNotEmpty) i,
      ].length;
      final folded = count - shown;
      expect(
        find.byKey(const ValueKey('criteria-more')),
        folded == 0 ? findsNothing : findsOneWidget,
      );
      if (folded > 0) expect(find.text('+$folded more'), findsOneWidget);
      var slack = 0.0;
      final extras = <double>[];
      for (var i = 0; i < chips.length; i++) {
        final needs = _needs(tester, chips[i]);
        slack += rects[i].width - needs;
        extras.add(rects[i].width - needs);
        expect(rects[i].width, greaterThanOrEqualTo(needs - 0.5));
        _expectWhole(tester, chips[i], reason: '$i');
      }
      // The spare width is shared evenly, so each chip gets the same beyond
      // what it needs: a row that measured a chip wrongly would not.
      final spread =
          extras.reduce((a, b) => a > b ? a : b) -
          extras.reduce((a, b) => a < b ? a : b);
      expect(spread, lessThan(2.5));
      // None folded that would have fit: the slack spread over the line is
      // less than the next hidden chip would need.
      if (folded > 0) {
        await _pump(tester, [labels[shown]], width: 2000);
        final next = _needs(tester, _chips(tester).first);
        expect(slack, lessThan(next + ActiveCriteriaRow.spacing));
      }
    });
  }

  testWidgets('2x text at 360dp: one criterion gives up width beside '
      'Advanced; more than one wraps, every chip whole and within the line', (
    tester,
  ) async {
    await _pump(tester, _labels.take(1).toList(), textScale: 2);
    expect(find.byKey(const ValueKey('criteria-row')), findsOneWidget);
    var chips = _chips(tester);
    expect(tester.getRect(chips.first).left, 16);
    expect(tester.getRect(chips.last).right, closeTo(360 - 16, 0.5));
    expect(
      tester.getRect(chips.first).width,
      lessThan(_needs(tester, chips.first)),
    );
    expect(tester.takeException(), isNull);

    await _pump(tester, _labels, textScale: 2);
    expect(find.byKey(const ValueKey('criteria-row')), findsNothing);
    expect(tester.takeException(), isNull);
    chips = [
      find.byKey(const ValueKey('criterion-c0')),
      find.byKey(const ValueKey('criteria-more')),
      find.byKey(const ValueKey('criteria-advanced')),
    ];
    expect(find.text('+6 more'), findsOneWidget);
    for (final chip in chips) {
      final rect = tester.getRect(chip);
      expect(rect.left, greaterThanOrEqualTo(16));
      expect(rect.right, lessThanOrEqualTo(360 - 16 + 0.5));
      expect(rect.width, greaterThanOrEqualTo(_needs(tester, chip) - 0.5));
      _expectWhole(tester, chip);
    }
  });

  testWidgets('"+N more" opens the tool holding the first criterion it '
      'hides; Advanced opens its editor', (tester) async {
    final bar = await _pump(
      tester,
      _labels,
      panels: [
        _filters,
        _filters,
        _phrases,
        _phrases,
        _phrases,
        _phrases,
        _phrases,
      ],
    );
    final shown = _chips(tester).length - 2;
    await tester.tap(find.byKey(const ValueKey('criteria-more')));
    await tester.tap(find.byKey(const ValueKey('criteria-advanced')));
    expect(bar.opened, [shown < 2 ? _filters : _phrases, _advanced]);
  });

  testWidgets('with nothing in force it builds nothing', (tester) async {
    await _pump(tester, const [], advanced: false);
    expect(tester.getSize(find.byType(ActiveCriteriaRow)).height, 0);
  });
}
