// The captions that say how long Perform's stage controls last (#3130, audit
// proposal P5; the maintainer's decision of 2026-12-18): "Timing only" under
// the dance-start toggle, and, once Adjust holds an edit, "Closing keeps these
// changes · undo together". Each is read by a screen reader and wraps at twice
// the text size on a 360 dp screen.
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/settings_keys.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/perform_program_screen.dart';
import 'package:compendium_app/src/search/collection_data.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/theme/color_schemes.dart';
import 'package:compendium_app/src/theme/wcag.dart';
import 'package:compendium_app/src/widgets/perform_captions.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_wakelock.dart';
import 'support/l10n_harness.dart';
import 'support/real_fonts.dart';
import 'support/test_repositories.dart';

final _now = DateTime.utc(2026, 1, 1);
final _renderer = FigureRenderer(contraTaxonomy);

const _timingCaption = ValueKey('perform-dance-start-caption');
const _adjustCaption = ValueKey('adjust-keeps-caption');

Future<void> _pumpPerform(
  WidgetTester tester, {
  Size size = const Size(1200, 1600),
  double textScale = 1,
  int? walkthroughMinutes = 5,
  ThemeData? theme,
  bool stageMode = false,
  Locale? locale,
  bool boldText = false,
}) async {
  await loadBundledFonts(tester);
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final notifier = ValueNotifier<Dialect>(Dialect.larksRobins);
  addTearDown(notifier.dispose);
  final repos = openTestRepositories();
  await repos.settings.set(kPerformStageModeKey, stageMode);
  for (final id in ['d1', 'd2']) {
    await repos.dances.create(
      Dance(id: id, title: 'Dance $id', createdAt: _now, updatedAt: _now),
    );
  }
  final data = await CollectionData.load(repos);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      locale: locale,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: ActiveDialectScope(
          notifier: notifier,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              boldText: boldText,
            ),
            child: child!,
          ),
        ),
      ),
      home: PerformProgramScreen(
        program: Program(
          id: 'p1',
          title: 'Spring Dance',
          slots: [
            ProgramSlot(
              id: 's1',
              position: 0,
              danceId: 'd1',
              walkthroughMinutes: walkthroughMinutes,
              danceMinutes: walkthroughMinutes == null ? null : 10,
            ),
            ProgramSlot(id: 's2', position: 1, danceId: 'd2'),
          ],
          createdAt: _now,
          updatedAt: _now,
        ),
        data: data,
        renderer: _renderer,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// [inner] lies wholly inside [outer]: nothing of it is clipped away.
void _expectInside(Rect inner, Rect outer, String what) {
  expect(
    inner.left >= outer.left - 0.5 &&
        inner.top >= outer.top - 0.5 &&
        inner.right <= outer.right + 0.5 &&
        inner.bottom <= outer.bottom + 0.5,
    isTrue,
    reason: '$what $inner should lie inside $outer',
  );
}

/// The caption wraps rather than truncating: no line limit, no ellipsis, and
/// its painted text needs more than one line here.
void _expectWraps(WidgetTester tester, ValueKey<String> key) {
  final text = tester.widget<Text>(find.byKey(key));
  expect(text.maxLines, isNull);
  expect(text.overflow, isNot(TextOverflow.ellipsis));
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(of: find.byKey(key), matching: find.byType(RichText)),
  );
  expect(paragraph.didExceedMaxLines, isFalse);
  final lineHeight = paragraph.getFullHeightForCaret(
    const TextPosition(offset: 0),
  );
  expect(
    paragraph.size.height,
    greaterThan(lineHeight * 1.5),
    reason: 'at this size the caption wraps onto a second line',
  );
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUp(installFakeWakelock);

  group('"Timing only" under the dance-start toggle', () {
    testWidgets('is read as part of the toggle, once', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpPerform(tester);
      expect(find.byKey(_timingCaption), findsOneWidget);
      expect(find.text('Timing only'), findsOneWidget);

      final node = tester.getSemantics(
        find.byKey(const ValueKey('perform-dance-start')),
      );
      // The button's name is its tooltip, as before; the caption is its hint,
      // which every platform reads after the name, on the same stop.
      final data = node.getSemanticsData();
      expect(data.tooltip, 'Walkthrough done — start the dance');
      expect(data.label, isEmpty);
      expect(data.hint, 'Timing only');
      expect(data.flagsCollection.isButton, isTrue);
      expect(
        find.bySemanticsLabel(RegExp('Timing only')),
        findsNothing,
        reason: 'the visible caption is not a second stop',
      );
      handle.dispose();
    });

    testWidgets('is absent without the toggle', (tester) async {
      await _pumpPerform(tester, walkthroughMinutes: null);
      expect(find.byKey(const ValueKey('perform-dance-start')), findsNothing);
      expect(find.byKey(_timingCaption), findsNothing);
    });

    testWidgets('wraps inside the footer at 2× text on a 360 dp screen', (
      tester,
    ) async {
      await _pumpPerform(tester, size: const Size(360, 800), textScale: 2);
      expect(tester.takeException(), isNull);
      final caption = tester.getRect(find.byKey(_timingCaption));
      _expectInside(
        caption,
        tester.getRect(find.byType(BottomAppBar)),
        'the caption',
      );
      _expectInside(caption, Offset.zero & const Size(360, 800), 'caption');
      _expectWraps(tester, _timingCaption);
      // The toggle keeps its full target beside the caption.
      expect(
        tester.getRect(find.byKey(const ValueKey('perform-dance-start'))).size,
        const Size(44, 44),
      );
    });
  });

  // The caption sits under a 44 px target in a bar of fixed height: one line
  // fits there at the usual size, two only at a larger one. A translation too
  // long for one line at 1× would overflow the footer.
  for (final locale in testSupportedLocales) {
    for (final (size, scale) in [
      (const Size(1200, 1600), 1.0),
      (const Size(360, 800), 1.0),
      (const Size(360, 800), 2.0),
    ]) {
      testWidgets('the footer fits the caption in $locale at ${scale}x on a '
          '${size.width.toInt()} dp screen', (tester) async {
        await _pumpPerform(
          tester,
          size: size,
          textScale: scale,
          locale: locale,
        );
        expect(tester.takeException(), isNull);
        expect(find.byKey(_timingCaption), findsOneWidget);
        _expectInside(
          tester.getRect(find.byKey(_timingCaption)),
          tester.getRect(find.byType(BottomAppBar)),
          'the caption',
        );
      });
    }
  }

  // A platform font or a translation can wrap the caption onto more lines
  // than the app's fonts do. A larger caption style stands in for one: it
  // wraps "Timing only" whatever font measures it.
  testWidgets('a wider font grows the footer rather than overflowing it', (
    tester,
  ) async {
    await _pumpPerform(
      tester,
      theme: ThemeData(
        textTheme: const TextTheme(labelSmall: TextStyle(fontSize: 24)),
      ),
    );
    expect(tester.takeException(), isNull);
    final bar = tester.getRect(find.byType(BottomAppBar));
    expect(bar.height, greaterThan(80));
    _expectInside(tester.getRect(find.byKey(_timingCaption)), bar, 'caption');
  });

  // With the app's fonts the toggle and its caption fit inside the height the
  // text-size rule gives the bar (A11Y-01: 80 px grown with the text, capped
  // at 2×), so the caption never makes the bar taller.
  for (final scale in const [1.0, 1.3, 2.0, 3.0]) {
    testWidgets('the footer keeps its text-size height at ${scale}x', (
      tester,
    ) async {
      await _pumpPerform(tester, size: const Size(360, 800), textScale: scale);
      expect(tester.takeException(), isNull);
      final capped = scale < 2 ? scale : 2.0;
      final bar = tester.getRect(find.byType(BottomAppBar));
      expect(bar.height, 80 * capped);
      final clock = tester.getRect(find.byKey(const ValueKey('perform-clock')));
      expect(bar.contains(clock.topLeft), isTrue);
      expect(bar.contains(clock.bottomRight), isTrue);
      _expectInside(tester.getRect(find.byKey(_timingCaption)), bar, 'caption');
    });
  }

  // Bold text (iOS Bold Text, Android's bold font) draws the caption wider, so
  // it can wrap where the regular weight does not. Across a range of sizes,
  // some wrap differently in bold; the bar must fit every one.
  testWidgets('bold text never overflows the footer', (tester) async {
    // The app's UI font, which ships a real bold.
    for (var size = 10.0; size <= 30; size += 0.5) {
      await _pumpPerform(
        tester,
        boldText: true,
        theme: ThemeData(
          textTheme: TextTheme(
            labelSmall: TextStyle(
              fontSize: size,
              fontFamily: 'AtkinsonHyperlegible',
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: 'labelSmall $size px');
      _expectInside(
        tester.getRect(find.byKey(_timingCaption)),
        tester.getRect(find.byType(BottomAppBar)),
        'caption at $size px',
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  group('Adjust says how its edits last', () {
    Future<void> openAdjust(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('perform-adjust')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('adjust-done')), findsOneWidget);
    }

    Future<void> markPerformed(WidgetTester tester) async {
      await tester.ensureVisible(
        find.byKey(const ValueKey('adjust-mark-performed')),
      );
      await tester.tap(find.byKey(const ValueKey('adjust-mark-performed')));
      await tester.pumpAndSettle();
    }

    testWidgets('only once there is an edit to keep, and to a screen reader', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pumpPerform(tester);
      await openAdjust(tester);
      expect(find.byKey(_adjustCaption), findsNothing);

      await markPerformed(tester);
      expect(find.byKey(_adjustCaption), findsOneWidget);
      expect(
        find.bySemanticsLabel('Closing keeps these changes · undo together'),
        findsOneWidget,
      );

      // Marked and cleared again: nothing is left to keep.
      await markPerformed(tester);
      expect(find.byKey(_adjustCaption), findsNothing);
      handle.dispose();
    });

    testWidgets('wraps at 2× text on a 360 dp screen', (tester) async {
      await _pumpPerform(tester, size: const Size(360, 800), textScale: 2);
      await tester.tap(find.byKey(const ValueKey('perform-overflow-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('perform-adjust-menu')));
      await tester.pumpAndSettle();
      await markPerformed(tester);
      expect(tester.takeException(), isNull);
      _expectInside(
        tester.getRect(find.byKey(_adjustCaption)),
        Offset.zero & const Size(360, 800),
        'the caption',
      );
      _expectWraps(tester, _adjustCaption);
    });
  });

  /// A caption's text colour and the fill it is on: the first opaque colour
  /// painted inside [surface].
  ({Color text, Color fill}) colours(
    WidgetTester tester,
    ValueKey<String> caption,
    Type surface,
  ) {
    final text = tester
        .renderObject<RenderParagraph>(
          find.descendant(
            of: find.byKey(caption),
            matching: find.byType(RichText),
          ),
        )
        .text
        .style!
        .color!;
    final painted = tester.widget(
      find
          .descendant(
            of: find.byType(surface),
            matching: find.byWidgetPredicate(
              (w) =>
                  (w is Material && (w.color?.a ?? 0) == 1) ||
                  (w is PhysicalShape && w.color.a == 1),
            ),
          )
          .first,
    );
    return (
      text: text,
      fill: painted is Material
          ? painted.color!
          : (painted as PhysicalShape).color,
    );
  }

  void expectReadable(({Color text, Color fill}) c, String what) => expect(
    Wcag.contrastRatio(c.text, c.fill),
    greaterThanOrEqualTo(Wcag.aaText),
    reason: what,
  );

  /// Both captions on the surfaces Perform puts them on, and nothing else.
  Future<void> pumpCaptions(WidgetTester tester, ThemeData theme) =>
      tester.pumpWidget(
        MaterialApp(
          // A fresh tree per theme, with no change of theme to animate.
          key: UniqueKey(),
          theme: theme,
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            bottomNavigationBar: const BottomAppBar(child: DanceStartCaption()),
            bottomSheet: BottomSheet(
              onClosing: () {},
              builder: (_) => const AdjustKeepsCaption(),
            ),
          ),
        ),
      );

  // The captions by themselves in every palette; the test after this one
  // holds them to what the whole screen shows.
  testWidgets('both captions read at AA in every shipped palette', (
    tester,
  ) async {
    final themes = <String, ThemeData>{
      'system light': AppTheme.light,
      'system dark': AppTheme.dark,
      for (final selection in AppThemeSelection.values)
        if (selection.scheme case final scheme?)
          selection.name: scheme == AppColorSchemes.highContrast
              ? AppTheme.highContrast
              : AppTheme.fromScheme(scheme),
    };
    expect(themes.length, greaterThan(30));
    for (final MapEntry(key: name, value: theme) in themes.entries) {
      await pumpCaptions(tester, theme);
      expectReadable(
        colours(tester, _timingCaption, BottomAppBar),
        '$name: "Timing only" on the footer',
      );
      expectReadable(
        colours(tester, _adjustCaption, BottomSheet),
        '$name: the Adjust caption on the sheet',
      );
    }
  });

  // The whole screen is slow to build, so it is built for a few themes only.
  testWidgets('both captions on the screen paint as they do by themselves, '
      'and read at AA in the stage theme', (tester) async {
    for (final (name, theme, stage) in [
      ('light', AppTheme.light, false),
      ('dark', AppTheme.dark, false),
      ('high contrast', AppTheme.highContrast, false),
      ('stage', AppTheme.light, true),
    ]) {
      await _pumpPerform(tester, theme: theme, stageMode: stage);
      final timing = colours(tester, _timingCaption, BottomAppBar);
      await tester.tap(find.byKey(const ValueKey('perform-adjust')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('adjust-mark-performed')));
      await tester.pumpAndSettle();
      final adjust = colours(tester, _adjustCaption, BottomSheet);
      expectReadable(timing, '$name: "Timing only" on the footer');
      expectReadable(adjust, '$name: the Adjust caption on the sheet');
      // A fresh tree for the next theme.
      await tester.pumpWidget(const SizedBox());
      if (stage) continue;
      await pumpCaptions(tester, theme);
      expect(
        colours(tester, _timingCaption, BottomAppBar),
        timing,
        reason: '$name: "Timing only"',
      );
      expect(
        colours(tester, _adjustCaption, BottomSheet),
        adjust,
        reason: '$name: the Adjust caption',
      );
      await tester.pumpWidget(const SizedBox());
    }
  });
}
