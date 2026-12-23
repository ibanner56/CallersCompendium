import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/collection_tile_fields_scope.dart';
import 'package:compendium_app/src/data/formation_colors_controller.dart';
import 'package:compendium_app/src/data/formation_colors_scope.dart';
import 'package:compendium_app/src/data/canonical_discouraged_terms_scope.dart';
import 'package:compendium_app/src/data/require_event_date_for_history_scope.dart';
import 'package:compendium_app/src/data/require_performed_for_history_scope.dart';
import 'package:compendium_app/src/data/default_program_caller_scope.dart';
import 'package:compendium_app/src/data/track_history_for_all_callers_scope.dart';
import 'package:compendium_app/src/models/dance_list_entry.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/theme/wcag.dart';
import 'package:compendium_app/src/widgets/dance_form_icon.dart';
import 'package:compendium_app/src/widgets/dance_form_avatar.dart';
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
  VoidCallback? onTap,
  VoidCallback? onLongPress,
  bool selectionMode = false,
}) async {
  Widget tile = DanceListTile(
    entry: entry,
    onTap: onTap ?? () {},
    onLongPress: onLongPress,
    selectionMode: selectionMode,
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

/// The detail line's text ("" when the row has none), the rating's star as
/// U+FFFC.
String _details(WidgetTester tester, String danceId) {
  final finder = find.byKey(ValueKey('dance-row-details-$danceId'));
  if (finder.evaluate().isEmpty) return '';
  return tester.widget<Text>(finder).textSpan!.toPlainText();
}

/// The detail line split into its values.
List<String> _detailValues(WidgetTester tester, String danceId) {
  final text = _details(tester, danceId);
  return text.isEmpty ? const [] : text.split(' · ');
}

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

  testWidgets('the rating is a star and its value, spelled out for AT', (
    tester,
  ) async {
    await _pump(tester, _entry(rating: 4));

    expect(find.byKey(const ValueKey('rating-star-d1')), findsOneWidget);
    expect(_detailValues(tester, 'd1'), contains('\uFFFC4'));
    final details = tester.widget<Text>(
      find.byKey(const ValueKey('dance-row-details-d1')),
    );
    expect(details.semanticsLabel, endsWith('Rating: 4 of 5 stars'));
  });

  testWidgets('no rating is shown for an unrated dance', (tester) async {
    await _pump(tester, _entry());
    expect(find.byKey(const ValueKey('rating-star-d1')), findsNothing);
    expect(_details(tester, 'd1'), 'Improper');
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
    String rule(WidgetTester tester) => tester
        .widget<Tooltip>(
          find
              .ancestor(of: find.byKey(chipKey), matching: find.byType(Tooltip))
              .first,
        )
        .message!;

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
      expect(label.semanticsLabel, '3 counted appearances');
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
      expect(label.semanticsLabel, '1 counted appearance');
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
        expect(label.semanticsLabel, '1 counted appearance');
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
        expect(rule(tester), contains('Primary slots count without'));
        expect(rule(tester), contains('An event date is not required.'));

        eventDate.value = true;
        await tester.pump();
        expect(label().data, '×2');
        expect(rule(tester), contains('An event date is required.'));

        performed.value = true;
        await tester.pump();
        expect(label().data, '×1');
        expect(rule(tester), contains('Only slots marked performed count.'));

        eventDate.value = false;
        await tester.pump();
        expect(label().data, '×3');
        expect(rule(tester), contains('An event date is not required.'));
      },
    );
    testWidgets('a tap opens About calling history, not the dance; a tap '
        'elsewhere on the row still opens the dance (#3101)', (tester) async {
      var taps = 0;
      await _pump(
        tester,
        _entry(callCounts: const DanceCallCounts(all: 4, performed: 2)),
        requirePerformed: true,
        onTap: () => taps++,
        onLongPress: () {},
      );
      await tester.tap(find.byKey(chipKey));
      await tester.pumpAndSettle();
      final dialog = find.byType(AlertDialog);
      expect(
        find.descendant(
          of: dialog,
          matching: find.text('About calling history'),
        ),
        findsOneWidget,
      );
      // The rule in force on the row is the one the dialog explains.
      expect(
        find.descendant(
          of: dialog,
          matching: find.textContaining('Only slots marked performed count.'),
        ),
        findsOneWidget,
      );
      expect(taps, 0);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
      expect(taps, 0);

      await tester.tap(find.text('Test Dance'));
      expect(taps, 1);
    });

    testWidgets('a long press on the chip is the row\'s; hovering it shows '
        'the rule', (tester) async {
      var longPresses = 0;
      await _pump(
        tester,
        _entry(callCounts: const DanceCallCounts(all: 1, performed: 0)),
        onLongPress: () => longPresses++,
      );
      final message = rule(tester);
      expect(message, startsWith('1 counted appearance.'));
      expect(message, contains('alternates count only when marked'));
      expect(message, contains('Caller scope follows'));

      await tester.longPress(find.byKey(chipKey));
      await tester.pumpAndSettle();
      expect(longPresses, 1);
      expect(find.text(message), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.byKey(chipKey)));
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
      await mouse.removePointer();
      await tester.pumpAndSettle();
    });

    testWidgets('in batch selection the chip is inert: a tap ticks the row, '
        'and a long press shows the rule', (tester) async {
      var taps = 0;
      await _pump(
        tester,
        _entry(callCounts: const DanceCallCounts(all: 4, performed: 2)),
        onTap: () => taps++,
        selectionMode: true,
      );
      await tester.tap(find.byKey(chipKey));
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(find.byType(AlertDialog), findsNothing);

      await tester.longPress(find.byKey(chipKey));
      await tester.pumpAndSettle();
      expect(find.text(rule(tester)), findsOneWidget);
    });

    testWidgets('a screen reader hears the count once, on one button that '
        'opens the explanation', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(
        tester,
        _entry(callCounts: const DanceCallCounts(all: 4, performed: 2)),
        onLongPress: () {},
      );
      expect(
        find.semantics.byPredicate(
          (node) => node.label.contains('counted appearance'),
        ),
        findsOne,
      );
      expect(
        tester.getSemantics(find.byKey(chipKey)),
        isSemantics(
          label: '4 counted appearances',
          hint: 'About calling history',
          tooltip: '',
          isButton: true,
          isFocusable: true,
          hasTapAction: true,
        ),
      );
      tester.semantics.tap(find.semantics.byLabel('4 counted appearances'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      semantics.dispose();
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
          rule(tester),
          contains('Caller scope: Test caller and unattributed programs.'),
        );
        caller.value = '';
        await tester.pump();
        expect(rule(tester), contains('Caller scope: all callers.'));
        caller.value = 'Someone else';
        allCallers.value = true;
        await tester.pump();
        expect(rule(tester), contains('Caller scope: all callers.'));
        expect(label().data, '×1');
      },
    );
  });

  group('a long press on the dance-form circle (#3101)', () {
    testWidgets('is the row\'s; hovering still names the form', (tester) async {
      var longPresses = 0;
      await _pump(tester, _entry(), onLongPress: () => longPresses++);
      final circle = find.byType(DanceFormAvatar);
      final form = tester
          .widget<Tooltip>(
            find.ancestor(of: circle, matching: find.byType(Tooltip)).first,
          )
          .message!;
      await tester.longPress(circle);
      await tester.pumpAndSettle();
      expect(longPresses, 1);
      expect(find.text(form), findsNothing);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(circle));
      await tester.pumpAndSettle();
      expect(find.text(form), findsOneWidget);
      await mouse.removePointer();
      await tester.pumpAndSettle();
    });

    testWidgets('names the form where the row has no use for it', (
      tester,
    ) async {
      await _pump(tester, _entry());
      final circle = find.byType(DanceFormAvatar);
      final form = tester
          .widget<Tooltip>(
            find.ancestor(of: circle, matching: find.byType(Tooltip)).first,
          )
          .message!;
      await tester.longPress(circle);
      await tester.pumpAndSettle();
      expect(find.text(form), findsOneWidget);
    });
  });

  group('formation colour (issue #367; #3095 maintainer decision)', () {
    const yellow = Color(0xFFFFEB3B);
    const navy = Color(0xFF1A237E);

    Future<void> pumpWithColors(
      WidgetTester tester, {
      Color? override,
      bool batch = false,
      ThemeData? theme,
      Set<CollectionTileField>? visibleFields,
    }) async {
      final repos = openTestRepositories();
      await repos.ensureMigrated();
      final controller = FormationColorsController(repos.settings);
      await controller.load();
      if (override != null) {
        await controller.setColor(FormationShape.becketCw, override);
      }
      await tester.pumpWidget(
        MaterialApp(
          theme: theme ?? AppTheme.light,
          // Read each theme's colours, not a lerp from the one before.
          themeAnimationDuration: Duration.zero,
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
                selectionMode: batch,
                visibleFields: visibleFields,
              ),
            ),
          ),
        ),
      );
    }

    final swatch = find.byKey(const ValueKey('formation-swatch-d1'));
    final ring = find.byKey(const ValueKey('formation-ring-d1'));
    final checkbox = find.byKey(const ValueKey('batch-checkbox-d1'));
    CircleAvatar avatar(WidgetTester tester) =>
        tester.widget<CircleAvatar>(find.byType(CircleAvatar));

    // The formation is written in the line's own colour in every mode: no
    // text on the line takes the override, and none sits on it.
    void expectFormationTextUncoloured(WidgetTester tester) {
      final details = tester.widget<Text>(
        find.byKey(const ValueKey('dance-row-details-d1')),
      );
      expect(details.semanticsLabel, 'Becket (CW)');
      final colours = <Color?>[];
      details.textSpan!.visitChildren((span) {
        if (span is TextSpan && span.text != null) {
          colours.add(span.style?.color);
        }
        return true;
      });
      expect(colours, isNotEmpty);
      expect(colours, everyElement(isNull));
      expect(details.style?.backgroundColor, isNull);
    }

    for (final batch in [false, true]) {
      final mode = batch ? 'batch selection' : 'a normal row';
      testWidgets('no override, $mode: theme colours, no swatch', (
        tester,
      ) async {
        await pumpWithColors(tester, batch: batch);
        expect(swatch, findsNothing);
        expect(ring, findsNothing);
        expect(_details(tester, 'd1'), 'Becket (CW)');
        if (batch) {
          expect(checkbox, findsOneWidget);
          expect(find.byType(CircleAvatar), findsNothing);
        } else {
          final scheme = AppTheme.light.colorScheme;
          expect(avatar(tester).backgroundColor, scheme.secondaryContainer);
          expect(avatar(tester).foregroundColor, scheme.onSecondaryContainer);
        }
        expectFormationTextUncoloured(tester);
      });
    }

    for (final (label, colour) in [('pale', yellow), ('dark', navy)]) {
      testWidgets('$label override, a normal row: the circle fills with it, '
          'its glyph readable, no swatch', (tester) async {
        await pumpWithColors(tester, override: colour);
        expect(avatar(tester).backgroundColor, colour);
        expect(
          Wcag.contrastRatio(avatar(tester).foregroundColor!, colour),
          greaterThanOrEqualTo(Wcag.aaText),
        );
        expect(ring, findsOneWidget);
        expect(swatch, findsNothing);
        expect(_details(tester, 'd1'), 'Becket (CW)');
        expectFormationTextUncoloured(tester);
      });
    }

    testWidgets('override, batch selection: the checkbox, and a swatch '
        'before the formation', (tester) async {
      await pumpWithColors(tester, override: yellow, batch: true);
      expect(checkbox, findsOneWidget);
      expect(find.byType(CircleAvatar), findsNothing);
      final box = tester.widget<Container>(swatch).decoration! as BoxDecoration;
      expect(box.color, yellow);
      final size = tester.getSize(swatch);
      expect(size, const Size(10, 10));
      expect(_details(tester, 'd1'), '\uFFFCBecket (CW)');
      expectFormationTextUncoloured(tester);
    });

    for (final batch in [false, true]) {
      final mode = batch ? 'batch selection' : 'a normal row';
      testWidgets('formation hidden, $mode: the override shows nowhere, so '
          'colour is never the only cue', (tester) async {
        await pumpWithColors(
          tester,
          override: yellow,
          batch: batch,
          visibleFields: CollectionTileField.all.difference({
            CollectionTileField.formation,
          }),
        );
        expect(swatch, findsNothing);
        expect(ring, findsNothing);
        if (!batch) {
          final scheme = AppTheme.light.colorScheme;
          expect(avatar(tester).backgroundColor, scheme.secondaryContainer);
          expect(avatar(tester).foregroundColor, scheme.onSecondaryContainer);
        }
      });
    }

    testWidgets('the filled circle\'s ring and the batch swatch\'s edge read '
        'at 3:1 on every background a row sits on, plain, focused or '
        'hovered, in every theme', (tester) async {
      final themes = {
        'light': AppTheme.light,
        'dark': AppTheme.dark,
        'high contrast': AppTheme.highContrast,
        for (final s in AppThemeSelection.values)
          if (s.scheme case final scheme?) s.name: AppTheme.fromScheme(scheme),
      };
      void expectEdge(ThemeData theme, String what, Color edge) {
        for (final ground in [
          theme.scaffoldBackgroundColor,
          theme.colorScheme.surface,
          theme.colorScheme.surfaceContainerLow,
        ]) {
          for (final background in [
            ground,
            Color.alphaBlend(theme.focusColor, ground),
            Color.alphaBlend(theme.hoverColor, ground),
          ]) {
            expect(
              Wcag.contrastRatio(edge, background),
              greaterThanOrEqualTo(Wcag.aaNonText),
              reason: what,
            );
          }
        }
      }

      Color edgeOf(Decoration decoration) =>
          ((decoration as BoxDecoration).border! as Border).top.color;
      for (final MapEntry(key: name, value: theme) in themes.entries) {
        await pumpWithColors(tester, override: yellow, theme: theme);
        expectEdge(
          theme,
          '$name ring',
          edgeOf(tester.widget<DecoratedBox>(ring).decoration),
        );
        await pumpWithColors(
          tester,
          override: yellow,
          theme: theme,
          batch: true,
        );
        expectEdge(
          theme,
          '$name swatch',
          edgeOf(tester.widget<Container>(swatch).decoration!),
        );
      }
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

      expect(_detailValues(tester, 'rich1'), [
        'Alice',
        'Improper',
        'Intermediate',
        '\uFFFC3',
      ]);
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

      expect(_detailValues(tester, 'rich1'), isNot(contains('Alice')));
      expect(_detailValues(tester, 'rich1'), contains('Improper'));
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

      expect(find.byKey(const ValueKey('rating-star-rich1')), findsNothing);
      expect(_detailValues(tester, 'rich1'), [
        'Alice',
        'Improper',
        'Intermediate',
      ]);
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
      'formation left off the detail line when CollectionTileField.formation absent',
      (tester) async {
        await _pumpWithFields(
          tester,
          _richEntry(),
          visibleFields: CollectionTileField.all.difference({
            CollectionTileField.formation,
          }),
        );

        expect(_detailValues(tester, 'rich1'), [
          'Alice',
          'Intermediate',
          '\uFFFC3',
        ]);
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

        // Every value shown despite the restricted scope.
        expect(find.text('tag-one'), findsOneWidget);
        expect(find.text('Rich Dance'), findsOneWidget);
        expect(_detailValues(tester, 'rich1'), [
          'Alice',
          'Improper',
          'Intermediate',
          '\uFFFC3',
        ]);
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
      // No detail line at all: authors, formation, level and rating hidden.
      expect(_details(tester, 'rich1'), isEmpty);
      expect(find.byType(RawChip), findsNothing);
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

  group('Mixer on the detail line (issue #732)', () {
    testWidgets('Mixer absent when dance.mixer is false', (tester) async {
      await _pump(tester, _entry(mixer: false));
      expect(_detailValues(tester, 'd1'), isNot(contains('Mixer')));
    });

    testWidgets('Mixer on the detail line when dance.mixer is true', (
      tester,
    ) async {
      await _pump(tester, _entry(mixer: true));
      expect(_detailValues(tester, 'd1'), ['Improper', 'Mixer']);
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
      expect(_detailValues(tester, 'd1'), ['Improper']);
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
