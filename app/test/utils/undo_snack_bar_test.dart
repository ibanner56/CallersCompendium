import 'dart:async';

import 'package:compendium_app/src/data/undo_prompt_duration_scope.dart';
import 'package:compendium_app/src/utils/app_scaffold_messenger.dart';
import 'package:compendium_app/src/utils/undo_snack_bar.dart';
import 'package:compendium_app/src/widgets/app_snack_bar_action.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/l10n_harness.dart';

/// Pumps a minimal Scaffold whose button shows an undo prompt via
/// [showUndoSnackBar], so we can exercise the helper's dismissal behavior in
/// isolation (issue #463).
Widget _harness({
  required bool accessibleNavigation,
  required FutureOr<void> Function() onUndo,
  Duration? duration = const Duration(seconds: 6),
  ValueNotifier<int>? undoSeconds,
}) {
  final app = MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: ElevatedButton(
            key: const ValueKey('show'),
            onPressed: () => showUndoSnackBar(
              ScaffoldMessenger.of(context),
              key: const ValueKey('undo-snackbar'),
              message: 'Item deleted.',
              undoLabel: 'Undo',
              undoFailedMessage: 'Undo failed.',
              accessibleNavigation: accessibleNavigation,
              duration: duration,
              onUndo: onUndo,
            ),
            child: const Text('show'),
          ),
        ),
      ),
    ),
  );
  // Above MaterialApp, where the app mounts it: the prompt reads it from the
  // ScaffoldMessenger's context.
  return undoSeconds == null
      ? app
      : UndoPromptDurationScope(notifier: undoSeconds, child: app);
}

Future<void> _showAndAwaitEntrance(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('show')));
  await tester.pump(); // enqueue the snackbar
  await tester.pump(const Duration(milliseconds: 300)); // finish entrance
}

void main() {
  group('showUndoSnackBar', () {
    testWidgets('default path auto-dismisses after its duration', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          accessibleNavigation: false,
          onUndo: () {},
          duration: const Duration(seconds: 3),
        ),
      );
      await _showAndAwaitEntrance(tester);
      expect(find.text('Item deleted.'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);

      // Advance past the duration: the auto-dismiss timer fires and the exit
      // animation removes the prompt.
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsNothing);
      expect(find.text('Item deleted.'), findsNothing);
    });

    testWidgets('Undo remains tappable before the timeout and fires onUndo', (
      tester,
    ) async {
      var undone = 0;
      await tester.pumpWidget(
        _harness(
          accessibleNavigation: false,
          onUndo: () => undone++,
          duration: const Duration(seconds: 3),
        ),
      );
      await _showAndAwaitEntrance(tester);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(undone, 1);
      expect(find.text('Undo'), findsNothing);
    });

    testWidgets('assistive path persists past its duration', (tester) async {
      await tester.pumpWidget(
        _harness(
          accessibleNavigation: true,
          onUndo: () {},
          duration: const Duration(seconds: 2),
        ),
      );
      await _showAndAwaitEntrance(tester);
      expect(find.text('Undo'), findsOneWidget);

      // Well beyond the duration: the timer fires but persist keeps the prompt
      // visible so assistive-tech users retain time to reach the action.
      await tester.pump(const Duration(seconds: 6));
      // Settled, so a prompt that had started to leave would be gone.
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsOneWidget);

      // Dismiss it explicitly so the persisting prompt doesn't linger.
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsNothing);
    });

    testWidgets('clears the current prompt so successive prompts do not stack', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          accessibleNavigation: false,
          onUndo: () {},
          duration: const Duration(seconds: 3),
        ),
      );
      await _showAndAwaitEntrance(tester);
      // Fire a second undoable action while the first prompt is still on screen.
      await tester.tap(find.byKey(const ValueKey('show')));
      await tester.pumpAndSettle();

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);
    });

    testWidgets('an Undo that throws asynchronously says it failed', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          accessibleNavigation: false,
          onUndo: () async {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            throw StateError('disk full');
          },
        ),
      );
      await _showAndAwaitEntrance(tester);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      // Reported, not escaped to the zone: the test would fail on an uncaught
      // async error.
      expect(
        find.byKey(const ValueKey('undo-failed-snackbar')),
        findsOneWidget,
      );
      expect(find.text('Undo failed.'), findsOneWidget);
      expect(find.text('Item deleted.'), findsNothing);
    });

    testWidgets('an Undo that throws synchronously says it failed', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          accessibleNavigation: false,
          onUndo: () => throw StateError('locked'),
        ),
      );
      await _showAndAwaitEntrance(tester);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      expect(find.text('Undo failed.'), findsOneWidget);
    });

    testWidgets('an Undo that succeeds shows no failure message', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(accessibleNavigation: false, onUndo: () async {}),
      );
      await _showAndAwaitEntrance(tester);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      expect(find.text('Undo failed.'), findsNothing);
    });
  });

  group('showUndoSnackBar timing', () {
    testWidgets('takes its duration from the Undo prompt setting', (
      tester,
    ) async {
      final seconds = ValueNotifier<int>(15);
      addTearDown(seconds.dispose);
      await tester.pumpWidget(
        _harness(
          accessibleNavigation: false,
          onUndo: () {},
          duration: null,
          undoSeconds: seconds,
        ),
      );
      await _showAndAwaitEntrance(tester);

      // Past the 10-second default, inside the chosen 15.
      await tester.pump(const Duration(seconds: 12));
      // Settled, so a prompt that had started to leave would be gone.
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsOneWidget);

      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsNothing);
    });

    testWidgets('the shortest choice counts from when the prompt is fully in', (
      tester,
    ) async {
      final seconds = ValueNotifier<int>(2);
      addTearDown(seconds.dispose);
      await tester.pumpWidget(
        _harness(
          accessibleNavigation: false,
          onUndo: () {},
          duration: null,
          undoSeconds: seconds,
        ),
      );
      await _showAndAwaitEntrance(tester);

      // 2.1 s after the prompt was shown, and 1.8 s after the frame that saw
      // its entrance complete (the 250 ms entrance ends inside the 300 ms
      // pump above): a timer that started when the prompt was first built
      // would have sent it out by now.
      await tester.pump(const Duration(milliseconds: 1800));
      expect(
        tester.widget<SnackBar>(find.byType(SnackBar)).animation!.status,
        AnimationStatus.completed,
        reason: 'still fully in, not on its way out',
      );

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsNothing);
    });

    testWidgets(
      '"Until I close it" never times out and offers a close button',
      (tester) async {
        final seconds = ValueNotifier<int>(kUndoPromptUntilDismissed);
        addTearDown(seconds.dispose);
        await tester.pumpWidget(
          _harness(
            accessibleNavigation: false,
            onUndo: () {},
            duration: null,
            undoSeconds: seconds,
          ),
        );
        await _showAndAwaitEntrance(tester);

        await tester.pump(const Duration(minutes: 10));
        // Settled, so a prompt that had started to leave would be gone.
        await tester.pumpAndSettle();
        expect(find.text('Undo'), findsOneWidget);

        final close = find.descendant(
          of: find.byType(SnackBar),
          matching: find.byIcon(Icons.close),
        );
        expect(close, findsOneWidget);
        await tester.tap(close);
        await tester.pumpAndSettle();
        expect(find.text('Undo'), findsNothing);
      },
    );

    testWidgets('a timed prompt shows no close button', (tester) async {
      await tester.pumpWidget(
        _harness(accessibleNavigation: false, onUndo: () {}),
      );
      await _showAndAwaitEntrance(tester);
      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.byIcon(Icons.close),
        ),
        findsNothing,
      );
      await tester.pumpAndSettle(const Duration(seconds: 7));
    });

    testWidgets(
      'stays while a mouse hovers it, and times out after it leaves',
      (tester) async {
        await tester.pumpWidget(
          _harness(
            accessibleNavigation: false,
            onUndo: () {},
            duration: const Duration(seconds: 3),
          ),
        );
        await _showAndAwaitEntrance(tester);

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(find.text('Item deleted.')));
        await tester.pump();

        // Far past its time while the pointer rests on it.
        await tester.pump(const Duration(seconds: 30));
        // Settled, so a prompt that had started to leave would be gone.
        await tester.pumpAndSettle();
        expect(find.text('Undo'), findsOneWidget);

        // Off the prompt: its full time starts again, then it goes.
        await mouse.moveTo(Offset.zero);
        await tester.pump(const Duration(seconds: 2));
        expect(find.text('Undo'), findsOneWidget);
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(find.text('Undo'), findsNothing);
      },
    );

    testWidgets('hovering the Undo button itself also holds it', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          accessibleNavigation: false,
          onUndo: () {},
          duration: const Duration(seconds: 3),
        ),
      );
      await _showAndAwaitEntrance(tester);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.text('Undo')));
      await tester.pump(const Duration(seconds: 30));
      // Settled, so a prompt that had started to leave would be gone.
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsOneWidget);
      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle(const Duration(seconds: 4));
    });

    testWidgets('stays while keyboard focus is on Undo, and times out after', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          accessibleNavigation: false,
          onUndo: () {},
          duration: const Duration(seconds: 3),
        ),
      );
      await _showAndAwaitEntrance(tester);

      final undoText = tester.element(find.text('Undo'));
      final undoFocus = Focus.of(undoText);
      undoFocus.requestFocus();
      await tester.pump();
      expect(undoFocus.hasPrimaryFocus, isTrue);

      await tester.pump(const Duration(seconds: 30));
      // Settled, so a prompt that had started to leave would be gone.
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsOneWidget);

      // Focus moves elsewhere: the full time starts again, then it goes.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Undo'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsNothing);
    });

    testWidgets('a touch on the prompt does not hold it', (tester) async {
      await tester.pumpWidget(
        _harness(
          accessibleNavigation: false,
          onUndo: () {},
          duration: const Duration(seconds: 3),
        ),
      );
      await _showAndAwaitEntrance(tester);

      final finger = await tester.startGesture(
        tester.getCenter(find.text('Item deleted.')),
      );
      await finger.moveBy(const Offset(1, 0));
      await tester.pump(const Duration(seconds: 4));
      await finger.up();
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsNothing);
    });
  });

  group('showUndoSnackBar across prompts and routes', () {
    testWidgets('a second prompt with the same key gets its own full time', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          accessibleNavigation: false,
          onUndo: () {},
          duration: const Duration(seconds: 3),
        ),
      );
      await _showAndAwaitEntrance(tester);
      await tester.pump(const Duration(seconds: 2));

      // The second prompt, same key, two seconds into the first one's three.
      await tester.tap(find.byKey(const ValueKey('show')));
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsOneWidget);

      // Past where the first prompt's time would have run out.
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsNothing);
    });

    Future<void> pumpPushed(WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              // A Scaffold under the route, with a bar that lifts its copy
              // of the prompt above where the visible copy sits.
              bottomNavigationBar: NavigationBar(
                destinations: const [
                  NavigationDestination(icon: Icon(Icons.home), label: 'a'),
                  NavigationDestination(icon: Icon(Icons.star), label: 'b'),
                ],
              ),
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => Scaffold(
                      body: Center(
                        child: ElevatedButton(
                          key: const ValueKey('show'),
                          onPressed: () => showUndoSnackBar(
                            ScaffoldMessenger.of(context),
                            message: 'Item deleted.',
                            undoLabel: 'Undo',
                            undoFailedMessage: 'Undo failed.',
                            accessibleNavigation: false,
                            duration: const Duration(seconds: 3),
                            onUndo: () {},
                          ),
                          child: const Text('show'),
                        ),
                      ),
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await _showAndAwaitEntrance(tester);
    }

    testWidgets('focus holds it with another Scaffold under the route', (
      tester,
    ) async {
      await pumpPushed(tester);
      final undoFocus = Focus.of(tester.element(find.text('Undo').last));
      undoFocus.requestFocus();
      await tester.pump();

      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsWidgets);

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsNothing);
    });

    testWidgets('hover holds it with another Scaffold under the route', (
      tester,
    ) async {
      await pumpPushed(tester);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      // The visible copy: the last one built is on the top route.
      await mouse.moveTo(tester.getCenter(find.text('Item deleted.').last));
      await tester.pump();

      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsWidgets);

      // Onto where the copy under the route sits: unseen, so it holds nothing.
      final hidden = tester.getCenter(
        find.text('Item deleted.', skipOffstage: false).first,
      );
      final shown = tester.getRect(find.text('Item deleted.').last);
      expect(shown.contains(hidden), isFalse);
      await mouse.moveTo(hidden);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsNothing);
    });
  });

  // F-03: on a long list a keyboard user can need some twenty Tab presses to
  // get from the control that deleted to the prompt's Undo.
  group('from the keyboard', () {
    /// A long list of rows, each with a Delete button that shows a prompt; a
    /// search field above it; and, when [nearerUndo] is given, a Ctrl-Z of
    /// the page's own (as the dance editor has) around the list.
    Widget listHarness({
      required ValueNotifier<int> undone,
      Duration duration = const Duration(seconds: 3),
      VoidCallback? nearerUndo,
      bool accessibleNavigation = false,
    }) {
      Widget list = Builder(
        builder: (context) => ListView(
          children: [
            for (var i = 0; i < 40; i++)
              ListTile(
                title: Text('Row $i'),
                onTap: () {},
                trailing: IconButton(
                  key: ValueKey('delete-$i'),
                  tooltip: 'Delete row $i',
                  icon: const Icon(Icons.delete),
                  onPressed: () => showUndoSnackBar(
                    ScaffoldMessenger.of(context),
                    key: const ValueKey('undo-snackbar'),
                    message: 'Row deleted.',
                    undoLabel: 'Undo',
                    undoFailedMessage: 'Undo failed.',
                    accessibleNavigation: accessibleNavigation,
                    duration: duration,
                    onUndo: () => undone.value++,
                  ),
                ),
              ),
          ],
        ),
      );
      if (nearerUndo != null) {
        list = CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.keyZ, control: true):
                nearerUndo,
          },
          child: list,
        );
      }
      return MaterialApp(
        home: Scaffold(
          appBar: AppBar(title: const Text('Rows')),
          body: Column(
            children: [
              const TextField(key: ValueKey('search')),
              Expanded(child: list),
            ],
          ),
        ),
      );
    }

    /// Deletes row 1 from the keyboard: focus its Delete button, press Enter.
    Future<void> deleteFromKeyboard(WidgetTester tester) async {
      // The icon sits inside the button's own Focus.
      Focus.of(
        tester.element(
          find.descendant(
            of: find.byKey(const ValueKey('delete-1')),
            matching: find.byIcon(Icons.delete),
          ),
        ),
      ).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Row deleted.'), findsOneWidget);
    }

    Future<void> pressUndoKey(WidgetTester tester, {bool meta = false}) async {
      final modifier = meta
          ? LogicalKeyboardKey.metaLeft
          : LogicalKeyboardKey.controlLeft;
      await tester.sendKeyDownEvent(modifier);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(modifier);
      await tester.pump();
    }

    // The platform's own undo key: Cmd-Z on a Mac, Ctrl-Z elsewhere, as a
    // text field's undo is. The other one is a text field's to ignore, and
    // the prompt's too.
    for (final (platform, meta) in [
      (TargetPlatform.android, false),
      (TargetPlatform.linux, false),
      (TargetPlatform.windows, false),
      (TargetPlatform.macOS, true),
    ]) {
      final key = meta ? 'Cmd-Z' : 'Ctrl-Z';
      final other = meta ? 'Ctrl-Z' : 'Cmd-Z';
      testWidgets('on ${platform.name}, $key presses Undo on the showing '
          'prompt, once; $other does not', (tester) async {
        final undone = ValueNotifier(0);
        addTearDown(undone.dispose);
        await tester.pumpWidget(listHarness(undone: undone));
        await deleteFromKeyboard(tester);

        await pressUndoKey(tester, meta: !meta);
        await tester.pumpAndSettle();
        expect(undone.value, 0, reason: other);
        expect(find.text('Row deleted.'), findsOneWidget);

        await pressUndoKey(tester, meta: meta);
        await tester.pumpAndSettle();
        expect(undone.value, 1);
        expect(find.text('Row deleted.'), findsNothing);

        // The prompt has gone, so the key has nothing left to undo.
        await pressUndoKey(tester, meta: meta);
        await tester.pumpAndSettle();
        expect(undone.value, 1);
      }, variant: TargetPlatformVariant.only(platform));
    }

    testWidgets('a prompt on a tab that is not showing answers no key, and '
        'keys pressed elsewhere do not keep it', (tester) async {
      final undone = ValueNotifier(0);
      addTearDown(undone.dispose);
      final tab = ValueNotifier(0);
      addTearDown(tab.dispose);
      // As the app's shell keeps its tabs: built, ticking, one of them shown,
      // each pane with a messenger of its own.
      await tester.pumpWidget(
        MaterialApp(
          home: ValueListenableBuilder<int>(
            valueListenable: tab,
            builder: (_, index, _) => IndexedStack(
              index: index,
              children: [
                ScaffoldMessenger(
                  child: Scaffold(
                    body: Builder(
                      builder: (context) => TextButton(
                        key: const ValueKey('delete-1'),
                        onPressed: () => showUndoSnackBar(
                          ScaffoldMessenger.of(context),
                          message: 'Row deleted.',
                          undoLabel: 'Undo',
                          undoFailedMessage: 'Undo failed.',
                          accessibleNavigation: false,
                          duration: const Duration(seconds: 3),
                          onUndo: () => undone.value++,
                        ),
                        child: const Text('Delete'),
                      ),
                    ),
                  ),
                ),
                ScaffoldMessenger(
                  child: Scaffold(
                    body: TextButton(
                      key: const ValueKey('other'),
                      onPressed: () {},
                      child: const Text('Other tab'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.text('Delete'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Row deleted.'), findsOneWidget);

      tab.value = 1;
      await tester.pump();
      Focus.of(tester.element(find.text('Other tab'))).requestFocus();
      await tester.pump();
      await pressUndoKey(tester);
      await tester.pump();
      expect(undone.value, 0, reason: 'the prompt is on a tab not showing');

      // Keys pressed for four seconds on the other tab: the hidden prompt's
      // three still run out.
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(seconds: 1));
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      }
      await tester.pumpAndSettle();
      tab.value = 0;
      await tester.pumpAndSettle();
      expect(find.text('Row deleted.'), findsNothing);
      expect(undone.value, 0);
    });

    testWidgets('the key pressed while a new prompt is still coming in, '
        'behind the last one leaving, undoes neither', (tester) async {
      final undone = ValueNotifier(0);
      addTearDown(undone.dispose);
      await tester.pumpWidget(listHarness(undone: undone));
      await deleteFromKeyboard(tester);
      // A second delete: the first prompt starts to leave, the second waits.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await pressUndoKey(tester);
      await tester.pumpAndSettle();
      expect(undone.value, 0);
      // The second prompt came in, and its Undo works once, by key.
      expect(find.text('Row deleted.'), findsOneWidget);
      await pressUndoKey(tester);
      await tester.pumpAndSettle();
      expect(undone.value, 1);
      expect(find.text('Row deleted.'), findsNothing);
    });

    testWidgets('the key and the Undo button run one undo between them, '
        'whichever comes first', (tester) async {
      final undone = ValueNotifier(0);
      addTearDown(undone.dispose);
      await tester.pumpWidget(listHarness(undone: undone));
      // The button, then the key while the prompt is still leaving.
      await deleteFromKeyboard(tester);
      await tester.tap(find.text('Undo'));
      await tester.pump(const Duration(milliseconds: 50));
      await pressUndoKey(tester);
      await tester.pumpAndSettle();
      expect(undone.value, 1);

      // The key, then the button while the prompt is still leaving.
      await deleteFromKeyboard(tester);
      await pressUndoKey(tester);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Undo'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(undone.value, 2);
    });

    testWidgets('the key works on a prompt that waits to be closed', (
      tester,
    ) async {
      final undone = ValueNotifier(0);
      addTearDown(undone.dispose);
      await tester.pumpWidget(
        listHarness(undone: undone, accessibleNavigation: true),
      );
      await deleteFromKeyboard(tester);
      await pressUndoKey(tester);
      await tester.pumpAndSettle();
      expect(undone.value, 1);
    });

    testWidgets('Ctrl-Z in a text field is left to the field', (tester) async {
      final undone = ValueNotifier(0);
      addTearDown(undone.dispose);
      await tester.pumpWidget(listHarness(undone: undone));
      await deleteFromKeyboard(tester);
      await tester.tap(find.byKey(const ValueKey('search')));
      await tester.pump();
      await pressUndoKey(tester);
      await tester.pump();
      expect(undone.value, 0);
      expect(find.text('Row deleted.'), findsOneWidget);
    });

    testWidgets("Ctrl-Z that a page binds itself is left to the page", (
      tester,
    ) async {
      final undone = ValueNotifier(0);
      addTearDown(undone.dispose);
      var pageUndos = 0;
      await tester.pumpWidget(
        listHarness(undone: undone, nearerUndo: () => pageUndos++),
      );
      await deleteFromKeyboard(tester);
      await pressUndoKey(tester);
      expect(pageUndos, 1);
      expect(undone.value, 0);
      expect(find.text('Row deleted.'), findsOneWidget);
    });

    testWidgets('a keyboard user tabbing toward Undo is not timed out '
        'mid-reach; the full time starts again after the last key', (
      tester,
    ) async {
      final undone = ValueNotifier(0);
      addTearDown(undone.dispose);
      await tester.pumpWidget(listHarness(undone: undone));
      await deleteFromKeyboard(tester);

      // Tab every two seconds for twelve seconds: four times the prompt's
      // three, and still far from the prompt on a forty-row list.
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(seconds: 2));
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(find.text('Row deleted.'), findsOneWidget, reason: 'tab $i');
      }
      final focused = FocusManager.instance.primaryFocus?.context;
      expect(
        focused == null ||
            find
                .descendant(
                  of: find.byType(SnackBar),
                  matching: find.byWidget(focused.widget),
                )
                .evaluate()
                .isEmpty,
        isTrue,
        reason: 'focus reached the prompt, so this is the focus hold',
      );

      // No key for a full three seconds: it goes.
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Row deleted.'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1100));
      await tester.pumpAndSettle();
      expect(find.text('Row deleted.'), findsNothing);
      expect(undone.value, 0);
    });
  });

  // Pre-release audit findings F-04 and E1-09.
  group('an earlier prompt\'s Undo', () {
    final body = GlobalKey();

    Future<ScaffoldMessengerState> pump(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(body: SizedBox.expand(key: body)),
        ),
      );
      return ScaffoldMessenger.of(body.currentContext!);
    }

    ScaffoldFeatureController<SnackBar, SnackBarClosedReason> show(
      ScaffoldMessengerState messenger,
      String name, {
      required FutureOr<void> Function() onUndo,
      bool onlyWayBack = false,
      bool replace = true,
      bool accessibleNavigation = false,
      VoidCallback? onGone,
    }) => showUndoSnackBar(
      messenger,
      message: '$name deleted.',
      undoLabel: 'Undo',
      undoFailedMessage: '$name failed.',
      accessibleNavigation: accessibleNavigation,
      duration: const Duration(seconds: 3),
      actionKey: ValueKey('undo-$name'),
      onUndo: onUndo,
      onlyWayBack: onlyWayBack,
      replace: replace,
      onGone: onGone,
    );

    testWidgets('is carried by the next prompt when it is the only way back; '
        'one Undo runs both, newest first', (tester) async {
      final messenger = await pump(tester);
      final ran = <String>[];
      show(messenger, 'A', onUndo: () => ran.add('A'), onlyWayBack: true);
      await tester.pumpAndSettle();
      show(messenger, 'B', onUndo: () => ran.add('B'), onlyWayBack: true);
      await tester.pumpAndSettle();
      show(messenger, 'C', onUndo: () => ran.add('C'));
      await tester.pumpAndSettle();

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('C deleted.'), findsOneWidget);
      expect(
        find.text('Undo also reverses 2 earlier changes.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('undo-C')));
      await tester.pumpAndSettle();
      expect(ran, ['C', 'B', 'A']);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('is replaced, as before, when something else brings it back', (
      tester,
    ) async {
      final messenger = await pump(tester);
      final ran = <String>[];
      show(messenger, 'A', onUndo: () => ran.add('A'));
      await tester.pumpAndSettle();
      show(messenger, 'B', onUndo: () => ran.add('B'), onlyWayBack: true);
      await tester.pumpAndSettle();
      expect(find.text('B deleted.'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('undo-B')));
      await tester.pumpAndSettle();
      expect(ran, ['B']);
    });

    testWidgets('goes when the prompt carrying it times out, and only then', (
      tester,
    ) async {
      final messenger = await pump(tester);
      final ran = <String>[];
      var gone = 0;
      show(
        messenger,
        'A',
        onUndo: () => ran.add('A'),
        onlyWayBack: true,
        onGone: () => gone++,
      );
      await tester.pumpAndSettle();
      show(messenger, 'B', onUndo: () => ran.add('B'), onlyWayBack: true);
      await tester.pumpAndSettle();
      expect(gone, 0, reason: 'B carries it');

      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      expect(gone, 1);
      expect(ran, isEmpty);

      // Gone means gone: a later prompt carries nothing.
      show(messenger, 'C', onUndo: () => ran.add('C'), onlyWayBack: true);
      await tester.pumpAndSettle();
      expect(find.text('C deleted.'), findsOneWidget);
    });

    testWidgets('an undo that ran is neither gone nor carried', (tester) async {
      final messenger = await pump(tester);
      final ran = <String>[];
      var gone = 0;
      show(
        messenger,
        'A',
        onUndo: () => ran.add('A'),
        onlyWayBack: true,
        onGone: () => gone++,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('undo-A')));
      await tester.pumpAndSettle();
      show(messenger, 'B', onUndo: () => ran.add('B'), onlyWayBack: true);
      await tester.pumpAndSettle();
      expect(find.text('B deleted.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('undo-B')));
      await tester.pumpAndSettle();
      expect(ran, ['A', 'B']);
      expect(gone, 0);
    });

    testWidgets('a carried undo that fails does not stop the others', (
      tester,
    ) async {
      final messenger = await pump(tester);
      final ran = <String>[];
      show(
        messenger,
        'A',
        onUndo: () => throw StateError('disk full'),
        onlyWayBack: true,
      );
      await tester.pumpAndSettle();
      show(messenger, 'B', onUndo: () => ran.add('B'), onlyWayBack: true);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('undo-B')));
      await tester.pumpAndSettle();
      expect(ran, ['B']);
      expect(find.text('A failed.'), findsOneWidget);
    });

    testWidgets('a prompt waiting with replace false is not dropped unseen by '
        'a later prompt; it waits behind that one instead', (tester) async {
      final messenger = await pump(tester);
      final ran = <String>[];
      show(
        messenger,
        'A',
        onUndo: () => ran.add('A'),
        onlyWayBack: true,
        accessibleNavigation: true,
      );
      await tester.pumpAndSettle();
      show(messenger, 'S', onUndo: () => ran.add('S'), replace: false);
      await tester.pumpAndSettle();
      show(messenger, 'B', onUndo: () => ran.add('B'), onlyWayBack: true);
      await tester.pumpAndSettle();
      expect(find.text('B deleted.'), findsOneWidget);
      expect(find.text('S deleted.'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('undo-B')));
      await tester.pumpAndSettle();
      expect(ran, ['B', 'A']);
      expect(find.text('S deleted.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('undo-S')));
      await tester.pumpAndSettle();
      expect(ran, ['B', 'A', 'S']);
    });

    testWidgets('comes back on its own when the app closes the prompt '
        'carrying it', (tester) async {
      final messenger = await pump(tester);
      final ran = <String>[];
      var gone = 0;
      show(
        messenger,
        'A',
        onUndo: () => ran.add('A'),
        onlyWayBack: true,
        onGone: () => gone++,
      );
      await tester.pumpAndSettle();
      // The owner of the next prompt closes it (as the dance editor closes
      // its figure-bars notice on the next edit).
      final b = show(messenger, 'B', onUndo: () => ran.add('B'));
      await tester.pumpAndSettle();
      expect(find.text('Undo also reverses 1 earlier change.'), findsOneWidget);
      b.close();
      await tester.pumpAndSettle();
      expect(find.text('A deleted.'), findsOneWidget);
      expect(gone, 0);

      // And again behind a plain message that clears the queue.
      messenger
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('Saved.')));
      await tester.pumpAndSettle();
      expect(find.text('Saved.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('A deleted.'), findsOneWidget);

      // Shown again without the original's keys.
      expect(find.byType(SnackBar), findsOneWidget);
      await tester.tap(find.widgetWithText(AppSnackBarAction, 'Undo'));
      await tester.pumpAndSettle();
      expect(ran, ['A']);
      expect(gone, 0);
    });

    testWidgets('a prompt still waiting when a plain message clears the queue '
        'is offered again behind that message', (tester) async {
      // The app's own messenger, which says what it drops.
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => AppScaffoldMessenger(child: child!),
          home: Scaffold(body: SizedBox.expand(key: body)),
        ),
      );
      final messenger = ScaffoldMessenger.of(body.currentContext!);
      final ran = <String>[];
      var gone = 0;
      show(
        messenger,
        'A',
        onUndo: () => ran.add('A'),
        onlyWayBack: true,
        onGone: () => gone++,
      );
      await tester.pumpAndSettle();
      show(messenger, 'B', onUndo: () => ran.add('B'), onlyWayBack: true);
      // A is still leaving, B waits behind it: a plain message clears both.
      await tester.pump();
      messenger
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('Saved.')));
      await tester.pumpAndSettle();
      expect(find.text('Saved.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('B deleted.'), findsOneWidget);
      expect(find.text('Undo also reverses 1 earlier change.'), findsOneWidget);

      await tester.tap(find.widgetWithText(AppSnackBarAction, 'Undo'));
      await tester.pumpAndSettle();
      expect(ran, ['B', 'A']);
      expect(gone, 0);
    });

    testWidgets('a waiting replace-false prompt a plain message clears comes '
        'back with a working Undo', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => AppScaffoldMessenger(child: child!),
          home: Scaffold(body: SizedBox.expand(key: body)),
        ),
      );
      final messenger = ScaffoldMessenger.of(body.currentContext!);
      final ran = <String>[];
      var gone = 0;
      show(
        messenger,
        'A',
        onUndo: () => ran.add('A'),
        accessibleNavigation: true,
      );
      await tester.pumpAndSettle();
      show(
        messenger,
        'S',
        onUndo: () => ran.add('S'),
        replace: false,
        onGone: () => gone++,
      );
      await tester.pumpAndSettle();
      messenger
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('Saved.')));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('S deleted.'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('undo-S')));
      await tester.pumpAndSettle();
      expect(ran, ['S']);
      expect(gone, 0);
    });

    testWidgets('goes with a messenger that is taken away with no messenger '
        'above it', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AppScaffoldMessenger(
            child: Scaffold(body: SizedBox.expand(key: body)),
          ),
        ),
      );
      final messenger = ScaffoldMessenger.of(body.currentContext!);
      var gone = 0;
      show(
        messenger,
        'A',
        onUndo: () {},
        onlyWayBack: true,
        onGone: () => gone++,
      );
      await tester.pumpAndSettle();
      // The whole app goes, the messengers above it with it.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(gone, 1);
    });

    group('in a split view\'s pane', () {
      // Two panes, each with its own messenger, while the window is wide; one
      // pane under the app's messenger once it narrows, as the collection
      // and programs shells lay themselves out.
      final pane = GlobalKey();
      final single = GlobalKey();

      Future<ScaffoldMessengerState> pumpSplit(WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(1000, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            builder: (context, child) => AppScaffoldMessenger(child: child!),
            home: LayoutBuilder(
              builder: (context, constraints) => constraints.maxWidth >= 800
                  ? Row(
                      children: [
                        Expanded(
                          child: AppScaffoldMessenger(
                            child: Scaffold(body: SizedBox.expand(key: pane)),
                          ),
                        ),
                        Expanded(
                          child: AppScaffoldMessenger(
                            child: Scaffold(body: Container()),
                          ),
                        ),
                      ],
                    )
                  : Scaffold(body: SizedBox.expand(key: single)),
            ),
          ),
        );
        return ScaffoldMessenger.of(pane.currentContext!);
      }

      Future<void> narrow(WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(500, 800));
        await tester.pumpAndSettle();
        expect(pane.currentContext, isNull, reason: 'the pane has gone');
      }

      testWidgets('a delete with no other way back is offered again in the '
          'outer messenger when the window narrows to one pane', (
        tester,
      ) async {
        final messenger = await pumpSplit(tester);
        final ran = <String>[];
        var gone = 0;
        show(
          messenger,
          'A',
          onUndo: () => ran.add('A'),
          onlyWayBack: true,
          onGone: () => gone++,
        );
        await tester.pumpAndSettle();
        await narrow(tester);

        expect(find.text('A deleted.'), findsOneWidget);
        expect(gone, 0);
        await tester.tap(find.widgetWithText(AppSnackBarAction, 'Undo'));
        await tester.pumpAndSettle();
        expect(ran, ['A']);
        expect(gone, 0, reason: 'it ran');
      });

      // A prompt the user let go is still going out when the pane goes,
      // with or without a later prompt shown in the pane meanwhile: it is
      // not offered again in the outer messenger, and its onGone runs.
      for (final replaced in [false, true]) {
        testWidgets(
          'a delete with no other way back that timed out is not offered '
          'again when the window narrows as it goes out'
          '${replaced ? ', after another prompt replaced it' : ''}',
          (tester) async {
            final messenger = await pumpSplit(tester);
            var gone = 0;
            show(
              messenger,
              'A',
              onUndo: () {},
              onlyWayBack: true,
              onGone: () => gone++,
            );
            await tester.pumpAndSettle();
            // It times out three seconds after the frame it came in on.
            await tester.pump(const Duration(seconds: 3));
            await tester.pump(const Duration(milliseconds: 100));
            expect(
              find.text('A deleted.'),
              findsOneWidget,
              reason: 'going out',
            );
            if (replaced) show(messenger, 'B', onUndo: () {});
            await narrow(tester);

            expect(find.text('A deleted.'), findsNothing);
            expect(find.text('B deleted.'), findsNothing);
            expect(gone, 1);
          },
        );
      }

      testWidgets('its onGone runs once the prompt offering it again times '
          'out, not when the pane goes; an Undo with another way back goes '
          'with the pane', (tester) async {
        final messenger = await pumpSplit(tester);
        var gone = 0;
        var otherGone = 0;
        show(
          messenger,
          'A',
          onUndo: () {},
          onlyWayBack: true,
          onGone: () => gone++,
        );
        await tester.pumpAndSettle();
        show(messenger, 'B', onUndo: () {}, onGone: () => otherGone++);
        await tester.pumpAndSettle();
        await narrow(tester);

        expect(otherGone, 1);
        expect(gone, 0);
        expect(find.text('A deleted.'), findsOneWidget);
        expect(find.text('B deleted.'), findsNothing);
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
        expect(find.byType(SnackBar), findsNothing);
        expect(gone, 1);
      });
    });

    testWidgets('a plain message shown a frame after a clear is not held '
        'behind the Undo that clear brought back', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => AppScaffoldMessenger(child: child!),
          home: Scaffold(body: SizedBox.expand(key: body)),
        ),
      );
      final messenger = ScaffoldMessenger.of(body.currentContext!);
      final ran = <String>[];
      // Never times out, as under a screen reader.
      show(
        messenger,
        'A',
        onUndo: () => ran.add('A'),
        onlyWayBack: true,
        accessibleNavigation: true,
      );
      await tester.pumpAndSettle();

      // The program screens' failed-undo idiom: replace the prompt showing,
      // then show the message on the next frame.
      messenger
        ..clearSnackBars()
        ..removeCurrentSnackBar();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        messenger.showSnackBar(const SnackBar(content: Text('Failed.')));
      });
      await tester.pumpAndSettle();
      expect(find.text('Failed.'), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('Failed.'), findsNothing);
      expect(find.text('A deleted.'), findsOneWidget);
      await tester.tap(find.widgetWithText(AppSnackBarAction, 'Undo'));
      await tester.pumpAndSettle();
      expect(ran, ['A']);
    });

    testWidgets('a waiting replace-false prompt a clear puts back gives way '
        'to a plain message shown a frame later', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => AppScaffoldMessenger(child: child!),
          home: Scaffold(body: SizedBox.expand(key: body)),
        ),
      );
      final messenger = ScaffoldMessenger.of(body.currentContext!);
      final ran = <String>[];
      show(messenger, 'P', onUndo: () => ran.add('P'));
      await tester.pumpAndSettle();
      // The startup message, waiting; never times out, as under a screen
      // reader.
      show(
        messenger,
        'S',
        onUndo: () => ran.add('S'),
        replace: false,
        accessibleNavigation: true,
      );
      await tester.pumpAndSettle();

      messenger
        ..clearSnackBars()
        ..removeCurrentSnackBar();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        messenger.showSnackBar(const SnackBar(content: Text('Failed.')));
      });
      await tester.pumpAndSettle();
      expect(find.text('Failed.'), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('S deleted.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('undo-S')));
      await tester.pumpAndSettle();
      expect(ran, ['S']);
    });

    // Decision sheet question 83: the message comes while the Undo the
    // clear brought back still waits behind another snackbar. However that
    // one leaves (timing out, or taken out at once as a screen reader has
    // it, or swiped away), the message goes next, and the Undo after it.
    for (final (screenReader, swiped) in [
      (false, false),
      (true, false),
      (false, true),
    ]) {
      testWidgets(
        'a plain message shown while the Undo a clear brought back still '
        'waits behind another goes ahead of it'
        '${screenReader ? ', with a screen reader on' : ''}'
        '${swiped ? ', when the one ahead is swiped away' : ''}',
        (tester) async {
          await tester.pumpWidget(
            MaterialApp(
              localizationsDelegates: testLocalizationsDelegates,
              supportedLocales: testSupportedLocales,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(accessibleNavigation: screenReader),
                child: AppScaffoldMessenger(child: child!),
              ),
              home: Scaffold(body: SizedBox.expand(key: body)),
            ),
          );
          final messenger = ScaffoldMessenger.of(body.currentContext!);
          final ran = <String>[];
          // Never times out, as under a screen reader.
          show(
            messenger,
            'A',
            onUndo: () => ran.add('A'),
            onlyWayBack: true,
            accessibleNavigation: true,
          );
          await tester.pumpAndSettle();

          messenger
            ..clearSnackBars()
            ..showSnackBar(const SnackBar(content: Text('Saved.')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          messenger.showSnackBar(const SnackBar(content: Text('Failed.')));
          await tester.pumpAndSettle();
          expect(find.text('Saved.'), findsOneWidget);
          expect(find.text('A deleted.'), findsNothing);

          if (swiped) {
            messenger.removeCurrentSnackBar(reason: SnackBarClosedReason.swipe);
          } else {
            await tester.pump(const Duration(seconds: 4));
          }
          await tester.pumpAndSettle();
          expect(find.text('Saved.'), findsNothing);
          expect(find.text('Failed.'), findsOneWidget);
          expect(find.text('A deleted.'), findsNothing);

          await tester.pump(const Duration(seconds: 4));
          await tester.pumpAndSettle();
          expect(find.text('Failed.'), findsNothing);
          expect(find.text('A deleted.'), findsOneWidget);
          await tester.tap(find.widgetWithText(AppSnackBarAction, 'Undo'));
          await tester.pumpAndSettle();
          expect(ran, ['A']);
        },
      );
    }

    // A prompt the user let go, timing out or closed, that is still going
    // out when the next prompt comes: the next one does not carry its Undo.
    for (final timedOut in [true, false]) {
      testWidgets('an Undo that is the only way back, '
          '${timedOut ? 'timed out' : 'closed by the user'}, is not carried by '
          'a prompt shown as it goes', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            builder: (context, child) => AppScaffoldMessenger(child: child!),
            home: Scaffold(body: SizedBox.expand(key: body)),
          ),
        );
        final messenger = ScaffoldMessenger.of(body.currentContext!);
        final ran = <String>[];
        var gone = 0;
        show(
          messenger,
          'A',
          onUndo: () => ran.add('A'),
          onlyWayBack: true,
          accessibleNavigation: !timedOut,
          onGone: () => gone++,
        );
        await tester.pumpAndSettle();
        if (timedOut) {
          // As in the test above: it times out three seconds after the
          // frame it came in on.
          await tester.pump(const Duration(seconds: 3));
        } else {
          // What its close button does.
          messenger.hideCurrentSnackBar(reason: SnackBarClosedReason.dismiss);
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('A deleted.'), findsOneWidget, reason: 'going out');

        show(messenger, 'B', onUndo: () => ran.add('B'));
        await tester.pumpAndSettle();
        expect(find.text('B deleted.'), findsOneWidget);
        expect(find.textContaining('earlier change'), findsNothing);
        expect(gone, 1);
        await tester.tap(find.widgetWithText(AppSnackBarAction, 'Undo'));
        await tester.pumpAndSettle();
        expect(ran, ['B']);
      });
    }

    // With a time limit (no screen reader, and not "Until I close it"), the
    // Undo gives way the same, then comes in and times out.
    testWidgets('the Undo a clear brought back, with a time limit, gives way '
        'to a plain message waiting behind it, then times out', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => AppScaffoldMessenger(child: child!),
          home: Scaffold(body: SizedBox.expand(key: body)),
        ),
      );
      final messenger = ScaffoldMessenger.of(body.currentContext!);
      var gone = 0;
      show(
        messenger,
        'A',
        onUndo: () {},
        onlyWayBack: true,
        onGone: () => gone++,
      );
      await tester.pumpAndSettle();

      messenger
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('Saved.')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      messenger.showSnackBar(const SnackBar(content: Text('Failed.')));
      await tester.pumpAndSettle();
      expect(find.text('Saved.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Failed.'), findsOneWidget);
      expect(find.text('A deleted.'), findsNothing);

      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('A deleted.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      expect(gone, 1);
    });

    // Giving way gains nothing if the message would still wait behind one
    // the user must close: a message with an action, or an Undo prompt with
    // no time limit that was not offered again (which does not give way).
    // The Undo stays, even with no time limit, as under a screen reader.
    for (final (screenReader, reviewAhead) in [
      (false, true),
      (true, true),
      (false, false),
      (true, false),
    ]) {
      testWidgets(
        'the Undo a clear brought back stays ahead of a plain message behind '
        '${reviewAhead ? 'a message with an action' : 'an Undo prompt with no time limit'}'
        '${screenReader ? ', with a screen reader on' : ''}',
        (tester) async {
          await tester.pumpWidget(
            MaterialApp(
              localizationsDelegates: testLocalizationsDelegates,
              supportedLocales: testSupportedLocales,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(accessibleNavigation: screenReader),
                child: AppScaffoldMessenger(child: child!),
              ),
              home: Scaffold(body: SizedBox.expand(key: body)),
            ),
          );
          final messenger = ScaffoldMessenger.of(body.currentContext!);
          show(
            messenger,
            'A',
            onUndo: () {},
            onlyWayBack: true,
            accessibleNavigation: true,
          );
          await tester.pumpAndSettle();

          messenger
            ..clearSnackBars()
            ..showSnackBar(const SnackBar(content: Text('Saved.')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          if (reviewAhead) {
            messenger.showSnackBar(
              SnackBar(
                content: const Text('New events.'),
                action: SnackBarAction(label: 'Review', onPressed: () {}),
              ),
            );
          } else {
            show(
              messenger,
              'S',
              onUndo: () {},
              replace: false,
              accessibleNavigation: true,
            );
          }
          messenger.showSnackBar(const SnackBar(content: Text('Failed.')));
          await tester.pumpAndSettle();
          expect(find.text('Saved.'), findsOneWidget);
          await tester.pump(const Duration(seconds: 4));
          await tester.pumpAndSettle();
          expect(find.text('A deleted.'), findsOneWidget);
          expect(find.text('Failed.'), findsNothing);
        },
      );
    }

    // Two Undos brought back by the same clear, under a screen reader (no
    // time limit): each gives way in turn, so the message is not held
    // behind the first until the user closes it.
    testWidgets('a plain message goes ahead of two Undos a clear brought '
        'back, with a screen reader on', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(accessibleNavigation: true),
            child: AppScaffoldMessenger(child: child!),
          ),
          home: Scaffold(body: SizedBox.expand(key: body)),
        ),
      );
      final messenger = ScaffoldMessenger.of(body.currentContext!);
      show(
        messenger,
        'A',
        onUndo: () {},
        onlyWayBack: true,
        accessibleNavigation: true,
      );
      await tester.pumpAndSettle();
      show(
        messenger,
        'S',
        onUndo: () {},
        replace: false,
        accessibleNavigation: true,
      );
      await tester.pumpAndSettle();

      messenger
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('Saved.')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      messenger.showSnackBar(const SnackBar(content: Text('Failed.')));
      await tester.pumpAndSettle();
      expect(find.text('Saved.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Failed.'), findsOneWidget);
      expect(find.text('A deleted.'), findsNothing);
      expect(find.text('S deleted.'), findsNothing);
    });

    // An Undo prompt waiting behind the message does not keep the Undo the
    // clear brought back from giving way to it.
    testWidgets('a plain message with an Undo prompt behind it still goes '
        'ahead of the Undo a clear brought back', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => AppScaffoldMessenger(child: child!),
          home: Scaffold(body: SizedBox.expand(key: body)),
        ),
      );
      final messenger = ScaffoldMessenger.of(body.currentContext!);
      show(
        messenger,
        'A',
        onUndo: () {},
        onlyWayBack: true,
        accessibleNavigation: true,
      );
      await tester.pumpAndSettle();

      messenger
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('Saved.')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      messenger.showSnackBar(const SnackBar(content: Text('Failed.')));
      show(messenger, 'P', onUndo: () {}, replace: false);
      await tester.pumpAndSettle();
      expect(find.text('Saved.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Failed.'), findsOneWidget);
      expect(find.text('A deleted.'), findsNothing);
    });

    // A snackbar that stays until it is closed would hold the Undo as long:
    // the Undo does not give way to it, whether it is shown while the Undo is
    // at the front or before.
    testWidgets('the Undo a clear brought back does not give way to a '
        'message that stays until it is closed', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => AppScaffoldMessenger(child: child!),
          home: Scaffold(body: SizedBox.expand(key: body)),
        ),
      );
      final messenger = ScaffoldMessenger.of(body.currentContext!);
      SnackBar review(String text) => SnackBar(
        content: Text(text),
        action: SnackBarAction(label: 'Review', onPressed: () {}),
      );
      for (final atFront in [false, true]) {
        show(
          messenger,
          'A',
          onUndo: () {},
          onlyWayBack: true,
          accessibleNavigation: true,
        );
        await tester.pumpAndSettle();
        expect(find.text('A deleted.'), findsOneWidget);

        if (atFront) {
          messenger
            ..clearSnackBars()
            ..removeCurrentSnackBar();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            messenger.showSnackBar(review('New events.'));
          });
        } else {
          messenger
            ..clearSnackBars()
            ..showSnackBar(const SnackBar(content: Text('Saved.')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          messenger.showSnackBar(review('New events.'));
          await tester.pumpAndSettle();
          expect(find.text('Saved.'), findsOneWidget);
          await tester.pump(const Duration(seconds: 4));
        }
        await tester.pumpAndSettle();
        expect(find.text('A deleted.'), findsOneWidget, reason: '$atFront');
        expect(find.text('New events.'), findsNothing, reason: '$atFront');

        // Closing the Undo lets the message in; then it is closed too.
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(find.text('New events.'), findsOneWidget, reason: '$atFront');
        messenger.hideCurrentSnackBar();
        await tester.pumpAndSettle();
        expect(find.byType(SnackBar), findsNothing, reason: '$atFront');
      }
    });

    // Giving way puts the Undo at the back. An Undo with a time limit
    // therefore stays if something waiting would hold it until the user
    // closes that (a message with an action, or an Undo prompt with no time
    // limit), even with a plain message ahead of that one. An Undo with no
    // time limit waits for the user anyway, and gives way.
    for (final (timed, reviewBehind) in [
      (true, true),
      (true, false),
      (false, true),
      (false, false),
    ]) {
      testWidgets('the Undo a clear brought back, '
          '${timed ? 'with' : 'with no'} time limit, '
          '${timed ? 'stays ahead of' : 'gives way to'} a plain message with '
          '${reviewBehind ? 'a message with an action' : 'an Undo prompt with no time limit'} '
          'behind it', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            builder: (context, child) => AppScaffoldMessenger(child: child!),
            home: Scaffold(body: SizedBox.expand(key: body)),
          ),
        );
        final messenger = ScaffoldMessenger.of(body.currentContext!);
        show(
          messenger,
          'A',
          onUndo: () {},
          onlyWayBack: true,
          accessibleNavigation: !timed,
        );
        await tester.pumpAndSettle();

        messenger
          ..clearSnackBars()
          ..showSnackBar(const SnackBar(content: Text('Saved.')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        messenger.showSnackBar(const SnackBar(content: Text('Failed.')));
        if (reviewBehind) {
          messenger.showSnackBar(
            SnackBar(
              content: const Text('New events.'),
              action: SnackBarAction(label: 'Review', onPressed: () {}),
            ),
          );
        } else {
          show(
            messenger,
            'P',
            onUndo: () {},
            replace: false,
            accessibleNavigation: true,
          );
        }
        await tester.pumpAndSettle();
        expect(find.text('Saved.'), findsOneWidget);
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
        expect(find.text('A deleted.'), timed ? findsOneWidget : findsNothing);
        expect(find.text('Failed.'), timed ? findsNothing : findsOneWidget);
      });
    }

    // Two prompts offered again, with nothing else waiting, do not give way
    // to each other: one comes in. (Giving way to an Undo prompt would loop
    // for ever, in microtasks; the messenger here fails the test instead.)
    testWidgets('two Undos a clear brought back do not give way to each '
        'other', (tester) async {
      late _BoundedMessengerState bounded;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => _BoundedMessenger(
            onState: (state) => bounded = state,
            child: child!,
          ),
          home: Scaffold(body: SizedBox.expand(key: body)),
        ),
      );
      final messenger = ScaffoldMessenger.of(body.currentContext!);
      show(messenger, 'A', onUndo: () {}, onlyWayBack: true);
      await tester.pumpAndSettle();
      show(messenger, 'S', onUndo: () {}, replace: false);
      await tester.pumpAndSettle();

      // The program screens' idiom, with no message after it: both come back.
      messenger
        ..clearSnackBars()
        ..removeCurrentSnackBar();
      await tester.pumpAndSettle();
      expect(bounded.shows, 4);
      expect(
        find.text('A deleted.').evaluate().length +
            find.text('S deleted.').evaluate().length,
        1,
      );
    });

    // A prompt the user closes as it comes back is gone, even if a message
    // arrives while it is going out: shown on its own, or after a clear, as
    // most of the app's messages are (the clear hides the prompt again).
    for (final clears in [false, true]) {
      testWidgets(
        'the Undo a clear brought back, closed by the user as it comes in, '
        'is not offered again by a message shown '
        '${clears ? 'after a clear ' : ''}as it goes',
        (tester) async {
          await tester.pumpWidget(
            MaterialApp(
              localizationsDelegates: testLocalizationsDelegates,
              supportedLocales: testSupportedLocales,
              builder: (context, child) => AppScaffoldMessenger(child: child!),
              home: Scaffold(body: SizedBox.expand(key: body)),
            ),
          );
          final messenger = ScaffoldMessenger.of(body.currentContext!);
          var gone = 0;
          // No time limit, so it shows a close button ("Until I close it").
          show(
            messenger,
            'A',
            onUndo: () {},
            onlyWayBack: true,
            accessibleNavigation: true,
            onGone: () => gone++,
          );
          await tester.pumpAndSettle();
          messenger
            ..clearSnackBars()
            ..removeCurrentSnackBar();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(find.text('A deleted.'), findsOneWidget, reason: 'coming in');

          // What its close button does.
          messenger.hideCurrentSnackBar(reason: SnackBarClosedReason.dismiss);
          await tester.pump(const Duration(milliseconds: 50));
          if (clears) messenger.clearSnackBars();
          messenger.showSnackBar(const SnackBar(content: Text('Saved.')));
          // Left to finish going out, not cut off by the message.
          await tester.pump();
          expect(find.text('A deleted.'), findsOneWidget, reason: 'going out');
          await tester.pumpAndSettle();
          expect(find.text('Saved.'), findsOneWidget);
          await tester.pump(const Duration(seconds: 5));
          await tester.pumpAndSettle();
          expect(find.byType(SnackBar), findsNothing);
          expect(gone, 1);
        },
      );
    }

    // Likewise a prompt that has timed out: a clear as it goes out hides it
    // again, which is not the app closing it.
    testWidgets('an Undo that is the only way back, timed out, is not offered '
        'again by a message shown after a clear as it goes', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => AppScaffoldMessenger(child: child!),
          home: Scaffold(body: SizedBox.expand(key: body)),
        ),
      );
      final messenger = ScaffoldMessenger.of(body.currentContext!);
      var gone = 0;
      show(
        messenger,
        'A',
        onUndo: () {},
        onlyWayBack: true,
        onGone: () => gone++,
      );
      // Its time runs from the frame it has come in on, the last one
      // pumpAndSettle pumps: it times out three seconds later, and is going
      // out 100 ms after that.
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('A deleted.'), findsOneWidget, reason: 'going out');

      messenger
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('Saved.')));
      await tester.pumpAndSettle();
      expect(find.text('Saved.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      expect(gone, 1);
    });

    testWidgets('a message shown behind a prompt stays behind it when the '
        'prompt was not offered again, or has come in', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => AppScaffoldMessenger(child: child!),
          home: Scaffold(body: SizedBox.expand(key: body)),
        ),
      );
      final messenger = ScaffoldMessenger.of(body.currentContext!);

      // A new prompt, still coming in: the message waits behind it.
      show(messenger, 'A', onUndo: () {}, onlyWayBack: true);
      messenger.showSnackBar(const SnackBar(content: Text('Saved.')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('A deleted.'), findsOneWidget);
      expect(find.text('Saved.'), findsNothing);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Saved.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);

      // Offered again, and come in: the message waits behind it too.
      show(
        messenger,
        'B',
        onUndo: () {},
        onlyWayBack: true,
        accessibleNavigation: true,
      );
      await tester.pumpAndSettle();
      final c = show(messenger, 'C', onUndo: () {});
      await tester.pumpAndSettle();
      c.close();
      await tester.pumpAndSettle();
      expect(find.text('B deleted.'), findsOneWidget, reason: 'offered again');
      messenger.showSnackBar(const SnackBar(content: Text('Later.')));
      await tester.pumpAndSettle();
      expect(find.text('B deleted.'), findsOneWidget);
      expect(find.text('Later.'), findsNothing);
    });

    testWidgets('closed by the user, it is gone', (tester) async {
      final messenger = await pump(tester);
      var gone = 0;
      show(
        messenger,
        'A',
        onUndo: () {},
        onlyWayBack: true,
        accessibleNavigation: true,
        onGone: () => gone++,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      expect(gone, 1);
    });

    testWidgets('with replace false, the new prompt waits behind it, and the '
        'undo key stays with the one showing', (tester) async {
      final messenger = await pump(tester);
      final ran = <String>[];
      show(
        messenger,
        'A',
        onUndo: () => ran.add('A'),
        accessibleNavigation: true,
      );
      await tester.pumpAndSettle();
      show(messenger, 'B', onUndo: () => ran.add('B'), replace: false);
      await tester.pumpAndSettle();
      expect(find.text('A deleted.'), findsOneWidget);
      expect(find.text('B deleted.'), findsNothing);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(ran, ['A']);
      expect(find.text('B deleted.'), findsOneWidget);

      // Once in, the waiting prompt takes the key.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(ran, ['A', 'B']);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
  });
}

/// An [AppScaffoldMessenger] that counts the snackbars shown, and fails the
/// test past [_BoundedMessengerState.limit] rather than let snackbars that
/// keep showing each other again hang it.
class _BoundedMessenger extends AppScaffoldMessenger {
  const _BoundedMessenger({required this.onState, required super.child});

  final void Function(_BoundedMessengerState) onState;

  @override
  ScaffoldMessengerState createState() => _BoundedMessengerState();
}

class _BoundedMessengerState extends AppScaffoldMessengerState {
  static const limit = 20;
  var shows = 0;

  @override
  void initState() {
    super.initState();
    (widget as _BoundedMessenger).onState(this);
  }

  @override
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showSnackBar(
    SnackBar snackBar, {
    AnimationStyle? snackBarAnimationStyle,
  }) {
    if (++shows > limit) {
      throw StateError('More than $limit snackbars shown: they loop');
    }
    return super.showSnackBar(
      snackBar,
      snackBarAnimationStyle: snackBarAnimationStyle,
    );
  }
}
