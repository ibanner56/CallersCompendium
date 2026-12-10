import 'package:compendium_app/src/screens/dance_editor/custom_field_editor.dart';
import 'package:compendium_app/src/screens/dance_editor/editor_fields.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/l10n_harness.dart';

/// The dance editor's long or growing drop-downs (Level, a date's month and
/// day, a custom field's choices): on a phone or tablet a tap on the field's
/// text opens the list and never the keyboard; on a computer the field takes
/// the focus, so typing narrows the list.
Future<void> _pump(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: Scaffold(
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            LevelDropdown(value: null, onChanged: (_) {}),
            PartialDateField(
              fieldKey: 'date',
              label: 'Date',
              helperText: '',
              value: PartialDate(2020, 3, 4),
              onChanged: (_) {},
            ),
            CustomFieldEditor(
              def: CustomFieldDef(
                id: 'cf',
                key: 'cf',
                label: 'Colour',
                type: CustomFieldType.choice,
                choices: const ['red', 'green'],
              ),
              dialect: Dialect.canonical,
              textController: null,
              currentValue: 'red',
              onTextChanged: () {},
              onValueChanged: (_) {},
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

const _fields = [
  ValueKey('level-field'),
  ValueKey('date-month'),
  ValueKey('date-day'),
  ValueKey('custom-cf-choice'),
];

EditableText _text(WidgetTester tester, Key field) => tester.widget(
  find.descendant(of: find.byKey(field), matching: find.byType(EditableText)),
);

Future<void> _tapText(WidgetTester tester, Key field) async {
  await tester.tap(
    find.descendant(of: find.byKey(field), matching: find.byType(EditableText)),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final field in _fields) {
    testWidgets('on a phone or tablet, a tap on $field opens its list, not '
        'the keyboard', (tester) async {
      await _pump(tester);
      await _tapText(tester, field);
      expect(find.byType(MenuItemButton), findsWidgets, reason: 'list open');
      expect(_text(tester, field).focusNode.hasFocus, isFalse);
      expect(_text(tester, field).readOnly, isTrue);
      expect(tester.testTextInput.isVisible, isFalse);
    }, variant: TargetPlatformVariant.mobile());

    testWidgets('on a computer, $field can be typed to narrow', (tester) async {
      await _pump(tester);
      await _tapText(tester, field);
      expect(find.byType(MenuItemButton), findsWidgets, reason: 'list open');
      expect(_text(tester, field).focusNode.hasFocus, isTrue);
      expect(_text(tester, field).readOnly, isFalse);
    }, variant: TargetPlatformVariant.desktop());
  }
}
