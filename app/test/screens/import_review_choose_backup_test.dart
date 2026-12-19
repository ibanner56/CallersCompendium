import 'dart:convert';
import 'dart:typed_data';

import 'package:compendium_app/src/data/backup_document.dart';
import 'package:compendium_app/src/data/import_io.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/import_review_screen.dart';
import 'package:compendium_app/src/widgets/app_dropdown_field.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

const _backupMessage =
    'That file is a backup, not a share file. To bring it into this device, '
    'go to Settings ▸ General and choose Restore from a backup.';

/// A library of one dance, as Settings ▸ General ▸ Export a backup writes it.
String _backupJson() => encodeBackup(
  BackupDocument(
    createdAt: DateTime.utc(2026, 7, 15),
    core: CompendiumArchive(
      exportedAt: DateTime.utc(2026, 7, 15),
      dances: [
        Dance(
          id: 'd1',
          title: 'My Whole Library',
          createdAt: DateTime.utc(2026, 1, 1),
          updatedAt: DateTime.utc(2026, 1, 1),
        ),
      ],
    ),
  ),
);

Future<CompendiumRepositories> _pump(
  WidgetTester tester, {
  required ImportFilePicker filePicker,
}) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final repos = openTestRepositories();
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: RepositoriesScope(
        repositories: repos,
        child: ImportReviewScreen(
          sources: defaultImportSources(),
          filePicker: filePicker,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repos;
}

AppDropdownField<ImportSource> _dropdown(WidgetTester tester) =>
    tester.widget<AppDropdownField<ImportSource>>(
      find.byKey(const ValueKey('import-source-select')),
    );

TextField _pasteField(WidgetTester tester) =>
    tester.widget<TextField>(find.byKey(const ValueKey('import-paste-field')));

void main() {
  // The docs promise that a full backup opened like a share file is named a
  // backup and pointed at Restore. Opened from the OS it was; chosen with
  // Import ▸ Choose file… it reached the review and read "No dances found".
  for (final name in ['Compendium backup.json', 'library.ccshare']) {
    testWidgets('choosing a backup ($name) says it is a backup and imports '
        'nothing', (tester) async {
      final repos = await _pump(
        tester,
        filePicker: () async => PickedImportFile(
          name: name,
          bytes: Uint8List.fromList(utf8.encode(_backupJson())),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('import-choose-file')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('import-file-is-backup')),
        findsOneWidget,
      );
      expect(find.text(_backupMessage), findsOneWidget);
      // The backup is not put up for review: the input stays empty, so there
      // is nothing for Review to read.
      expect(_pasteField(tester).controller!.text, isEmpty);
      // Nor is it held as a chosen file (#3131).
      expect(find.byKey(const ValueKey('import-chosen-file')), findsNothing);
      // Nor does a .ccshare name switch the source: the file is not taken.
      expect(_dropdown(tester).initialValue!.kind, ImportSourceKind.callersBox);
      expect(await repos.dances.listAll(), isEmpty);
    });
  }

  // The backup check reads the chosen text as JSON; text that is not JSON (a
  // title list, or a file cut off part way) must still be taken as the
  // chosen file, not be reported as unreadable.
  // The last is a backup cut off part way: it names the envelope, so it is
  // parsed, and the parse fails.
  for (final text in [
    'Chorus Jig\nPetronella',
    '{"dances": [',
    '{"backupContainer": 1, "payload": "',
  ]) {
    testWidgets('choosing a file that is not JSON is still taken as the '
        'chosen file (${text.split('\n').first})', (tester) async {
      await _pump(
        tester,
        filePicker: () async => PickedImportFile(
          name: 'titles.json',
          bytes: Uint8List.fromList(utf8.encode(text)),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('import-choose-file')));
      await tester.pumpAndSettle();

      expect(find.byType(SnackBar), findsNothing);
      // Described, not pasted into the box (#3131).
      expect(_pasteField(tester).controller!.text, isEmpty);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('import-chosen-file')),
          matching: find.text('titles.json'),
        ),
        findsOneWidget,
      );
    });
  }
}
