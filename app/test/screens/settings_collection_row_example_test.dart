// Settings ▸ Collection ▸ Collection card fields (#3098): a made-up example
// row, drawn by the real DanceListTile, that each of the eight switches
// changes at once through CollectionTileFieldsScope, and that cannot be
// tapped, focused, expanded or saved.
import 'dart:ui' show CheckedState, Tristate;

import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/collection_facets_scope.dart';
import 'package:compendium_app/src/data/collection_tile_fields_scope.dart';
import 'package:compendium_app/src/data/dance_share_fields_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/require_event_date_for_history_scope.dart';
import 'package:compendium_app/src/data/require_performed_for_history_scope.dart';
import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/screens/settings/collection_section.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/theme/wcag.dart';
import 'package:compendium_app/src/widgets/dance_list_tile.dart';

import '../support/l10n_harness.dart';
import '../support/real_fonts.dart';
import '../support/test_repositories.dart';
import '../support/text_scale.dart';

const _exampleKey = ValueKey('collection-row-example');
const _label = 'Example only · not in your collection';
const _note = 'Warnings about unreadable figures always show.';
const _spoken =
    'Example row, not in your collection. It shows how your settings '
    'change a dance row.';

Finder get _example => find.byKey(_exampleKey);

Finder _inExample(Finder matching) =>
    find.descendant(of: _example, matching: matching);

/// The example's chip labels, matched whole: "Sample" is also part of the
/// title and the author.
const _chipLabels = {'×4', 'Draft', 'Sample', 'Key: G'};

/// [text] in the example: a chip's whole label, or part of the title or the
/// detail line's single rich text.
Finder _exampleText(String text) => _chipLabels.contains(text)
    ? _inExample(find.text(text))
    : _inExample(find.textContaining(text, findRichText: true));

Future<ValueNotifier<Set<CollectionTileField>>> _pump(
  WidgetTester tester,
  CompendiumRepositories repos, {
  Size size = const Size(800, 6400),
  double textScale = 1,
  Set<CollectionTileField> fields = CollectionTileField.all,
  ThemeData? theme,
  Locale? locale,
  bool requirePerformed = false,
  bool requireEventDate = false,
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
  final performed = ValueNotifier<bool>(requirePerformed);
  final eventDate = ValueNotifier<bool>(requireEventDate);
  addTearDown(performed.dispose);
  addTearDown(eventDate.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light,
      locale: locale,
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
                child: RequirePerformedForHistoryScope(
                  notifier: performed,
                  child: RequireEventDateForHistoryScope(
                    notifier: eventDate,
                    child: child!,
                  ),
                ),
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
  CollectionTileField.tags: ['Sample'],
  CollectionTileField.customFields: ['Key: G'],
};

void main() {
  testWidgets('the example sits under the group heading, labelled as an '
      'example, above the note and the eight switches', (tester) async {
    await _pump(tester, openTestRepositories());

    expect(_example, findsOneWidget);
    expect(_inExample(find.byType(DanceListTile)), findsOneWidget);
    expect(find.text(_label), findsOneWidget);
    expect(find.text(_note), findsOneWidget);
    expect(_exampleText('Sample reel'), findsOneWidget);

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
    expect(_exampleText('Sample reel'), findsOneWidget);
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
      'switches, with no button, focus or action inside it', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, openTestRepositories(), size: const Size(800, 2400));
    await tester.ensureVisible(_example);
    await tester.pumpAndSettle();

    final node = tester.getSemantics(_example);
    expect(node.label, _spoken);
    // Neither the example's node nor any node inside it is a button, can
    // take focus, or offers an action.
    final inside = <SemanticsNode>[node];
    void collect(SemanticsNode n) {
      n.visitChildren((child) {
        inside.add(child);
        collect(child);
        return true;
      });
    }

    collect(node);
    for (final n in inside) {
      final data = n.getSemanticsData();
      expect(data.flagsCollection.isButton, isFalse, reason: n.label);
      // A node that can take focus has a focused state, true or false.
      expect(data.flagsCollection.isFocused, Tristate.none, reason: n.label);
      expect(data.actions, 0, reason: n.label);
    }
    // The row's own reading is not exposed, and the visible label is not
    // read a second time.
    expect(find.bySemanticsLabel(RegExp('Sample reel')), findsNothing);
    expect(find.bySemanticsLabel(_label), findsNothing);

    // Each switch is still its own node and announces its own state.
    final authorsBox = find.byKey(
      const ValueKey('collection-tile-field-authors'),
    );
    SemanticsData authors() =>
        tester.getSemantics(authorsBox).getSemanticsData();
    expect(identical(tester.getSemantics(authorsBox), node), isFalse);
    expect(authors().label, contains('Authors'));
    expect(authors().flagsCollection.isChecked, CheckedState.isTrue);
    await _toggle(tester, CollectionTileField.authors);
    expect(authors().flagsCollection.isChecked, CheckedState.isFalse);
    semantics.dispose();
  });

  testWidgets('showing the example creates no record and persists nothing, '
      'and shows none of your own dances', (tester) async {
    final repos = openTestRepositories();
    final tagId = await repos.tags.upsert(
      Tag(id: 'real-tag', name: 'Real tag'),
    );
    await repos.dances.create(
      Dance(
        id: 'real',
        title: 'Real Dance',
        tagIds: [tagId],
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

  // Japanese is left out: no Japanese font is bundled for tests, so its
  // glyph widths cannot be measured here.
  for (final locale in AppLocalizations.supportedLocales) {
    if (locale.languageCode == 'ja') continue;
    testWidgets('at 360 dp and 1× text in $locale the chip line shows all '
        'three chips, unfolded', (tester) async {
      await loadBundledFonts(tester);
      await _pump(
        tester,
        openTestRepositories(),
        size: const Size(360, 3000),
        locale: locale,
      );
      await tester.ensureVisible(_example);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('dance-row-more-collection-row-example')),
        findsNothing,
      );
      final l10n = lookupAppLocalizations(locale);
      for (final chip in [
        l10n.collectionCalledBadge(4),
        l10n.settingsCollectionRowExampleTag,
        '${l10n.settingsCollectionRowExampleCustomField}: '
            '${l10n.settingsCollectionRowExampleCustomFieldValue}',
      ]) {
        expect(_inExample(find.text(chip)), findsOneWidget, reason: chip);
      }
    });
  }

  for (final (performed, eventDate) in const [
    (false, false),
    (true, false),
    (false, true),
    (true, true),
  ]) {
    testWidgets('×4 shows whatever the calling-history settings '
        '(performed only: $performed, event date: $eventDate)', (tester) async {
      await _pump(
        tester,
        openTestRepositories(),
        requirePerformed: performed,
        requireEventDate: eventDate,
      );
      expect(_exampleText('×4'), findsOneWidget);
    });
  }

  for (final selection in AppThemeSelection.values) {
    final scheme = selection.scheme;
    if (scheme == null) continue;
    testWidgets('the label and note read at 4.5:1 on the Settings pane in '
        '${selection.name}', (tester) async {
      final theme = selection.isHighContrast
          ? AppTheme.highContrast
          : AppTheme.fromScheme(scheme);
      await _pump(
        tester,
        openTestRepositories(),
        size: const Size(800, 2400),
        theme: theme,
      );
      await tester.ensureVisible(_example);
      await tester.pumpAndSettle();
      // The pane sits on the Scaffold's background; a section page's too.
      final backgrounds = [
        theme.scaffoldBackgroundColor,
        theme.colorScheme.surface,
      ];
      for (final text in [_label, _note]) {
        final color = tester.widget<Text>(find.text(text)).style!.color!;
        for (final background in backgrounds) {
          final ratio = Wcag.contrastRatio(color, background);
          expect(
            ratio,
            greaterThanOrEqualTo(Wcag.aaText),
            reason: '$text on $background: ${ratio.toStringAsFixed(2)}',
          );
        }
      }
    });
  }
}
