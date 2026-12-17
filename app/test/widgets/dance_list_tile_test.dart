import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/collection_tile_fields_scope.dart';
import 'package:compendium_app/src/data/formation_colors_controller.dart';
import 'package:compendium_app/src/data/formation_colors_scope.dart';
import 'package:compendium_app/src/data/canonical_discouraged_terms_scope.dart';
import 'package:compendium_app/src/data/require_event_date_for_history_scope.dart';
import 'package:compendium_app/src/data/require_performed_for_history_scope.dart';
import 'package:compendium_app/src/data/default_program_caller_scope.dart';
import 'package:compendium_app/src/data/track_history_for_all_callers_scope.dart';
import 'package:compendium_app/src/models/dance_list_entry.dart';
import 'package:compendium_app/src/search/facet_labels.dart';
import 'package:compendium_app/src/theme/set_list_accents.dart';
import 'package:compendium_app/src/widgets/dance_form_icon.dart';
import 'package:compendium_app/src/widgets/dance_list_tile.dart';

import '../support/test_repositories.dart';
import '../support/l10n_harness.dart';

final _now = DateTime.utc(2026, 1, 1);

DanceListEntry _entry({
  int? rating,
  DanceCallCounts callCounts = const DanceCallCounts(all: 0, performed: 0),
  Formation formation = const Formation(FormationShape.dupleImproper),
  bool mixer = false,
}) => DanceListEntry(
  dance: Dance(
    id: 'd1',
    title: 'Test Dance',
    form: DanceForm.ecd,
    formation: formation,
    rating: rating,
    mixer: mixer,
    createdAt: _now,
    updatedAt: _now,
  ),
  authorNames: const [],
  tagNames: const [],
  listCustomFields: const [],
  callCounts: callCounts,
);

Future<void> _pump(
  WidgetTester tester,
  DanceListEntry entry, {
  bool? requirePerformed,
  VoidCallback? onLongPress,
}) async {
  Widget tile = DanceListTile(
    entry: entry,
    onTap: () {},
    onLongPress: onLongPress,
  );
  if (requirePerformed != null) {
    tile = RequirePerformedForHistoryScope(
      notifier: ValueNotifier<bool>(requirePerformed),
      child: tile,
    );
  }
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: Scaffold(body: tile),
    ),
  );
}

/// Pumps a [DanceListTile] with [visibleFields] passed directly to the tile.
/// When [visibleFields] is omitted the parameter is null and the tile defaults
/// to showing all fields (same as all non-collection call sites).
Future<void> _pumpWithFields(
  WidgetTester tester,
  DanceListEntry entry, {
  Set<CollectionTileField>? visibleFields,
}) async {
  final tile = DanceListTile(
    entry: entry,
    onTap: () {},
    visibleFields: visibleFields,
  );
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: Scaffold(body: tile),
    ),
  );
}

/// A [DanceListEntry] populated with every field that [DanceListTile] can
/// show so tests can selectively hide them via the [DanceListTile.visibleFields] parameter.
DanceListEntry _richEntry() => DanceListEntry(
  dance: Dance(
    id: 'rich1',
    title: 'Rich Dance',
    form: DanceForm.contra,
    formation: const Formation(FormationShape.dupleImproper),
    rating: 3,
    level: DanceLevel.intermediate,
    createdAt: _now,
    updatedAt: _now,
  ),
  authorNames: const ['Alice'],
  tagNames: const ['tag-one'],
  tags: const [(id: 't1', name: 'tag-one', color: null)],
  listCustomFields: const [(label: 'Custom', value: 'custom-val')],
  callCounts: const DanceCallCounts(all: 7, performed: 7),
);

void main() {
  testWidgets('selection checkbox toggles through the required onTap', (
    tester,
  ) async {
    var taps = 0;
    final entry = _entry();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: DanceListTile(
            entry: entry,
            selectionMode: true,
            onTap: () => taps++,
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(ValueKey('batch-checkbox-${entry.dance.id}')));
    expect(taps, 1);
    await tester.tap(find.byType(ListTile));
    expect(taps, 2);
  });

  testWidgets('shows the drill-in chevron by default', (tester) async {
    await _pump(tester, _entry());

    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
  });

  testWidgets('can hide the drill-in chevron without a trailing placeholder', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: DanceListTile(
            entry: _entry(),
            onTap: () {},
            showChevron: false,
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.chevron_right), findsNothing);
    expect(tester.widget<ListTile>(find.byType(ListTile)).trailing, isNull);
  });

  testWidgets('hiding the chevron preserves row actions', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: DanceListTile(
            entry: _entry(),
            onTap: () {},
            onDuplicate: () {},
            showChevron: false,
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('dance-actions-d1')), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsNothing);
  });

  group('Add tags row action (issue #1416)', () {
    Future<void> pumpWith(
      WidgetTester tester, {
      VoidCallback? onAddTags,
      VoidCallback? onDuplicate,
    }) => tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: DanceListTile(
            entry: _entry(),
            onTap: () {},
            onAddTags: onAddTags,
            onDuplicate: onDuplicate,
          ),
        ),
      ),
    );

    testWidgets('the menu offers Add tags and invokes only onAddTags', (
      tester,
    ) async {
      var addTags = 0;
      var duplicates = 0;
      await pumpWith(
        tester,
        onAddTags: () => addTags++,
        onDuplicate: () => duplicates++,
      );

      await tester.tap(find.byKey(const ValueKey('dance-actions-d1')));
      await tester.pumpAndSettle();
      expect(find.text('Add tags'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('dance-action-add-tags')));
      await tester.pumpAndSettle();

      expect(addTags, 1);
      expect(duplicates, 0);
    });

    testWidgets('the menu exists for onAddTags alone', (tester) async {
      await pumpWith(tester, onAddTags: () {});
      expect(find.byKey(const ValueKey('dance-actions-d1')), findsOneWidget);
    });

    testWidgets('no item appears when onAddTags is not wired', (tester) async {
      await pumpWith(tester, onDuplicate: () {});

      await tester.tap(find.byKey(const ValueKey('dance-actions-d1')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('dance-action-duplicate')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('dance-action-add-tags')), findsNothing);
    });
  });

  testWidgets('rating indicator shows the value with a semantic label', (
    tester,
  ) async {
    await _pump(tester, _entry(rating: 4));

    final indicator = find.byKey(const ValueKey('rating-indicator'));
    expect(indicator, findsOneWidget);
    expect(
      find.descendant(of: indicator, matching: find.text('4')),
      findsOneWidget,
    );

    final label = tester.widget<Text>(
      find.descendant(of: indicator, matching: find.byType(Text)),
    );
    expect(label.semanticsLabel, 'Rating: 4 of 5 stars');
  });

  testWidgets('no rating indicator is shown for an unrated dance', (
    tester,
  ) async {
    await _pump(tester, _entry());
    expect(find.byKey(const ValueKey('rating-indicator')), findsNothing);
  });

  testWidgets('shows a form-type leading avatar with an icon + text label', (
    tester,
  ) async {
    await _pump(tester, _entry());

    // The avatar carries the form icon...
    final avatar = find.byType(CircleAvatar);
    expect(avatar, findsOneWidget);
    expect(
      find.descendant(
        of: avatar,
        matching: find.byWidgetPredicate(
          (w) => w is DanceFormIcon && w.form == DanceForm.ecd,
        ),
      ),
      findsOneWidget,
    );
    // ...and the meaning is not glyph-only: the form label is the tooltip.
    expect(
      find.ancestor(of: avatar, matching: find.byType(Tooltip)),
      findsOneWidget,
    );
    final tooltip = tester.widget<Tooltip>(
      find.ancestor(of: avatar, matching: find.byType(Tooltip)),
    );
    expect(tooltip.message, 'English (ECD)');
  });

  testWidgets('title uses the themed titleMedium style', (tester) async {
    await _pump(tester, _entry());
    final title = tester.widget<Text>(find.text('Test Dance'));
    final expected = Theme.of(
      tester.element(find.text('Test Dance')),
    ).textTheme.titleMedium;
    expect(title.style, expected);
  });

  group('×N chip (called count)', () {
    final chipKey = const ValueKey('called-count-d1');

    testWidgets('is hidden when the dance has never been called', (
      tester,
    ) async {
      await _pump(tester, _entry());
      expect(find.byKey(chipKey), findsNothing);
    });

    testWidgets('shows the all-occurrences count with plural semantics', (
      tester,
    ) async {
      await _pump(
        tester,
        _entry(callCounts: const DanceCallCounts(all: 3, performed: 1)),
      );
      final chip = find.byKey(chipKey);
      expect(chip, findsOneWidget);
      final label = tester.widget<Text>(
        find.descendant(of: chip, matching: find.byType(Text)),
      );
      expect(label.data, '×3');
      expect(label.semanticsLabel, startsWith('3 counted appearances.'));
    });

    testWidgets('uses the singular counted-appearance semantic label', (
      tester,
    ) async {
      await _pump(
        tester,
        _entry(callCounts: const DanceCallCounts(all: 1, performed: 0)),
      );
      final label = tester.widget<Text>(
        find.descendant(of: find.byKey(chipKey), matching: find.byType(Text)),
      );
      expect(label.data, '×1');
      expect(label.semanticsLabel, startsWith('1 counted appearance.'));
    });

    testWidgets(
      'honors Require-mark-performed: shows the performed-only count',
      (tester) async {
        await _pump(
          tester,
          _entry(callCounts: const DanceCallCounts(all: 3, performed: 1)),
          requirePerformed: true,
        );
        final label = tester.widget<Text>(
          find.descendant(of: find.byKey(chipKey), matching: find.byType(Text)),
        );
        expect(label.data, '×1');
        expect(label.semanticsLabel, startsWith('1 counted appearance.'));
      },
    );

    testWidgets(
      'is hidden when performed count is zero and mark-performed is required',
      (tester) async {
        await _pump(
          tester,
          _entry(callCounts: const DanceCallCounts(all: 2, performed: 0)),
          requirePerformed: true,
        );
        expect(find.byKey(chipKey), findsNothing);
      },
    );

    testWidgets(
      'count updates live when the RequirePerformedForHistoryScope flips '
      '(no list reload)',
      (tester) async {
        final notifier = ValueNotifier<bool>(false);
        addTearDown(notifier.dispose);
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: Scaffold(
              body: RequirePerformedForHistoryScope(
                notifier: notifier,
                child: DanceListTile(
                  entry: _entry(
                    callCounts: const DanceCallCounts(all: 3, performed: 1),
                  ),
                  onTap: () {},
                ),
              ),
            ),
          ),
        );

        // Default scope: all occurrences.
        Text label() => tester.widget<Text>(
          find.descendant(of: find.byKey(chipKey), matching: find.byType(Text)),
        );
        expect(label().data, '×3');

        // Flip the setting on — the InheritedNotifier rebuilds the tile with
        // the performed-only tally, without any reload of the list.
        notifier.value = true;
        await tester.pump();
        expect(label().data, '×1');

        // Flip back off — the tile returns to the all-occurrences tally.
        notifier.value = false;
        await tester.pump();
        expect(label().data, '×3');
      },
    );

    testWidgets(
      'count follows Require an event date live, combined with Require mark '
      'performed (F6)',
      (tester) async {
        final performed = ValueNotifier<bool>(false);
        final eventDate = ValueNotifier<bool>(false);
        addTearDown(performed.dispose);
        addTearDown(eventDate.dispose);
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: Scaffold(
              body: RequirePerformedForHistoryScope(
                notifier: performed,
                child: RequireEventDateForHistoryScope(
                  notifier: eventDate,
                  child: DanceListTile(
                    entry: _entry(
                      callCounts: const DanceCallCounts(
                        all: 4,
                        performed: 3,
                        dated: 2,
                        performedDated: 1,
                      ),
                    ),
                    onTap: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        Text label() => tester.widget<Text>(
          find.descendant(of: find.byKey(chipKey), matching: find.byType(Text)),
        );
        expect(label().data, '×4');
        expect(label().semanticsLabel, contains('Primary slots count without'));
        expect(
          label().semanticsLabel,
          contains('An event date is not required.'),
        );

        eventDate.value = true;
        await tester.pump();
        expect(label().data, '×2');
        expect(label().semanticsLabel, contains('An event date is required.'));

        performed.value = true;
        await tester.pump();
        expect(label().data, '×1');
        expect(
          label().semanticsLabel,
          contains('Only slots marked performed count.'),
        );

        eventDate.value = false;
        await tester.pump();
        expect(label().data, '×3');
        expect(
          label().semanticsLabel,
          contains('An event date is not required.'),
        );
      },
    );
    testWidgets('count tooltip explains policy without taking the row tap', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: DanceListTile(
              entry: _entry(
                callCounts: const DanceCallCounts(all: 1, performed: 0),
              ),
              onTap: () => taps++,
            ),
          ),
        ),
      );
      final chip = find.byKey(chipKey);
      final tooltip = tester.widget<Tooltip>(
        find.ancestor(of: chip, matching: find.byType(Tooltip)),
      );
      expect(tooltip.message, startsWith('1 counted appearance.'));
      expect(tooltip.message, contains('alternates count only when marked'));
      expect(tooltip.message, contains('Caller scope follows'));
      expect(tooltip.message, contains('About calling history'));
      await tester.tap(chip);
      expect(taps, 1);
    });
    testWidgets('count tooltip preserves row long press and mouse hover', (
      tester,
    ) async {
      var longPresses = 0;
      await _pump(
        tester,
        _entry(callCounts: const DanceCallCounts(all: 1, performed: 0)),
        onLongPress: () => longPresses++,
      );
      final chip = find.byKey(chipKey);
      final tooltip = tester.widget<Tooltip>(
        find.ancestor(of: chip, matching: find.byType(Tooltip)),
      );

      await tester.longPress(chip);
      await tester.pumpAndSettle();
      expect(longPresses, 1);
      expect(find.text(tooltip.message!), findsNothing);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(chip));
      await tester.pumpAndSettle();
      expect(find.text(tooltip.message!), findsOneWidget);
      await mouse.removePointer();
      await tester.pumpAndSettle();
    });
    testWidgets('count tooltip retains long press without a row handler', (
      tester,
    ) async {
      await _pump(
        tester,
        _entry(callCounts: const DanceCallCounts(all: 1, performed: 0)),
      );
      final chip = find.byKey(chipKey);
      final tooltip = tester.widget<Tooltip>(
        find.ancestor(of: chip, matching: find.byType(Tooltip)),
      );

      await tester.longPress(chip);
      await tester.pumpAndSettle();
      expect(find.text(tooltip.message!), findsOneWidget);
    });
    testWidgets(
      'count explanation follows live caller scope without guessing',
      (tester) async {
        final caller = ValueNotifier<String>('Test caller');
        final allCallers = ValueNotifier<bool>(false);
        addTearDown(caller.dispose);
        addTearDown(allCallers.dispose);
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: TrackHistoryForAllCallersScope(
              notifier: allCallers,
              child: DefaultProgramCallerScope(
                notifier: caller,
                child: Scaffold(
                  body: DanceListTile(
                    entry: _entry(
                      callCounts: const DanceCallCounts(all: 1, performed: 0),
                    ),
                    onTap: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        Text label() => tester.widget<Text>(
          find.descendant(of: find.byKey(chipKey), matching: find.byType(Text)),
        );
        expect(
          label().semanticsLabel,
          contains('Caller scope: Test caller and unattributed programs.'),
        );
        caller.value = '';
        await tester.pump();
        expect(label().semanticsLabel, contains('Caller scope: all callers.'));
        caller.value = 'Someone else';
        allCallers.value = true;
        await tester.pump();
        expect(label().semanticsLabel, contains('Caller scope: all callers.'));
        expect(label().data, '×1');
      },
    );
  });

  group('formation glyph turns for a Becket', () {
    Finder formationGlyph() =>
        find.byWidgetPredicate((w) => w is Icon && w.icon == formationIcon);
    // The formation Chip whose avatar holds the glyph. Asserting on the
    // avatar itself (not any RotatedBox ancestor) means a mutation that turns
    // the whole chip instead of the glyph fails these tests.
    Finder formationChip() =>
        find.ancestor(of: formationGlyph(), matching: find.byType(Chip));

    testWidgets(
      'a Becket (CW or CCW) turns the glyph a quarter turn clockwise',
      (tester) async {
        for (final shape in [
          FormationShape.becketCw,
          FormationShape.becketCcw,
        ]) {
          await _pump(tester, _entry(formation: Formation(shape)));
          final avatar = tester.widget<Chip>(formationChip()).avatar;
          expect(avatar, isA<RotatedBox>(), reason: '$shape');
          expect((avatar! as RotatedBox).quarterTurns, 1, reason: '$shape');
        }
      },
    );

    testWidgets(
      'a longways dance detailed Becket reads Becket, so it turns too',
      (tester) async {
        await _pump(
          tester,
          _entry(
            formation: const Formation(
              FormationShape.longways,
              detail: 'Becket',
            ),
          ),
        );
        final avatar = tester.widget<Chip>(formationChip()).avatar;
        expect(avatar, isA<RotatedBox>());
        expect((avatar! as RotatedBox).quarterTurns, 1);
      },
    );

    testWidgets('a longways dance with an unrelated detail stays upright', (
      tester,
    ) async {
      await _pump(
        tester,
        _entry(
          formation: const Formation(
            FormationShape.longways,
            detail: 'double progression variant',
          ),
        ),
      );
      expect(tester.widget<Chip>(formationChip()).avatar, isA<Icon>());
    });

    testWidgets('other formations keep the glyph upright', (tester) async {
      await _pump(
        tester,
        _entry(formation: const Formation(FormationShape.dupleImproper)),
      );
      expect(formationGlyph(), findsOneWidget);
      expect(tester.widget<Chip>(formationChip()).avatar, isA<Icon>());
    });
  });

  group('formation label colour (issue #367)', () {
    Chip formationChip(WidgetTester tester) {
      final chip = find.ancestor(
        of: find.text('Becket (CW)'),
        matching: find.byType(Chip),
      );
      return tester.widget<Chip>(chip);
    }

    testWidgets('no override ⇒ formation chip renders with no tint', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.ensureMigrated();
      final controller = FormationColorsController(repos.settings);
      await controller.load();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: FormationColorsScope(
              controller: controller,
              child: DanceListTile(
                entry: _entry(
                  formation: const Formation(FormationShape.becketCw),
                ),
                onTap: () {},
              ),
            ),
          ),
        ),
      );
      expect(formationChip(tester).backgroundColor, isNull);
    });

    testWidgets('an override tints the formation chip with a readable label', (
      tester,
    ) async {
      const yellow = Color(0xFFFFEB3B);
      final repos = openTestRepositories();
      await repos.ensureMigrated();
      final controller = FormationColorsController(repos.settings);
      await controller.load();
      await controller.setColor(FormationShape.becketCw, yellow);

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: FormationColorsScope(
              controller: controller,
              child: DanceListTile(
                entry: _entry(
                  formation: const Formation(FormationShape.becketCw),
                ),
                onTap: () {},
              ),
            ),
          ),
        ),
      );

      expect(formationChip(tester).backgroundColor, yellow);
      // The label stays present (colour is never the only signal) and legible.
      final label = tester.widget<Text>(find.text('Becket (CW)'));
      expect(label.style?.color, readableForegroundOn(yellow));
    });
  });

  // ── CollectionTileFieldsScope field-visibility (issue #767) ─────────────
  group('CollectionTileFieldsScope', () {
    testWidgets(
      'title is always shown regardless of which fields are visible',
      (tester) async {
        await _pumpWithFields(
          tester,
          _richEntry(),
          visibleFields: const {}, // nothing visible
        );

        expect(find.text('Rich Dance'), findsOneWidget);
      },
    );

    testWidgets('all fields shown when visibleFields is null (safe default)', (
      tester,
    ) async {
      // null visibleFields → effectiveFields defaults to CollectionTileField.all.
      await _pumpWithFields(tester, _richEntry());

      expect(find.text('Alice'), findsOneWidget);
      expect(find.byKey(const ValueKey('rating-indicator')), findsOneWidget);
      expect(find.text('tag-one'), findsOneWidget);
    });

    testWidgets('tags hidden when CollectionTileField.tags absent', (
      tester,
    ) async {
      await _pumpWithFields(
        tester,
        _richEntry(),
        visibleFields: CollectionTileField.all.difference({
          CollectionTileField.tags,
        }),
      );

      expect(find.text('tag-one'), findsNothing);
      // Title must still be present.
      expect(find.text('Rich Dance'), findsOneWidget);
    });

    testWidgets('authors hidden when CollectionTileField.authors absent', (
      tester,
    ) async {
      await _pumpWithFields(
        tester,
        _richEntry(),
        visibleFields: CollectionTileField.all.difference({
          CollectionTileField.authors,
        }),
      );

      expect(find.text('Alice'), findsNothing);
      expect(find.text('Rich Dance'), findsOneWidget);
    });

    testWidgets('rating hidden when CollectionTileField.rating absent', (
      tester,
    ) async {
      await _pumpWithFields(
        tester,
        _richEntry(),
        visibleFields: CollectionTileField.all.difference({
          CollectionTileField.rating,
        }),
      );

      expect(find.byKey(const ValueKey('rating-indicator')), findsNothing);
      expect(find.text('Rich Dance'), findsOneWidget);
    });

    testWidgets(
      'called-count chip hidden when CollectionTileField.calledCount absent',
      (tester) async {
        await _pumpWithFields(
          tester,
          _richEntry(),
          visibleFields: CollectionTileField.all.difference({
            CollectionTileField.calledCount,
          }),
        );

        expect(find.byKey(const ValueKey('called-count-rich1')), findsNothing);
        expect(find.text('Rich Dance'), findsOneWidget);
      },
    );

    testWidgets(
      'formation chip hidden when CollectionTileField.formation absent',
      (tester) async {
        await _pumpWithFields(
          tester,
          _richEntry(),
          visibleFields: CollectionTileField.all.difference({
            CollectionTileField.formation,
          }),
        );

        // The formation label text is absent when the chip is hidden.
        expect(find.text('Improper'), findsNothing);
        expect(find.text('Rich Dance'), findsOneWidget);
      },
    );

    testWidgets(
      'tile with visibleFields: null shows all chips even when an ancestor '
      'scope holds a restricted set — call sites that do not opt in are unaffected',
      (tester) async {
        // This pins the opt-in contract: a call site that passes no visibleFields
        // always gets full density regardless of any CollectionTileFieldsScope
        // in the tree. A future refactor that makes the widget read the scope
        // again "as a convenience" would break this test.
        final restrictedNotifier = ValueNotifier<Set<CollectionTileField>>(
          {CollectionTileField.formation}, // only formation would be visible
        );
        addTearDown(restrictedNotifier.dispose);

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: Scaffold(
              body: CollectionTileFieldsScope(
                notifier: restrictedNotifier,
                // visibleFields omitted — simulates picker, search, program list
                child: DanceListTile(entry: _richEntry(), onTap: () {}),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // All chips shown despite the restricted scope.
        expect(find.text('tag-one'), findsOneWidget);
        expect(find.text('Rich Dance'), findsOneWidget);
        expect(find.text('Alice'), findsOneWidget);
        expect(find.text('Improper'), findsOneWidget);
      },
    );

    test('fromJson returns null for unrecognised field names', () {
      // Guards against a silent rename hiding a chip forever: if an old stored
      // name is not recognised, fromJson must return null so the loading code
      // can fall back to the full set rather than silently dropping the field.
      expect(CollectionTileField.fromJson('nonexistentField'), isNull);
      expect(CollectionTileField.fromJson(''), isNull);
      // Recognised values still round-trip correctly.
      for (final f in CollectionTileField.values) {
        expect(CollectionTileField.fromJson(f.toJson()), f);
      }
    });

    group('decodeStored', () {
      // These are unit tests of the persistence-decoding logic that lives in
      // CollectionTileFieldsScope.decodeStored.  Each case corresponds to a
      // real storage state that must produce a specific outcome.

      test('null (key absent) falls back to all-visible', () {
        expect(
          CollectionTileFieldsScope.decodeStored(null),
          CollectionTileField.all,
        );
      });

      test('non-List value (corrupt) falls back to all-visible', () {
        expect(
          CollectionTileFieldsScope.decodeStored('notAList'),
          CollectionTileField.all,
        );
      });

      test('empty list honours the user choice of zero visible fields', () {
        // The user unchecked every field and the setting was persisted as [].
        // Reloading must honour the empty choice, not revert to all-visible.
        expect(CollectionTileFieldsScope.decodeStored(<dynamic>[]), isEmpty);
      });

      test('list of only unknown names falls back to all-visible', () {
        // Forward-compat: stored on a future build, opened on an older one.
        // All values unrecognised → safer to show everything than nothing.
        expect(
          CollectionTileFieldsScope.decodeStored(['futureField', 'anotherNew']),
          CollectionTileField.all,
        );
      });

      test('list of known names decodes to the matching set', () {
        expect(CollectionTileFieldsScope.decodeStored(['tags', 'rating']), {
          CollectionTileField.tags,
          CollectionTileField.rating,
        });
      });

      test('mixed known/unknown names: keeps only the recognised subset', () {
        expect(
          CollectionTileFieldsScope.decodeStored(['tags', 'futureField']),
          {CollectionTileField.tags},
        );
      });
    });

    testWidgets('tile shows only the title when the scope holds an empty set '
        '(the state produced by loading [] from settings after the bug fix)', (
      tester,
    ) async {
      await _pumpWithFields(tester, _richEntry(), visibleFields: const {});
      expect(find.text('Rich Dance'), findsOneWidget); // title always shown
      expect(find.text('tag-one'), findsNothing); // tags hidden
      expect(find.text('Alice'), findsNothing); // authors hidden
      // Spot-check a second chip group to confirm it's not just tags.
      expect(find.text('Improper'), findsNothing); // formation hidden
    });
  });

  group('unreadable badge (#1347)', () {
    // The badge's defining property is that it does NOT belong to the
    // visible-field configuration: a row whose stored figures or tunes cannot be
    // decoded looks exactly like a row that simply has none, and a user who has
    // turned every optional field off is the one least able to tell. The tests
    // below therefore pump with `visibleFields: const {}` — the state the group
    // above proves hides everything else — so a refactor that nests this chip
    // under any configured field reds here instead of passing quietly.
    DanceListEntry unreadableEntry({
      bool figures = false,
      bool tunes = false,
    }) => DanceListEntry(
      dance: Dance(
        id: 'u1',
        title: 'Unreadable Dance',
        figuresSource: figures ? const UnreadableFigures('[{"kind":') : null,
        tunesSource: tunes ? const UnreadableTunes('[1,2,3]') : null,
        createdAt: _now,
        updatedAt: _now,
      ),
      authorNames: const [],
      tagNames: const [],
      listCustomFields: const [],
      callCounts: const DanceCallCounts(all: 0, performed: 0),
    );

    testWidgets('shown for unreadable figures with no fields visible', (
      tester,
    ) async {
      await _pumpWithFields(
        tester,
        unreadableEntry(figures: true),
        visibleFields: const {},
      );

      expect(find.text("Can't be read"), findsOneWidget);
    });

    testWidgets('shown for unreadable tunes with no fields visible', (
      tester,
    ) async {
      await _pumpWithFields(
        tester,
        unreadableEntry(tunes: true),
        visibleFields: const {},
      );

      expect(find.text("Can't be read"), findsOneWidget);
    });

    testWidgets('absent when both stored lists decode', (tester) async {
      await _pumpWithFields(tester, _richEntry(), visibleFields: const {});

      expect(find.text("Can't be read"), findsNothing);
    });
  });

  group('mixer chip (issue #732)', () {
    testWidgets('mixer chip absent when dance.mixer is false', (tester) async {
      await _pump(tester, _entry(mixer: false));
      expect(find.byKey(const ValueKey('mixer-chip')), findsNothing);
    });

    testWidgets('mixer chip present when dance.mixer is true', (tester) async {
      await _pump(tester, _entry(mixer: true));
      expect(find.byKey(const ValueKey('mixer-chip')), findsOneWidget);
    });

    testWidgets('mixer chip hidden when CollectionTileField.level absent', (
      tester,
    ) async {
      await _pumpWithFields(
        tester,
        DanceListEntry(
          dance: Dance(
            id: 'd1',
            title: 'Test Dance',
            form: DanceForm.contra,
            formation: const Formation(FormationShape.dupleImproper),
            mixer: true,
            createdAt: _now,
            updatedAt: _now,
          ),
          authorNames: const [],
          tagNames: const [],
          listCustomFields: const [],
          callCounts: const DanceCallCounts(all: 0, performed: 0),
        ),
        visibleFields: CollectionTileField.values.toSet()
          ..remove(CollectionTileField.level),
      );
      expect(find.byKey(const ValueKey('mixer-chip')), findsNothing);
    });
  });

  testWidgets('canonicalizes custom-field values without rewriting labels', (
    tester,
  ) async {
    final entry = DanceListEntry(
      dance: Dance(
        id: 'custom-field',
        title: 'Custom Field Dance',
        form: DanceForm.contra,
        formation: const Formation(FormationShape.dupleImproper),
        createdAt: _now,
        updatedAt: _now,
      ),
      authorNames: const [],
      tagNames: const [],
      listCustomFields: const [(label: 'Group: Ladies', value: 'Gypsy')],
      callCounts: const DanceCallCounts(all: 0, performed: 0),
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: CanonicalDiscouragedTermsScope(
            notifier: ValueNotifier<bool>(true),
            child: DanceListTile(entry: entry, onTap: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Group: Ladies: Shoulder round'), findsOneWidget);
  });
}
