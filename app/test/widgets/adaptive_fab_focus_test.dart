// #3122 F19: the floating button stays (docs/design/ux.md), so a row that takes
// keyboard focus under it is scrolled clear of it. At the very end of a list
// that may not be possible, which the maintainer accepted.
import 'package:compendium_app/src/widgets/adaptive_fab.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/l10n_harness.dart';

const _rows = 40;

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(400, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          floatingActionButton: adaptiveExtendedFab(
            context,
            key: const ValueKey('fab'),
            heroTag: 'fab',
            onPressed: () {},
            icon: const Icon(Icons.add),
            label: 'New dance',
          ),
          body: ListView(
            children: [
              for (var i = 0; i < _rows; i++)
                ListTile(
                  title: Text('Row $i'),
                  trailing: IconButton(
                    key: ValueKey('trailing-$i'),
                    tooltip: 'More',
                    icon: const Icon(Icons.more_vert),
                    onPressed: () {},
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// The trailing button of the last row whose button sits, at least partly,
/// under the floating button.
int _coveredRow(WidgetTester tester) {
  // A hidden tab's button counts as offstage, and is still laid out.
  final fab = tester.getRect(
    find.byKey(const ValueKey('fab'), skipOffstage: false),
  );
  for (var i = _rows - 1; i >= 0; i--) {
    final button = find.byKey(ValueKey('trailing-$i'));
    if (button.evaluate().isEmpty) continue;
    if (tester.getRect(button).overlaps(fab)) return i;
  }
  fail('no trailing button is under the floating button');
}

FocusNode _focusOf(WidgetTester tester, int row) => Focus.of(
  tester.element(
    find.descendant(
      of: find.byKey(ValueKey('trailing-$row')),
      matching: find.byType(Icon),
    ),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a row focused from the keyboard is scrolled clear of the '
      'floating button', (tester) async {
    await _pump(tester);
    final row = _coveredRow(tester);
    // A key press puts the app in keyboard (traditional) highlight mode.
    await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
    _focusOf(tester, row).requestFocus();
    await tester.pumpAndSettle();

    final fab = tester.getRect(find.byKey(const ValueKey('fab')));
    final button = tester.getRect(find.byKey(ValueKey('trailing-$row')));
    expect(button.overlaps(fab), isFalse, reason: '$button under $fab');
    expect(button.top, greaterThanOrEqualTo(0));
  });

  testWidgets('Tab onto a row under the floating button scrolls it clear', (
    tester,
  ) async {
    await _pump(tester);
    final row = _coveredRow(tester);
    // Focus the row above it, then Tab twice: the row, then its button.
    _focusOf(tester, row - 1).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();

    final focused = FocusManager.instance.primaryFocus!;
    final fab = tester.getRect(find.byKey(const ValueKey('fab')));
    expect(focused.rect.overlaps(fab), isFalse, reason: '${focused.rect}');
  });

  testWidgets('focus that came from touch does not move the list', (
    tester,
  ) async {
    final strategy = FocusManager.instance.highlightStrategy;
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTouch;
    addTearDown(() => FocusManager.instance.highlightStrategy = strategy);
    await _pump(tester);
    final row = _coveredRow(tester);
    final before = tester.getRect(find.byKey(ValueKey('trailing-$row')));
    _focusOf(tester, row).requestFocus();
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(ValueKey('trailing-$row'))), before);
  });

  testWidgets('focus given by a mouse click does not move the list', (
    tester,
  ) async {
    // A mouse leaves a desktop in keyboard (traditional) highlight mode, so
    // the mode alone cannot tell a click from a Tab.
    await _pump(tester);
    final row = _coveredRow(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
    await tester.tapAt(const Offset(10, 10), kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(FocusManager.instance.highlightMode, FocusHighlightMode.traditional);
    final before = tester.getRect(find.byKey(ValueKey('trailing-$row')));
    // What a click on a control under the button does: focus it.
    _focusOf(tester, row).requestFocus();
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(ValueKey('trailing-$row'))), before);
  });

  testWidgets("a hidden tab's floating button does not move the shown tab's "
      'list', (tester) async {
    // AppShell keeps every tab alive in an IndexedStack on one route, so the
    // Collection's button is laid out (with a rect) while Settings shows.
    tester.view.physicalSize = const Size(400, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: IndexedStack(
          index: 1,
          children: [
            Builder(
              builder: (context) => Scaffold(
                floatingActionButton: adaptiveExtendedFab(
                  context,
                  key: const ValueKey('fab'),
                  heroTag: 'fab',
                  onPressed: () {},
                  icon: const Icon(Icons.add),
                  label: 'New dance',
                ),
                body: const SizedBox.expand(),
              ),
            ),
            Scaffold(
              body: ListView(
                children: [
                  for (var i = 0; i < _rows; i++)
                    ListTile(
                      title: Text('Row $i'),
                      trailing: IconButton(
                        key: ValueKey('trailing-$i'),
                        tooltip: 'More',
                        icon: const Icon(Icons.more_vert),
                        onPressed: () {},
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final row = _coveredRow(tester);
    final before = tester.getRect(find.byKey(ValueKey('trailing-$row')));
    await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
    _focusOf(tester, row).requestFocus();
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(ValueKey('trailing-$row'))), before);
  });
}
