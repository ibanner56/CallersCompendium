import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/programs_list_screen.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/widgets/program_list_tile.dart';
import 'package:compendium_app/src/widgets/weekday_header_strip.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/l10n_harness.dart';
import 'support/real_fonts.dart';
import 'support/test_repositories.dart';

final _created = DateTime.utc(2026, 1, 1);

/// Twelve programs, `Program 00` to `Program 11`, which sort in that order.
/// With [chips], the first is a contra program, the second an English one and
/// the third both, so the list offers its dance-type chips; the fourth has an
/// event date, which the week strip is given to mark.
Future<CompendiumRepositories> _seed({bool chips = false}) async {
  final repos = openTestRepositories();
  if (chips) {
    for (final (id, form) in [('c', DanceForm.contra), ('e', DanceForm.ecd)]) {
      await repos.dances.create(
        Dance(
          id: id,
          title: id,
          form: form,
          createdAt: _created,
          updatedAt: _created,
        ),
      );
    }
  }
  final slots = <int, List<ProgramSlot>>{
    if (chips) ...{
      0: [ProgramSlot(id: 's0', position: 0, danceId: 'c')],
      1: [ProgramSlot(id: 's1', position: 0, danceId: 'e')],
      2: [
        ProgramSlot(id: 's2', position: 0, danceId: 'c'),
        ProgramSlot(id: 's3', position: 1, danceId: 'e'),
      ],
    },
  };
  for (var i = 0; i < 12; i++) {
    await repos.programs.create(
      Program(
        id: 'p$i',
        title: 'Program ${'$i'.padLeft(2, '0')}',
        status: ProgramStatus.draft,
        eventDate: i == 3 ? DateTime.utc(2026, 3, 14) : null,
        slots: slots[i] ?? const [],
        createdAt: _created,
        updatedAt: _created,
      ),
    );
  }
  return repos;
}

Future<void> _pump(
  WidgetTester tester,
  CompendiumRepositories repos, {
  required Size size,
  required double scale,
  EdgeInsets insets = EdgeInsets.zero,
}) async {
  await loadBundledFonts(tester);
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          padding: insets,
          viewPadding: insets,
        ),
        child: RepositoriesScope(repositories: repos, child: child!),
      ),
      home: const ProgramsListScreen(),
    ),
  );
  await tester.pumpAndSettle();
}

/// Expects the floating New program button wholly inside [window].
void _expectNewProgramOnScreen(WidgetTester tester, Rect window) {
  final fab = tester.getRect(find.byKey(const ValueKey('new-program')));
  expect(
    fab.left >= window.left && fab.right <= window.right,
    isTrue,
    reason: 'New program spans ${fab.left} to ${fab.right}, off the window',
  );
}

Finder get _list => find
    .descendant(
      of: find.byType(ProgramsListScreen),
      matching: find.byType(Scrollable),
    )
    .first;

/// #3089: at the largest text size the week strip grows, and wraps to two
/// rows when seven cells don't fit (as in a 320 dp iPad pane). The Programs
/// list must stay usable beside it in a short window (a phone in landscape,
/// where the strip is one taller row) and in a narrow iPad split pane.
void main() {
  // Landscape iPhone, and a 320 dp iPad split pane (a portrait iPad tall).
  const sizes = {
    'phone landscape 844x390': (Size(844, 390), false),
    'iPad split pane 320x1024': (Size(320, 1024), true),
  };

  for (final entry in sizes.entries) {
    final (size, wraps) = entry.value;
    testWidgets('${entry.key} at 3.12x: no overflow, list scrolls, a program '
        'row is reachable, New program is on screen', (tester) async {
      await _pump(tester, await _seed(), size: size, scale: 3.12);
      expect(tester.takeException(), isNull);
      // One row (a Row) when seven badges fit, two rows (a Column) when not.
      expect(
        tester.widget(find.byKey(const ValueKey('weekday-header-strip'))),
        wraps ? isA<Column>() : isA<Row>(),
      );

      final window = Offset.zero & size;
      // #3153 F-16: the button folds to its icon rather than run off the
      // window's edge.
      _expectNewProgramOnScreen(tester, window);

      final tiles = find.byType(ProgramListTile);
      // The list scrolls: dragging brings a program row up the screen.
      // (A full row never fits a landscape phone at this size: rows are
      // 253 dp tall there.)
      await tester.scrollUntilVisible(
        find.widgetWithText(ProgramListTile, 'Program 00'),
        100,
        scrollable: _list,
      );
      expect(tiles, findsWidgets, reason: 'a program row is built');
      final top = tester.getRect(tiles.first).top;
      expect(
        top,
        lessThan(window.bottom - 48),
        reason: 'the first row starts at $top, below the usable window',
      );
      final before = tester.getTopLeft(tiles.first).dy;
      await tester.drag(_list, const Offset(0, -150));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getTopLeft(tiles.first).dy, lessThan(before));
    });
  }

  // #3153 F-11: the full Programs screen on an iPhone SE and an iPhone 15,
  // with their status bar and home indicator insets, at iOS's largest text.
  // The strip wraps to two rows and the chips to several, which once left
  // the list no room; now they scroll away with it.
  const phones = {
    'iPhone SE 375x667': (Size(375, 667), EdgeInsets.only(top: 20)),
    'iPhone 15 393x852': (Size(393, 852), EdgeInsets.only(top: 59, bottom: 34)),
  };
  for (final MapEntry(key: name, value: (size, insets)) in phones.entries) {
    testWidgets('$name at 3.12x with chips: nothing overflows, every program '
        'row is reached by scrolling, the header scrolls away', (tester) async {
      await _pump(
        tester,
        await _seed(chips: true),
        size: size,
        scale: 3.12,
        insets: insets,
      );
      expect(tester.takeException(), isNull);
      final window = Offset.zero & size;
      _expectNewProgramOnScreen(tester, window);
      expect(
        find.byKey(const ValueKey('programs-form-filter')),
        findsOneWidget,
        reason: 'the chips are offered',
      );
      final strip = find.byKey(const ValueKey('weekday-header-strip'));
      expect(tester.widget(strip), isA<Column>(), reason: 'two rows');

      // Every row, top to bottom, scrolls to where it can be seen and
      // tapped: its top sits below the app bar and above the window's foot.
      final bar = tester.getRect(find.byType(AppBar)).bottom;
      for (var i = 0; i < 12; i++) {
        final title = 'Program ${'$i'.padLeft(2, '0')}';
        final row = find.widgetWithText(ProgramListTile, title);
        await tester.scrollUntilVisible(row, 100, scrollable: _list);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final rect = tester.getRect(row);
        expect(
          rect.top >= bar - 0.5 &&
              rect.top < window.bottom - insets.bottom - 48,
          isTrue,
          reason: '$title is at $rect, under the bar at $bar',
        );
      }
      // Nothing stays pinned: at the list's end the strip, the chips and
      // the count have all scrolled off above the bar.
      for (final header in [
        strip,
        find.byKey(const ValueKey('programs-form-filter')),
        find.text('12 programs'),
      ]) {
        if (header.evaluate().isEmpty) continue; // scrolled out and freed
        expect(
          tester.getRect(header).bottom,
          lessThanOrEqualTo(bar),
          reason: '$header stays on screen',
        );
      }
    });
  }

  testWidgets('the header scrolls with the list at default text, and '
      'starts where it always did', (tester) async {
    const size = Size(375, 667);
    await _pump(tester, await _seed(chips: true), size: size, scale: 1);
    expect(tester.takeException(), isNull);
    final strip = find.byKey(const ValueKey('weekday-header-strip'));
    final chips = find.byKey(const ValueKey('programs-form-filter'));
    final count = find.text('12 programs');
    final first = find.widgetWithText(ProgramListTile, 'Program 00');
    // At rest: the strip, the chips, the count and the first row, in that
    // order, from just under the app bar, as before the header scrolled.
    final bar = tester.getRect(find.byType(AppBar)).bottom;
    // The rects measured on main before #3153, with these fonts.
    expect(bar, 56);
    expect(
      tester.getRect(strip),
      rectMoreOrLessEquals(const Rect.fromLTRB(16, 64, 359, 118), epsilon: 0.1),
    );
    expect(
      tester.getRect(chips),
      rectMoreOrLessEquals(const Rect.fromLTRB(0, 118, 375, 226), epsilon: 0.1),
    );
    expect(
      tester.getRect(count),
      rectMoreOrLessEquals(
        const Rect.fromLTRB(16, 234, 85.3, 250),
        epsilon: 0.1,
      ),
    );
    expect(
      tester.getRect(first),
      rectMoreOrLessEquals(const Rect.fromLTRB(0, 259, 375, 377), epsilon: 0.1),
    );
    expect(tester.getRect(chips).top, greaterThan(tester.getRect(strip).top));
    expect(
      tester.getRect(count).top,
      greaterThan(tester.getRect(chips).bottom),
    );
    expect(
      tester.getRect(first).top,
      greaterThan(tester.getRect(count).bottom),
    );
    expect(tester.widget(strip), isA<Row>(), reason: 'one row of seven days');
    // The strip is given the programs' event dates to mark.
    expect(
      tester
          .widget<WeekdayHeaderStrip>(find.byType(WeekdayHeaderStrip))
          .markedDates,
      {DateTime(2026, 3, 14)},
    );

    final stripTop = tester.getRect(strip).top;
    await tester.drag(_list, const Offset(0, -40));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(strip).top,
      lessThan(stripTop),
      reason: 'the strip moves with the list',
    );
  });

  testWidgets('a screen reader reads the header and the programs as one '
      'consistent run of list items', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      await _seed(chips: true),
      size: const Size(375, 667),
      scale: 1,
    );
    SemanticsNode? scroll;
    void findScroll(SemanticsNode node) {
      if (node.getSemanticsData().scrollChildCount != null) scroll ??= node;
      node.visitChildren((SemanticsNode child) {
        findScroll(child);
        return true;
      });
    }

    // The list's own items, as Android counts them for "items X to Y of N":
    // the scroll node's children that are not hidden (built off screen).
    List<int?> items() {
      scroll = null;
      findScroll(tester.getSemantics(find.byType(ProgramsListScreen)));
      final out = <int?>[];
      scroll!.visitChildren((SemanticsNode child) {
        if (!child.getSemanticsData().flagsCollection.isHidden) {
          out.add(child.indexInParent);
        }
        return true;
      });
      return out;
    }

    void expectConsistent(String where) {
      final shown = items();
      final data = scroll!.getSemanticsData();
      final first = data.scrollIndex!;
      expect(data.scrollChildCount, 13, reason: '$where: header + 12');
      // Every item carries its index, and they run on from the first shown,
      // so the announced range ends inside the count.
      expect(shown, [
        for (var i = 0; i < shown.length; i++) first + i,
      ], reason: '$where: $shown from $first');
      expect(first + shown.length, lessThanOrEqualTo(13), reason: where);
    }

    expectConsistent('at rest');
    expect(items().first, 0, reason: 'the header is the first item');
    await tester.scrollUntilVisible(
      find.widgetWithText(ProgramListTile, 'Program 11'),
      200,
      scrollable: _list,
    );
    await tester.pumpAndSettle();
    expectConsistent('at the end');
    semantics.dispose();
  });

  testWidgets('Tab reaches the chips before the program rows', (tester) async {
    await _pump(
      tester,
      await _seed(chips: true),
      size: const Size(375, 667),
      scale: 1,
    );
    final filter = find.byKey(const ValueKey('programs-form-filter'));
    // Where each Tab lands: in the chips, in a program row, or elsewhere
    // (the app bar's actions).
    final order = <String>[];
    for (var i = 0; i < 30 && !order.contains('row'); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focused = FocusManager.instance.primaryFocus?.context as Element?;
      if (focused == null) continue;
      bool inside(Finder f) =>
          f.evaluate().any((e) => e == focused || _isAncestor(e, focused));
      order.add(
        inside(filter)
            ? 'chip'
            : inside(find.byType(ProgramListTile))
            ? 'row'
            : 'other',
      );
    }
    expect(order, contains('chip'));
    expect(order, contains('row'));
    expect(
      order.lastIndexOf('chip'),
      lessThan(order.indexOf('row')),
      reason: 'focus order: $order',
    );
  });
}

bool _isAncestor(Element ancestor, Element of) {
  var found = false;
  of.visitAncestorElements((e) {
    found = e == ancestor;
    return !found;
  });
  return found;
}
