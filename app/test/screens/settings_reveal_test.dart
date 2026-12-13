import 'package:compendium_app/src/screens/settings/settings_reveal.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A pane like a Settings section: a lazy list, long enough to scroll, with a
/// group nested in a group, both closed, halfway down, and a row titled like
/// the inner group's a screenful above it.
class _Pane extends StatelessWidget {
  const _Pane({required this.pane, required this.scroll, required this.shown});

  final GlobalKey pane;
  final ScrollController scroll;
  final ValueNotifier<bool> shown;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: ValueListenableBuilder<bool>(
          valueListenable: shown,
          builder: (context, shown, _) => !shown
              ? const SizedBox.shrink()
              : KeyedSubtree(
                  key: pane,
                  child: ListView(
                    controller: scroll,
                    children: [
                      for (var i = 0; i < 40; i++)
                        ListTile(title: Text('Row $i')),
                      ExpansionTile(
                        key: const ValueKey('outer'),
                        title: const Text('Outer'),
                        children: [
                          // A row titled like the target, built alongside it.
                          const ListTile(title: Text('Target')),
                          for (var i = 0; i < 20; i++)
                            ListTile(title: Text('Outer $i')),
                          const ExpansionTile(
                            key: ValueKey('inner'),
                            title: Text('Inner'),
                            children: [
                              ListTile(
                                key: ValueKey('target'),
                                title: Text('Target'),
                              ),
                            ],
                          ),
                        ],
                      ),
                      for (var i = 40; i < 80; i++)
                        ListTile(title: Text('Row $i')),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

void main() {
  late GlobalKey pane;
  late ScrollController scroll;
  late ValueNotifier<bool> shown;

  Future<void> pumpPane(WidgetTester tester) async {
    pane = GlobalKey();
    scroll = ScrollController();
    shown = ValueNotifier(true);
    addTearDown(scroll.dispose);
    addTearDown(shown.dispose);
    await tester.pumpWidget(_Pane(pane: pane, scroll: scroll, shown: shown));
  }

  /// Pumps frames until [reveal] completes, up to a frame deadline; returns
  /// its result and the frames it took, or null if it never completed.
  Future<(bool, int)?> settle(
    WidgetTester tester,
    Future<bool> reveal, {
    int deadline = 2000,
  }) async {
    bool? result;
    reveal.then((value) => result = value);
    for (var frame = 0; frame < deadline; frame++) {
      if (result != null) return (result!, frame);
      await tester.pump(const Duration(milliseconds: 16));
    }
    return null;
  }

  testWidgets('opens nested groups, then brings the keyed row on screen', (
    tester,
  ) async {
    await pumpPane(tester);
    final outcome = await settle(
      tester,
      revealSettingsRow(
        pane,
        label: 'Target',
        rowKey: 'target',
        groups: const ['outer', 'inner'],
        stillWanted: () => true,
      ),
    );

    expect(outcome?.$1, isTrue);
    // By title alone it would have stopped at the first "Target".
    expect(find.byKey(const ValueKey('target')).hitTestable(), findsOneWidget);
  });

  testWidgets('finds a row far down the lazy list by its title', (
    tester,
  ) async {
    await pumpPane(tester);
    expect(find.text('Row 75'), findsNothing);

    final outcome = await settle(
      tester,
      revealSettingsRow(pane, label: 'Row 75', stillWanted: () => true),
    );

    expect(outcome?.$1, isTrue);
    expect(find.text('Row 75').hitTestable(), findsOneWidget);
  });

  testWidgets('a wheel scroll of the pane stops it', (tester) async {
    await pumpPane(tester);
    final reveal = revealSettingsRow(
      pane,
      label: 'Row 75',
      stillWanted: () => true,
    );
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('Row 75'), findsNothing, reason: 'stopped too late');
    final before = scroll.position.pixels;
    tester.binding.handlePointerEvent(
      PointerScrollEvent(
        position: tester.getCenter(find.byType(ListView)),
        scrollDelta: const Offset(0, 40),
      ),
    );
    final wheeled = scroll.position.pixels;
    expect(wheeled, isNot(before), reason: 'the wheel did not scroll');

    final outcome = await settle(tester, reveal);

    expect(outcome?.$1, isFalse);
    expect(scroll.position.pixels, wheeled, reason: 'the wheel was overruled');
  });

  testWidgets('stops once it is no longer wanted', (tester) async {
    await pumpPane(tester);
    var wanted = true;
    final reveal = revealSettingsRow(
      pane,
      label: 'Row 75',
      stillWanted: () => wanted,
    );
    await tester.pump(const Duration(milliseconds: 16));
    wanted = false;

    final outcome = await settle(tester, reveal);

    expect(outcome?.$1, isFalse);
    expect(outcome!.$2, lessThan(3));
    expect(find.text('Row 75'), findsNothing);
  });

  testWidgets('gives up on a row it cannot find, scrolling back', (
    tester,
  ) async {
    await pumpPane(tester);
    scroll.jumpTo(300);
    await tester.pump();

    final outcome = await settle(
      tester,
      revealSettingsRow(
        pane,
        label: 'No such row',
        stillWanted: () => true,
        frameBudget: 60,
      ),
    );

    expect(outcome?.$1, isFalse);
    expect(scroll.position.pixels, 300);
  });

  testWidgets('stops when its pane goes away', (tester) async {
    await pumpPane(tester);
    final reveal = revealSettingsRow(
      pane,
      label: 'No such row',
      stillWanted: () => true,
      frameBudget: 1000,
    );
    await tester.pump(const Duration(milliseconds: 16));
    shown.value = false;

    final outcome = await settle(tester, reveal);

    expect(outcome?.$1, isFalse);
    expect(outcome!.$2, lessThan(5), reason: 'ran on without its pane');
  });

  testWidgets('a spring-back it did not start does not stop it', (
    tester,
  ) async {
    // The pane grows while scrolled to its end (a keyboard closing), which
    // leaves it past its new end and springs it back: a scroll, but nobody's.
    final pane = GlobalKey();
    final scroll = ScrollController();
    final height = ValueNotifier<double>(400);
    addTearDown(scroll.dispose);
    addTearDown(height.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<double>(
            valueListenable: height,
            builder: (context, h, _) => Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                height: h,
                child: KeyedSubtree(
                  key: pane,
                  child: ListView(
                    controller: scroll,
                    children: [
                      for (var i = 0; i < 30; i++)
                        ListTile(title: Text('Row $i')),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final reveal = revealSettingsRow(
      pane,
      label: 'No such row',
      stillWanted: () => true,
      frameBudget: 60,
    );
    bool? result;
    reveal.then((value) => result = value);
    for (var frame = 0; frame < 30; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (scroll.position.pixels == scroll.position.maxScrollExtent) break;
    }
    expect(
      scroll.position.pixels,
      scroll.position.maxScrollExtent,
      reason: 'the sweep never reached the end',
    );
    height.value = 560;
    for (var frame = 0; frame < 10; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(result, isNull, reason: 'stopped by a scroll it did not see begin');
    expect(await settle(tester, reveal), isNotNull);
  });

  testWidgets('a tap stops it, and it lets go of the input it watched', (
    tester,
  ) async {
    await pumpPane(tester);
    final routes = GestureBinding.instance.pointerRouter.debugGlobalRouteCount;
    final reveal = revealSettingsRow(
      pane,
      label: 'No such row',
      stillWanted: () => true,
      frameBudget: 1000,
    );
    // Past a double-click's second press (the next test).
    for (var frame = 0; frame < 25; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.tapAt(const Offset(5, 5));

    final outcome = await settle(tester, reveal);

    expect(outcome?.$1, isFalse);
    expect(outcome!.$2, lessThan(5), reason: 'the tap did not stop it');
    expect(
      GestureBinding.instance.pointerRouter.debugGlobalRouteCount,
      routes,
      reason: 'its pointer route outlived it',
    );
  });

  testWidgets('the second press of a double-click does not stop it', (
    tester,
  ) async {
    await pumpPane(tester);
    final reveal = revealSettingsRow(
      pane,
      label: 'Row 75',
      stillWanted: () => true,
    );
    await tester.pump(const Duration(milliseconds: 16));
    await tester.tapAt(tester.getCenter(find.byType(ListView)));

    final outcome = await settle(tester, reveal);

    expect(outcome?.$1, isTrue);
    expect(find.text('Row 75').hitTestable(), findsOneWidget);
  });

  testWidgets('a key press stops it', (tester) async {
    await pumpPane(tester);
    final reveal = revealSettingsRow(
      pane,
      label: 'Row 75',
      stillWanted: () => true,
    );
    await tester.pump(const Duration(milliseconds: 16));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);

    final outcome = await settle(tester, reveal);

    expect(outcome?.$1, isFalse);
    expect(find.text('Row 75'), findsNothing);
  });
}
