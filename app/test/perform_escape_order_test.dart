// One Esc order in both Perform views (#3130, audit proposal P5; the
// maintainer's decision of 2026-12-18): Esc first closes the topmost sheet or
// dialog, then the walkthrough, then leaves full screen, and never quits
// Perform. `docs/user/perform.md` "Leaving Perform" and
// `docs/user/accessibility.md` "Using the keyboard" describe it.
//
// These run in the whole app, so Esc takes its real path: the app's own
// binding closes a sheet (`GoBackIntent`), and Perform's binding sits nearer
// the focus. Perform's exit confirmation is turned off in every test, so a
// "back" that slipped through would leave Perform at once, where a test sees
// it, rather than stopping at a dialog.
import 'package:compendium_app/main.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/app_database.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/settings_keys.dart';
import 'package:compendium_app/src/screens/perform_dance_screen.dart';
import 'package:compendium_app/src/screens/perform_full_screen.dart';
import 'package:compendium_app/src/screens/perform_program_screen.dart';
import 'package:compendium_app/src/screens/perform_walkthrough_overlay.dart';
import 'package:compendium_app/src/search/collection_data.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/full_app_harness.dart';
import 'support/l10n_harness.dart';
import 'support/test_repositories.dart';

/// Plays a desktop window that can go full screen.
class _WindowBackend extends PerformFullScreenBackend {
  _WindowBackend([this.support = PerformFullScreenSupport.window]);

  bool fullScreen = false;
  final List<ValueChanged<bool>> _watchers = [];

  @override
  final PerformFullScreenSupport support;

  @override
  Future<void> setImmersive(bool on) async {}

  @override
  Future<bool> isWindowFullScreen() async => fullScreen;

  @override
  Future<void> setWindowFullScreen(bool on) async {
    if (fullScreen == on) return;
    fullScreen = on;
    for (final watcher in List.of(_watchers)) {
      watcher(on);
    }
  }

  @override
  VoidCallback watchWindowFullScreen(ValueChanged<bool> onChanged) {
    _watchers.add(onChanged);
    return () => _watchers.remove(onChanged);
  }
}

_WindowBackend _installBackend([
  PerformFullScreenSupport support = PerformFullScreenSupport.window,
]) {
  final previous = performFullScreenBackend;
  final backend = _WindowBackend(support);
  performFullScreenBackend = backend;
  addTearDown(() => performFullScreenBackend = previous);
  return backend;
}

final _walkthrough = find.byType(PerformWalkthroughOverlay);
final _programPerform = find.byType(PerformProgramScreen);
final _dancePerform = find.byType(PerformDanceScreen);
const _exitDialog = ValueKey('perform-exit-dialog');

/// Wide, so every Perform action is inline in the toolbar.
Future<AppData> _pumpApp(
  WidgetTester tester, {
  bool confirmExit = false,
}) async {
  await tester.binding.setSurfaceSize(const Size(1200, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final appData = openTestAppData();
  final repos = appData.repositories;
  final stamp = DateTime.utc(2026, 1, 1);
  await repos.settings.set(kConfirmPerformExitKey, confirmExit);
  for (final (id, title) in [('d1', 'Petronella'), ('d2', 'Hull\'s Victory')]) {
    await repos.dances.create(
      Dance(
        id: id,
        title: title,
        walkthrough: 'Walk the $title figures slowly.',
        createdAt: stamp,
        updatedAt: stamp,
      ),
    );
  }
  await repos.programs.create(
    Program(
      id: 'p1',
      title: 'Autumn Ball',
      slots: [
        ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
        ProgramSlot(id: 's2', position: 1, danceId: 'd2'),
      ],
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
  return appData;
}

Future<void> _openProgramPerform(WidgetTester tester) async {
  await tester.tap(find.text('Programs'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Autumn Ball'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('summary-perform')));
  await tester.pumpAndSettle();
  expect(_programPerform, findsOneWidget);
}

Future<void> _openDancePerform(WidgetTester tester) async {
  await tester.tap(find.text('Petronella'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('perform-dance')).first);
  await tester.pumpAndSettle();
  expect(_dancePerform, findsOneWidget);
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(ValueKey(key)));
  await tester.pumpAndSettle();
}

Future<void> _escape(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await tester.pumpAndSettle();
}

/// Gives the keyboard focus to the toolbar button [key], as Tab would.
Future<void> _focusToolbarButton(WidgetTester tester, String key) async {
  final button = find.byKey(ValueKey(key));
  Focus.of(
    tester.element(
      find.descendant(of: button, matching: find.byType(Icon)).first,
    ),
  ).requestFocus();
  await tester.pump();
}

/// Full screen on, the walkthrough open, and the stack [sheetKey] opens on top.
Future<void> _stackEverything(
  WidgetTester tester,
  _WindowBackend backend, {
  required String sheetKey,
}) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.f11);
  await tester.pumpAndSettle();
  expect(backend.fullScreen, isTrue);
  await _tapKey(tester, 'perform-walkthrough-toggle');
  expect(_walkthrough, findsOneWidget);
  await _tapKey(tester, sheetKey);
  expect(find.byType(BottomSheet), findsOneWidget);
}

/// Esc from here on: the walkthrough, then full screen, then nothing.
Future<void> _expectWalkthroughThenFullScreen(
  WidgetTester tester,
  _WindowBackend backend,
  Finder perform,
) async {
  await _escape(tester);
  expect(_walkthrough, findsNothing, reason: 'Esc closes the walkthrough');
  expect(backend.fullScreen, isTrue, reason: 'and only the walkthrough');

  await _escape(tester);
  expect(backend.fullScreen, isFalse, reason: 'then Esc leaves full screen');
  expect(perform, findsOneWidget);

  await _escape(tester);
  expect(perform, findsOneWidget, reason: 'and Esc never quits Perform');
  expect(find.byKey(_exitDialog), findsNothing);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUp(rootBundle.clear);

  group('program Perform', () {
    for (final sheet in [
      'perform-jump',
      'perform-adjust',
      'perform-metronome',
    ]) {
      testWidgets('Esc closes the $sheet sheet, then the walkthrough, then '
          'leaves full screen, and never quits', (tester) async {
        final backend = _installBackend();
        await _pumpApp(tester);
        await _openProgramPerform(tester);
        await _stackEverything(tester, backend, sheetKey: sheet);

        await _escape(tester);
        expect(find.byType(BottomSheet), findsNothing);
        expect(_walkthrough, findsOneWidget, reason: 'the sheet goes first');
        expect(backend.fullScreen, isTrue);
        expect(find.text('Slot 1 of 2'), findsOneWidget);

        await _expectWalkthroughThenFullScreen(
          tester,
          backend,
          _programPerform,
        );
        expect(find.text('Slot 1 of 2'), findsOneWidget);
      });
    }

    testWidgets('a sheet Adjust opens closes before Adjust does', (
      tester,
    ) async {
      _installBackend();
      await _pumpApp(tester);
      await _openProgramPerform(tester);
      await _tapKey(tester, 'perform-adjust');
      await _tapKey(tester, 'adjust-insert-dance');
      expect(find.byKey(const ValueKey('adjust-picker')), findsOneWidget);

      await _escape(tester);
      expect(find.byKey(const ValueKey('adjust-picker')), findsNothing);
      expect(find.byKey(const ValueKey('adjust-done')), findsOneWidget);

      await _escape(tester);
      expect(find.byKey(const ValueKey('adjust-done')), findsNothing);
      expect(_programPerform, findsOneWidget);
    });

    testWidgets('Esc closes the walkthrough with the focus on the toolbar', (
      tester,
    ) async {
      final backend = _installBackend();
      await _pumpApp(tester);
      await _openProgramPerform(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.f11);
      await tester.pumpAndSettle();
      await _tapKey(tester, 'perform-walkthrough-toggle');
      await _focusToolbarButton(tester, 'perform-metronome');

      await _expectWalkthroughThenFullScreen(tester, backend, _programPerform);
    });

    testWidgets('Esc does not quit with no control focused', (tester) async {
      _installBackend();
      await _pumpApp(tester);
      await _openProgramPerform(tester);
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();

      await _escape(tester);
      expect(_programPerform, findsOneWidget);
    });

    testWidgets('Esc answers the exit question with "keep performing"', (
      tester,
    ) async {
      _installBackend();
      await _pumpApp(tester, confirmExit: true);
      await _openProgramPerform(tester);
      await _tapKey(tester, 'perform-program-exit');
      expect(find.byKey(_exitDialog), findsOneWidget);

      await _escape(tester);
      expect(find.byKey(_exitDialog), findsNothing);
      expect(_programPerform, findsOneWidget);
    });

    // The maintainer kept this as it is (#3130): callers may rely on a Jump
    // to the slot they are on to restart its timer.
    testWidgets('a Jump to the current slot still restarts its timer', (
      tester,
    ) async {
      _installBackend();
      await _pumpApp(tester);
      await _openProgramPerform(tester);
      await tester.pump(const Duration(seconds: 3));
      String slotTime() => tester
          .widget<Text>(find.byKey(const ValueKey('perform-slot-elapsed')))
          .data!;
      expect(slotTime(), isNot('0:00'));

      await _tapKey(tester, 'perform-jump');
      await tester.tap(find.byKey(const ValueKey('perform-jump-slot-0')));
      await tester.pump();
      expect(slotTime(), '0:00');
      expect(find.text('Slot 1 of 2'), findsOneWidget);
    });
  });

  group('single-dance Perform', () {
    testWidgets('Esc closes Tap tempo, then the walkthrough, then leaves full '
        'screen, and never quits', (tester) async {
      final backend = _installBackend();
      await _pumpApp(tester);
      await _openDancePerform(tester);
      await _stackEverything(tester, backend, sheetKey: 'perform-metronome');

      await _escape(tester);
      expect(find.byType(BottomSheet), findsNothing);
      expect(_walkthrough, findsOneWidget, reason: 'the sheet goes first');
      expect(backend.fullScreen, isTrue);

      await _expectWalkthroughThenFullScreen(tester, backend, _dancePerform);
    });

    testWidgets('Esc closes the walkthrough with the focus on the toolbar', (
      tester,
    ) async {
      final backend = _installBackend();
      await _pumpApp(tester);
      await _openDancePerform(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.f11);
      await tester.pumpAndSettle();
      await _tapKey(tester, 'perform-walkthrough-toggle');
      await _focusToolbarButton(tester, 'perform-metronome');

      await _expectWalkthroughThenFullScreen(tester, backend, _dancePerform);
    });

    testWidgets('Esc does not quit with no control focused', (tester) async {
      _installBackend();
      await _pumpApp(tester);
      await _openDancePerform(tester);
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();

      await _escape(tester);
      expect(_dancePerform, findsOneWidget);
    });
  });

  testWidgets('on a phone, Esc closes the walkthrough and then does nothing', (
    tester,
  ) async {
    _installBackend(PerformFullScreenSupport.immersive);
    await _pumpApp(tester);
    await _openProgramPerform(tester);
    await _tapKey(tester, 'perform-walkthrough-toggle');
    expect(_walkthrough, findsOneWidget);

    await _escape(tester);
    expect(_walkthrough, findsNothing);
    await _escape(tester);
    expect(_programPerform, findsOneWidget);
    expect(find.byKey(_exitDialog), findsNothing);
  });

  // The entry points hide Perform for a program with no slots, but the screen
  // still guards it (#434). Nothing in that state takes the focus, so on main
  // it rested on the route's scope and Esc went on to the app's own binding.
  testWidgets('Esc in an empty program never reaches the app', (tester) async {
    _installBackend();
    final repos = openTestRepositories();
    final data = await CollectionData.load(repos);
    final notifier = ValueNotifier<Dialect>(Dialect.larksRobins);
    addTearDown(notifier.dispose);
    var appEscapes = 0;
    await tester.pumpWidget(
      CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () => appEscapes++,
        },
        child: MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => RepositoriesScope(
            repositories: repos,
            child: ActiveDialectScope(notifier: notifier, child: child!),
          ),
          home: PerformProgramScreen(
            program: Program(
              id: 'p0',
              title: 'Empty',
              slots: const [],
              createdAt: DateTime.utc(2026, 1, 1),
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
            data: data,
            renderer: FigureRenderer(contraTaxonomy),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _escape(tester);
    expect(appEscapes, 0);
    expect(_programPerform, findsOneWidget);
  });
}
