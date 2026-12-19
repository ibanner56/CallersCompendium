import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/widgets/by_phrase_panel.dart';
import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import '../support/l10n_harness.dart';
import '../support/real_fonts.dart';
import '../support/screen_size.dart';

Future<void> _pump(
  WidgetTester tester, {
  required ByPhraseSelections selections,
  List<String> sectionLabels = const ['A1', 'A2', 'B1', 'B2'],
  // Only set when a test needs to exercise ResponsiveAutocomplete's narrow
  // layout; unset (default) tests rely on the default test window (800x600),
  // already above the compact breakpoints (600/480), so MoveTypeAheadField's
  // wide inline overlay behaves the same as before its ResponsiveAutocomplete
  // migration.
  Size? screenSize,
  Taxonomy? taxonomy,
  double textScale = 1,
  TextScaler? textScaler,
  Locale? locale,
  ThemeData? theme,
  required VoidCallback onChanged,
}) async {
  if (screenSize != null) {
    await setScreenSize(tester, screenSize);
  }
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      locale: locale,
      theme: theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: textScaler ?? TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => SingleChildScrollView(
            child: ByPhrasePanel(
              selections: selections,
              taxonomy: taxonomy ?? contraTaxonomy,
              sectionLabels: sectionLabels,
              onChanged: () {
                onChanged();
                setState(() {});
              },
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  // ---------------------------------------------------------------------
  // Baseline coverage (this widget had none before the ResponsiveAutocomplete
  // migration added its first ValueKeys via MoveTypeAheadField.fieldKey).
  // ---------------------------------------------------------------------

  testWidgets('a standard phrase keeps its place\'s caption beside named '
      'ones, which are captioned by their label', (tester) async {
    await _pump(
      tester,
      selections: ByPhraseSelections(),
      sectionLabels: const ['A', 'A1', 'A2', 'B', 'B1', 'B2', 'C'],
      onChanged: () {},
    );
    expect(find.text('first phrase (usually A1)'), findsOneWidget);
    expect(find.text('third phrase (usually B1)'), findsOneWidget);
    expect(find.text('fourth phrase (usually B2)'), findsOneWidget);
    for (final label in ['A', 'B', 'C']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('a chip for another form\'s figure names its form', (
    tester,
  ) async {
    // A search over every dance tells contra's and ECD's circle apart, as
    // its suggestions do (ADR-006).
    final selections = ByPhraseSelections()
      ..match['A1'] = ['circle', 'ecd_circle', 'ecd_hand_cast'];
    await _pump(
      tester,
      selections: selections,
      taxonomy: shippedTaxonomies.anyForm,
      onChanged: () {},
    );
    expect(find.text('circle'), findsOneWidget);
    expect(find.text('circle · English (ECD)'), findsOneWidget);
    expect(find.text('hand cast · English (ECD)'), findsOneWidget);
  });

  testWidgets('wide layout: adding a "match" move for A1 updates selections '
      'and shows a chip', (tester) async {
    final selections = ByPhraseSelections();
    var changes = 0;
    await _pump(tester, selections: selections, onChanged: () => changes++);

    final fieldKey = const ValueKey('match-A1-input');
    await tester.enterText(find.byKey(fieldKey), 'swing');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('match-A1-option-swing')));
    await tester.pumpAndSettle();

    expect(selections.match['A1'], ['swing']);
    expect(changes, 1);
    expect(find.byKey(const ValueKey('match-A1-chip-swing')), findsOneWidget);
  });

  testWidgets(
    'wide layout: "exclude" and "match" fields for the same phrase are '
    'independent',
    (tester) async {
      final selections = ByPhraseSelections();
      await _pump(tester, selections: selections, onChanged: () {});

      await tester.enterText(
        find.byKey(const ValueKey('match-A1-input')),
        'swing',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('match-A1-option-swing')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('exclude-A1-input')),
        'chain',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exclude-A1-option-chain')));
      await tester.pumpAndSettle();

      expect(selections.match['A1'], ['swing']);
      expect(selections.exclude['A1'], ['chain']);
    },
  );

  // ---------------------------------------------------------------------
  // Narrow-mode coverage (#716): MoveTypeAheadField's new fieldKey threads
  // straight through to ResponsiveAutocomplete's keyboard-safe sheet.
  // ---------------------------------------------------------------------

  testWidgets(
    'narrow layout: adding a "match" move for A1 via the keyboard-safe '
    'sheet updates selections and closes the sheet, with the option fully '
    'visible above a simulated keyboard inset',
    (tester) async {
      final selections = ByPhraseSelections();
      var changes = 0;
      await _pump(
        tester,
        selections: selections,
        screenSize: const Size(360, 720),
        onChanged: () => changes++,
      );

      final fieldKey = const ValueKey('match-A1-input');
      await tester.tap(find.byKey(fieldKey), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);

      // Simulate a software keyboard inset, as issue #716 describes.
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(fieldKey), 'swing');
      await tester.pumpAndSettle();

      final option = find.byKey(const ValueKey('match-A1-option-swing'));
      expect(option, findsOneWidget);
      final optionRect = tester.getRect(option);
      final screenHeight =
          tester.view.physicalSize.height / tester.view.devicePixelRatio;
      expect(optionRect.bottom, lessThanOrEqualTo(screenHeight - 300));

      await tester.tap(option);
      await tester.pumpAndSettle();

      expect(selections.match['A1'], ['swing']);
      expect(changes, 1);
      // Picking always closes the sheet (owner's Q1 decision, uniform
      // across all seven call sites).
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.byKey(const ValueKey('match-A1-chip-swing')), findsOneWidget);
    },
  );

  testWidgets('a phrase no dance has still shows its picks, removable '
      '(#2325)', (tester) async {
    // A saved search can ask for a figure in a phrase that no dance in the
    // collection has (any more). The pick still narrows the search, so its
    // row must be there to see and clear.
    final selections = ByPhraseSelections();
    selections.exclude['C1'] = ['swing'];
    var changes = 0;
    await _pump(tester, selections: selections, onChanged: () => changes++);
    expect(find.byKey(const ValueKey('by-phrase-C1')), findsOneWidget);
    final chip = find.byKey(const ValueKey('exclude-C1-chip-swing'));
    expect(chip, findsOneWidget);
    tester.widget<InputChip>(chip).onDeleted!();
    await tester.pumpAndSettle();
    expect(selections.isEmpty, isTrue);
    expect(changes, 1);
  });

  // #3121 F21 (maintainer): the two inputs read "Contains" and "Must not
  // contain", the deciding words first; the phrase is the row's heading and
  // follows the visible label in each field's accessible name.
  group('Contains and Must not contain (#3121 F21)', () {
    testWidgets('each phrase labels its inputs Contains and Must not contain, '
        'and names the phrase to a screen reader', (tester) async {
      await _pump(tester, selections: ByPhraseSelections(), onChanged: () {});
      expect(find.text('Contains'), findsNWidgets(4));
      expect(find.text('Must not contain'), findsNWidgets(4));
      final handle = tester.ensureSemantics();
      expect(
        tester.getSemantics(
          find.descendant(
            of: find.byKey(const ValueKey('match-A1-input-0')),
            matching: find.byType(TextField),
          ),
        ),
        isSemantics(
          label: 'Contains, first phrase (usually A1)',
          isTextField: true,
        ),
      );
      expect(
        tester.getSemantics(
          find.descendant(
            of: find.byKey(const ValueKey('exclude-B2-input-0')),
            matching: find.byType(TextField),
          ),
        ),
        isSemantics(
          label: 'Must not contain, fourth phrase (usually B2)',
          isTextField: true,
        ),
      );
      handle.dispose();
    });

    // Measured with the app's own fonts and theme: the Ahem test font draws
    // every glyph a full em wide and would fail a label that fits. The
    // nonlinear run scales small text as Android 14+ does: the 16sp label
    // doubles while a number as large as the field's 260 barely grows.
    for (final (name, scaler) in [
      ('2x', const TextScaler.linear(2)),
      ('nonlinear 2x', const _NonlinearScaler()),
    ]) {
      for (final locale in AppLocalizations.supportedLocales) {
        testWidgets('at $name text on a 360dp phone neither label is cut short '
            '(${locale.languageCode})', (tester) async {
          await loadBundledFonts(tester);
          final l10n = lookupAppLocalizations(locale);
          await _pump(
            tester,
            selections: ByPhraseSelections(),
            screenSize: const Size(360, 1600),
            textScaler: scaler,
            locale: locale,
            theme: AppTheme.light,
            onChanged: () {},
          );
          for (final label in [
            l10n.collectionByPhraseContains,
            l10n.collectionByPhraseMustNotContain,
          ]) {
            final paragraph = tester.renderObject<RenderParagraph>(
              find
                  .descendant(
                    of: find.text(label).first,
                    matching: find.byType(RichText),
                    matchRoot: true,
                  )
                  .first,
            );
            expect(
              paragraph.getMaxIntrinsicWidth(double.infinity),
              lessThanOrEqualTo(paragraph.size.width + 0.5),
              reason: '"$label" is ellipsized',
            );
            expect(paragraph.didExceedMaxLines, isFalse, reason: label);
          }
        });
      }
    }
  });
}

/// Doubles small sizes and leaves large ones nearly as they are, like the
/// nonlinear font scaling of Android 14 and later.
class _NonlinearScaler extends TextScaler {
  const _NonlinearScaler();

  @override
  double scale(double fontSize) =>
      fontSize <= 24 ? fontSize * 2 : fontSize + 24;

  @override
  double get textScaleFactor => 2;

  @override
  bool operator ==(Object other) => other is _NonlinearScaler;

  @override
  int get hashCode => (_NonlinearScaler).hashCode;
}
