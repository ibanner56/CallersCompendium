import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/widgets/program_slot_list_editor.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/l10n_harness.dart';

/// [slots] as their ids in order, an alternate's marked `*`.
List<String> _order(List<ProgramSlot> slots) => [
  for (final s in slots) s.isAlt ? '${s.id}*' : s.id,
];

List<ProgramSlot> _slots() => [
  ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
  ProgramSlot(id: 's2', position: 1, danceId: 'd2'),
];

void main() {
  // Regression for issue #628 (F-L1): `SemanticsService.sendAnnouncement` must
  // honour the ambient `Directionality`, not a hardcoded `TextDirection.ltr`,
  // matching the pattern already used in `figure_list_editor.dart`.
  testWidgets('slot-moved announcement uses the ambient RTL direction, not a '
      'hardcoded LTR (issue #628)', (tester) async {
    final TestDefaultBinaryMessenger messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final List<Map<Object?, Object?>> announcements = [];
    messenger.setMockMessageHandler(SystemChannels.accessibility.name, (
      ByteData? message,
    ) async {
      final decoded = SystemChannels.accessibility.codec.decodeMessage(message);
      if (decoded is Map) announcements.add(decoded.cast());
      return null;
    });
    addTearDown(
      () => messenger.setMockMessageHandler(
        SystemChannels.accessibility.name,
        null,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Directionality(
          // Ambient RTL, established below the MaterialApp's own (LTR,
          // English-locale) Directionality — exactly the context the
          // announcement's `Directionality.maybeOf(context)` call reads.
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: ProgramSlotListEditor(
              slots: _slots(),
              danceTitles: (id) => 'Dance $id',
              formationFor: (_) => null,
              mixerFor: (_) => false,
              onReorder: (_) {},
              onSlotChanged: (_, _) {},
              onPromoteAlternate: (_, _) {},
              onRemove: (_) {},
              onCreateDance: (_) {},
            ),
          ),
        ),
      ),
    );

    // Slot 1 (index 1) has a "move up" action; slot 0 does not.
    await tester.tap(find.byKey(const ValueKey('slot-1-move-up')));
    await tester.pump();

    expect(announcements, isNotEmpty);
    final data = announcements.last['data'] as Map<Object?, Object?>;
    expect(data['textDirection'], TextDirection.rtl.index);
    expect(data['textDirection'], isNot(TextDirection.ltr.index));
  });

  group('dance forms (ADR-006 S5)', () {
    Future<void> pumpForms(WidgetTester tester, Map<String, DanceForm> forms) =>
        tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: Scaffold(
              body: ProgramSlotListEditor(
                slots: [
                  ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
                  ProgramSlot(id: 's2', position: 1, text: 'Break'),
                  ProgramSlot(id: 's3', position: 2, danceId: 'd2'),
                ],
                danceTitles: (id) => 'Dance $id',
                formationFor: (_) => null,
                mixerFor: (_) => false,
                formFor: (id) => forms[id],
                onReorder: (_) {},
                onSlotChanged: (_, _) {},
                onPromoteAlternate: (_, _) {},
                onRemove: (_) {},
                onCreateDance: (_) {},
              ),
            ),
          ),
        );

    Finder subtitle(String slotId, String text) => find.descendant(
      of: find.byKey(ValueKey('slot-$slotId')),
      matching: find.text(text),
    );

    testWidgets('a program that mixes forms names each dance\'s form', (
      tester,
    ) async {
      await pumpForms(tester, {'d1': DanceForm.contra, 'd2': DanceForm.ecd});

      expect(subtitle('s1', 'Contra'), findsOneWidget);
      expect(subtitle('s3', 'English (ECD)'), findsOneWidget);
    });

    testWidgets('a program of one form names none', (tester) async {
      await pumpForms(tester, {'d1': DanceForm.ecd, 'd2': DanceForm.ecd});

      expect(find.text('English (ECD)'), findsNothing);
    });
  });

  // A note's replacement is held locally until Save, just like a dance's
  // replacement. Saving converts the note slot into a dance slot.
  testWidgets('replacing a free-text slot converts it to a dance slot', (
    tester,
  ) async {
    final changes = <ProgramSlot>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: ProgramSlotListEditor(
            slots: [
              ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
              ProgramSlot(id: 's2', position: 1, text: 'Caller note'),
            ],
            danceTitles: (id) => 'Dance $id',
            formationFor: (_) => null,
            mixerFor: (_) => false,
            onReorder: (_) {},
            onSlotChanged: (_, updated) => changes.add(updated),
            onPromoteAlternate: (_, _) {},
            onRemove: (_) {},
            onCreateDance: (_) {},
            onPickReplacementDance: (_) async => 'd2',
          ),
        ),
      ),
    );

    // Dance slot: the replace affordance is present.
    await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit slot'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('slot-edit-replace-dance')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('slot-edit-cancel')));
    await tester.pumpAndSettle();

    // Free-text slots offer the same replacement flow.
    await tester.tap(find.byKey(const ValueKey('slot-1-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit slot'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('slot-edit-replace-dance')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('slot-edit-replace-dance')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('slot-edit-save')));
    await tester.pumpAndSettle();

    expect(changes, hasLength(1));
    expect(changes.single.danceId, 'd2');
    expect(changes.single.text, isNull);
  });

  testWidgets('the edit dialog\'s Alternate dance checkbox explains itself as '
      '"Make an alternate to the row above"', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: ProgramSlotListEditor(
            slots: _slots(),
            danceTitles: (id) => 'Dance $id',
            formationFor: (_) => null,
            mixerFor: (_) => false,
            onReorder: (_, _) {},
            onSlotChanged: (_, _) {},
            onPromoteAlternate: (_, _) {},
            onRemove: (_) {},
            onCreateDance: (_) {},
            onPickReplacementDance: (_) async => null,
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('slot-1-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit slot'));
    await tester.pumpAndSettle();

    final checkbox = find.byKey(const ValueKey('slot-edit-alt'));
    expect(
      find.descendant(of: checkbox, matching: find.text('Alternate dance')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: checkbox,
        matching: find.text('Make an alternate to the row above'),
      ),
      findsOneWidget,
    );
  });

  group('a break in German', () {
    final de = lookupAppLocalizations(const Locale('de'));

    Future<List<ProgramSlot>> editBreak(
      WidgetTester tester,
      Future<void> Function() edit,
    ) async {
      final changes = <ProgramSlot>[];
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: ProgramSlotListEditor(
              slots: [
                ProgramSlot(
                  id: 'break',
                  position: 0,
                  text: Program.breakSlotText,
                ),
              ],
              danceTitles: (id) => 'Dance $id',
              formationFor: (_) => null,
              mixerFor: (_) => false,
              onReorder: (_) {},
              onSlotChanged: (_, updated) => changes.add(updated),
              onPromoteAlternate: (_, _) {},
              onRemove: (_) {},
              onCreateDance: (_) {},
            ),
          ),
        ),
      );
      expect(find.text(de.programsBreakSlotLabel), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(de.programsEditSlotMenu));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('slot-edit-note')))
            .controller!
            .text,
        de.programsBreakSlotLabel,
      );
      await edit();
      await tester.tap(find.byKey(const ValueKey('slot-edit-save')));
      await tester.pumpAndSettle();
      return changes;
    }

    testWidgets('saving another field keeps the stored token', (tester) async {
      final changes = await editBreak(tester, () async {
        await tester.enterText(
          find.byKey(const ValueKey('slot-edit-guest')),
          'Kim',
        );
      });
      expect(changes.single.text, Program.breakSlotText);
      expect(changes.single.isBreak, isTrue);
      expect(changes.single.guestCaller, 'Kim');
    });

    testWidgets('rewriting the label stores what was typed', (tester) async {
      final changes = await editBreak(tester, () async {
        await tester.enterText(
          find.byKey(const ValueKey('slot-edit-note')),
          'Teepause',
        );
      });
      expect(changes.single.text, 'Teepause');
      expect(changes.single.isBreak, isFalse);
    });
  });

  testWidgets('break slots do not offer dance replacement', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: ProgramSlotListEditor(
            slots: [
              ProgramSlot(
                id: 'break',
                position: 0,
                text: Program.breakSlotText,
              ),
            ],
            danceTitles: (id) => 'Dance $id',
            formationFor: (_) => null,
            mixerFor: (_) => false,
            onReorder: (_) {},
            onSlotChanged: (_, _) {},
            onPromoteAlternate: (_, _) {},
            onRemove: (_) {},
            onCreateDance: (_) {},
            onPickReplacementDance: (_) async => 'd2',
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit slot'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('slot-edit-replace-dance')), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('slot-edit-note')),
      'Breakdance',
    );
    await tester.pump();
    expect(
      find.byKey(const ValueKey('slot-edit-replace-dance')),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const ValueKey('slot-edit-note')),
      'Break',
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('slot-edit-replace-dance')), findsNothing);
  });

  testWidgets('replacing after a note validation error clears the error', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: ProgramSlotListEditor(
            slots: [ProgramSlot(id: 'note', position: 0, text: 'Caller note')],
            danceTitles: (id) => 'Dance $id',
            formationFor: (_) => null,
            mixerFor: (_) => false,
            onReorder: (_) {},
            onSlotChanged: (_, _) {},
            onPromoteAlternate: (_, _) {},
            onRemove: (_) {},
            onCreateDance: (_) {},
            onPickReplacementDance: (_) async => 'd2',
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit slot'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('slot-edit-note')), '');
    await tester.tap(find.byKey(const ValueKey('slot-edit-save')));
    await tester.pumpAndSettle();
    expect(find.text('Enter some text for this slot.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('slot-edit-replace-dance')));
    await tester.pumpAndSettle();

    expect(find.text('Enter some text for this slot.'), findsNothing);
  });

  // M3 (issue #964): a pick must be held in the dialog's own state and only
  // committed by Save — otherwise Cancel (or dismissing the dialog any other
  // way) would still have applied the replacement.
  testWidgets('cancelling the slot edit dialog discards a picked replacement '
      '(issue #964)', (tester) async {
    final changes = <ProgramSlot>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: ProgramSlotListEditor(
            slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
            danceTitles: (id) => 'Dance $id',
            formationFor: (_) => null,
            mixerFor: (_) => false,
            onReorder: (_) {},
            onSlotChanged: (_, updated) => changes.add(updated),
            onPromoteAlternate: (_, _) {},
            onRemove: (_) {},
            onCreateDance: (_) {},
            onPickReplacementDance: (_) async => 'd2',
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit slot'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('slot-edit-replace-dance')));
    await tester.pumpAndSettle();

    // The dialog now shows the picked replacement's title...
    expect(find.text('Dance d2'), findsOneWidget);

    // ...but Cancel must discard it: onSlotChanged is never invoked.
    await tester.tap(find.byKey(const ValueKey('slot-edit-cancel')));
    await tester.pumpAndSettle();

    expect(changes, isEmpty);
  });

  // Issue #1270: the scissors button removes the slot (it used to start a
  // cut/paste reorder, leaving "Remove slot" only in the overflow menu). The
  // tooltip keeps its "Cut …" wording by maintainer decision, so these tests
  // find the button by that tooltip and not by key.
  group('row action buttons are full-size touch targets', () {
    testWidgets('move up, move down and cut are at least 44 x 44', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1000, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: ProgramSlotListEditor(
              slots: [
                ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
                ProgramSlot(id: 's2', position: 1, danceId: 'd2'),
              ],
              danceTitles: (id) => 'Dance $id',
              formationFor: (_) => null,
              mixerFor: (_) => false,
              onReorder: (_) {},
              onSlotChanged: (_, _) {},
              onPromoteAlternate: (_, _) {},
              onRemove: (_) {},
              onCreateDance: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final action in ['move-up', 'move-down', 'remove']) {
        final size = tester.getSize(find.byKey(ValueKey('slot-0-$action')));
        expect(size.width, greaterThanOrEqualTo(44), reason: action);
        expect(size.height, greaterThanOrEqualTo(44), reason: action);
      }
    });
  });

  group('scissors button removes the slot (issue #1270)', () {
    Future<void> pumpEditor(
      WidgetTester tester, {
      required List<ProgramSlot> slots,
      required void Function(int index) onRemove,
    }) => tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: ProgramSlotListEditor(
            slots: slots,
            danceTitles: (id) => 'Dance $id',
            formationFor: (_) => null,
            mixerFor: (_) => false,
            onReorder: (_) {},
            onSlotChanged: (_, _) {},
            onPromoteAlternate: (_, _) {},
            onRemove: onRemove,
            onCreateDance: (_) {},
          ),
        ),
      ),
    );

    testWidgets('removes exactly the tapped slot and starts no cut/paste', (
      tester,
    ) async {
      final removed = <int>[];
      await pumpEditor(
        tester,
        slots: [
          ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
          ProgramSlot(id: 's2', position: 1, danceId: 'd2'),
          ProgramSlot(id: 's3', position: 2, danceId: 'd3'),
        ],
        onRemove: removed.add,
      );

      await tester.tap(find.byTooltip('Cut Dance d2'));
      await tester.pumpAndSettle();

      expect(removed, [1]);
      expect(find.byKey(const ValueKey('slot-cut-banner')), findsNothing);
      expect(find.text('Paste here'), findsNothing);
      // The list stays reorderable: every row keeps a live drag handle (the
      // icon alone would also render on an inert placeholder).
      expect(find.byType(ReorderableListView), findsOneWidget);
      expect(find.byType(ReorderableDragStartListener), findsNWidgets(3));
    });

    for (final (kind, slot, tooltip) in [
      (
        'dance',
        ProgramSlot(id: 's', position: 0, danceId: 'd1'),
        'Cut Dance d1',
      ),
      (
        'free-text note',
        ProgramSlot(id: 's', position: 0, text: 'Caller note'),
        'Cut Caller note',
      ),
      (
        'break',
        ProgramSlot(id: 's', position: 0, text: Program.breakSlotText),
        'Cut ${Program.breakSlotText}',
      ),
    ]) {
      testWidgets('works for a $kind slot', (tester) async {
        final removed = <int>[];
        await pumpEditor(tester, slots: [slot], onRemove: removed.add);

        await tester.tap(find.byTooltip(tooltip));
        await tester.pumpAndSettle();

        expect(removed, [0]);
      });
    }

    testWidgets('the overflow menu no longer offers Remove slot', (
      tester,
    ) async {
      await pumpEditor(
        tester,
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        onRemove: (_) {},
      );

      await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
      await tester.pumpAndSettle();

      expect(find.text('Remove slot'), findsNothing);
      // The rest of the menu is untouched.
      expect(find.text('Edit slot'), findsOneWidget);
      expect(find.text('Mark as alternate'), findsOneWidget);
      expect(find.text('Mark performed'), findsOneWidget);
    });

    testWidgets('announces the removal by slot name', (tester) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final announcements = <String>[];
      messenger.setMockMessageHandler(SystemChannels.accessibility.name, (
        ByteData? message,
      ) async {
        final decoded = SystemChannels.accessibility.codec.decodeMessage(
          message,
        );
        if (decoded is Map) {
          final data = decoded['data'];
          if (data is Map && data['message'] is String) {
            announcements.add(data['message'] as String);
          }
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMessageHandler(
          SystemChannels.accessibility.name,
          null,
        ),
      );
      await pumpEditor(
        tester,
        slots: [
          ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
          ProgramSlot(id: 's2', position: 1, danceId: 'd2'),
        ],
        onRemove: (_) {},
      );

      await tester.tap(find.byTooltip('Cut Dance d2'));
      await tester.pump();

      expect(announcements, ['Removed Dance d2.']);
    });
  });

  // Maintainer decision D-2 (quoted and linked in docs/design/ux.md §4): below the 600dp breakpoint a row keeps only its
  // drag handle and "…" menu, and View details, move up/down and cut become
  // menu items, up and down first. Every path stays reachable without a drag.
  group('compact rows (360dp)', () {
    // Each reorder as its slot ids in order, an alternate's marked `*`.
    late List<List<String>> reorders;
    late List<int> removals;
    late List<String> viewed;

    List<ProgramSlot> phoneSlots() => [
      ProgramSlot(id: 'p1', position: 0, danceId: 'd1'),
      ProgramSlot(id: 'a1', position: 1, danceId: 'd2', isAlt: true),
      ProgramSlot(id: 'p2', position: 2, danceId: 'd3'),
    ];

    Future<void> pumpPhone(
      WidgetTester tester, {
      Size size = const Size(360, 800),
      double? listWidth,
    }) async {
      reorders = [];
      removals = [];
      viewed = [];
      // The view, not setSurfaceSize: the window rule reads MediaQuery, which
      // setSurfaceSize leaves at 800x600.
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: listWidth,
                  child: ProgramSlotListEditor(
                    slots: phoneSlots(),
                    danceTitles: (id) => 'Dance $id',
                    formationFor: (_) => null,
                    mixerFor: (_) => false,
                    onReorder: (next) => reorders.add(_order(next)),
                    onSlotChanged: (_, _) {},
                    onPromoteAlternate: (_, _) {},
                    onRemove: removals.add,
                    onCreateDance: (_) {},
                    onViewDanceDetails: viewed.add,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    Future<void> chooseFromMenu(
      WidgetTester tester,
      int index,
      String action,
    ) async {
      await tester.tap(find.byKey(ValueKey('slot-$index-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('slot-$index-$action')));
      await tester.pumpAndSettle();
    }

    testWidgets('the row shows only the drag handle and the menu', (
      tester,
    ) async {
      await pumpPhone(tester);
      for (final i in [0, 1, 2]) {
        for (final action in ['view-details', 'move-up', 'move-down']) {
          expect(find.byKey(ValueKey('slot-$i-$action')), findsNothing);
        }
        expect(find.byKey(ValueKey('slot-$i-remove')), findsNothing);
        expect(find.byKey(ValueKey('slot-$i-menu')), findsOneWidget);
      }
      expect(find.byIcon(Icons.drag_handle), findsNWidgets(3));
    });

    testWidgets('the menu lists move up and move down first, then View '
        'details and the cut wording', (tester) async {
      await pumpPhone(tester);
      await tester.tap(find.byKey(const ValueKey('slot-1-menu')));
      await tester.pumpAndSettle();
      final items = tester
          .widgetList<PopupMenuItem<String>>(
            find.byWidgetPredicate((w) => w is PopupMenuItem<String>),
          )
          .map((item) => item.value)
          .toList();
      expect(items.take(4), ['move_up', 'move_down', 'view_details', 'remove']);
      // #1270 / #1385: the scissors item still reads "Cut" and the slot.
      expect(find.text('Cut Dance d2'), findsOneWidget);
      expect(find.byIcon(Icons.content_cut), findsOneWidget);
      // The existing items are still there, alternate toggle included.
      expect(find.text('Edit slot'), findsOneWidget);
      expect(find.text('Make primary'), findsOneWidget);
    });

    testWidgets('a primary row moves up, moves down and is cut from the menu', (
      tester,
    ) async {
      await pumpPhone(tester);
      await chooseFromMenu(tester, 2, 'move-up');
      await chooseFromMenu(tester, 0, 'move-down');
      await chooseFromMenu(tester, 2, 'remove');
      // p1 moves with its alternate a1 either way, and p2 never lands
      // between them.
      expect(reorders, [
        ['p2', 'p1', 'a1*'],
        ['p2', 'p1', 'a1*'],
      ]);
      expect(removals, [2]);
    });

    testWidgets('an alternate row moves up, moves down and is cut from the '
        'menu', (tester) async {
      await pumpPhone(tester);
      // a1 is p1's only alternate, so either move takes it out of its stack
      // and asks where it goes.
      await chooseFromMenu(tester, 1, 'move-up');
      expect(find.byKey(const ValueKey('alt-move-out-dialog')), findsOneWidget);
      // Above p1 there is no dance to be an alternate of.
      expect(
        find.byKey(const ValueKey('alt-move-out-alternate')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('alt-move-out-primary')));
      await tester.pumpAndSettle();
      await chooseFromMenu(tester, 1, 'move-down');
      // Just below its own stack it can only become a primary; Cancel
      // changes nothing.
      expect(
        find.byKey(const ValueKey('alt-move-out-alternate')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('alt-move-out-cancel')));
      await tester.pumpAndSettle();
      await chooseFromMenu(tester, 1, 'remove');
      expect(reorders, [
        ['a1', 'p1', 'p2'],
      ]);
      expect(removals, [1]);
    });

    testWidgets('View details opens from the menu', (tester) async {
      await pumpPhone(tester);
      await chooseFromMenu(tester, 1, 'view-details');
      expect(viewed, ['d2']);
    });

    testWidgets('the ends of the list disable the move they cannot make', (
      tester,
    ) async {
      await pumpPhone(tester);
      await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
      await tester.pumpAndSettle();
      PopupMenuItem<String> item(String key) =>
          tester.widget<PopupMenuItem<String>>(find.byKey(ValueKey(key)));
      expect(item('slot-0-move-up').enabled, isFalse);
      expect(item('slot-0-move-down').enabled, isTrue);
      await tester.tap(find.byKey(const ValueKey('slot-0-move-up')));
      await tester.pumpAndSettle();
      expect(reorders, isEmpty);
      // A disabled item ignores the tap, so the menu is still open.
      expect(find.byKey(const ValueKey('slot-0-move-down')), findsOneWidget);
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('slot-2-menu')));
      await tester.pumpAndSettle();
      expect(item('slot-2-move-up').enabled, isTrue);
      expect(item('slot-2-move-down').enabled, isFalse);
    });

    testWidgets('a narrow program pane on a wide window also compacts', (
      tester,
    ) async {
      // The builder's two-pane layout halves the window, so its program pane
      // can be far narrower than the window: a 378dp pane is where the full
      // row overflowed an alternate.
      await pumpPhone(tester, size: const Size(820, 800), listWidth: 378);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('slot-1-move-up')), findsNothing);
      expect(find.byKey(const ValueKey('slot-1-menu')), findsOneWidget);
    });

    testWidgets('a window under 600dp compacts even when the row would fit', (
      tester,
    ) async {
      // 590dp leaves the list 558dp, wider than minFullRowWidth: only the
      // window breakpoint (decision D-2) makes this a compact row.
      await pumpPhone(tester, size: const Size(590, 800));
      expect(find.byKey(const ValueKey('slot-1-move-up')), findsNothing);
      expect(find.byKey(const ValueKey('slot-1-menu')), findsOneWidget);
    });

    testWidgets('exactly 600dp of window and 520dp of list keep the full row', (
      tester,
    ) async {
      await pumpPhone(tester, size: const Size(600, 800), listWidth: 520);
      expect(find.byKey(const ValueKey('slot-1-move-up')), findsOneWidget);
    });

    testWidgets('519dp of list on a 600dp window compacts', (tester) async {
      await pumpPhone(tester, size: const Size(600, 800), listWidth: 519);
      expect(find.byKey(const ValueKey('slot-1-move-up')), findsNothing);
    });

    testWidgets('a wide window keeps the inline buttons', (tester) async {
      await pumpPhone(tester, size: const Size(800, 800));
      expect(find.byKey(const ValueKey('slot-1-move-up')), findsOneWidget);
      expect(find.byKey(const ValueKey('slot-1-move-down')), findsOneWidget);
      expect(find.byKey(const ValueKey('slot-1-remove')), findsOneWidget);
      expect(find.byKey(const ValueKey('slot-1-view-details')), findsOneWidget);
    });
  });

  // #2339: "Add a dance before" / "Add a dance after" on every slot's menu,
  // after D-2's compact items and before Edit slot.
  group('add a dance before/after (#2339)', () {
    late List<(int, bool)> requests;

    List<ProgramSlot> groupedSlots() => [
      ProgramSlot(id: 'p1', position: 0, danceId: 'd1'),
      ProgramSlot(id: 'a1', position: 1, danceId: 'd2', isAlt: true),
      ProgramSlot(id: 'brk', position: 2, text: Program.breakSlotText),
    ];

    Future<void> pumpList(
      WidgetTester tester, {
      required Size size,
      Set<String> targets = const {},
    }) async {
      requests = [];
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: ProgramSlotListEditor(
              slots: groupedSlots(),
              danceTitles: (id) => 'Dance $id',
              formationFor: (_) => null,
              mixerFor: (_) => false,
              onReorder: (_) {},
              onSlotChanged: (_, _) {},
              onPromoteAlternate: (_, _) {},
              onRemove: (_) {},
              onCreateDance: (_) {},
              onViewDanceDetails: (_) {},
              onAddDanceAt: (index, {required after}) =>
                  requests.add((index, after)),
              insertionTargetSlotIds: targets,
            ),
          ),
        ),
      );
    }

    List<String?> menuValues(WidgetTester tester) => tester
        .widgetList<PopupMenuItem<String>>(
          find.byWidgetPredicate((w) => w is PopupMenuItem<String>),
        )
        .map((item) => item.value)
        .toList();

    testWidgets('on a compact row they follow move up, move down, View '
        'details and Cut, and come before Edit slot', (tester) async {
      await pumpList(tester, size: const Size(360, 800));
      await tester.tap(find.byKey(const ValueKey('slot-0-menu')));
      await tester.pumpAndSettle();
      expect(menuValues(tester).take(7), [
        'move_up',
        'move_down',
        'view_details',
        'remove',
        'add_before',
        'add_after',
        'edit',
      ]);
      expect(find.text('Add a dance before'), findsOneWidget);
      expect(find.text('Add a dance after'), findsOneWidget);
    });

    testWidgets('on a full row they open the menu, before Edit slot', (
      tester,
    ) async {
      await pumpList(tester, size: const Size(800, 800));
      await tester.tap(find.byKey(const ValueKey('slot-2-menu')));
      await tester.pumpAndSettle();
      expect(menuValues(tester).take(3), ['add_before', 'add_after', 'edit']);
    });

    testWidgets("an alternate's items target its primary", (tester) async {
      await pumpList(tester, size: const Size(800, 800));
      for (final action in ['add-before', 'add-after']) {
        await tester.tap(find.byKey(const ValueKey('slot-1-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey('slot-1-$action')));
        await tester.pumpAndSettle();
      }
      expect(requests, [(0, false), (0, true)]);
    });

    testWidgets('the items are at least 24dp tall and keyboard-operable', (
      tester,
    ) async {
      await pumpList(tester, size: const Size(800, 800));
      await tester.tap(find.byKey(const ValueKey('slot-2-menu')));
      await tester.pumpAndSettle();
      for (final action in ['add-before', 'add-after']) {
        final size = tester.getSize(find.byKey(ValueKey('slot-2-$action')));
        expect(size.height, greaterThanOrEqualTo(24));
        expect(size.width, greaterThanOrEqualTo(24));
      }
      // Arrow down to "Add a dance after" and press Enter.
      final after = find.byKey(const ValueKey('slot-2-add-after'));
      bool afterFocused() {
        final focused = FocusManager.instance.primaryFocus?.context;
        if (focused == null) return false;
        final targets = after.evaluate().toSet();
        if (targets.contains(focused)) return true;
        var found = false;
        focused.visitAncestorElements((element) {
          found = targets.contains(element);
          return !found;
        });
        return found;
      }

      for (var i = 0; i < 6 && !afterFocused(); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
      }
      expect(afterFocused(), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(requests, [(2, true)]);
    });

    testWidgets('the target slots are highlighted', (tester) async {
      await pumpList(
        tester,
        size: const Size(800, 800),
        targets: const {'p1', 'a1'},
      );
      expect(
        find.byKey(const ValueKey('slot-p1-insertion-target')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('slot-a1-insertion-target')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('slot-brk-insertion-target')),
        findsNothing,
      );
    });
  });

  group('a primary and its alternates reorder as a stack', () {
    // p1 | p2, p2a, p2b | p3
    List<ProgramSlot> stackSlots() => [
      ProgramSlot(id: 'p1', position: 0, danceId: 'd1'),
      ProgramSlot(id: 'p2', position: 1, danceId: 'd2'),
      ProgramSlot(id: 'p2a', position: 2, danceId: 'd2a', isAlt: true),
      ProgramSlot(id: 'p2b', position: 3, danceId: 'd2b', isAlt: true),
      ProgramSlot(id: 'p3', position: 4, danceId: 'd3'),
    ];
    late List<List<String>> reorders;

    Future<void> pumpStack(
      WidgetTester tester, {
      List<ProgramSlot>? slots,
    }) async {
      reorders = [];
      tester.view.physicalSize = const Size(900, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ProgramSlotListEditor(
                slots: slots ?? stackSlots(),
                danceTitles: (id) => 'Dance $id',
                formationFor: (_) => null,
                mixerFor: (_) => false,
                onReorder: (next) => reorders.add(_order(next)),
                onSlotChanged: (_, _) {},
                onPromoteAlternate: (_, _) {},
                onRemove: (_) {},
                onCreateDance: (_) {},
              ),
            ),
          ),
        ),
      );
    }

    double rowHeight(WidgetTester tester) =>
        tester.getSize(find.byKey(const ValueKey('slot-p1'))).height;

    /// Drags slot [id] by its handle [rows] row heights down (up when
    /// negative), in steps, and drops it.
    Future<void> dragRows(WidgetTester tester, String id, double rows) async {
      final handle = find.descendant(
        of: find.byKey(ValueKey('slot-$id')),
        matching: find.byIcon(Icons.drag_handle),
      );
      final dy = rows * rowHeight(tester);
      final gesture = await tester.startGesture(tester.getCenter(handle));
      // Past the touch slop first, so every later step moves the row.
      await gesture.moveBy(Offset(0, dy.sign * 20));
      await tester.pump();
      for (var step = 0; step < 10; step++) {
        await gesture.moveBy(Offset(0, (dy - dy.sign * 20) / 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();
    }

    testWidgets('dragging a primary takes its alternates with it', (
      tester,
    ) async {
      await pumpStack(tester);
      await dragRows(tester, 'p2', 1.6);
      expect(reorders, [
        ['p1', 'p3', 'p2', 'p2a*', 'p2b*'],
      ]);
    });

    testWidgets('a slot dragged onto a stack moves past all of it or none', (
      tester,
    ) async {
      await pumpStack(tester);
      // Into the stack's lower alternates: no place opens between them.
      await dragRows(tester, 'p3', -1.2);
      expect(reorders, isEmpty);
      // Past the stack's middle: above the whole stack.
      await dragRows(tester, 'p3', -2.6);
      expect(reorders, [
        ['p1', 'p3', 'p2', 'p2a*', 'p2b*'],
      ]);
    });

    testWidgets('an alternate reorders within its stack', (tester) async {
      await pumpStack(tester);
      await dragRows(tester, 'p2b', -1);
      expect(reorders, [
        ['p1', 'p2', 'p2b*', 'p2a*', 'p3'],
      ]);
      expect(find.byKey(const ValueKey('alt-move-out-dialog')), findsNothing);
    });

    testWidgets('an alternate dragged out of its stack asks where it goes, '
        'and can join the dance above', (tester) async {
      await pumpStack(tester);
      await dragRows(tester, 'p2a', 2.8);
      expect(find.byKey(const ValueKey('alt-move-out-dialog')), findsOneWidget);
      expect(reorders, isEmpty);
      expect(find.text('Make alternate of Dance d3'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('alt-move-out-alternate')));
      await tester.pumpAndSettle();
      // Not also reordered within its stack.
      expect(reorders, [
        ['p1', 'p2', 'p2b*', 'p3', 'p2a*'],
      ]);
    });

    testWidgets('an alternate dragged above its stack can become a primary', (
      tester,
    ) async {
      await pumpStack(tester);
      // Into p1's lower half: under p1, above p2's stack.
      await dragRows(tester, 'p2a', -1.8);
      expect(find.text('Make alternate of Dance d1'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('alt-move-out-primary')));
      await tester.pumpAndSettle();
      expect(reorders, [
        ['p1', 'p2a', 'p2', 'p2b*', 'p3'],
      ]);
    });

    testWidgets('cancelling the dialog leaves the stack as it was', (
      tester,
    ) async {
      await pumpStack(tester);
      await dragRows(tester, 'p2a', 2.8);
      await tester.tap(find.byKey(const ValueKey('alt-move-out-cancel')));
      await tester.pumpAndSettle();
      expect(reorders, isEmpty);
    });

    testWidgets('move up and down on a primary move its whole stack', (
      tester,
    ) async {
      await pumpStack(tester);
      await tester.tap(find.byKey(const ValueKey('slot-1-move-up')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('slot-1-move-down')));
      await tester.pumpAndSettle();
      // An alternate in the middle of its stack moves within it.
      await tester.tap(find.byKey(const ValueKey('slot-3-move-up')));
      await tester.pumpAndSettle();
      expect(reorders, [
        ['p2', 'p2a*', 'p2b*', 'p1', 'p3'],
        ['p1', 'p3', 'p2', 'p2a*', 'p2b*'],
        ['p1', 'p2', 'p2b*', 'p2a*', 'p3'],
      ]);
    });

    testWidgets(
      'a drop among the upper alternates of a tall stack is under its '
      'primary',
      (tester) async {
        await pumpStack(
          tester,
          slots: [
            ProgramSlot(id: 'p1', position: 0, danceId: 'd1'),
            ProgramSlot(id: 'p2', position: 1, danceId: 'd2'),
            ProgramSlot(id: 'p2a', position: 2, danceId: 'd2a', isAlt: true),
            ProgramSlot(id: 'p2b', position: 3, danceId: 'd2b', isAlt: true),
            ProgramSlot(id: 'p2c', position: 4, danceId: 'd2c', isAlt: true),
            ProgramSlot(id: 'p3', position: 5, danceId: 'd3'),
            ProgramSlot(id: 'p3a', position: 6, danceId: 'd3a', isAlt: true),
          ],
        );
        // p3a onto p2a's row, just under p2: p2 is the dance above it.
        await dragRows(tester, 'p3a', -4);
        expect(find.text('Make alternate of Dance d2'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('alt-move-out-primary')));
        await tester.pumpAndSettle();
        expect(reorders, [
          ['p1', 'p2', 'p2a*', 'p2b*', 'p2c*', 'p3a', 'p3'],
        ]);
      },
    );

    testWidgets('screen-reader reorder actions still work after an '
        'alternate was dropped outside its stack', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpStack(tester);
      await dragRows(tester, 'p2a', 2.8);
      await tester.tap(find.byKey(const ValueKey('alt-move-out-cancel')));
      await tester.pumpAndSettle();
      expect(reorders, isEmpty);

      // The list's own "Move up" action on p2b, as TalkBack or VoiceOver
      // offers it: no drag starts, so nothing resets a drag's state first.
      final moveUp = CustomSemanticsAction(
        label: const DefaultMaterialLocalizations().reorderItemUp,
      );
      var node = tester.getSemantics(find.byKey(const ValueKey('slot-p2b')));
      while (!(node.getSemanticsData().customSemanticsActionIds ?? const [])
          .contains(CustomSemanticsAction.getIdentifier(moveUp))) {
        node = node.parent!;
      }
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        CustomSemanticsAction.getIdentifier(moveUp),
      );
      await tester.pumpAndSettle();
      expect(reorders, [
        ['p1', 'p2', 'p2b*', 'p2a*', 'p3'],
      ]);
      handle.dispose();
    });
  });
}
