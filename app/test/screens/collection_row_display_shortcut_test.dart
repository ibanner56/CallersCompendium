// The Collection's ⋮ ▸ Row display… (#3098): opens Settings ▸ Collection at
// Collection card fields, revealed as a Settings search result is, and Back
// returns to the Collection with its search and selected dance as they were.
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/collection_shell.dart';
import 'package:compendium_app/src/screens/dance_detail_screen.dart';
import 'package:compendium_app/src/screens/dance_list_screen.dart';
import 'package:compendium_app/src/screens/settings_screen.dart';

import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

Dance _dance(String id, String title) => Dance(
  id: id,
  title: title,
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
);

Future<CompendiumRepositories> _pumpShell(
  WidgetTester tester, {
  required Size size,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  final repos = openTestRepositories();
  await repos.dances.create(_dance('alpha', 'Alpha Reel'));
  await repos.dances.create(_dance('becket', 'Becket Jig'));
  final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
  addTearDown(dialect.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: ActiveDialectScope(notifier: dialect, child: child!),
      ),
      home: const CollectionShell(),
    ),
  );
  await tester.pumpAndSettle();
  return repos;
}

/// Types [query] in the Collection's search and waits out its debounce.
Future<void> _search(WidgetTester tester, String query) async {
  await tester.enterText(
    find.byKey(const ValueKey('collection-search-field')),
    query,
  );
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

Future<void> _openRowDisplay(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('collection-more-actions')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('collection-row-display')));
}

String _searchText(WidgetTester tester) => tester
    .widget<TextField>(find.byKey(const ValueKey('collection-search-field')))
    .controller!
    .text;

Finder _inList(String title) => find.descendant(
  of: find.byType(DanceListScreen),
  matching: find.text(title),
);

void main() {
  testWidgets('the ⋮ menu offers Row display… after Manage custom fields', (
    tester,
  ) async {
    await _pumpShell(tester, size: const Size(400, 800));
    await tester.tap(find.byKey(const ValueKey('collection-more-actions')));
    await tester.pumpAndSettle();
    final item = find.byKey(const ValueKey('collection-row-display'));
    expect(item, findsOneWidget);
    expect(
      find.descendant(of: item, matching: find.text('Row display…')),
      findsOneWidget,
    );
    double top(String key) => tester.getTopLeft(find.byKey(ValueKey(key))).dy;
    expect(
      top('manage-custom-fields'),
      lessThan(top('collection-row-display')),
    );
    expect(top('collection-row-display'), lessThan(top('recently-deleted')));
  });

  testWidgets('narrow: it opens Collection card fields revealed, and Back '
      'returns to the same search', (tester) async {
    await _pumpShell(tester, size: const Size(390, 560));
    await _search(tester, 'Reel');
    expect(_inList('Alpha Reel'), findsOneWidget);
    expect(_inList('Becket Jig'), findsNothing);

    await _openRowDisplay(tester);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen, skipOffstage: false), findsOneWidget);
    expect(
      find.byKey(const ValueKey('collection-card-fields-header')).hitTestable(),
      findsOneWidget,
    );
    expect(
      find.text('Example only · not in your collection').hitTestable(),
      findsOneWidget,
    );
    // The first switch is on screen too, not below the example.
    expect(
      find.byKey(const ValueKey('collection-tile-field-authors')).hitTestable(),
      findsOneWidget,
    );

    // The section page, then Settings itself.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen, skipOffstage: false), findsNothing);
    expect(_searchText(tester), 'Reel');
    expect(_inList('Alpha Reel'), findsOneWidget);
    expect(_inList('Becket Jig'), findsNothing);
  });

  testWidgets('wide: it opens Collection card fields revealed beside the '
      'sections, and Back returns to the same search and dance', (
    tester,
  ) async {
    await _pumpShell(tester, size: const Size(1400, 560));
    await _search(tester, 'Reel');
    await tester.tap(_inList('Alpha Reel'));
    await tester.pumpAndSettle();
    expect(find.byType(DanceDetailScreen), findsOneWidget);

    await _openRowDisplay(tester);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen, skipOffstage: false), findsOneWidget);
    // Side by side: the sidebar is on screen, Collection chosen in it.
    final collectionNav = tester.widget<ListTile>(
      find.byKey(const ValueKey('settings-nav-collection')),
    );
    expect(collectionNav.selected, isTrue);
    expect(
      find.byKey(const ValueKey('collection-card-fields-header')).hitTestable(),
      findsOneWidget,
    );
    expect(
      find.text('Example only · not in your collection').hitTestable(),
      findsOneWidget,
    );
    // The first switch is on screen too, not below the example.
    expect(
      find.byKey(const ValueKey('collection-tile-field-authors')).hitTestable(),
      findsOneWidget,
    );

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen, skipOffstage: false), findsNothing);
    expect(_searchText(tester), 'Reel');
    expect(_inList('Becket Jig'), findsNothing);
    final detail = find.byType(DanceDetailScreen);
    expect(detail, findsOneWidget);
    expect(
      find.descendant(of: detail, matching: find.text('Alpha Reel')),
      findsWidgets,
    );
  });

  for (final size in const [Size(400, 800), Size(1400, 900)]) {
    testWidgets('leaving before the reveal ends stops it (${size.width} dp)', (
      tester,
    ) async {
      await _pumpShell(tester, size: size);
      await _search(tester, 'Reel');
      final list = find
          .descendant(
            of: find.byType(DanceListScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      final before = tester.state<ScrollableState>(list).position.pixels;

      await _openRowDisplay(tester);
      // Two frames: Settings is up and its reveal has started.
      await tester.pump();
      await tester.pump();
      expect(find.byType(SettingsScreen, skipOffstage: false), findsOneWidget);
      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );
      navigator.popUntil((route) => route.isFirst);
      // A reveal that kept looking would keep asking for frames for its
      // whole budget (240); a stopped one leaves only the pop's animation.
      final frames = await tester.pumpAndSettle();
      expect(frames, lessThan(60));

      expect(find.byType(SettingsScreen, skipOffstage: false), findsNothing);
      expect(tester.takeException(), isNull);
      expect(tester.state<ScrollableState>(list).position.pixels, before);
      expect(_searchText(tester), 'Reel');
    });
  }
}
