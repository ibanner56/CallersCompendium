// Ctrl/Cmd-F in a Settings page pushed outside the app shell (KEY-1): the
// Collection's ⋮ ▸ Row display… and the calling-history explanation's Settings
// button each push a SettingsScreen of their own, and About ▸ User guide in it
// pushes the guide. The shell routes the key only for the pages it hosts
// (`AppShellState.focusSearch`), so each of these pages handles the key itself
// (`PageSearchScope`), wherever the focus is on it, and Ctrl/Cmd-K and the
// pages pushed over it keep the app's own behaviour.
// `docs/user/accessibility.md` "Using the keyboard".
import 'package:compendium_app/main.dart';
import 'package:compendium_app/src/data/app_database.dart';
import 'package:compendium_app/src/screens/settings_screen.dart';
import 'package:compendium_app/src/screens/user_guide/user_guide_screen.dart';
import 'package:compendium_app/src/widgets/app_shortcuts.dart';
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
    Future<void> openGuide(WidgetTester tester) async {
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
        find.byKey(const ValueKey('user-guide-find-button')),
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
    Future<({List<int> app, List<int> page})> pumpScope(
      WidgetTester tester, {
      required bool takes,
    }) async {
      final app = <int>[];
      final page = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          shortcuts: {...WidgetsApp.defaultShortcuts, ...appShortcuts},
          actions: {
            ...WidgetsApp.defaultActions,
            FocusSearchIntent: CallbackAction<FocusSearchIntent>(
              onInvoke: (_) => app.add(1),
            ),
          },
          home: PageSearchScope(
            onSearch: () {
              page.add(1);
              return takes;
            },
            child: const Scaffold(body: Text('page')),
          ),
        ),
      );
      await tester.pumpAndSettle();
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
  });
}
