import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/repeated_dance_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/program_editor_screen.dart';
import 'package:compendium_app/src/widgets/program_slot_list_editor.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/l10n_harness.dart';
import 'support/test_repositories.dart';

/// The **Repeated dances** setting: what the program builder does when a dance
/// is added that the program already holds.
void main() {
  final now = DateTime.utc(2026, 1, 1);
  Finder k(String key) => find.byKey(ValueKey(key));

  Future<ValueNotifier<RepeatedDanceHandling>> pumpBuilder(
    WidgetTester tester,
    RepeatedDanceHandling handling, {
    List<ProgramSlot> slots = const [],
    Size size = const Size(1200, 2000),
  }) async {
    final repos = openTestRepositories();
    for (final (id, title) in [
      ('d1', 'Chorus Jig'),
      ('d2', 'Petronella'),
      ('d3', 'Money Musk'),
    ]) {
      await repos.dances.create(
        Dance(id: id, title: title, createdAt: now, updatedAt: now),
      );
    }
    await repos.programs.create(
      Program(
        id: 'p1',
        title: 'Friday dance',
        slots: slots,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
    addTearDown(dialect.dispose);
    final setting = ValueNotifier(handling);
    addTearDown(setting.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => RepositoriesScope(
          repositories: repos,
          child: ActiveDialectScope(
            notifier: dialect,
            child: RepeatedDanceScope(notifier: setting, child: child!),
          ),
        ),
        home: ProgramEditorScreen(programId: 'p1', onSaved: (_) {}),
      ),
    );
    await tester.pumpAndSettle();
    return setting;
  }

  List<String?> dances(WidgetTester tester) => [
    for (final slot
        in tester
            .widget<ProgramSlotListEditor>(find.byType(ProgramSlotListEditor))
            .slots)
      slot.danceId,
  ];

  ProgramSlot slot(String id, String? danceId, {bool alt = false}) =>
      ProgramSlot(
        id: id,
        position: 0,
        danceId: danceId,
        text: danceId == null ? Program.breakSlotText : null,
        isAlt: alt,
      );
  List<ProgramSlot> inOrder(List<ProgramSlot> slots) => [
    for (final (i, s) in slots.indexed) s.copyWith(position: i),
  ];

  group('Ask first', () {
    testWidgets('asks only once the program holds the dance; Cancel adds '
        'nothing and Add again adds it', (tester) async {
      await pumpBuilder(tester, RepeatedDanceHandling.ask);

      await tester.tap(k('picker-add-d1'));
      await tester.pumpAndSettle();
      expect(k('add-again-dialog'), findsNothing);
      expect(dances(tester), ['d1']);

      await tester.tap(k('picker-add-d1'));
      await tester.pumpAndSettle();
      expect(
        find.text('"Chorus Jig" is already in "Friday dance". Add it again?'),
        findsOneWidget,
      );
      expect(dances(tester), ['d1']);
      ScaffoldMessenger.of(
        tester.element(find.byType(ProgramEditorScreen)),
      ).clearSnackBars();
      await tester.tap(k('add-again-cancel'));
      await tester.pumpAndSettle();
      expect(dances(tester), ['d1']);
      expect(find.byType(SnackBar), findsNothing);

      await tester.tap(k('picker-add-d1'));
      await tester.pumpAndSettle();
      await tester.tap(k('add-again-confirm'));
      await tester.pumpAndSettle();
      expect(dances(tester), ['d1', 'd1']);
      expect(find.textContaining('Also in slot'), findsNothing);
    });

    testWidgets('two taps before the question shows ask once', (tester) async {
      await pumpBuilder(
        tester,
        RepeatedDanceHandling.ask,
        slots: [slot('s1', 'd1')],
      );
      await tester.tap(k('picker-add-d1'));
      await tester.tap(k('picker-add-d1'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(k('add-again-dialog'), findsOneWidget);
      await tester.tap(k('add-again-confirm'));
      await tester.pumpAndSettle();
      expect(k('add-again-dialog'), findsNothing);
      expect(dances(tester), ['d1', 'd1']);
    });

    testWidgets('Add a dance after, on a phone: Cancel leaves the picker open '
        'for another dance', (tester) async {
      await pumpBuilder(
        tester,
        RepeatedDanceHandling.ask,
        slots: inOrder([slot('s1', 'd1'), slot('s2', 'd2')]),
        size: const Size(400, 1600),
      );
      await tester.tap(k('slot-0-menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add a dance after'));
      await tester.pumpAndSettle();

      await tester.tap(k('picker-add-d1'));
      await tester.pumpAndSettle();
      await tester.tap(k('add-again-cancel'));
      await tester.pumpAndSettle();
      expect(k('sheet-picker'), findsOneWidget);

      await tester.tap(k('picker-add-d1'));
      await tester.pumpAndSettle();
      await tester.tap(k('add-again-confirm'));
      await tester.pumpAndSettle();
      expect(k('sheet-picker'), findsNothing);
      expect(dances(tester), ['d1', 'd1', 'd2']);
    });

    testWidgets('Replace… asks too', (tester) async {
      await pumpBuilder(
        tester,
        RepeatedDanceHandling.ask,
        slots: inOrder([slot('s1', 'd1'), slot('s2', 'd2')]),
      );
      await tester.tap(k('slot-1-menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit slot'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Replace…'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: k('replace-picker'), matching: k('picker-add-d1')),
      );
      await tester.pumpAndSettle();
      expect(k('add-again-dialog'), findsOneWidget);
      await tester.tap(k('add-again-cancel'));
      await tester.pumpAndSettle();
      expect(k('replace-picker'), findsOneWidget);

      await tester.tap(
        find.descendant(of: k('replace-picker'), matching: k('picker-add-d1')),
      );
      await tester.pumpAndSettle();
      await tester.tap(k('add-again-confirm'));
      await tester.pumpAndSettle();
      expect(k('replace-picker'), findsNothing);
      await tester.tap(k('slot-edit-save'));
      await tester.pumpAndSettle();
      expect(dances(tester), ['d1', 'd1']);
    });

    testWidgets("Replace… back to the slot's own dance asks nothing", (
      tester,
    ) async {
      await pumpBuilder(
        tester,
        RepeatedDanceHandling.ask,
        slots: inOrder([slot('s1', 'd1')]),
      );
      await tester.tap(k('slot-0-menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit slot'));
      await tester.pumpAndSettle();
      for (final id in ['d2', 'd1']) {
        await tester.tap(k('slot-edit-replace-dance'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: k('replace-picker'),
            matching: k('picker-add-$id'),
          ),
        );
        await tester.pumpAndSettle();
        expect(k('add-again-dialog'), findsNothing);
        expect(k('replace-picker'), findsNothing);
      }
    });

    testWidgets('narrowing the window under the question keeps the place '
        'chosen with Add a dance after', (tester) async {
      await pumpBuilder(
        tester,
        RepeatedDanceHandling.ask,
        slots: inOrder([slot('s1', 'd1'), slot('s2', 'd2')]),
      );
      await tester.tap(k('slot-0-menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add a dance after'));
      await tester.pumpAndSettle();
      await tester.tap(k('picker-add-d1'));
      await tester.pumpAndSettle();
      await tester.binding.setSurfaceSize(const Size(400, 1600));
      await tester.pumpAndSettle();
      expect(k('inline-picker'), findsNothing);
      await tester.tap(k('add-again-confirm'));
      await tester.pumpAndSettle();
      expect(dances(tester), ['d1', 'd1', 'd2']);
    });
  });

  testWidgets('Just add it: adds with no question and no mark', (tester) async {
    await pumpBuilder(tester, RepeatedDanceHandling.add);
    for (var i = 0; i < 2; i++) {
      await tester.tap(k('picker-add-d1'));
      await tester.pumpAndSettle();
    }
    expect(k('add-again-dialog'), findsNothing);
    expect(dances(tester), ['d1', 'd1']);
    expect(find.textContaining('Also in slot'), findsNothing);
  });

  testWidgets('Mark in the list: adds with no question and marks both slots, '
      'and follows the setting live', (tester) async {
    final setting = await pumpBuilder(
      tester,
      RepeatedDanceHandling.mark,
      slots: inOrder([slot('s1', 'd1'), slot('b', null), slot('s2', 'd2')]),
    );
    expect(find.textContaining('Also in slot'), findsNothing);
    await tester.tap(k('picker-add-d1'));
    await tester.pumpAndSettle();
    expect(k('add-again-dialog'), findsNothing);
    // The break has no number, so the added dance is the list's 3.
    expect(
      find.descendant(
        of: k('slot-s1-repeat-marker'),
        matching: find.text('Also in slot 3'),
      ),
      findsOneWidget,
    );
    expect(find.text('Also in slot 1'), findsOneWidget);

    setting.value = RepeatedDanceHandling.ask;
    await tester.pumpAndSettle();
    expect(find.textContaining('Also in slot'), findsNothing);
  });

  group('repeatedDanceNumbers', () {
    test('names every other slot, an alternate by its primary', () {
      final slots = inOrder([
        slot('a', 'd1'),
        slot('b', 'd2'),
        slot('b-alt', 'd1', alt: true),
        slot('c', 'd1'),
        slot('d', 'd3'),
      ]);
      expect(repeatedDanceNumbers(slots), {
        'a': [2, 3],
        'b-alt': [1, 3],
        'c': [1, 2],
      });
    });

    test("leaves out the slot's own number, which its alternates share", () {
      final slots = inOrder([
        slot('a', 'd1'),
        slot('a-alt', 'd1', alt: true),
        slot('b', 'd2'),
        slot('b-alt', 'd3', alt: true),
        slot('b-alt2', 'd3', alt: true),
        slot('c', 'd3'),
      ]);
      expect(repeatedDanceNumbers(slots), {
        'a': <int>[],
        'a-alt': <int>[],
        'b-alt': [3],
        'b-alt2': [3],
        'c': [2],
      });
    });

    test('gives no number for an alternate under the break', () {
      final slots = inOrder([
        slot('a', 'd1'),
        slot('break', null),
        slot('alt', 'd1', alt: true),
      ]);
      expect(repeatedDanceNumbers(slots), {
        'a': <int>[],
        'alt': [1],
      });
    });
  });

  test('a stored value this build does not know means add', () {
    expect(
      [
        for (final stored in <Object?>['ask', 'mark', 'add', null, 7, 'x'])
          RepeatedDanceHandling.fromStored(stored),
      ],
      [
        RepeatedDanceHandling.ask,
        RepeatedDanceHandling.mark,
        RepeatedDanceHandling.add,
        RepeatedDanceHandling.add,
        RepeatedDanceHandling.add,
        RepeatedDanceHandling.add,
      ],
    );
  });
}
