// #3122 F18: on Linux the share sheet cannot carry files, so its button saved
// through the same Save As dialog as Save beside it. Each delivery dialog now
// offers one "Save…" there, and Save and Share elsewhere.
import 'package:compendium_app/src/export/csv_export.dart';
import 'package:compendium_app/src/export/programs_csv.dart';
import 'package:compendium_app/src/export/programs_csv_export_dialog.dart';
import 'package:compendium_app/src/export/share_file.dart';
import 'package:compendium_app/src/widgets/calendar_export_dialogs.dart';
import 'package:compendium_app/src/widgets/json_export_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/l10n_harness.dart';

/// Each dialog, opened from [context], and the result its Save action gives.
final _dialogs = <String, (Future<Object?> Function(BuildContext), Object)>{
  'JSON': (showJsonExportChoiceDialog, JsonExportChoice.save),
  'dances CSV': (
    (context) => showCsvExportChoiceDialog(context),
    CsvExportChoice.save,
  ),
  'programs CSV': (
    (context) async => (await showProgramsCsvExportDialog(
      context,
      summary: const ProgramsCsvSummary(programs: 1, archived: 0, withPay: 0),
      showPay: false,
    ))?.delivery,
    CsvExportChoice.save,
  ),
  'calendar': (showCalendarExportChoiceDialog, CalendarExportChoice.save),
};

Future<void> _open(
  WidgetTester tester,
  Future<Object?> Function(BuildContext) open,
  void Function(Object?) onChoice,
) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => onChoice(await open(context)),
          child: const Text('Open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

/// The labels of the dialog's action buttons, in order.
List<String> _actions(WidgetTester tester) => [
  for (final button in tester.widgetList<TextButton>(
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextButton),
    ),
  ))
    if (button.child case Text(:final data?)) data,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final MapEntry(key: name, value: (open, save)) in _dialogs.entries) {
    testWidgets('$name: Linux offers one Save… and no Save as…', (
      tester,
    ) async {
      final saved = isBundleShareUnsupported;
      isBundleShareUnsupported = () => true;
      addTearDown(() => isBundleShareUnsupported = saved);
      Object? choice;
      await _open(tester, open, (c) => choice = c);

      final actions = _actions(tester);
      expect(actions.where((a) => a.startsWith('Save')), ['Save…']);
      expect(actions, isNot(contains('Share')));
      await tester.tap(find.text('Save…'));
      await tester.pumpAndSettle();
      expect(choice, save);
    });

    testWidgets('$name: elsewhere offers Save and Share', (tester) async {
      final saved = isBundleShareUnsupported;
      isBundleShareUnsupported = () => false;
      addTearDown(() => isBundleShareUnsupported = saved);
      await _open(tester, open, (_) {});

      final actions = _actions(tester);
      expect(actions, containsAllInOrder(['Save', 'Share']));
      expect(actions, isNot(contains('Save…')));
    });
  }

  // Fix-B item 1: the CSV dialogs' body said "or share it with another app"
  // on Linux, where Share is not offered.
  for (final name in ['dances CSV', 'programs CSV']) {
    testWidgets('$name: the message does not promise sharing where Share is '
        'not offered', (tester) async {
      final saved = isBundleShareUnsupported;
      isBundleShareUnsupported = () => true;
      addTearDown(() => isBundleShareUnsupported = saved);
      await _open(tester, _dialogs[name]!.$1, (_) {});

      final texts = [
        for (final t in tester.widgetList<Text>(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(Text),
          ),
        ))
          if (t.data != null) t.data!,
      ];
      expect(texts.where((t) => t.toLowerCase().contains('share')), isEmpty);
      // Positive control: the message under test is on screen.
      expect(texts.where((t) => t.contains('Excel')), hasLength(1));
    });
  }
}
