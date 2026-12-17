// The scannable rows of #3095 in the two screens that list them: the
// Collection and the program's dance picker, with the issue's stress fixture
// among ordinary dances and similar titles.
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/collection_filter_scope.dart';
import 'package:compendium_app/src/data/custom_themes_controller.dart';
import 'package:compendium_app/src/data/custom_themes_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/sort_ignore_articles_scope.dart';
import 'package:compendium_app/src/screens/dance_list_screen.dart';
import 'package:compendium_app/src/search/collection_data.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/widgets/collection_picker.dart';
import 'package:compendium_app/src/widgets/dance_list_tile.dart';

import 'support/fab_clearance.dart';
import 'support/l10n_harness.dart';
import 'support/real_fonts.dart';
import 'support/scannable_rows_fixture.dart';
import 'support/screen_size.dart';
import 'support/test_repositories.dart';

const _stress = ScannableRowsFixture.stressId;
Finder _more(String id) => find.byKey(ValueKey('dance-row-more-$id'));
Finder _less(String id) => find.byKey(ValueKey('dance-row-less-$id'));

/// [screen] in a window of [window], laid out [pane] wide at its leading edge
/// when given: at 1024dp the Collection lists dances in a 400dp pane beside
/// the open dance, and the builder gives its picker half the window.
Future<CompendiumRepositories> _pump(
  WidgetTester tester,
  Widget Function(CompendiumRepositories repos, CollectionData data) screen, {
  Size window = const Size(1024, 768),
  double? pane,
}) async {
  await loadBundledFonts(tester);
  await setScreenSize(tester, window);
  final repos = openTestRepositories();
  await ScannableRowsFixture.seed(repos);
  final data = await tester.runAsync(() => CollectionData.load(repos));
  final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
  addTearDown(dialect.dispose);
  final theme = ValueNotifier<AppThemeSelection>(AppThemeSelection.system);
  addTearDown(theme.dispose);
  final customThemes = CustomThemesController(repos.settings);
  await customThemes.load();
  addTearDown(customThemes.dispose);
  final ignoreArticles = ValueNotifier<bool>(true);
  addTearDown(ignoreArticles.dispose);
  final filter = CollectionFilterController();
  addTearDown(filter.dispose);
  Widget home = screen(repos, data!);
  if (pane != null) {
    home = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(width: pane, child: home),
        const Expanded(child: SizedBox.shrink()),
      ],
    );
  }
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: AppThemeScope(
          notifier: theme,
          child: CustomThemesScope(
            controller: customThemes,
            child: ActiveDialectScope(
              notifier: dialect,
              child: SortIgnoreArticlesScope(
                notifier: ignoreArticles,
                child: CollectionFilterScope(controller: filter, child: child!),
              ),
            ),
          ),
        ),
      ),
      home: home,
    ),
  );
  await tester.pumpAndSettle();
  return repos;
}

Widget _collection(CompendiumRepositories repos, CollectionData data) =>
    const DanceListScreen();

/// The rows wholly inside the results list's viewport.
int _wholeRows(WidgetTester tester) {
  final tiles = find.byType(DanceListTile);
  final view = tester.getRect(
    find.ancestor(of: tiles.first, matching: find.byType(Scrollable)).first,
  );
  return tiles.evaluate().where((e) {
    final box = e.renderObject! as RenderBox;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    return rect.top >= view.top && rect.bottom <= view.bottom;
  }).length;
}

/// The Collection's results list, which builds its rows lazily.
Finder get _results => find
    .descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    )
    .first;

/// Scrolls the results until [finder] is built and on screen: down, or up
/// with a negative [delta].
Future<void> _reveal(
  WidgetTester tester,
  Finder finder, {
  double delta = 150,
}) async {
  await tester.scrollUntilVisible(finder, delta, scrollable: _results);
  await tester.pumpAndSettle();
}

bool _checked(WidgetTester tester, String id) =>
    tester.widget<Checkbox>(find.byKey(ValueKey('batch-checkbox-$id'))).value!;

void main() {
  group('Collection', () {
    testWidgets('a 1024dp window shows more whole rows than before', (
      tester,
    ) async {
      await _pump(tester, _collection, pane: 400);
      // 2 on main 8a10a8f0a with this fixture: Harbour Breeze, Harbour
      // Evening; Harbour Lantern (440dp) was cut off.
      expect(_wholeRows(tester), greaterThan(2));
    });

    testWidgets('the last row clears the New dance button', (tester) async {
      await _pump(tester, _collection, window: const Size(360, 780));
      await expectFabClearsLastRow(
        tester,
        list: find.byType(CustomScrollView),
        lastRow: find.byKey(const ValueKey('slidable-quay-3')),
      );
    });

    testWidgets('an opened row stays open with its dance when the list '
        're-sorts and filters', (tester) async {
      await _pump(tester, _collection, pane: 400);
      await _reveal(tester, _more(_stress));
      await tester.tap(_more(_stress));
      await tester.pumpAndSettle();
      expect(_less(_stress), findsOneWidget);

      // Reverse the order: Harbour Lights now sits below Harbour Lines.
      await tester.tap(find.byKey(const ValueKey('collection-sort-direction')));
      await tester.pumpAndSettle();
      await _reveal(tester, _less(_stress));
      // Its neighbours, as rich, stay folded.
      for (final id in ScannableRowsFixture.richIds) {
        if (find
            .byType(DanceListTile)
            .evaluate()
            .any((e) => (e.widget as DanceListTile).entry.dance.id == id)) {
          expect(_more(id), findsOneWidget, reason: id);
        }
      }

      // Filter to the one dance and back.
      final search = find.byKey(const ValueKey('collection-search-field'));
      await tester.enterText(search, 'Harbour Lights');
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(_less(_stress), findsOneWidget);
      await tester.enterText(search, '');
      await tester.pumpAndSettle(const Duration(seconds: 1));
      await _reveal(tester, _less(_stress));
    });

    testWidgets('in batch selection "+N more" opens the line without '
        'changing the selection', (tester) async {
      await _pump(tester, _collection, window: const Size(360, 780));
      await tester.longPress(find.text('Harbour Evening'));
      await tester.pumpAndSettle();
      expect(_checked(tester, ScannableRowsFixture.eveningId), isTrue);
      expect(find.text('1 selected'), findsOneWidget);
      await _reveal(tester, _more(ScannableRowsFixture.richIds[0]));
      await tester.tap(_more(ScannableRowsFixture.richIds[0]));
      await tester.pumpAndSettle();
      expect(_less(ScannableRowsFixture.richIds[0]), findsOneWidget);
      expect(_checked(tester, ScannableRowsFixture.richIds[0]), isFalse);
      // Still only the row the long press selected.
      expect(find.text('1 selected'), findsOneWidget);
      // Tags stay inert while selecting: no tag filters from here.
      expect(
        find.byKey(const ValueKey('tag-filter-chip-t-workshop')),
        findsNothing,
      );
    });
  });

  group('dance picker', () {
    Widget picker(
      CompendiumRepositories repos,
      CollectionData data, {
      required void Function(String) onAdd,
      required void Function(String) onDetails,
    }) => Scaffold(
      body: CollectionPicker(
        data: data,
        dialect: Dialect.larksRobins,
        enrichment: SearchEnrichment.empty,
        onAddDance: onAdd,
        onViewDanceDetails: onDetails,
      ),
    );

    testWidgets('half a 1024dp window shows more whole rows than before', (
      tester,
    ) async {
      await _pump(
        tester,
        (repos, data) => picker(repos, data, onAdd: (_) {}, onDetails: (_) {}),
        pane: 511,
      );
      // 3 on main 8a10a8f0a with this fixture.
      expect(_wholeRows(tester), greaterThan(3));
    });

    testWidgets('"+N more" opens the line without adding the dance; add '
        'and details still act', (tester) async {
      final added = <String>[];
      final details = <String>[];
      await _pump(
        tester,
        (repos, data) =>
            picker(repos, data, onAdd: added.add, onDetails: details.add),
        window: const Size(360, 780),
      );
      await tester.ensureVisible(_more(ScannableRowsFixture.richIds[0]));
      await tester.pumpAndSettle();
      // At the default text size the folded chips take one line, even
      // beside the picker's preview and add buttons on a phone.
      final line = find.byKey(
        ValueKey('dance-row-chips-${ScannableRowsFixture.richIds[0]}'),
      );
      final centres = {
        for (final chip
            in find
                .descendant(of: line, matching: find.byType(RawChip))
                .evaluate())
          tester.getCenter(find.byWidget(chip.widget)).dy,
      };
      expect(centres, hasLength(1), reason: 'chip centres: $centres');
      await tester.tap(_more(ScannableRowsFixture.richIds[0]));
      await tester.pumpAndSettle();
      expect(_less(ScannableRowsFixture.richIds[0]), findsOneWidget);
      expect(added, isEmpty);

      final id = ScannableRowsFixture.richIds[0];
      await tester.tap(find.byKey(ValueKey('picker-details-$id')));
      await tester.pumpAndSettle();
      expect(details, [id]);
      await tester.tap(find.byKey(ValueKey('picker-add-$id')));
      await tester.pumpAndSettle(const Duration(seconds: 2));
      expect(added, [id]);
    });
  });
}
