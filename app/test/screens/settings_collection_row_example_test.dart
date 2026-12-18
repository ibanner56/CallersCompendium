// Settings ▸ Collection ▸ Collection card fields (#3098): a made-up example
// row, drawn by the real DanceListTile, that each of the eight switches
// changes at once through CollectionTileFieldsScope, and that cannot be
// tapped, focused, expanded or saved.
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/collection_facets_scope.dart';
import 'package:compendium_app/src/data/collection_tile_fields_scope.dart';
import 'package:compendium_app/src/data/dance_share_fields_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/settings/collection_section.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/widgets/dance_list_tile.dart';

import '../support/l10n_harness.dart';
import '../support/real_fonts.dart';
import '../support/test_repositories.dart';
import '../support/text_scale.dart';

const _exampleKey = ValueKey('collection-row-example');
const _label = 'Example only · not in your collection';
const _note = 'Warnings about unreadable figures always show.';
const _spoken =
    'Example row, not in your collection. It shows how these settings '
    'change a dance row.';

Finder get _example => find.byKey(_exampleKey);

Finder _inExample(Finder matching) =>
    find.descendant(of: _example, matching: matching);

/// [text] anywhere in the example, including inside the detail line's
/// single rich text.
Finder _exampleText(String text) =>
    _inExample(find.textContaining(text, findRichText: true));

Future<ValueNotifier<Set<CollectionTileField>>> _pump(
  WidgetTester tester,
  CompendiumRepositories repos, {
  Size size = const Size(800, 6400),
  double textScale = 1,
  Set<CollectionTileField> fields = CollectionTileField.all,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final tileFields = ValueNotifier<Set<CollectionTileField>>(fields);
  final shareFields = ValueNotifier<Set<DanceShareField>>(
    DanceShareField.allExceptTunes,
  );
  final hiddenFacets = ValueNotifier<Set<String>>(const {});
  addTearDown(tileFields.dispose);
  addTearDown(shareFields.dispose);
  addTearDown(hiddenFacets.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) {
        final scoped = RepositoriesScope(
          repositories: repos,
          child: CollectionTileFieldsScope(
            notifier: tileFields,
            child: DanceShareFieldsScope(
              notifier: shareFields,
              child: CollectionFacetsScope(
                notifier: hiddenFacets,
                child: child!,
              ),
            ),
          ),
        );
        return textScaleBuilder(textScale)?.call(context, scoped) ?? scoped;
      },
      home: const Scaffold(body: CollectionSection()),
    ),
  );
  await tester.pumpAndSettle();
  return tileFields;
}

Future<void> _toggle(WidgetTester tester, CollectionTileField field) async {
  final box = find.byKey(ValueKey('collection-tile-field-${field.name}'));
  await tester.ensureVisible(box);
  await tester.pumpAndSettle();
  await tester.tap(box);
  await tester.pumpAndSettle();
}

/// What each switch shows on the example, as text found inside it.
const _shows = <CollectionTileField, List<String>>{
  CollectionTileField.authors: ['A. Sample'],
  CollectionTileField.calledCount: ['×4'],
  CollectionTileField.formation: ['Improper'],
  CollectionTileField.status: ['Draft'],
  CollectionTileField.level: ['Intermediate', 'Mixed level', 'Mixer'],
  CollectionTileField.rating: ['4'],
  CollectionTileField.tags: ['Sample tag'],
  CollectionTileField.customFields: ['Tempo: 120'],
};

void main() {
  testWidgets('the example sits under the group heading, labelled as an '
      'example, above the note and the eight switches', (tester) async {
    await _pump(tester, openTestRepositories());

    expect(_example, findsOneWidget);
    expect(_inExample(find.byType(DanceListTile)), findsOneWidget);
    expect(find.text(_label), findsOneWidget);
    expect(find.text(_note), findsOneWidget);
    expect(_exampleText('Sample Reel'), findsOneWidget);

    double top(Finder f) => tester.getTopLeft(f).dy;
    final header = find.byKey(const ValueKey('collection-card-fields-header'));
    expect(top(header), lessThan(top(find.text(_label))));
    expect(top(find.text(_label)), lessThan(top(_example)));
    expect(top(_example), lessThan(top(find.text(_note))));
    for (final field in CollectionTileField.values) {
      expect(
        top(find.text(_note)),
        lessThan(
          top(find.byKey(ValueKey('collection-tile-field-${field.name}'))),
        ),
        reason: field.name,
      );
    }
  });

  testWidgets('the example is drawn with exactly the fields the scope holds', (
    tester,
  ) async {
    final fields = await _pump(tester, openTestRepositories());
    DanceListTile tile() =>
        tester.widget<DanceListTile>(_inExample(find.byType(DanceListTile)));

    expect(tile().visibleFields, CollectionTileField.all);
    await _toggle(tester, CollectionTileField.rating);
    expect(tile().visibleFields, fields.value);
    expect(tile().visibleFields, isNot(contains(CollectionTileField.rating)));
  });

  for (final field in CollectionTileField.values) {
    testWidgets(
      'turning ${field.name} off and on changes the example at once',
      (tester) async {
        final fields = await _pump(tester, openTestRepositories());
        final texts = _shows[field]!;
        for (final text in texts) {
          expect(_exampleText(text), findsWidgets, reason: '$text shown');
        }
        if (field == CollectionTileField.rating) {
          expect(_inExample(find.byIcon(Icons.star)), findsOneWidget);
        }

        await _toggle(tester, field);
        expect(fields.value, isNot(contains(field)));
        for (final text in texts) {
          // The rating's "4" is also in "×4"; look for the star instead.
          if (field == CollectionTileField.rating) break;
          expect(_exampleText(text), findsNothing, reason: '$text hidden');
        }
        if (field == CollectionTileField.rating) {
          expect(_inExample(find.byIcon(Icons.star)), findsNothing);
        }
        // Every other field is still shown.
        for (final other in CollectionTileField.values) {
          if (other == field) continue;
          for (final text in _shows[other]!) {
            expect(_exampleText(text), findsWidgets, reason: '$other: $text');
          }
        }

        await _toggle(tester, field);
        expect(fields.value, contains(field));
        for (final text in texts) {
          expect(_exampleText(text), findsWidgets, reason: '$text back');
        }
      },
    );
  }

  testWidgets('with every switch off only the title is left, and the '
      'note still says warnings show', (tester) async {
    await _pump(tester, openTestRepositories(), fields: const {});
    expect(_exampleText('Sample Reel'), findsOneWidget);
    for (final texts in _shows.values) {
      for (final text in texts) {
        if (text == '4') continue;
        expect(_exampleText(text), findsNothing, reason: text);
      }
    }
    expect(_inExample(find.byIcon(Icons.star)), findsNothing);
    expect(find.text(_note), findsOneWidget);
  });

  testWidgets('the example cannot be tapped, focused or expanded', (
    tester,
  ) async {
    await _pump(tester, openTestRepositories(), size: const Size(800, 2400));
    await tester.ensureVisible(_example);
    await tester.pumpAndSettle();

    // Nothing in it receives a pointer: not the row, a chip, or "+N more".
    expect(_inExample(find.byType(ListTile)).hitTestable(), findsNothing);
    expect(_inExample(find.byType(Chip)).hitTestable(), findsNothing);
    expect(_inExample(find.byType(InkWell)).hitTestable(), findsNothing);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    await tester.tap(_example, warnIfMissed: false);
    await tester.longPress(_example, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(navigator.canPop(), isFalse);
    expect(find.byType(PopupMenuItem<Object>), findsNothing);

    // The keyboard passes over it: Tab from the top of the pane through the
    // switches never lands inside the example.
    final authors = find.byKey(const ValueKey('collection-tile-field-authors'));
    final exampleElement = tester.element(_example);
    bool focusInExample() {
      final focused = FocusManager.instance.primaryFocus?.context;
      if (focused == null) return false;
      var inside = false;
      focused.visitAncestorElements((e) {
        if (e == exampleElement) inside = true;
        return !inside;
      });
      return inside || focused == exampleElement;
    }

    var reachedAuthors = false;
    for (var i = 0; i < 80 && !reachedAuthors; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focusInExample(), isFalse, reason: 'tab $i');
      final focused = FocusManager.instance.primaryFocus?.context;
      if (focused != null) {
        focused.visitAncestorElements((e) {
          if (e.widget.key == authors.evaluate().single.widget.key) {
            reachedAuthors = true;
          }
          return !reachedAuthors;
        });
      }
    }
    expect(reachedAuthors, isTrue, reason: 'Tab reached the first switch');
  });

  testWidgets('a screen reader hears one example node, apart from the '
      'switches, with no action and no button', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, openTestRepositories(), size: const Size(800, 2400));
    await tester.ensureVisible(_example);
    await tester.pumpAndSettle();

    final node = tester.getSemantics(_example);
    expect(node.label, _spoken);
    final data = node.getSemanticsData();
    expect(data.flagsCollection.isButton, isFalse);
    expect(data.hasAction(SemanticsAction.tap), isFalse);
    expect(data.hasAction(SemanticsAction.longPress), isFalse);
    expect(data.hasAction(SemanticsAction.focus), isFalse);
    // The row's own reading is not exposed: nothing under it is a button
    // or reads its title, and the visible label is not read twice.
    expect(node.mergeAllDescendantsIntoThisNode || !node.hasChildren, isTrue);
    expect(find.bySemanticsLabel(RegExp('Sample Reel')), findsNothing);
    expect(find.bySemanticsLabel(_label), findsNothing);
    // The switches stay their own nodes.
    final authors = tester.getSemantics(
      find.byKey(const ValueKey('collection-tile-field-authors')),
    );
    expect(authors.label, contains('Authors'));
    expect(identical(authors, node), isFalse);
    semantics.dispose();
  });

  testWidgets('showing the example creates no record and persists nothing, '
      'and shows none of your own dances', (tester) async {
    final repos = openTestRepositories();
    await repos.tags.upsert(Tag(id: 'real-tag', name: 'Real tag'));
    await repos.dances.create(
      Dance(
        id: 'real',
        title: 'Real Dance',
        tagIds: const ['real-tag'],
        rating: 2,
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      ),
    );
    final settingsBefore = await repos.settings.keysWithPrefix('');
    final dancesBefore = await repos.dances.listAll(includeDeleted: true);
    final tagsBefore = await repos.tags.listAll();

    await _pump(tester, repos);
    expect(_example, findsOneWidget);

    expect(await repos.settings.keysWithPrefix(''), settingsBefore);
    expect(
      (await repos.dances.listAll(
        includeDeleted: true,
      )).map((d) => d.id).toList(),
      dancesBefore.map((d) => d.id).toList(),
    );
    expect(
      (await repos.tags.listAll()).map((t) => t.id).toList(),
      tagsBefore.map((t) => t.id).toList(),
    );
    for (final text in ['Real Dance', 'Real tag']) {
      expect(_exampleText(text), findsNothing, reason: text);
    }
  });

  testWidgets('at 360 dp and 2× text the example stays shorter than the '
      'pane, nothing clips, and each switch is a 48 dp target', (tester) async {
    // Real glyph widths: Ahem's full-em boxes roughly double the wrapping.
    await loadBundledFonts(tester);
    await _pump(
      tester,
      openTestRepositories(),
      size: const Size(360, 640),
      textScale: 2,
    );
    // The pane builds its rows lazily: scroll down to the example.
    await tester.scrollUntilVisible(
      _example,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    final pane = tester.getSize(find.byType(Scrollable).first).height;
    final example = tester.getSize(_example).height;
    // Never taller than the pane, so a switch is always a short scroll away:
    // about 430 of 640 dp with the bundled fonts.
    expect(example, lessThan(pane), reason: 'example $example of $pane dp');
    for (final field in CollectionTileField.values) {
      final box = find.byKey(ValueKey('collection-tile-field-${field.name}'));
      await tester.scrollUntilVisible(
        box,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(box).height, greaterThanOrEqualTo(48));
      expect(box.hitTestable(), findsOneWidget, reason: field.name);
    }
    // Overflow (clipping) is reported as an exception, which fails the test.
    expect(tester.takeException(), isNull);
  });
}
