import 'package:compendium_app/src/data/backup_document.dart';
import 'package:compendium_app/src/data/import_io.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/import_review_screen.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

const _backupMessage =
    'That file is a backup, not a share file. To bring it into this device, '
    'go to Settings ▸ General and choose Restore from a backup.';

const _noDancesTitle = 'No dances found';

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

Future<CompendiumRepositories> _pump(
  WidgetTester tester, {
  List<ImportSource>? sources,
  UrlFetcher? fetcher,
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
          sources: sources ?? defaultImportSources(),
          fetcher: fetcher,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repos;
}

List<ImportSource> _shareFileSource() => [
  ImportSource(
    kind: ImportSourceKind.genericJson,
    adapterFactory: GenericJsonAdapter.new,
  ),
];

TextField _pasteField(WidgetTester tester) =>
    tester.widget<TextField>(find.byKey(const ValueKey('import-paste-field')));

Future<void> _review(WidgetTester tester) async {
  // Typed text enables the button on the next frame.
  await tester.pump();
  await tester.tap(find.byKey(const ValueKey('import-continue')));
  await tester.pumpAndSettle();
}

void main() {
  // #2721 made Choose file… name a backup a backup. Pasted into the text box,
  // or fetched by URL, the same backup still reached the review and read
  // "No dances found".
  // The share-file source read "No dances found"; the Caller's Box source,
  // selected by default, read "This isn't a Caller's Box dance".
  for (final (label, sources) in [
    ('share file', _shareFileSource()),
    ('default sources', null),
  ]) {
    testWidgets('a pasted backup ($label) says it is a backup and imports '
        'nothing', (tester) async {
      final repos = await _pump(tester, sources: sources);
      final backup = _backupJson();
      await tester.enterText(
        find.byKey(const ValueKey('import-paste-field')),
        backup,
      );
      await _review(tester);

      expect(find.text(_noDancesTitle), findsNothing);
      expect(find.text("Couldn't read the import"), findsNothing);
      expect(find.byKey(const ValueKey('import-paste-error')), findsOneWidget);
      expect(find.text(_backupMessage), findsOneWidget);
      // Still on the input step, with the text left for the person to replace.
      expect(_pasteField(tester).controller!.text, backup);
      expect(await repos.dances.listAll(), isEmpty);

      // Editing the text drops the message, as editing drops other refusals.
      await tester.enterText(
        find.byKey(const ValueKey('import-paste-field')),
        'something else',
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('import-paste-error')), findsNothing);
    });
  }

  testWidgets('a fetched backup says it is a backup and imports nothing', (
    tester,
  ) async {
    final repos = await _pump(
      tester,
      sources: _shareFileSource(),
      fetcher: (url) async => _backupJson(),
    );
    await tester.enterText(
      find.byKey(const ValueKey('import-url-field')),
      'https://example.com/library.json',
    );
    await tester.tap(find.byKey(const ValueKey('import-fetch-url')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('import-url-error')), findsOneWidget);
    expect(find.text(_backupMessage), findsOneWidget);
    // The body is not put in the text box, so there is nothing to review.
    expect(_pasteField(tester).controller!.text, isEmpty);
    expect(await repos.dances.listAll(), isEmpty);
  });

  testWidgets('a fetched backup leaves text already in the box as it was', (
    tester,
  ) async {
    await _pump(
      tester,
      sources: _shareFileSource(),
      fetcher: (url) async => _backupJson(),
    );
    final share = _shareJson();
    await tester.enterText(
      find.byKey(const ValueKey('import-paste-field')),
      share,
    );
    await tester.enterText(
      find.byKey(const ValueKey('import-url-field')),
      'https://example.com/library.json',
    );
    await tester.tap(find.byKey(const ValueKey('import-fetch-url')));
    await tester.pumpAndSettle();

    expect(find.text(_backupMessage), findsOneWidget);
    expect(_pasteField(tester).controller!.text, share);
  });

  testWidgets('a backup pasted as a title list is named a backup', (
    tester,
  ) async {
    final repos = await _pump(
      tester,
      sources: [
        ImportSource(
          kind: ImportSourceKind.titleList,
          adapterFactory: CallersBoxAdapter.new,
          pastedTextOnly: true,
        ),
      ],
    );
    await tester.enterText(
      find.byKey(const ValueKey('import-titles-field')),
      _backupJson(),
    );
    await _review(tester);

    expect(find.byKey(const ValueKey('import-titles-error')), findsOneWidget);
    expect(find.text(_backupMessage), findsOneWidget);
    expect(await repos.dances.listAll(), isEmpty);
  });

  // Ordinary text still reaches the review on both routes.
  testWidgets('a pasted share file still reaches the review', (tester) async {
    await _pump(tester, sources: _shareFileSource());
    await tester.enterText(
      find.byKey(const ValueKey('import-paste-field')),
      _shareJson(),
    );
    await _review(tester);

    expect(find.text('Shared Reel'), findsOneWidget);
    expect(find.text(_backupMessage), findsNothing);
  });

  testWidgets('a fetched share file still fills the input and reviews', (
    tester,
  ) async {
    await _pump(
      tester,
      sources: _shareFileSource(),
      fetcher: (url) async => _shareJson(),
    );
    await tester.enterText(
      find.byKey(const ValueKey('import-url-field')),
      'https://example.com/share.json',
    );
    await tester.tap(find.byKey(const ValueKey('import-fetch-url')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('import-url-error')), findsNothing);
    expect(_pasteField(tester).controller!.text, _shareJson());
    await _review(tester);
    expect(find.text('Shared Reel'), findsOneWidget);
  });
}
