// The Program builder at large text (#3152), in the whole app with the
// bundled fonts, at the sizes the issue measured: Android's largest text
// (2.0x), 2.35x, 2.76x and iOS's largest (AX5, 3.12x).
//
// - F-17: the Event date field. The date keeps a readable width and its
//   button stays inside the field, dropping below the date when the two
//   don't fit side by side.
// - F-18: the Matrix legend scrolls away with the matrix, so every row can
//   be reached and the legend read, in the compact and the wide view.
// - F-19: the Build and Matrix tabs. No overflow, no faded label, and the
//   tabs keep their keys, order and screen-reader names.
import 'dart:async';
import 'dart:math' as math;

import 'package:compendium_app/main.dart';
import 'package:compendium_app/src/data/locale_scope.dart';
import 'package:compendium_app/src/screens/program_editor_screen.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/full_app_harness.dart';
import 'support/real_fonts.dart';
import 'support/screen_size.dart';

const _buildTab = ValueKey('program-build-tab');
const _matrixTab = ValueKey('program-matrix-tab');
const _pickDate = ValueKey('pick-event-date');
const _table = ValueKey('program-matrix-table');

/// Runs [body] and collects every error its frames report (a RenderFlex
/// overflow, for one), rather than failing at the first. The handler is put
/// back before the test ends, as the test binding requires.
Future<void> _collectingErrors(
  WidgetTester tester,
  Future<void> Function(List<String> errors) body,
) async {
  final errors = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (details) =>
      errors.add(details.exceptionAsString().split('\n').first);
  try {
    await body(errors);
  } finally {
    FlutterError.onError = previous;
  }
}

/// Opens the builder for a program of [danceCount] dances with figures (and a
/// dance with only notes when [notesOnly]), at [size], [scale] and [locale].
Future<void> _openBuilder(
  WidgetTester tester, {
  required Size size,
  required double scale,
  String locale = 'en',
  int danceCount = 4,
  bool notesOnly = false,
}) async {
  await loadBundledFonts(tester);
  // The window's size too, not only the surface's: the builder and the
  // matrix choose their layouts from MediaQuery.
  await setScreenSize(tester, size);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final appData = openTestAppData();
  final repos = appData.repositories;
  await repos.settings.set(kLocaleKey, locale);
  final stamp = DateTime.utc(2026, 1, 1);
  final slots = <ProgramSlot>[];
  // Each dance uses moves of its own as well as shared ones, so the compact
  // view has cards under both of its headings.
  const moves = ['allemande', 'chain', 'circle', 'petronella'];
  for (var i = 0; i < danceCount; i++) {
    await repos.dances.create(
      Dance(
        id: 'd$i',
        title: 'Dance $i',
        figures: [
          testFigure(move: 'swing', params: {'beats': 16}),
          testFigure(move: 'balance', params: {'beats': 16}),
          testFigure(move: moves[i % moves.length]),
        ],
        createdAt: stamp,
        updatedAt: stamp,
      ),
    );
    slots.add(ProgramSlot(id: 's$i', position: i, danceId: 'd$i'));
  }
  if (notesOnly) {
    await repos.dances.create(
      Dance(id: 'dn', title: 'Notes only', createdAt: stamp, updatedAt: stamp),
    );
    slots.add(ProgramSlot(id: 'sn', position: danceCount, danceId: 'dn'));
  }
  await repos.programs.create(
    Program(
      id: 'p1',
      title: 'Autumn Ball',
      slots: slots,
      createdAt: stamp,
      updatedAt: stamp,
    ),
  );
  await tester.pumpWidget(
    CompendiumApp(
      appData: appData,
      windowService: NoopWindowService(repos.settings),
      integrityCheck: () async => true,
    ),
  );
  await tester.pumpAndSettle();
  // The builder opens on the root navigator, as the program summary's Edit
  // button opens it. (Pushed here rather than tapped through: at 3.12x on a
  // small phone the Programs list's floating button covers the program's
  // row, which is #3153's to fix.)
  unawaited(
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .push<String>(
          MaterialPageRoute<String>(
            builder: (_) => const ProgramEditorScreen(programId: 'p1'),
          ),
        ),
  );
  await tester.pumpAndSettle();
  expect(find.byKey(_buildTab), findsOneWidget);
}

/// A widget test whose frames' errors are collected in `errors` rather than
/// failing it at the first ([_collectingErrors]).
void _testWidgets(
  String description,
  Future<void> Function(WidgetTester tester, List<String> errors) body,
) => testWidgets(
  description,
  (tester) => _collectingErrors(tester, (errors) => body(tester, errors)),
);

/// The errors collected so far, and clears them.
List<String> _take(List<String> errors) {
  final taken = [...errors];
  errors.clear();
  return taken;
}

RenderParagraph _paragraph(WidgetTester tester, Finder text) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(of: text, matching: find.byType(RichText)).first,
    );

/// The width the paragraph's widest word takes on one line, at its own style
/// and text scale.
double _widestWord(RenderParagraph paragraph) {
  var widest = 0.0;
  for (final word in paragraph.text.toPlainText().split(RegExp(r'\s+'))) {
    final painter = TextPainter(
      text: TextSpan(text: word, style: paragraph.text.style),
      textDirection: paragraph.textDirection,
      textScaler: paragraph.textScaler,
    )..layout();
    widest = math.max(widest, painter.width);
    painter.dispose();
  }
  return widest;
}

/// [inner] lies wholly inside [outer], to within a rounding error.
void _expectInside(Rect inner, Rect outer, String what) {
  const slack = 0.01;
  expect(
    inner.left >= outer.left - slack &&
        inner.top >= outer.top - slack &&
        inner.right <= outer.right + slack &&
        inner.bottom <= outer.bottom + slack,
    isTrue,
    reason: '$what: $inner is not inside $outer',
  );
}

const _noDateSet = {
  'en': 'No date set',
  'fr': 'Aucune date définie',
  'de': 'Kein Datum festgelegt',
};

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUp(rootBundle.clear);

  group('F-17: Event date field', () {
    final field = find.ancestor(
      of: find.byKey(_pickDate),
      matching: find.byType(InputDecorator),
    );

    // The issue's cases: German at Android's largest size, French and German
    // at iOS's largest on the common iPhone widths, English at 320 dp.
    const cases = [
      ('de', Size(360, 780), 2.0),
      ('de', Size(320, 568), 2.0),
      ('fr', Size(375, 667), 3.12),
      ('fr', Size(393, 852), 3.12),
      ('de', Size(375, 667), 3.12),
      ('de', Size(430, 932), 3.12),
      ('en', Size(320, 568), 3.12),
    ];
    for (final (locale, size, scale) in cases) {
      _testWidgets('$locale ${size.width.toInt()}x${size.height.toInt()} at '
          '${scale}x: the date keeps whole words, the button is inside the '
          'field, below the date', (tester, errors) async {
        await _openBuilder(tester, size: size, scale: scale, locale: locale);
        final date = find.descendant(
          of: field,
          matching: find.text(_noDateSet[locale]!),
        );
        final paragraph = _paragraph(tester, date);
        expect(
          paragraph.size.width,
          greaterThanOrEqualTo(_widestWord(paragraph) - 0.01),
          reason: 'the date breaks inside a word',
        );
        final fieldRect = tester.getRect(field);
        final button = tester.getRect(find.byKey(_pickDate));
        _expectInside(button, fieldRect, 'the date button');
        // Its label too: before the fix it ran past the button and the field.
        final label = find.descendant(
          of: find.byKey(_pickDate),
          matching: find.byType(Text),
        );
        _expectInside(tester.getRect(label), fieldRect, 'its label');
        expect(
          button.top,
          greaterThanOrEqualTo(tester.getRect(date).bottom),
          reason: "they don't fit side by side, so the button is below",
        );
        // Last, so a failure above names the geometry that is wrong.
        expect(errors, isEmpty);
      });
    }

    _testWidgets('en 375x667 at 1x: the date and its button share a line, '
        'the button at the end, as before', (tester, errors) async {
      await _openBuilder(tester, size: const Size(375, 667), scale: 1);
      final fieldRect = tester.getRect(field);
      final date = tester.getRect(
        find.descendant(of: field, matching: find.text('No date set')),
      );
      final button = tester.getRect(find.byKey(_pickDate));
      // Measured on main before #3152 (7b2773c1c): a 375 dp window, 1x,
      // the bundled fonts. The field is 80 dp tall; the button, 110.5x48,
      // ends 16 dp in from the field's right edge, centred on the date's
      // line, which starts 16 dp in from its left.
      expect(fieldRect.height, 80);
      expect(button.width, closeTo(110.5, 0.01));
      expect(button.height, 48);
      expect(fieldRect.right - button.right, 16);
      expect(button.center.dy, closeTo(date.center.dy, 0.01));
      expect(date.left - fieldRect.left, 16);
    });

    _testWidgets('fr 375x667 at 3.12x: the date picker still opens', (
      tester,
      errors,
    ) async {
      await _openBuilder(
        tester,
        size: const Size(375, 667),
        scale: 3.12,
        locale: 'fr',
      );
      await tester.ensureVisible(find.byKey(_pickDate));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_pickDate));
      await tester.pumpAndSettle();
      // Flutter's own picker overflowing at this size is out of scope.
      _take(errors);
      expect(find.byType(DatePickerDialog), findsOneWidget);
    });
  });

  group('F-19: Build and Matrix tabs', () {
    for (final scale in [2.35, 2.76, 3.12]) {
      for (final width in [320.0, 375.0, 430.0]) {
        _testWidgets('${width.toInt()} dp at ${scale}x: no overflow, each '
            'label whole and inside its tab', (tester, errors) async {
          await _openBuilder(tester, size: Size(width, 800), scale: scale);
          expect(_take(errors), isEmpty);
          for (final (key, text) in [
            (_buildTab, 'Build'),
            (_matrixTab, 'Matrix'),
          ]) {
            final label = find.descendant(
              of: find.byKey(key),
              matching: find.text(text),
            );
            _expectInside(
              tester.getRect(label),
              tester.getRect(find.byKey(key)),
              text,
            );
          }
        });
      }
    }

    for (final scale in [1.0, 2.0]) {
      _testWidgets('375 dp at ${scale}x: icon above label, in fixed 72 dp '
          'tabs, as before', (tester, errors) async {
        await _openBuilder(tester, size: const Size(375, 667), scale: scale);
        for (final (key, icon) in [
          (_buildTab, Icons.list_alt_outlined),
          (_matrixTab, Icons.grid_on_outlined),
        ]) {
          expect(tester.getSize(find.byKey(key)).height, 72);
          expect(
            find.descendant(of: find.byKey(key), matching: find.byIcon(icon)),
            findsOneWidget,
          );
        }
        expect(tester.widget<TabBar>(find.byType(TabBar)).isScrollable, false);
        expect(errors, isEmpty);
      });
    }

    for (final (locale, build, matrix) in [
      ('en', 'Build', 'Matrix'),
      ('fr', 'Construire', 'Matrice'),
    ]) {
      _testWidgets('$locale 375 dp at 3.12x: no faded label; the tabs switch '
          'and keep their names and order', (tester, errors) async {
        await _openBuilder(
          tester,
          size: const Size(375, 667),
          scale: 3.12,
          locale: locale,
        );
        expect(_take(errors), isEmpty);
        for (final (key, text) in [(_buildTab, build), (_matrixTab, matrix)]) {
          final label = find.descendant(
            of: find.byKey(key),
            matching: find.text(text),
          );
          final paragraph = _paragraph(tester, label);
          final painter = TextPainter(
            text: paragraph.text,
            textDirection: paragraph.textDirection,
            textScaler: paragraph.textScaler,
          )..layout();
          expect(
            paragraph.size.width,
            greaterThanOrEqualTo(painter.width - 0.01),
            reason: '"$text" is cut and fades at its tab\'s edge',
          );
          painter.dispose();
          // What a screen reader says, as on main at 1x: the icons carry no
          // label of their own, so dropping them changes nothing here.
          expect(
            tester.getSemantics(find.byKey(key)),
            matchesSemantics(
              label:
                  '$text\n'
                  '${MaterialLocalizations.of(tester.element(find.byKey(key))).tabLabel(tabIndex: key == _buildTab ? 1 : 2, tabCount: 2)}',
              hasTapAction: true,
              hasFocusAction: true,
              isFocusable: true,
              hasSelectedState: true,
              isSelected: key == _buildTab,
            ),
          );
        }
        // Build comes before Matrix on screen. (Reading and focus order are
        // the TabBar's child order, which the change leaves as it was.)
        expect(
          tester.getRect(find.byKey(_buildTab)).left,
          lessThan(tester.getRect(find.byKey(_matrixTab)).left),
        );
        await tester.tap(find.byKey(_matrixTab));
        await tester.pumpAndSettle();
        _take(errors);
        expect(find.byKey(_table), findsOneWidget);
        await tester.tap(find.byKey(_buildTab));
        await tester.pumpAndSettle();
        expect(find.byKey(_table), findsNothing);
      });
    }
  });

  group('F-18: Matrix legend', () {
    final legendLabels = [
      'Shares beats with an adjacent dance',
      'Introduced here',
      "Dance's first figure",
      'Present',
    ];

    /// The part of the window the Matrix tab's content shows in.
    Rect matrixWindow(WidgetTester tester, Size size) => Rect.fromLTRB(
      0,
      tester.getRect(find.byKey(_table)).top,
      size.width,
      size.height,
    );

    /// Drags the matrix until [target] is wholly in [window], as a person
    /// would, or fails after [maxDrags].
    Future<void> dragUntilVisible(
      WidgetTester tester,
      Finder target,
      Rect window, {
      int maxDrags = 40,
    }) async {
      // From near the bottom: where the matrix itself shows, if it has
      // any room, rather than on the legend above it.
      final from = Offset(window.center.dx, window.bottom - 24);
      for (var i = 0; i < maxDrags; i++) {
        final rect = tester.getRect(target);
        if (rect.top >= window.top - 0.01 && rect.bottom <= window.bottom) {
          return;
        }
        // Up to bring it from below, down to bring it back from above.
        final dy = rect.top < window.top ? 60.0 : -60.0;
        await tester.dragFrom(from, Offset(0, dy));
        await tester.pumpAndSettle();
      }
      fail('$target never came wholly into $window');
    }

    for (final size in [const Size(320, 568), const Size(375, 667)]) {
      for (final notesOnly in [false, true]) {
        final what = notesOnly ? 'with a notes-only dance' : 'with figures';
        _testWidgets('compact ${size.width.toInt()}x${size.height.toInt()} '
            'at 3.12x, $what: the legend reads in full and every dance can '
            'be reached', (tester, errors) async {
          await _openBuilder(
            tester,
            size: size,
            scale: 3.12,
            notesOnly: notesOnly,
          );
          // The Build tab's own errors are F-17's and F-19's to catch.
          _take(errors);
          await tester.tap(find.byKey(_matrixTab));
          await tester.pumpAndSettle();
          final window = matrixWindow(tester, size);
          expect(window.height, greaterThan(0));
          // At rest, the legend's first entry starts in view.
          final table = find.byKey(_table);
          final labels = [
            ...legendLabels,
            if (notesOnly) 'No structured figures',
          ];
          expect(
            tester.getRect(find.text(labels.first).first).top,
            greaterThanOrEqualTo(window.top),
          );
          // Every legend entry can be read whole, then every dance reached.
          final targets = [
            for (final label in labels)
              find.descendant(of: table, matching: find.text(label)).first,
            for (var i = 0; i < 4; i++)
              find.descendant(of: table, matching: find.text('Dance $i')).last,
            if (notesOnly)
              find.descendant(of: table, matching: find.text('Notes only')),
          ];
          for (final target in targets) {
            await dragUntilVisible(tester, target, window);
          }
          // Last, so a failure above names what can't be reached.
          expect(errors, isEmpty);
        });
      }
    }

    // The wide view, at the issue's two heights in a window wide enough for
    // it (600 dp and up).
    for (final size in [const Size(1024, 568), const Size(1024, 667)]) {
      for (final notesOnly in [false, true]) {
        final what = notesOnly ? 'with a notes-only dance' : 'with figures';
        _testWidgets('wide ${size.width.toInt()}x${size.height.toInt()} at '
            '3.12x, $what: the legend reads in full and every row can be '
            'reached', (tester, errors) async {
          await _openBuilder(
            tester,
            size: size,
            scale: 3.12,
            danceCount: 8,
            notesOnly: notesOnly,
          );
          // The Build tab's own errors are F-17's and F-19's to catch.
          _take(errors);
          await tester.tap(find.byKey(_matrixTab));
          await tester.pumpAndSettle();
          final window = matrixWindow(tester, size);
          final table = find.byKey(_table);
          final targets = [
            for (final label in [
              ...legendLabels,
              if (notesOnly) 'No structured figures',
            ])
              find.descendant(of: table, matching: find.text(label)).first,
            for (var i = 0; i < 8; i++)
              find.descendant(of: table, matching: find.text('Dance $i')),
            if (notesOnly)
              find.descendant(of: table, matching: find.text('Notes only')),
          ];
          for (final target in targets) {
            await dragUntilVisible(tester, target, window);
          }
          // Last, so a failure above names what can't be reached.
          expect(errors, isEmpty);
        });
      }
    }

    _testWidgets('compact 375x667 at 1x: at rest, the legend and the matrix '
        'sit where they did', (tester, errors) async {
      await _openBuilder(tester, size: const Size(375, 667), scale: 1);
      await tester.tap(find.byKey(_matrixTab));
      await tester.pumpAndSettle();
      final table = tester.getRect(find.byKey(_table));
      final legend = tester.getRect(find.text('Introduced here').first);
      final heading = tester.getRect(find.text('Repeated moves'));
      expect(table.top, _restTableTop);
      expect(legend.top - table.top, _restLegendOffset);
      expect(heading.top - table.top, _restHeadingOffset);
    });
  });
}

// Measured on main before #3152 (7b2773c1c): 375x667, 1x, the bundled fonts.
// The Matrix tab's table starts 186 dp down, the legend's text 31 dp into
// it, and the compact view's first heading 99 dp into it.
const double _restTableTop = 186;
const double _restLegendOffset = 31;
const double _restHeadingOffset = 99;
