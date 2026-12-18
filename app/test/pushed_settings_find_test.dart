// Ctrl/Cmd-F in a Settings page pushed outside the app shell (KEY-1): the
// Collection's ⋮ ▸ Row display… and the calling-history explanation's Settings
// button each push a SettingsScreen of their own, and About ▸ User guide in it
// pushes the guide. The shell routes the key only for the pages it hosts
// (`AppShellState.focusSearch`), so each of these pages handles the key itself
// (`PageSearchScope`), wherever the focus is on it, and Ctrl/Cmd-K and the
// pages pushed over it keep the app's own behaviour.
// `docs/user/accessibility.md` "Using the keyboard".
import 'dart:async';
import 'dart:convert' show utf8;

import 'package:compendium_app/main.dart';
import 'package:compendium_app/src/data/app_database.dart';
import 'package:compendium_app/src/screens/settings_screen.dart';
import 'package:compendium_app/src/screens/user_guide/user_guide_screen.dart';
import 'package:compendium_app/src/utils/perform_route_observer.dart';
import 'package:compendium_app/src/widgets/app_shortcuts.dart';
import 'package:compendium_app/src/widgets/command_palette.dart'
    show performRouteName;
import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/full_app_harness.dart';
import 'support/pump_until.dart';

const _palette = ValueKey('command-palette');
const _settingsSearch = ValueKey('settings-search');
const _guideFindField = ValueKey('user-guide-find-field');

/// Wide enough that Settings shows its sidebar beside the section, so the
/// pushed Settings is one page.
const _wide = Size(1200, 1000);

/// Narrow enough that Settings opens a section as a page of its own.
const _narrow = Size(500, 900);

/// macOS, where the app's key is Cmd-F, and Linux, where it is Ctrl-F.
final _platforms = TargetPlatformVariant(const {
  TargetPlatform.macOS,
  TargetPlatform.linux,
});

LogicalKeyboardKey get _modifier =>
    defaultTargetPlatform == TargetPlatform.macOS
    ? LogicalKeyboardKey.metaLeft
    : LogicalKeyboardKey.controlLeft;

Future<AppData> _pump(WidgetTester tester, {required Size size}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final appData = openTestAppData();
  final stamp = DateTime.utc(2026, 1, 1);
  await appData.repositories.dances.create(
    Dance(id: 'd1', title: 'Petronella', createdAt: stamp, updatedAt: stamp),
  );
  await tester.pumpWidget(
    CompendiumApp(
      appData: appData,
      windowService: NoopWindowService(appData.repositories.settings),
      integrityCheck: () async => true,
    ),
  );
  await tester.pumpAndSettle();
  return appData;
}

/// Presses [key] with the platform's command modifier (Cmd on macOS, Ctrl
/// elsewhere), or with [modifier] when one is given.
Future<void> _press(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  LogicalKeyboardKey? modifier,
}) async {
  final held = modifier ?? _modifier;
  await tester.sendKeyDownEvent(held);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(held);
  await tester.pumpAndSettle();
}

/// The Collection's ⋮ ▸ Row display…: a SettingsScreen pushed over the shell.
Future<void> _openRowDisplay(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('collection-more-actions')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('collection-row-display')));
  await tester.pumpAndSettle();
  expect(_pushedSettings, findsOneWidget);
}

/// The dance's calling-history explanation ▸ Settings: a SettingsScreen pushed
/// over the dance.
Future<void> _openFromCallingHistory(WidgetTester tester) async {
  await tester.tap(find.text('Petronella'));
  await tester.pumpAndSettle();
  final about = find.byKey(const ValueKey('about-calling-history'));
  await tester.scrollUntilVisible(
    about,
    200,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.tap(about);
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(TextButton, 'Calling history settings'),
    ),
  );
  await tester.pumpAndSettle();
  expect(_pushedSettings, findsOneWidget);
}

/// The focused field lets the focus go, as a tap outside it does: no control
/// on the page has the keyboard focus.
Future<void> _focusNothing(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
}

/// The keyboard focus on the page's app-bar Back button.
Future<void> _focusBackButton(WidgetTester tester) async {
  final icon = find.descendant(
    of: find.byType(BackButton).hitTestable(),
    matching: find.byType(Icon),
  );
  Focus.of(tester.element(icon)).requestFocus();
  await tester.pump();
  expect(
    FocusManager.instance.primaryFocus?.context
        ?.findAncestorWidgetOfExactType<BackButton>(),
    isNotNull,
  );
}

/// A SettingsScreen pushed as a page (no shell commands), on screen or under
/// a section page it opened.
final Finder _pushedSettings = find.byWidgetPredicate(
  (w) => w is SettingsScreen && w.commands == null,
  skipOffstage: false,
);

/// What a `PopScope(canPop: false)` registers on its route: a page that asks
/// before it closes. Counts the times it was asked.
class _AskingPopEntry extends PopEntry<Object?> {
  final ValueNotifier<bool> _canPop = ValueNotifier(false);
  int asked = 0;

  @override
  ValueListenable<bool> get canPopNotifier => _canPop;

  @override
  void onPopInvokedWithResult(bool didPop, Object? result) {
    if (!didPop) asked++;
  }

  void dispose() => _canPop.dispose();
}

/// The asset key a `flutter/assets` message asks for.
String _assetKey(ByteData? message) => utf8.decode(
  message!.buffer.asUint8List(message.offsetInBytes, message.lengthInBytes),
);

TextField _searchField(WidgetTester tester) =>
    tester.widget<TextField>(find.byKey(_settingsSearch));

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUp(rootBundle.clear);

  group('a pushed Settings', () {
    testWidgets(
      'from Row display…, the key focuses its own search box when the page '
      'has just opened',
      (tester) async {
        await _pump(tester, size: _wide);
        await _openRowDisplay(tester);
        expect(_searchField(tester).focusNode!.hasFocus, isFalse);

        await _press(tester, LogicalKeyboardKey.keyF);

        expect(_searchField(tester).focusNode!.hasFocus, isTrue);
        expect(find.byKey(_palette), findsNothing);
      },
      variant: _platforms,
    );

    testWidgets(
      'from Row display…, the key focuses its search box from the app bar',
      (tester) async {
        await _pump(tester, size: _wide);
        await _openRowDisplay(tester);
        await _focusBackButton(tester);

        await _press(tester, LogicalKeyboardKey.keyF);

        expect(_searchField(tester).focusNode!.hasFocus, isTrue);
        expect(find.byKey(_palette), findsNothing);
      },
      variant: _platforms,
    );

    testWidgets(
      'the key selects what is typed, after the search box let the focus go',
      (tester) async {
        await _pump(tester, size: _wide);
        await _openRowDisplay(tester);
        await tester.enterText(find.byKey(_settingsSearch), 'row');
        await tester.pumpAndSettle();
        await _focusNothing(tester);
        expect(_searchField(tester).focusNode!.hasFocus, isFalse);

        await _press(tester, LogicalKeyboardKey.keyF);

        expect(_searchField(tester).focusNode!.hasFocus, isTrue);
        expect(
          _searchField(tester).controller!.selection,
          const TextSelection(baseOffset: 0, extentOffset: 3),
        );
        expect(find.byKey(_palette), findsNothing);
      },
      variant: _platforms,
    );

    testWidgets(
      'from the calling-history explanation, the key focuses its search box',
      (tester) async {
        await _pump(tester, size: _wide);
        await _openFromCallingHistory(tester);

        await _press(tester, LogicalKeyboardKey.keyF);

        expect(_searchField(tester).focusNode!.hasFocus, isTrue);
        expect(find.byKey(_palette), findsNothing);

        await _focusBackButton(tester);
        await _press(tester, LogicalKeyboardKey.keyF);
        expect(_searchField(tester).focusNode!.hasFocus, isTrue);
        expect(find.byKey(_palette), findsNothing);
      },
      variant: _platforms,
    );

    testWidgets(
      'on a narrow window, the key goes back from the section page it opened '
      'to its search box',
      (tester) async {
        await _pump(tester, size: _narrow);
        await _openRowDisplay(tester);
        // Row display opens the Collection section as its own page.
        expect(find.byKey(_settingsSearch).hitTestable(), findsNothing);

        await _press(tester, LogicalKeyboardKey.keyF);

        expect(find.byKey(_settingsSearch).hitTestable(), findsOneWidget);
        expect(_searchField(tester).focusNode!.hasFocus, isTrue);
        expect(find.byKey(_palette), findsNothing);
        // The pushed Settings is still open, over the Collection.
        expect(_pushedSettings, findsOneWidget);
      },
      variant: _platforms,
    );

    testWidgets(
      'on a narrow window, a section page that asks before it closes is '
      'asked, and stays',
      (tester) async {
        await _pump(tester, size: _narrow);
        await _openRowDisplay(tester);
        expect(find.byKey(_settingsSearch).hitTestable(), findsNothing);
        // No section page asks today. This one does, as a `PopScope(canPop:
        // false)` on it would: the same entry, registered on its route.
        final sectionRoute = ModalRoute.of(
          tester.element(find.byType(BackButton).hitTestable()),
        )!;
        final guard = _AskingPopEntry();
        addTearDown(guard.dispose);
        sectionRoute.registerPopEntry(guard);

        await _press(tester, LogicalKeyboardKey.keyF);

        expect(guard.asked, 1);
        expect(sectionRoute.isCurrent, isTrue);
        expect(find.byKey(_settingsSearch).hitTestable(), findsNothing);
        expect(find.byKey(_palette), findsNothing);
        expect(_pushedSettings, findsOneWidget);
        // Off the route while it is still mounted, as a PopScope leaving it is.
        sectionRoute.unregisterPopEntry(guard);
      },
      variant: _platforms,
    );

    testWidgets(
      'on a narrow window, back from the section page, the key focuses the '
      'search box',
      (tester) async {
        await _pump(tester, size: _narrow);
        await _openRowDisplay(tester);
        await tester.tap(find.byType(BackButton).hitTestable());
        await tester.pumpAndSettle();
        expect(find.byKey(_settingsSearch).hitTestable(), findsOneWidget);
        expect(_searchField(tester).focusNode!.hasFocus, isFalse);

        await _press(tester, LogicalKeyboardKey.keyF);

        expect(_searchField(tester).focusNode!.hasFocus, isTrue);
        expect(find.byKey(_palette), findsNothing);
      },
      variant: _platforms,
    );

    testWidgets(
      "the page's Perform guard sees a Perform route on the app's navigator",
      (tester) async {
        await _pump(tester, size: _wide);
        await _openRowDisplay(tester);
        final page = tester.element(find.byKey(_settingsSearch));
        expect(PerformRouteObserver.performingOf(page), isFalse);

        // A route named as Perform's is, on the app's own navigator: the
        // observer the app's actions read must see it, and so must the guard.
        final root = Navigator.of(page, rootNavigator: true);
        unawaited(
          root.push(
            MaterialPageRoute<void>(
              settings: const RouteSettings(name: performRouteName),
              builder: (_) => const Scaffold(body: Text('performing')),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(PerformRouteObserver.performingOf(page), isTrue);

        root.pop();
        await tester.pumpAndSettle();
        expect(PerformRouteObserver.performingOf(page), isFalse);
      },
    );

    testWidgets('Ctrl/Cmd-K still opens Quick search', (tester) async {
      await _pump(tester, size: _wide);
      await _openRowDisplay(tester);

      await _press(tester, LogicalKeyboardKey.keyK);

      expect(find.byKey(_palette), findsOneWidget);
    }, variant: _platforms);

    testWidgets(
      'a page pushed over it, Manage venues, still gets Quick search',
      (tester) async {
        await _pump(tester, size: _wide);
        await _openRowDisplay(tester);
        await tester.tap(find.byKey(const ValueKey('settings-nav-program')));
        await tester.pumpAndSettle();
        final venues = find.byKey(const ValueKey('general-manage-venues'));
        await tester.scrollUntilVisible(
          venues,
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(venues);
        await tester.pumpAndSettle();
        expect(find.byKey(_settingsSearch).hitTestable(), findsNothing);

        await _press(tester, LogicalKeyboardKey.keyF);

        expect(find.byKey(_palette), findsOneWidget);
      },
      variant: _platforms,
    );

    testWidgets('in a macOS text field, Ctrl-F keeps moving the cursor', (
      tester,
    ) async {
      await _pump(tester, size: _wide);
      await _openRowDisplay(tester);
      await tester.enterText(find.byKey(_settingsSearch), 'row');
      await tester.pumpAndSettle();
      _searchField(tester).controller!.selection =
          const TextSelection.collapsed(offset: 0);
      await tester.pump();

      await _press(
        tester,
        LogicalKeyboardKey.keyF,
        modifier: LogicalKeyboardKey.controlLeft,
      );

      expect(
        _searchField(tester).controller!.selection,
        const TextSelection.collapsed(offset: 1),
      );
      expect(find.byKey(_palette), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  });

  group('the guide pushed from a pushed Settings', () {
    /// Opens the guide; with [loads] false, waits for the state a guide
    /// that did not load shows instead of its Find button.
    Future<void> openGuide(WidgetTester tester, {bool loads = true}) async {
      await _pump(tester, size: _wide);
      await _openRowDisplay(tester);
      await tester.tap(find.byKey(const ValueKey('settings-nav-about')));
      await tester.pumpAndSettle();
      final tile = find.byKey(const ValueKey('about-user-guide'));
      await tester.scrollUntilVisible(
        tile,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.byType(UserGuideScreen), findsOneWidget);
      await pumpUntilFound(
        tester,
        find.byKey(
          ValueKey(loads ? 'user-guide-find-button' : 'user-guide-open-online'),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('the key opens Find when the page has just opened', (
      tester,
    ) async {
      await openGuide(tester);

      await _press(tester, LogicalKeyboardKey.keyF);

      expect(find.byKey(_guideFindField), findsOneWidget);
      final field = tester.widget<TextField>(find.byKey(_guideFindField));
      expect(field.focusNode!.hasFocus, isTrue);
      expect(find.byKey(_palette), findsNothing);
    }, variant: _platforms);

    testWidgets('the key opens Find from the app bar', (tester) async {
      await openGuide(tester);
      await _focusBackButton(tester);

      await _press(tester, LogicalKeyboardKey.keyF);

      expect(find.byKey(_guideFindField), findsOneWidget);
      expect(find.byKey(_palette), findsNothing);
    }, variant: _platforms);

    testWidgets(
      'a guide that did not load passes the key on: Quick search opens',
      (tester) async {
        // Every guide page fails to read; the rest of the app's assets load.
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.allMessagesHandler = (channel, handler, message) {
          if (channel == 'flutter/assets' &&
              _assetKey(message).startsWith('assets/docs/user/')) {
            return Future.value();
          }
          return handler != null
              ? handler(message)
              : messenger.delegate.send(channel, message);
        };
        addTearDown(() => messenger.allMessagesHandler = null);
        await openGuide(tester, loads: false);
        expect(
          find.byKey(const ValueKey('user-guide-find-button')),
          findsNothing,
        );

        await _press(tester, LogicalKeyboardKey.keyF);

        expect(find.byKey(_palette), findsOneWidget);
        expect(find.byKey(_guideFindField), findsNothing);
      },
      variant: _platforms,
    );

    testWidgets('Ctrl/Cmd-K still opens Quick search', (tester) async {
      await openGuide(tester);

      await _press(tester, LogicalKeyboardKey.keyK);

      expect(find.byKey(_palette), findsOneWidget);
      expect(find.byKey(_guideFindField), findsNothing);
    }, variant: _platforms);
  });

  group('PageSearchScope', () {
    /// A page in a scope whose search takes the key when [takes] says so, in
    /// an app whose own action counts the keys that reach it.
    ///
    /// With [overPerform], the page is pushed over a route named as Perform's
    /// is, in an app that watches its routes as the real one does
    /// ([PerformRouteObserver]): no Perform path pushes a Settings or a guide
    /// today, but the key must stay quiet there if one ever does.
    Future<({List<int> app, List<int> page})> pumpScope(
      WidgetTester tester, {
      required bool takes,
      bool overPerform = false,
    }) async {
      final app = <int>[];
      final page = <int>[];
      Widget scoped() => PageSearchScope(
        onSearch: () {
          page.add(1);
          return takes;
        },
        child: const Scaffold(body: Text('page')),
      );
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          navigatorObservers: [PerformRouteObserver()],
          shortcuts: {...WidgetsApp.defaultShortcuts, ...appShortcuts},
          actions: {
            ...WidgetsApp.defaultActions,
            FocusSearchIntent: CallbackAction<FocusSearchIntent>(
              onInvoke: (_) => app.add(1),
            ),
          },
          home: overPerform ? const Scaffold(body: Text('home')) : scoped(),
        ),
      );
      await tester.pumpAndSettle();
      if (overPerform) {
        unawaited(
          navigator.currentState!.push(
            MaterialPageRoute<void>(
              settings: const RouteSettings(name: performRouteName),
              builder: (_) => const Scaffold(body: Text('performing')),
            ),
          ),
        );
        await tester.pumpAndSettle();
        unawaited(
          navigator.currentState!.push(
            MaterialPageRoute<void>(builder: (_) => scoped()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('page'), findsOneWidget);
      }
      return (app: app, page: page);
    }

    testWidgets('a page that takes the key keeps it from the app', (
      tester,
    ) async {
      final counts = await pumpScope(tester, takes: true);
      await _press(tester, LogicalKeyboardKey.keyF);
      expect(counts.page, [1]);
      expect(counts.app, isEmpty);
    }, variant: _platforms);

    testWidgets(
      'a page that does not take the key (a guide that did not load) passes '
      'it on to the app',
      (tester) async {
        final counts = await pumpScope(tester, takes: false);
        await _press(tester, LogicalKeyboardKey.keyF);
        expect(counts.page, [1]);
        expect(counts.app, [1]);
      },
      variant: _platforms,
    );

    testWidgets(
      "over Perform, the key does nothing, as the app's own action does "
      'nothing there',
      (tester) async {
        final counts = await pumpScope(tester, takes: true, overPerform: true);
        await _press(tester, LogicalKeyboardKey.keyF);
        expect(counts.page, isEmpty);
        expect(counts.app, isEmpty);
      },
      variant: _platforms,
    );
  });
}
