// The captions that say how long Perform's stage controls last (#3130, audit
// proposal P5; the maintainer's decision of 2026-12-18): "Timing only" under
// the dance-start toggle, and, once Adjust holds an edit, "Closing keeps these
// changes · undo together". Each is read by a screen reader and wraps at twice
// the text size on a 360 dp screen.
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/perform_program_screen.dart';
import 'package:compendium_app/src/search/collection_data.dart';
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
}) async {
  await loadBundledFonts(tester);
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final notifier = ValueNotifier<Dialect>(Dialect.larksRobins);
  addTearDown(notifier.dispose);
  final repos = openTestRepositories();
  for (final id in ['d1', 'd2']) {
    await repos.dances.create(
      Dance(id: id, title: 'Dance $id', createdAt: _now, updatedAt: _now),
    );
  }
  final data = await CollectionData.load(repos);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: ActiveDialectScope(
          notifier: notifier,
          child: MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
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
      // The button's name is its tooltip; the caption is its label, on the
      // same node, so both are read at the one stop.
      final data = node.getSemanticsData();
      expect(data.tooltip, 'Walkthrough done — start the dance');
      expect(data.label, 'Timing only');
      expect(data.flagsCollection.isButton, isTrue);
      expect(
        find.bySemanticsLabel(RegExp('Timing only')),
        findsOneWidget,
        reason: 'one stop, not a second node of its own',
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
}
