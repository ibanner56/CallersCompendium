import 'dart:convert';
import 'dart:typed_data';

import 'package:compendium_app/src/data/backup_document.dart';
import 'package:compendium_app/src/data/import_io.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/diagnostics/crash_reporter.dart';
import 'package:compendium_app/src/diagnostics/error_log.dart';
import 'package:compendium_app/src/screens/import_review_screen.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

/// On Import dances, a full backup larger than a share file may be, but no
/// larger than Restore accepts, gets the backup message, not "too large". The
/// bytes go through the real capped readers (the picker's and the fetcher's);
/// only the native dialog and the network are stood in for.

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

/// A share file of one dance, as Share ▸ Share file writes it.
String _shareJson() => encodeArchive(
  CompendiumArchive(
    exportedAt: DateTime.utc(2026, 7, 15),
    dances: [
      Dance(
        id: 's1',
        title: 'Shared Reel',
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      ),
    ],
  ),
);

/// [json] grown to exactly [size] bytes with whitespace before its closing
/// brace, so it is still the same, valid JSON document.
Uint8List _padded(String json, int size) {
  final head = utf8.encode(json.substring(0, json.length - 1));
  final out = Uint8List(size);
  out.setRange(0, head.length, head);
  out.fillRange(head.length, size - 1, 0x20);
  out[size - 1] = 0x7d; // }
  return out;
}

/// Between the share-file cap and the backup cap (50 MiB).
const int _midSize = kMaxImportFileBytes + 5 * 1024 * 1024;

Future<void> _pump(
  WidgetTester tester, {
  ImportFilePicker? filePicker,
  UrlFetcher? fetcher,
  List<ImportSource>? sources,
}) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: RepositoriesScope(
        repositories: openTestRepositories(),
        child: ImportReviewScreen(
          sources:
              sources ??
              [
                ImportSource(
                  kind: ImportSourceKind.genericJson,
                  adapterFactory: GenericJsonAdapter.new,
                ),
              ],
          filePicker: filePicker,
          fetcher: fetcher,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

TextField _pasteField(WidgetTester tester) =>
    tester.widget<TextField>(find.byKey(const ValueKey('import-paste-field')));

/// The picker as production reads a chosen file, from memory.
ImportFilePicker _picking(String name, Uint8List bytes) => () async {
  // The io XFile takes its name from `path`; `name:` alone leaves it empty.
  final file = XFile.fromData(bytes, name: name, path: '/virtual/$name');
  return PickedImportFile(
    name: name,
    bytes: await readImportAnyFileBytes(file),
  );
};

/// The fetcher as production reads a response, from a stand-in server.
UrlFetcher _serving(Uint8List bytes) =>
    (url) => fetchImportUrl(
      url,
      client: MockClient.streaming(
        (_, _) async => http.StreamedResponse(Stream.value(bytes), 200),
      ),
    );

void main() {
  testWidgets('choosing a backup over the share-file cap says it is a '
      'backup', (tester) async {
    await _pump(
      tester,
      filePicker: _picking(
        'Compendium backup.json',
        _padded(_backupJson(), _midSize),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('import-choose-file')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('import-file-is-backup')), findsOneWidget);
    expect(find.text(_backupMessage), findsOneWidget);
    expect(find.byKey(const ValueKey('import-file-too-large')), findsNothing);
    expect(_pasteField(tester).controller!.text, isEmpty);
    // Nor is it held as a chosen file (#3131).
    expect(find.byKey(const ValueKey('import-chosen-file')), findsNothing);
  });

  // Mutation caught: a .txt/.md/.csv Choose-file branch without the backup cap
  // says "too large" here instead of the backup message.
  testWidgets('choosing a backup renamed .txt over the share-file cap says it '
      'is a backup', (tester) async {
    await _pump(
      tester,
      filePicker: _picking(
        'Compendium backup.txt',
        _padded(_backupJson(), _midSize),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('import-choose-file')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('import-file-is-backup')), findsOneWidget);
    expect(find.text(_backupMessage), findsOneWidget);
    expect(find.byKey(const ValueKey('import-file-too-large')), findsNothing);
  });

  // Mutation caught: the refusal not being caught on the byte-picker route (it
  // would then read as unreadable and be logged as an error), or the shared
  // reader losing its backup allowance (too large). This drives the screen's
  // byte-picker seam with the shared reader. It does NOT exercise the source's
  // own pickImportCsvFile, which opens the native dialog and cannot run in a
  // test; those two pickers call the same reader and are unverified by a test.
  testWidgets('a backup renamed .csv, read by the byte-picker route, says it '
      'is a backup', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final bytes = _padded(_backupJson(), _midSize);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: RepositoriesScope(
          repositories: openTestRepositories(),
          child: ImportReviewScreen(
            sources: [
              ImportSource(
                kind: ImportSourceKind.csv,
                adapterFactory: CsvAdapter.new,
                bytePicker: () async => null,
              ),
            ],
            picker: () async => '',
            bytePicker: () => readImportCsvTextBytesCapped(
              XFile.fromData(
                bytes,
                name: 'backup.csv',
                path: '/virtual/backup.csv',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('import-choose-usr-file')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('import-file-is-backup')), findsOneWidget);
    expect(find.text(_backupMessage), findsOneWidget);
    expect(find.byKey(const ValueKey('import-file-too-large')), findsNothing);
    expect(find.byKey(const ValueKey('import-file-unreadable')), findsNothing);
  });

  // Mutation caught: the sniff removed from the .csv/.txt/.md reader, so a
  // small backup under the cap is read as the file it is named as. This goes
  // through the reader the picker uses (readImportAnyFileBytes via _picking),
  // with the app's own sources so the file is routed as the app routes it. It
  // does not run the source's own pickImportCsvFile, which opens a native
  // dialog; that picker calls the same reader.
  for (final name in ['Compendium backup.txt', 'backup.csv']) {
    testWidgets('choosing a small backup named $name says it is a backup', (
      tester,
    ) async {
      // The app's own sources, so a .csv or .txt is detected and routed to its
      // byte-picker source, as it is in the app.
      await _pump(
        tester,
        sources: defaultImportSources(),
        filePicker: _picking(
          name,
          Uint8List.fromList(utf8.encode(_backupJson())),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('import-choose-file')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('import-file-is-backup')),
        findsOneWidget,
      );
      expect(find.text(_backupMessage), findsOneWidget);
      expect(_pasteField(tester).controller!.text, isEmpty);
      // Nor is it held as a chosen file (#3131).
      expect(find.byKey(const ValueKey('import-chosen-file')), findsNothing);
    });
  }

  testWidgets('choosing a share file over the cap is still too large', (
    tester,
  ) async {
    await _pump(
      tester,
      filePicker: _picking('library.ccshare', _padded(_shareJson(), _midSize)),
    );
    await tester.tap(find.byKey(const ValueKey('import-choose-file')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('import-file-too-large')), findsOneWidget);
    expect(find.text(_backupMessage), findsNothing);
  });

  testWidgets('fetching a backup over the fetch cap says it is a backup', (
    tester,
  ) async {
    await _pump(tester, fetcher: _serving(_padded(_backupJson(), _midSize)));
    await tester.enterText(
      find.byKey(const ValueKey('import-url-field')),
      'https://example.com/library.json',
    );
    await tester.tap(find.byKey(const ValueKey('import-fetch-url')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('import-url-error')), findsOneWidget);
    expect(find.text(_backupMessage), findsOneWidget);
    expect(_pasteField(tester).controller!.text, isEmpty);
    // Nor is it held as a chosen file (#3131).
    expect(find.byKey(const ValueKey('import-chosen-file')), findsNothing);
  });

  // A sink that records each caught error's call site (source), to check what
  // the URL route logs. Installed per test and reset after it.
  group('logging on the URL route', () {
    late _SourceSink sink;
    setUp(() {
      sink = _SourceSink();
      installCaughtErrorLog(sink);
    });
    tearDown(resetCaughtErrorLogForTesting);

    // Mutation caught: logging every UrlFetchException, as the fetch catch did
    // before, records a refused backup as a caught error. An expected refusal
    // is not an error, so nothing is logged here.
    testWidgets('a backup refused by URL is not logged', (tester) async {
      await _pump(tester, fetcher: _serving(_padded(_backupJson(), _midSize)));
      await tester.enterText(
        find.byKey(const ValueKey('import-url-field')),
        'https://example.com/library.json',
      );
      await tester.tap(find.byKey(const ValueKey('import-fetch-url')));
      await tester.pumpAndSettle();

      expect(find.text(_backupMessage), findsOneWidget);
      expect(sink.sources, isEmpty);
    });

    // Mutation caught: dropping the log for every URL failure (not just the
    // backup refusal) would lose a real fetch failure from the diagnostic log.
    testWidgets('a real URL fetch failure is still logged', (tester) async {
      await _pump(
        tester,
        fetcher: (url) async => throw const UrlFetchException(
          UrlFetchFailureReason.httpStatus,
          statusCode: 500,
        ),
      );
      await tester.enterText(
        find.byKey(const ValueKey('import-url-field')),
        'https://example.com/library.json',
      );
      await tester.tap(find.byKey(const ValueKey('import-fetch-url')));
      await tester.pumpAndSettle();

      expect(sink.sources, ['import_review_screen._fetchFromUrl.fetch']);
    });
  });
}

class _SourceSink implements CrashLogSink {
  final List<String> sources = [];

  @override
  void record(Object error, StackTrace? stack, {required String source}) {
    sources.add(source);
  }
}
