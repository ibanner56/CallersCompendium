import '../support/announcements.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/widgets/app_dropdown_field.dart';
import 'package:compendium_app/src/data/confirm_before_delete_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/custom_fields_screen.dart';
import 'package:compendium_app/src/screens/settings/settings_keys.dart';

import '../support/fab_clearance.dart';
import '../support/fail_once_interceptor.dart';
import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

// ---------------------------------------------------------------------------
// Test helpers
// ---------------------------------------------------------------------------

Future<void> _pumpScreen(
  WidgetTester tester,
  CompendiumRepositories repos, {
  bool confirmBeforeDelete = false,
}) async {
  final confirm = ValueNotifier<bool>(confirmBeforeDelete);
  addTearDown(confirm.dispose);
  await tester.binding.setSurfaceSize(const Size(1200, 2400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (_, child) => ConfirmBeforeDeleteScope(
        notifier: confirm,
        child: RepositoriesScope(repositories: repos, child: child!),
      ),
      home: const CustomFieldsScreen(),
    ),
  );
  await tester.pumpAndSettle();
}

/// Opens the "New field" form from the screen: the empty message's button
/// while there are no fields, the floating button once there are.
Future<void> _openNewForm(WidgetTester tester) async {
  final fab = find.byKey(const ValueKey('add-field'));
  await tester.tap(
    fab.evaluate().isEmpty
        ? find.byKey(const ValueKey('custom-fields-empty-add'))
        : fab,
  );
  await tester.pumpAndSettle();
}

/// Opens the edit form for the field with the given label.
Future<void> _openEditForm(WidgetTester tester, String label) async {
  // Find the tile for the given label and tap its edit icon.
  final tileFinder = find.widgetWithText(ListTile, label);
  final editIcon = find.descendant(
    of: tileFinder,
    matching: find.byIcon(Icons.edit_outlined),
  );
  await tester.tap(editIcon.first);
  await tester.pumpAndSettle();
}

/// Fills the create/edit form and taps Save. Returns after the bottom sheet
/// closes (and, for a new field's first save, after the one-time sharing
/// disclosure dialog is dismissed — #780).
Future<void> _fillAndSave(
  WidgetTester tester, {
  required String label,
  String? key,
  CustomFieldType type = CustomFieldType.text,
  List<String> choices = const [],
}) async {
  await tester.enterText(find.byKey(const ValueKey('cf-label')), label);
  if (key != null) {
    await tester.enterText(find.byKey(const ValueKey('cf-key')), key);
  }
  if (type != CustomFieldType.text) {
    await tester.tap(find.byKey(const ValueKey('cf-type')));
    await tester.pumpAndSettle();
    final typeLabel = switch (type) {
      CustomFieldType.text => 'Text',
      CustomFieldType.number => 'Number',
      CustomFieldType.boolean => 'Yes/No',
      CustomFieldType.choice => 'Choice',
    };
    await tester.tap(find.text(typeLabel).last);
    await tester.pumpAndSettle();
  }
  for (final choice in choices) {
    await tester.enterText(find.byKey(const ValueKey('choice-input')), choice);
    await tester.tap(find.byKey(const ValueKey('add-choice')));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byKey(const ValueKey('cf-form-save')));
  await tester.pumpAndSettle();
  // Dismiss the one-time sharing disclosure if it appeared (first new field
  // creation only). Tests that specifically want to observe the dialog should
  // skip this helper and drive the dialog themselves.
  if (tester.any(find.byKey(const ValueKey('sharing-disclosure-ok')))) {
    await tester.tap(find.byKey(const ValueKey('sharing-disclosure-ok')));
    await tester.pumpAndSettle();
  }
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('CustomFieldsScreen', () {
    testWidgets('shows empty state when no fields defined', (tester) async {
      final repos = openTestRepositories();
      await _pumpScreen(tester, repos);
      expect(find.textContaining('No custom fields'), findsOneWidget);
    });

    testWidgets('lists existing field defs with label and type', (
      tester,
    ) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.customFieldDefs.upsert(
        CustomFieldDef(
          id: 'f1',
          key: 'difficulty',
          label: 'Difficulty',
          type: CustomFieldType.choice,
          choices: const ['easy', 'hard'],
          searchable: true,
          showInList: true,
        ),
      );
      await _pumpScreen(tester, repos);
      expect(find.text('Difficulty'), findsOneWidget);
      expect(find.textContaining('Choice'), findsOneWidget);
    });

    testWidgets('creates a text field and it appears in the list', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pumpScreen(tester, repos);
      await _openNewForm(tester);
      await _fillAndSave(tester, label: 'Notes', key: 'notes');
      expect(find.text('Notes'), findsOneWidget);
      // Also persisted in the repository.
      final saved = await repos.customFieldDefs.listAll();
      expect(saved, hasLength(1));
      expect(saved.first.label, 'Notes');
      expect(saved.first.type, CustomFieldType.text);
    });

    testWidgets('creates a choice field with choices', (tester) async {
      final repos = openTestRepositories();
      await _pumpScreen(tester, repos);
      await _openNewForm(tester);
      await _fillAndSave(
        tester,
        label: 'Level',
        key: 'level',
        type: CustomFieldType.choice,
        choices: ['beginner', 'intermediate', 'advanced'],
      );
      expect(find.text('Level'), findsOneWidget);
      final saved = await repos.customFieldDefs.listAll();
      expect(saved.first.choices, ['beginner', 'intermediate', 'advanced']);
    });

    testWidgets('choices can be reordered with move buttons, not only by '
        'dragging', (tester) async {
      final repos = openTestRepositories();
      await _pumpScreen(tester, repos);
      await _openNewForm(tester);
      await _fillAndSave(
        tester,
        label: 'Level',
        key: 'level',
        type: CustomFieldType.choice,
        choices: ['beginner', 'intermediate', 'advanced'],
      );
      final field = (await repos.customFieldDefs.listAll()).single;
      expect(field.choices, ['beginner', 'intermediate', 'advanced']);

      await _openEditForm(tester, 'Level');
      // The ends cannot move past the ends.
      IconButton button(String choice, String dir) => tester.widget<IconButton>(
        find.byKey(ValueKey('choice-$choice-move-$dir')),
      );
      expect(button('beginner', 'up').onPressed, isNull);
      expect(button('advanced', 'down').onPressed, isNull);

      final announced = recordAnnouncements();
      await tester.tap(find.byKey(const ValueKey('choice-beginner-move-down')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('choice-advanced-move-up')));
      await tester.pumpAndSettle();
      expect(announced, [
        'beginner moved to position 2 of 3',
        'advanced moved to position 2 of 3',
      ]);
      await tester.tap(find.byKey(const ValueKey('cf-form-save')));
      await tester.pumpAndSettle();

      final saved = (await repos.customFieldDefs.listAll()).single;
      expect(saved.choices, ['intermediate', 'advanced', 'beginner']);
    });

    testWidgets('edits a field label without changing type or key', (
      tester,
    ) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.customFieldDefs.upsert(
        CustomFieldDef(
          id: 'f1',
          key: 'notes',
          label: 'Notes',
          type: CustomFieldType.text,
        ),
      );
      await _pumpScreen(tester, repos);
      await _openEditForm(tester, 'Notes');
      // Clear label and type a new one.
      await tester.enterText(find.byKey(const ValueKey('cf-label')), 'Remarks');
      await tester.tap(find.byKey(const ValueKey('cf-form-save')));
      await tester.pumpAndSettle();
      expect(find.text('Remarks'), findsOneWidget);
      expect(find.text('Notes'), findsNothing);
    });

    testWidgets('refuses a rename onto a key another field holds', (
      tester,
    ) async {
      // Issue #1348: the repository used to keep the old key, raise nothing and
      // record a normalisation skip. The screen re-reads from the database, so
      // the un-renamed field simply reappeared with no explanation.
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.customFieldDefs.upsert(
        CustomFieldDef(
          id: 'f1',
          key: 'notes',
          label: 'Notes',
          type: CustomFieldType.text,
        ),
      );
      // ignore: unused_result
      await repos.customFieldDefs.upsert(
        CustomFieldDef(
          id: 'f2',
          key: 'remarks',
          label: 'Remarks',
          type: CustomFieldType.text,
        ),
      );
      await _pumpScreen(tester, repos);
      await _openEditForm(tester, 'Remarks');
      await tester.enterText(find.byKey(const ValueKey('cf-key')), 'notes');
      await tester.tap(find.byKey(const ValueKey('cf-form-save')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('field-key-duplicate-snackbar')),
        findsOneWidget,
      );
      // Assert the *rename* wording specifically. The create case shows a
      // different sentence from the same snackbar key, so matching the key
      // alone would pass with the two branches swapped.
      expect(find.textContaining("The key wasn't changed"), findsOneWidget);
      expect((await repos.customFieldDefs.getById('f2'))!.key, 'remarks');
    });

    testWidgets('refuses CREATING a field onto a key a live field holds', (
      tester,
    ) async {
      // The create half of #1348, which that PR's `collidingEdit` ruling did
      // not reach: `_write` only consults `resolveNaturalKeyCollision` when the
      // row already exists, so a fresh UUID fell through to the insert and
      // SQLite refused it with a raw `SqliteException`. This screen catches
      // `DuplicateNaturalKeyError` only, and the key validator checks format —
      // never uniqueness — so there was no snackbar, no diagnostic entry and no
      // field: an action that failed while telling the user nothing.
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.customFieldDefs.upsert(
        CustomFieldDef(
          id: 'f1',
          key: 'notes',
          label: 'Notes',
          type: CustomFieldType.text,
        ),
      );
      await _pumpScreen(tester, repos);
      await _openNewForm(tester);
      await tester.enterText(
        find.byKey(const ValueKey('cf-label')),
        'Second Notes',
      );
      await tester.enterText(find.byKey(const ValueKey('cf-key')), 'notes');
      await tester.tap(find.byKey(const ValueKey('cf-form-save')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('field-key-duplicate-snackbar')),
        findsOneWidget,
      );
      // The creation wording: nothing was created, and — unlike the rename
      // case — no key was "not changed", because there was no key to change.
      expect(
        find.textContaining("The new field wasn't created"),
        findsOneWidget,
      );
      // The incumbent is untouched and no second definition exists.
      final defs = await repos.customFieldDefs.listAll();
      expect(defs, hasLength(1));
      expect(defs.single.id, 'f1');
      expect(defs.single.label, 'Notes');
    });

    testWidgets('deletes an unused field at once, and Undo brings it back', (
      tester,
    ) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.customFieldDefs.upsert(
        CustomFieldDef(
          id: 'f1',
          key: 'notes',
          label: 'Notes',
          type: CustomFieldType.text,
        ),
      );
      await _pumpScreen(tester, repos);
      await tester.tap(find.byKey(const ValueKey('delete-field-f1')));
      await tester.pumpAndSettle();
      // No dialog: "Confirm before delete" is off by default.
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Notes'), findsNothing);
      expect(await repos.customFieldDefs.listAll(), isEmpty);
      expect(find.text('"Notes" deleted.'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('custom-field-delete-undo')));
      await tester.pumpAndSettle();
      expect(find.text('Notes'), findsOneWidget);
      expect(
        [for (final d in await repos.customFieldDefs.listAll()) d.id],
        ['f1'],
      );
    });

    testWidgets('Undo refuses once a new field has taken the deleted key', (
      tester,
    ) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.customFieldDefs.upsert(
        CustomFieldDef(
          id: 'f1',
          key: 'notes',
          label: 'Notes',
          type: CustomFieldType.text,
        ),
      );
      await _pumpScreen(tester, repos);
      await tester.tap(find.byKey(const ValueKey('delete-field-f1')));
      await tester.pumpAndSettle();

      // A new field with the same key, made while the prompt is up.
      // ignore: unused_result
      await repos.customFieldDefs.upsert(
        CustomFieldDef(
          id: 'f2',
          key: 'notes',
          label: 'Remarks',
          type: CustomFieldType.number,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('custom-field-delete-undo')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('undo-failed-snackbar')),
        findsOneWidget,
      );
      final defs = await repos.customFieldDefs.listAll();
      expect([for (final d in defs) d.label], ['Remarks']);
    });

    testWidgets('with Confirm before delete on, Cancel keeps the field', (
      tester,
    ) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.customFieldDefs.upsert(
        CustomFieldDef(
          id: 'f1',
          key: 'notes',
          label: 'Notes',
          type: CustomFieldType.text,
        ),
      );
      await _pumpScreen(tester, repos, confirmBeforeDelete: true);
      await tester.tap(find.byKey(const ValueKey('delete-field-f1')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('confirm-delete-dialog')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('confirm-delete-cancel')));
      await tester.pumpAndSettle();
      expect(find.text('Notes'), findsOneWidget);
      expect(find.text('"Notes" deleted.'), findsNothing);
    });

    testWidgets(
      'shows friendly snackbar when deleting a field in use on dances',
      (tester) async {
        final repos = openTestRepositories();
        final def = CustomFieldDef(
          id: 'f1',
          key: 'notes',
          label: 'Notes',
          type: CustomFieldType.text,
        );
        // ignore: unused_result
        await repos.customFieldDefs.upsert(def);
        // Create a dance that uses this field.
        await repos.dances.create(
          Dance(
            id: 'd1',
            title: 'Chase the Squirrel',
            customFields: [CustomFieldValue(fieldId: 'f1', value: 'some note')],
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        );
        await _pumpScreen(tester, repos);
        await tester.tap(find.byKey(const ValueKey('delete-field-f1')));
        await tester.pumpAndSettle();
        // Field must still be in the list (not deleted).
        expect(find.text('Notes'), findsOneWidget);
        // Friendly message surfaced via snackbar.
        expect(
          find.byKey(const ValueKey('delete-in-use-snackbar')),
          findsOneWidget,
        );
        expect(find.textContaining("Can't delete"), findsOneWidget);
        expect(find.textContaining('1 dance.'), findsOneWidget);
      },
    );

    testWidgets('a delete that fails for another reason says so', (
      tester,
    ) async {
      final failer = FailOnceInterceptor(
        'custom_field_defs',
        failUpdates: true,
      );
      final repos = CompendiumRepositories(
        openWidgetTestDatabase(
          executor: NativeDatabase.memory().interceptWith(failer),
        ),
        contraTaxonomy,
      );
      // ignore: unused_result
      await repos.customFieldDefs.upsert(
        CustomFieldDef(
          id: 'f1',
          key: 'notes',
          label: 'Notes',
          type: CustomFieldType.text,
        ),
      );
      await _pumpScreen(tester, repos);
      failer.arm();

      await tester.tap(find.byKey(const ValueKey('delete-field-f1')));
      await tester.pumpAndSettle();

      expect(failer.fired, isTrue, reason: 'the injected failure must fire');
      expect(
        find.byKey(const ValueKey('delete-failed-snackbar')),
        findsOneWidget,
      );
      expect(find.text('Couldn\'t delete "Notes". Try again.'), findsOneWidget);
      expect(find.text('Notes'), findsOneWidget);
    });

    testWidgets('the in-use snackbar pluralises the live dance count', (
      tester,
    ) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.customFieldDefs.upsert(
        CustomFieldDef(
          id: 'f1',
          key: 'notes',
          label: 'Notes',
          type: CustomFieldType.text,
        ),
      );
      for (final id in ['d1', 'd2', 'd3']) {
        await repos.dances.create(
          Dance(
            id: id,
            title: 'Dance $id',
            customFields: [CustomFieldValue(fieldId: 'f1', value: 'n')],
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        );
      }
      await _pumpScreen(tester, repos);
      await tester.tap(find.byKey(const ValueKey('delete-field-f1')));
      await tester.pumpAndSettle();
      expect(find.textContaining('3 dances'), findsOneWidget);
    });

    // ---- form validation ----

    testWidgets('form rejects an empty label', (tester) async {
      final repos = openTestRepositories();
      await _pumpScreen(tester, repos);
      await _openNewForm(tester);
      // Leave label blank, fill key.
      await tester.enterText(find.byKey(const ValueKey('cf-key')), 'k');
      await tester.tap(find.byKey(const ValueKey('cf-form-save')));
      await tester.pumpAndSettle();
      expect(find.text('Label is required'), findsOneWidget);
      // Bottom sheet should still be open (form not submitted).
      expect(find.byKey(const ValueKey('cf-form-save')), findsOneWidget);
    });

    testWidgets('form rejects an empty key', (tester) async {
      final repos = openTestRepositories();
      await _pumpScreen(tester, repos);
      await _openNewForm(tester);
      await tester.enterText(find.byKey(const ValueKey('cf-label')), 'Label');
      // Clear key field (it starts empty).
      await tester.tap(find.byKey(const ValueKey('cf-form-save')));
      await tester.pumpAndSettle();
      expect(find.text('Key is required'), findsOneWidget);
    });

    testWidgets('form rejects a choice field with no choices', (tester) async {
      final repos = openTestRepositories();
      await _pumpScreen(tester, repos);
      await _openNewForm(tester);
      await tester.enterText(find.byKey(const ValueKey('cf-label')), 'Level');
      await tester.enterText(find.byKey(const ValueKey('cf-key')), 'level');
      // Switch type to choice.
      await tester.tap(find.byKey(const ValueKey('cf-type')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choice').last);
      await tester.pumpAndSettle();
      // Don't add any choices.
      await tester.tap(find.byKey(const ValueKey('cf-form-save')));
      await tester.pumpAndSettle();
      expect(find.text('Add at least one choice'), findsOneWidget);
    });

    // ---- mutability guards ----

    testWidgets('key field is locked when field is in use', (tester) async {
      final repos = openTestRepositories();
      final def = CustomFieldDef(
        id: 'f1',
        key: 'notes',
        label: 'Notes',
        type: CustomFieldType.text,
      );
      // ignore: unused_result
      await repos.customFieldDefs.upsert(def);
      await repos.dances.create(
        Dance(
          id: 'd1',
          title: 'Dance',
          customFields: [CustomFieldValue(fieldId: 'f1', value: 'hi')],
          createdAt: DateTime.utc(2026, 1, 1),
          updatedAt: DateTime.utc(2026, 1, 1),
        ),
      );
      await _pumpScreen(tester, repos);
      await _openEditForm(tester, 'Notes');
      // Key field should be disabled.
      final keyField = tester.widget<TextFormField>(
        find.byKey(const ValueKey('cf-key')),
      );
      expect(keyField.enabled, isFalse);
    });

    testWidgets('type dropdown is disabled when field is in use', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final def = CustomFieldDef(
        id: 'f1',
        key: 'notes',
        label: 'Notes',
        type: CustomFieldType.text,
      );
      // ignore: unused_result
      await repos.customFieldDefs.upsert(def);
      await repos.dances.create(
        Dance(
          id: 'd1',
          title: 'Dance',
          customFields: [CustomFieldValue(fieldId: 'f1', value: 'hi')],
          createdAt: DateTime.utc(2026, 1, 1),
          updatedAt: DateTime.utc(2026, 1, 1),
        ),
      );
      await _pumpScreen(tester, repos);
      await _openEditForm(tester, 'Notes');
      // The type dropdown's onChanged should be null (disabled).
      final dropdown = tester.widget<AppDropdownField<CustomFieldType>>(
        find.byKey(const ValueKey('cf-type')),
      );
      expect(dropdown.onChanged, isNull);
    });

    testWidgets(
      'blocking removal of a choice value that is in use shows snackbar',
      (tester) async {
        final repos = openTestRepositories();
        final def = CustomFieldDef(
          id: 'f1',
          key: 'level',
          label: 'Level',
          type: CustomFieldType.choice,
          choices: const ['easy', 'hard'],
        );
        // ignore: unused_result
        await repos.customFieldDefs.upsert(def);
        // A dance uses the 'easy' choice.
        await repos.dances.create(
          Dance(
            id: 'd1',
            title: 'Dance',
            customFields: [CustomFieldValue(fieldId: 'f1', value: 'easy')],
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        );
        await _pumpScreen(tester, repos);
        await _openEditForm(tester, 'Level');
        // Try to remove the 'easy' choice.
        await tester.tap(find.byKey(const ValueKey('remove-choice-easy')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('choice-in-use-snackbar')),
          findsOneWidget,
        );
        // 'easy' should still be in the list.
        expect(find.text('easy'), findsOneWidget);
      },
    );

    testWidgets('allows removing an unused choice', (tester) async {
      final repos = openTestRepositories();
      final def = CustomFieldDef(
        id: 'f1',
        key: 'level',
        label: 'Level',
        type: CustomFieldType.choice,
        choices: const ['easy', 'hard'],
      );
      // ignore: unused_result
      await repos.customFieldDefs.upsert(def);
      await _pumpScreen(tester, repos);
      await _openEditForm(tester, 'Level');
      // Remove 'easy' (not in use).
      await tester.tap(find.byKey(const ValueKey('remove-choice-easy')));
      await tester.pumpAndSettle();
      expect(find.text('easy'), findsNothing);
      // Save and verify.
      await tester.tap(find.byKey(const ValueKey('cf-form-save')));
      await tester.pumpAndSettle();
      final saved = await repos.customFieldDefs.listAll();
      expect(saved.first.choices, ['hard']);
    });

    testWidgets('adds a new choice to an existing choice field', (
      tester,
    ) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.customFieldDefs.upsert(
        CustomFieldDef(
          id: 'f1',
          key: 'level',
          label: 'Level',
          type: CustomFieldType.choice,
          choices: const ['easy'],
        ),
      );
      await _pumpScreen(tester, repos);
      await _openEditForm(tester, 'Level');
      // Add a new choice.
      await tester.enterText(
        find.byKey(const ValueKey('choice-input')),
        'hard',
      );
      await tester.tap(find.byKey(const ValueKey('add-choice')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('cf-form-save')));
      await tester.pumpAndSettle();
      final saved = await repos.customFieldDefs.listAll();
      expect(saved.first.choices, containsAll(['easy', 'hard']));
    });

    testWidgets(
      'key and type are editable when field has no values on any dance',
      (tester) async {
        final repos = openTestRepositories();
        // ignore: unused_result
        await repos.customFieldDefs.upsert(
          CustomFieldDef(
            id: 'f1',
            key: 'notes',
            label: 'Notes',
            type: CustomFieldType.text,
          ),
        );
        await _pumpScreen(tester, repos);
        await _openEditForm(tester, 'Notes');
        final keyField = tester.widget<TextFormField>(
          find.byKey(const ValueKey('cf-key')),
        );
        expect(keyField.enabled, isNot(false));
        final dropdown = tester.widget<AppDropdownField<CustomFieldType>>(
          find.byKey(const ValueKey('cf-type')),
        );
        expect(dropdown.onChanged, isNotNull);
      },
    );

    // ---- key validation pattern enforcement ----

    testWidgets('form rejects a key with invalid characters (spaces)', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pumpScreen(tester, repos);
      await _openNewForm(tester);
      await tester.enterText(
        find.byKey(const ValueKey('cf-label')),
        'My Field',
      );
      await tester.enterText(find.byKey(const ValueKey('cf-key')), 'my field');
      await tester.tap(find.byKey(const ValueKey('cf-form-save')));
      await tester.pumpAndSettle();
      // Should show a validation error about the key format.
      expect(find.textContaining('letters'), findsOneWidget);
      expect(find.byKey(const ValueKey('cf-form-save')), findsOneWidget);
    });

    testWidgets('form rejects a key starting with a digit', (tester) async {
      final repos = openTestRepositories();
      await _pumpScreen(tester, repos);
      await _openNewForm(tester);
      await tester.enterText(
        find.byKey(const ValueKey('cf-label')),
        'My Field',
      );
      await tester.enterText(find.byKey(const ValueKey('cf-key')), '1invalid');
      await tester.tap(find.byKey(const ValueKey('cf-form-save')));
      await tester.pumpAndSettle();
      expect(find.textContaining('letter or underscore'), findsOneWidget);
    });

    testWidgets('form accepts a valid key with letters, digits, underscores', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pumpScreen(tester, repos);
      await _openNewForm(tester);
      await _fillAndSave(tester, label: 'Score', key: 'score_2024');
      expect(find.text('Score'), findsOneWidget);
    });

    // ---- delete-snackbar pluralization ----

    testWidgets(
      'delete snackbar says "1 dance" (singular) when only one dance uses it',
      (tester) async {
        final repos = openTestRepositories();
        final def = CustomFieldDef(
          id: 'f1',
          key: 'notes',
          label: 'Notes',
          type: CustomFieldType.text,
        );
        // ignore: unused_result
        await repos.customFieldDefs.upsert(def);
        await repos.dances.create(
          Dance(
            id: 'd1',
            title: 'Dance',
            customFields: [CustomFieldValue(fieldId: 'f1', value: 'some note')],
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        );
        await _pumpScreen(tester, repos);
        await tester.tap(find.byKey(const ValueKey('delete-field-f1')));
        await tester.pumpAndSettle();
        // Snackbar must say "1 dance" not "1 dances".
        expect(find.textContaining('1 dance'), findsOneWidget);
        expect(find.textContaining('1 dances'), findsNothing);
      },
    );

    // ---- shareable flag & disclosure (#780) ----

    testWidgets(
      'one-time sharing disclosure appears on first new field, not on second',
      (tester) async {
        final repos = openTestRepositories();
        await _pumpScreen(tester, repos);

        // First creation: disclosure must appear.
        await _openNewForm(tester);
        await tester.enterText(find.byKey(const ValueKey('cf-label')), 'Alpha');
        await tester.enterText(find.byKey(const ValueKey('cf-key')), 'alpha');
        await tester.tap(find.byKey(const ValueKey('cf-form-save')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('sharing-disclosure-ok')),
          findsOneWidget,
          reason: 'disclosure must appear on first custom field creation',
        );
        // Latch must be set before the dialog is awaited (not after).
        expect(
          await repos.settings.contains(kCustomFieldSharingDisclosureKey),
          isTrue,
          reason: 'latch must be set before the dialog is shown',
        );
        await tester.tap(find.byKey(const ValueKey('sharing-disclosure-ok')));
        await tester.pumpAndSettle();

        // Second creation: disclosure must NOT appear again.
        await _openNewForm(tester);
        await tester.enterText(find.byKey(const ValueKey('cf-label')), 'Beta');
        await tester.enterText(find.byKey(const ValueKey('cf-key')), 'beta');
        await tester.tap(find.byKey(const ValueKey('cf-form-save')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('sharing-disclosure-ok')),
          findsNothing,
          reason: 'disclosure must not appear a second time (latch is set)',
        );
      },
    );

    testWidgets('a yes/no field\'s Searchable subtitle does not promise the '
        'search bar', (tester) async {
      // A yes/no value is never text-indexed (`customFieldIndexesValueText`,
      // maintainer decision search-index (a)), so its subtitle names the
      // Filters panel only.
      final repos = openTestRepositories();
      await _pumpScreen(tester, repos);
      await _openNewForm(tester);
      String subtitle() =>
          ((tester
                      .widget<SwitchListTile>(
                        find.byKey(const ValueKey('cf-searchable')),
                      )
                      .subtitle!)
                  as Text)
              .data!;
      expect(
        subtitle(),
        'Offer this field in the Filters panel, and let the search bar find '
        'its values',
      );

      await tester.tap(find.byKey(const ValueKey('cf-type')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yes/No').last);
      await tester.pumpAndSettle();

      expect(subtitle(), 'Offer this field in the Filters panel');
    });

    testWidgets('shareable toggle defaults to on for new fields', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pumpScreen(tester, repos);
      await _openNewForm(tester);
      final toggle = tester.widget<SwitchListTile>(
        find.byKey(const ValueKey('cf-shareable')),
      );
      expect(
        toggle.value,
        isTrue,
        reason: 'new fields must default to shareable=true',
      );
    });

    testWidgets(
      'toggling shareable off persists shareable=false to the repository',
      (tester) async {
        final repos = openTestRepositories();
        await _pumpScreen(tester, repos);
        await _openNewForm(tester);
        await tester.tap(find.byKey(const ValueKey('cf-shareable')));
        await tester.pumpAndSettle();
        await _fillAndSave(tester, label: 'Private', key: 'private');
        final saved = await repos.customFieldDefs.listAll();
        expect(saved, hasLength(1));
        expect(
          saved.first.shareable,
          isFalse,
          reason:
              'field saved after toggling shareable off must have shareable=false',
        );
      },
    );

    testWidgets('editing an existing field preserves its shareable flag', (
      tester,
    ) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.customFieldDefs.upsert(
        CustomFieldDef(
          id: 'f1',
          key: 'secret',
          label: 'Secret',
          type: CustomFieldType.text,
          shareable: false,
        ),
      );
      await _pumpScreen(tester, repos);
      await _openEditForm(tester, 'Secret');
      // shareable toggle must reflect the stored value (false).
      final toggle = tester.widget<SwitchListTile>(
        find.byKey(const ValueKey('cf-shareable')),
      );
      expect(toggle.value, isFalse);
      // Save without changing anything.
      await tester.tap(find.byKey(const ValueKey('cf-form-save')));
      await tester.pumpAndSettle();
      final saved = await repos.customFieldDefs.listAll();
      expect(saved.single.shareable, isFalse);
    });
  });

  // UX2-1e: the form must not close over unsaved changes. A swipe pops the
  // route directly, past `PopScope`, so the form must not be draggable.
  group('CustomFieldsScreen form, leaving with unsaved changes', () {
    const aboveForm = Offset(600, 10);
    final formTitle = find.text('New custom field');

    testWidgets('the form cannot be dragged and shows no drag handle', (
      tester,
    ) async {
      await _pumpScreen(tester, openTestRepositories());
      await _openNewForm(tester);
      final sheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
      expect(sheet.enableDrag, isFalse);
      expect(sheet.showDragHandle ?? false, isFalse);
    });

    testWidgets('an untouched form closes on a tap above it', (tester) async {
      await _pumpScreen(tester, openTestRepositories());
      await _openNewForm(tester);
      await tester.tapAt(aboveForm);
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsNothing);
      expect(formTitle, findsNothing);
    });

    testWidgets('a typed label asks on a tap above; Keep editing stays', (
      tester,
    ) async {
      await _pumpScreen(tester, openTestRepositories());
      await _openNewForm(tester);
      await tester.enterText(find.byKey(const ValueKey('cf-label')), 'Key');
      await tester.pump();
      await tester.tapAt(aboveForm);
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('discard-cancel')));
      await tester.pumpAndSettle();
      expect(formTitle, findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('cf-label')),
          matching: find.text('Key'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a flipped switch asks on Back; Discard creates nothing', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pumpScreen(tester, repos);
      await _openNewForm(tester);
      await tester.tap(find.byKey(const ValueKey('cf-show-in-list')));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('discard-confirm')));
      await tester.pumpAndSettle();
      expect(formTitle, findsNothing);
      expect(await repos.customFieldDefs.listAll(), isEmpty);
    });

    testWidgets('editing a field and putting it back is not a change', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pumpScreen(tester, repos);
      await _openNewForm(tester);
      await _fillAndSave(tester, label: 'Key', key: 'key');
      await _openEditForm(tester, 'Key');
      await tester.tap(find.byKey(const ValueKey('cf-searchable')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('cf-searchable')));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsNothing);
      expect(find.byKey(const ValueKey('cf-label')), findsNothing);
    });

    testWidgets('choices added to a field set back to Text are not a change', (
      tester,
    ) async {
      await _pumpScreen(tester, openTestRepositories());
      await _openNewForm(tester);
      await tester.tap(find.byKey(const ValueKey('cf-type')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choice').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('choice-input')), 'a');
      await tester.tap(find.byKey(const ValueKey('add-choice')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('cf-type')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Text').last);
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsNothing);
      expect(formTitle, findsNothing);
    });

    testWidgets('a swipe down does not close an edited form', (tester) async {
      await _pumpScreen(tester, openTestRepositories());
      await _openNewForm(tester);
      await tester.enterText(find.byKey(const ValueKey('cf-label')), 'Key');
      await tester.pump();
      await tester.fling(formTitle, const Offset(0, 800), 2000);
      await tester.pumpAndSettle();
      expect(formTitle, findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('cf-label')),
          matching: find.text('Key'),
        ),
        findsOneWidget,
      );
    });
  });

  group('CustomFieldsScreen floating New field', () {
    CustomFieldDef field(int i) {
      final n = '$i'.padLeft(2, '0');
      return CustomFieldDef(
        id: 'f$n',
        key: 'field_$n',
        label: 'Field $n',
        type: CustomFieldType.text,
      );
    }

    testWidgets('waits for a list: the empty message carries New field', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pumpScreen(tester, repos);

      expect(
        find.byKey(const ValueKey('custom-fields-empty-add')),
        findsOneWidget,
      );
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('shows once there is a field', (tester) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.customFieldDefs.upsert(field(0));
      await _pumpScreen(tester, repos);

      expect(find.byKey(const ValueKey('add-field')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('custom-fields-empty-add')),
        findsNothing,
      );
    });

    for (final c in fabClearanceCases) {
      testWidgets('never covers the last field (${c.name})', (tester) async {
        final repos = openTestRepositories();
        for (var i = 0; i < 30; i++) {
          // ignore: unused_result
          await repos.customFieldDefs.upsert(field(i));
        }
        await _pumpScreen(tester, repos);
        await atPhoneSize(
          tester,
          width: c.width,
          scale: c.scale,
          keyboard: c.keyboard,
        );
        await tester.pumpAndSettle();

        await expectFabClearsLastRow(
          tester,
          list: find.byType(ListView),
          lastRow: find.byKey(const ValueKey('field-tile-f29')),
        );
      });
    }
  });
}
