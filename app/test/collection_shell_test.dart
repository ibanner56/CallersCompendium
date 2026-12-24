import 'dart:async';
import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/l10n/app_localizations_en.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/callersbox_online.dart';
import 'package:compendium_app/src/data/collection_filter_scope.dart';
import 'package:compendium_app/src/data/import_io.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/collection_shell.dart';
import 'package:compendium_app/src/screens/dance_detail_screen.dart';
import 'package:compendium_app/src/screens/dance_editor_screen.dart';
import 'package:compendium_app/src/screens/dance_list_screen.dart';
import 'package:compendium_app/src/screens/import_review_screen.dart';
import 'package:compendium_app/src/published_collections/published_collection_service.dart';
import 'package:compendium_app/src/published_collections/published_collection_config.dart';
import 'package:compendium_app/src/widgets/brand_mark.dart';
import 'package:compendium_app/src/widgets/collection_search_controls.dart';
import 'package:compendium_app/src/widgets/dance_list_tile.dart';

import 'support/dance_detail_actions.dart';
import 'support/test_repositories.dart';
import 'support/l10n_harness.dart';

// ── helpers ──────────────────────────────────────────────────────────────────

Dance _dance({
  required String id,
  required String title,
  List<String> authorIds = const [],
  List<String> tagIds = const [],
}) => Dance(
  id: id,
  title: title,
  authorIds: authorIds,
  tagIds: tagIds,
  figures: const [],
  customFields: const [],
  hook: '',
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
);

PublishedCollectionService _publishedCatalogService(String archiveJson) {
  final archiveBytes = utf8.encode(archiveJson);
  final digest = sha256.convert(archiveBytes).toString();
  final manifest = jsonEncode({
    'manifestSchema': {'major': 1, 'minor': 0},
    'minReaderVersion': '0.0.1',
    'collections': [
      {
        'id': 'sample-1',
        'version': '1.0.0',
        'title': 'Sample published collection',
        'archiveUrl':
            'https://analect.callerscompendium.com/collections/sample.json',
        'archiveBytes': archiveBytes.length,
        'sha256': digest,
        'danceCount': 1,
        'license': 'CC0-1.0',
        'permission': {
          'grantor': 'Grantor',
          'holder': 'Holder',
          'basis': 'Basis',
          'license': 'CC0-1.0',
          'fields': <String>[],
        },
        'requiredCapabilities': <String>[],
      },
    ],
  });
  return PublishedCollectionService(
    bytesFetcher: (uri, _) async {
      if (uri.toString() == kPublishedCollectionManifestUrl) {
        return utf8.encode(manifest);
      }
      if (uri.toString() == kPublishedCollectionSignatureUrl) {
        return utf8.encode('signature');
      }
      return archiveBytes;
    },
    signatureVerifier: (_, _) async => true,
  );
}

/// Picks the generic Caller's Compendium JSON source in the embedded import
/// pane. Needed because #823 changed the default selection to The Caller's Box:
/// order and default are now separate concerns, so a JSON archive must be routed
/// to its own adapter explicitly.
Future<void> _selectGenericJsonSource(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('import-source-select')));
  await tester.pumpAndSettle();
  await tester.tap(find.text("a Caller's Compendium JSON file").last);
  await tester.pumpAndSettle();
}

/// Pump [CollectionShell] at a given surface [size].
/// Wide surface (≥ 900 wide) triggers the split-pane layout.
/// Use at least 1400 px wide for wide tests to give the 400 px list pane
/// enough room for its AppBar actions without overflow.
///
/// [importPicker] / [urlFetcher] / [importSources] are forwarded to the shell
/// so import tests can drive the flow without real file-picking or network.
Future<void> _pumpShell(
  WidgetTester tester,
  CompendiumRepositories repos, {
  required Size size,
  ImportPicker? importPicker,
  UrlFetcher? urlFetcher,
  List<ImportSource>? importSources,
  PublishedCollectionService? publishedCollectionService,
  CallersBoxOnline? callersBoxOnline,
  CollectionCommands? commands,
  CollectionFilterController? filter,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  final notifier = ValueNotifier<Dialect>(Dialect.larksRobins);
  addTearDown(notifier.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: ActiveDialectScope(
          notifier: notifier,
          child: filter == null
              ? child!
              : CollectionFilterScope(controller: filter, child: child!),
        ),
      ),
      home: CollectionShell(
        importPicker: importPicker,
        urlFetcher: urlFetcher,
        importSources: importSources,
        publishedCollectionService: publishedCollectionService,
        callersBoxOnline: callersBoxOnline,
        commands: commands,
      ),
    ),
  );
}

/// Runs the Collection's debounced search: the debounce is a timer, which
/// [WidgetTester.pumpAndSettle] does not wait for.
Future<void> _pumpPastSearchDebounce(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

/// [danceId]'s row in the Collection list, whichever key its mode gives it.
Finder _listRow(String danceId) => find.descendant(
  of: find.byType(DanceListScreen),
  matching: find.byWidgetPredicate(
    (w) =>
        w.key == ValueKey('slidable-$danceId') ||
        w.key == ValueKey('row-$danceId'),
  ),
);

/// Encodes a one-or-more-dance archive as the generic-JSON payload the
/// [GenericJsonAdapter] consumes (used by injected import pickers).
String _archivePayload(List<Dance> dances) => encodeArchive(
  CompendiumArchive(exportedAt: DateTime.utc(2026, 7, 15), dances: dances),
);

/// Opens a one-dance import in the wide layout's detail pane, planned and
/// waiting to be decided.
Future<void> _pumpOpenReview(
  WidgetTester tester,
  CompendiumRepositories repos,
) async {
  await _pumpShell(
    tester,
    repos,
    size: const Size(1400, 900),
    importPicker: () async =>
        _archivePayload([_dance(id: 'x1', title: 'Incoming Dance')]),
  );
  await tester.pumpAndSettle();
  await _openReview(tester);
}

/// Opens Import from the list and plans the file the shell's picker gives.
Future<void> _openReview(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('import-dances')));
  await tester.pumpAndSettle();
  await _selectGenericJsonSource(tester);
  await tester.tap(find.byKey(const ValueKey('import-choose-file')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('import-continue')));
  await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('import-commit-button')), findsOneWidget);
}

/// Chooses [action] from the Collection's ⋮ menu.
Future<void> _chooseMoreAction(WidgetTester tester, String action) async {
  await tester.tap(find.byKey(const ValueKey('collection-more-actions')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey(action)));
}

// ── narrow layout ─────────────────────────────────────────────────────────────

void main() {
  group('narrow layout (< 900 px)', () {
    testWidgets('renders DanceListScreen (no split pane)', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Narrow Dance'));

      await _pumpShell(tester, repos, size: const Size(600, 900));
      await tester.pumpAndSettle();

      // Only a single DanceListScreen — no DanceDetailScreen visible
      expect(find.byType(DanceListScreen), findsOneWidget);
      expect(find.byType(DanceDetailScreen), findsNothing);
      expect(find.text('Narrow Dance'), findsOneWidget);
    });

    testWidgets('tapping a dance pushes detail as a full-screen route', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Push Me'));

      await _pumpShell(tester, repos, size: const Size(600, 900));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Push Me'));
      await tester.pumpAndSettle();

      // DanceDetailScreen pushed — list is no longer visible
      expect(find.byType(DanceDetailScreen), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('dance-actions-overflow')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('reimport-dance')), findsOneWidget);
      expect(find.text('Push Me'), findsWidgets);
    });

    testWidgets('delete from detail pops back to list and removes dance', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Delete Narrow'));
      await repos.dances.create(_dance(id: 'd2', title: 'Stay Narrow'));

      await _pumpShell(tester, repos, size: const Size(600, 900));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Delete Narrow'));
      await tester.pumpAndSettle();

      await tapDanceOverflowAction(tester, 'delete-dance');

      // Popped back to list; deleted dance gone
      expect(find.byType(DanceListScreen), findsOneWidget);
      expect(find.text('Delete Narrow'), findsNothing);
      expect(find.text('Stay Narrow'), findsOneWidget);
    });

    testWidgets('saving a new dance opens its detail page', (tester) async {
      final repos = openTestRepositories();

      await _pumpShell(tester, repos, size: const Size(600, 900));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('collection-empty-new-dance')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(DanceEditorScreen), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Saved On A Phone',
      );
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      // The editor closed onto the new dance's own page, not the list.
      expect(find.byType(DanceEditorScreen), findsNothing);
      final saved = (await repos.dances.listAll()).single;
      final detail = tester.widget<DanceDetailScreen>(
        find.byType(DanceDetailScreen),
      );
      expect(detail.danceId, saved.id);

      // Back goes to the list, which now holds the dance.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(DanceDetailScreen), findsNothing);
      expect(find.byType(DanceListScreen), findsOneWidget);
      expect(find.text('Saved On A Phone'), findsOneWidget);
    });

    testWidgets('cancelling the new-dance editor returns to the list', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Existing Dance'));

      await _pumpShell(tester, repos, size: const Size(600, 900));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('new-dance')));
      await tester.pumpAndSettle();
      expect(find.byType(DanceEditorScreen), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(DanceEditorScreen), findsNothing);
      expect(find.byType(DanceDetailScreen), findsNothing);
      expect(find.byType(DanceListScreen), findsOneWidget);
    });

    testWidgets('saving an edit returns to the edited dance', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Before Edit'));

      await _pumpShell(tester, repos, size: const Size(600, 900));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Before Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('edit-dance')));
      await tester.pumpAndSettle();
      expect(find.byType(DanceEditorScreen), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'After Edit',
      );
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      expect(find.byType(DanceEditorScreen), findsNothing);
      final detail = tester.widget<DanceDetailScreen>(
        find.byType(DanceDetailScreen),
      );
      expect(detail.danceId, 'd1');
      expect(find.text('After Edit'), findsWidgets);
    });

    testWidgets('custom fields and dance trash remain full-screen routes', (
      tester,
    ) async {
      final repos = openTestRepositories();

      await _pumpShell(tester, repos, size: const Size(600, 900));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('collection-more-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('manage-custom-fields')));
      await tester.pumpAndSettle();
      expect(find.byType(DanceListScreen), findsNothing);
      expect(find.text('Custom fields'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('collection-more-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('recently-deleted')));
      await tester.pumpAndSettle();
      expect(find.byType(DanceListScreen), findsNothing);
      expect(find.text('Recently deleted'), findsOneWidget);
    });
  });

  // ── wide layout ─────────────────────────────────────────────────────────────

  group('wide layout (≥ 900 px)', () {
    // The split pane catches re-import failures itself, separately from the
    // routed coordinator (#1907), so each typed failure is checked here too.
    Future<CompendiumRepositories> reimportByLinkInSplitPane(
      WidgetTester tester,
      UrlFetcher jsonFetcher, {
      Dance Function(Dance)? saved,
    }) async {
      final repos = openTestRepositories();
      final dance = _dance(id: 'd1', title: 'A1 Reel');
      await repos.dances.create(saved == null ? dance : saved(dance));
      await _pumpShell(
        tester,
        repos,
        size: const Size(1400, 900),
        callersBoxOnline: CallersBoxOnline(jsonFetcher: jsonFetcher),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('A1 Reel'));
      await tester.pumpAndSettle();
      await tapDanceOverflowAction(tester, 'reimport-dance');
      await tester.tap(find.byKey(const ValueKey('reimport-source-link')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('reimport-link-field')),
        '1605',
      );
      await tester.tap(find.byKey(const ValueKey('reimport-link-fetch')));
      await tester.pumpAndSettle();
      return repos;
    }

    testWidgets('re-import of an English dance from a contra source says what '
        'it removes', (tester) async {
      // Pre-release audit finding GAPC-02: the split pane builds its own
      // preview, so it carries the same notice as the routed one.
      final repos = await reimportByLinkInSplitPane(
        tester,
        (_) async => jsonEncode({
          'ID': '1605',
          'Name': 'A-1 Reel',
          'Permission': 'full',
          'FormationBase': 'Duple Minor - Improper',
          'phrases': [
            {
              'name': 'A1',
              'figures': ['(8) Long lines forward and back'],
            },
          ],
        }),
        saved: (dance) =>
            dance.copyWith(form: DanceForm.ecd, barnesReference: 'BIII p. 92'),
      );
      final l10n = AppLocalizationsEn();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('preview-import-notice')),
          matching: find.text(
            l10n.danceReimportFormChangeNotice(
              'barnes',
              l10n.commonDanceFormContra,
            ),
          ),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('import-dance')));
      await tester.pumpAndSettle();
      final after = (await repos.dances.getById('d1'))!;
      expect(after.form, DanceForm.contra);
      expect(after.barnesReference, isEmpty);
    });

    testWidgets('re-import by id: a missing Caller\'s Box id reads as that', (
      tester,
    ) async {
      await reimportByLinkInSplitPane(
        tester,
        (_) async => throw const UrlFetchException(
          UrlFetchFailureReason.httpStatus,
          statusCode: 404,
        ),
      );
      expect(
        find.text(AppLocalizationsEn().importErrorCallersBoxHttpNotFound),
        findsOneWidget,
      );
    });

    testWidgets('re-import by id: a dance without its figures is refused', (
      tester,
    ) async {
      await reimportByLinkInSplitPane(
        tester,
        (_) async => jsonEncode({
          'ID': '1605',
          'Name': 'A-1 Reel',
          'Authors': ['Chris Weiler'],
          'Permission': 'search',
          'phrases': <Object>[],
        }),
      );
      expect(
        find.text(AppLocalizationsEn().danceReimportFiguresUnavailable),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('import-dance')), findsNothing);
    });

    testWidgets('400px list pane title does not overflow', (tester) async {
      final repos = openTestRepositories();

      await _pumpShell(tester, repos, size: const Size(900, 900));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('shows list pane and empty-state detail pane side-by-side', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Wide Dance'));

      await _pumpShell(tester, repos, size: const Size(1400, 900));
      await tester.pumpAndSettle();

      // Both panes present simultaneously
      expect(find.byType(DanceListScreen), findsOneWidget);
      expect(find.text('Wide Dance'), findsOneWidget);

      // Empty-state placeholder (no selection yet)
      expect(find.text('Select a dance'), findsOneWidget);
      // The empty detail pane leads with the brand mark (§4.4). The list pane
      // holds a dance, so this is the only mark on screen.
      expect(find.byType(BrandMark), findsOneWidget);
      // No DanceDetailScreen yet
      expect(find.byType(DanceDetailScreen), findsNothing);
    });

    testWidgets('empty-detail pane body text uses onSurfaceVariant (AA)', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pumpShell(tester, repos, size: const Size(1400, 900));
      await tester.pumpAndSettle();

      final bodyText = AppLocalizationsEn().collectionSplitEmptySubtitle;
      final finder = find.text(bodyText);
      expect(finder, findsOneWidget);

      // Body text must use a text color role (onSurfaceVariant, ≥4.5:1) rather
      // than the hairline outlineVariant role it previously used.
      final textWidget = tester.widget<Text>(finder);
      final scheme = Theme.of(tester.element(finder)).colorScheme;
      expect(textWidget.style?.color, scheme.onSurfaceVariant);
      expect(textWidget.style?.color, isNot(scheme.outlineVariant));
    });

    testWidgets('selecting a dance shows detail pane without pushing a route', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Selectable Dance'));

      await _pumpShell(tester, repos, size: const Size(1400, 900));
      await tester.pumpAndSettle();

      expect(find.text('Select a dance'), findsOneWidget);

      await tester.tap(find.text('Selectable Dance'));
      await tester.pumpAndSettle();

      // Detail screen now visible inline (no full-screen route push)
      expect(find.byType(DanceDetailScreen), findsOneWidget);
      // Placeholder is gone
      expect(find.text('Select a dance'), findsNothing);
      // List is still visible alongside detail
      expect(find.byType(DanceListScreen), findsOneWidget);
    });

    testWidgets('selecting a different dance swaps the detail pane content', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Alpha Dance'));
      await repos.dances.create(_dance(id: 'd2', title: 'Beta Dance'));

      // Use a tall surface so both tiles are visible without scrolling.
      await _pumpShell(tester, repos, size: const Size(1400, 3000));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Alpha Dance'));
      await tester.pumpAndSettle();

      // Detail shows Alpha
      expect(
        find.descendant(
          of: find.byType(DanceDetailScreen),
          matching: find.text('Alpha Dance'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Beta Dance'));
      await tester.pumpAndSettle();

      // Detail now shows Beta
      expect(
        find.descendant(
          of: find.byType(DanceDetailScreen),
          matching: find.text('Beta Dance'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('custom fields and dance trash render in the detail pane', (
      tester,
    ) async {
      final repos = openTestRepositories();

      await _pumpShell(tester, repos, size: const Size(1400, 900));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('collection-more-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('manage-custom-fields')));
      await tester.pumpAndSettle();
      expect(find.byType(DanceListScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('custom-fields-close')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('custom-fields-close')));
      await tester.pumpAndSettle();
      expect(find.text('Select a dance'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('collection-more-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('recently-deleted')));
      await tester.pumpAndSettle();
      expect(find.byType(DanceListScreen), findsOneWidget);
      expect(
        find.byKey(const ValueKey('recently-deleted-close')),
        findsOneWidget,
      );
    });

    testWidgets('keyboard New dance over a narrow embedded view opens the '
        'saved dance', (tester) async {
      final repos = openTestRepositories();
      final commands = CollectionCommands();

      await _pumpShell(
        tester,
        repos,
        size: const Size(1400, 900),
        commands: commands,
      );
      await tester.pumpAndSettle();

      // Custom fields stays mounted in place of the list once narrow, so the
      // list is not there to open the editor (the shell's fallback path).
      await tester.tap(find.byKey(const ValueKey('collection-more-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('manage-custom-fields')));
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(800, 900);
      await tester.pumpAndSettle();
      expect(find.byType(DanceListScreen), findsNothing);

      expect(commands.newDance(), isTrue);
      await tester.pumpAndSettle();
      expect(find.byType(DanceEditorScreen), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'From The Keyboard',
      );
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      expect(find.byType(DanceEditorScreen), findsNothing);
      final saved = (await repos.dances.listAll()).single;
      expect(
        tester
            .widget<DanceDetailScreen>(find.byType(DanceDetailScreen))
            .danceId,
        saved.id,
      );

      // Back returns to the embedded view the editor opened over.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(DanceDetailScreen), findsNothing);
      expect(find.byKey(const ValueKey('custom-fields-close')), findsOneWidget);
    });

    testWidgets('a new dance saved after resizing narrow opens its page', (
      tester,
    ) async {
      final repos = openTestRepositories();

      await _pumpShell(tester, repos, size: const Size(1400, 900));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('collection-empty-new-dance')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(DanceEditorScreen), findsOneWidget);

      // The window crosses the split breakpoint while the editor is open.
      tester.view.physicalSize = const Size(600, 900);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Saved After Narrowing',
      );
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      expect(find.byType(DanceEditorScreen), findsNothing);
      final saved = (await repos.dances.listAll()).single;
      expect(
        tester
            .widget<DanceDetailScreen>(find.byType(DanceDetailScreen))
            .danceId,
        saved.id,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(DanceDetailScreen), findsNothing);
      expect(find.byType(DanceListScreen), findsOneWidget);
    });

    testWidgets('a new dance saved after resizing wide is selected in the '
        'pane', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Existing Dance'));

      await _pumpShell(tester, repos, size: const Size(600, 900));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('new-dance')));
      await tester.pumpAndSettle();
      expect(find.byType(DanceEditorScreen), findsOneWidget);

      tester.view.physicalSize = const Size(1400, 900);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Saved After Widening',
      );
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      // Selected in the split view's pane, not pushed as a page over it.
      expect(find.byType(DanceEditorScreen), findsNothing);
      final saved = (await repos.dances.listAll()).singleWhere(
        (d) => d.id != 'd1',
      );
      expect(
        tester
            .widget<DanceDetailScreen>(find.byType(DanceDetailScreen))
            .danceId,
        saved.id,
      );
      expect(
        Navigator.of(tester.element(find.byType(CollectionShell))).canPop(),
        isFalse,
      );
    });

    testWidgets('custom fields and dance trash survive narrow resize', (
      tester,
    ) async {
      final repos = openTestRepositories();

      await _pumpShell(tester, repos, size: const Size(1400, 900));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('collection-more-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('manage-custom-fields')));
      await tester.pumpAndSettle();
      final customFieldsClose = tester.element(
        find.byKey(const ValueKey('custom-fields-close')),
      );
      tester.view.physicalSize = const Size(800, 900);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('custom-fields-close')), findsOneWidget);
      expect(find.byType(DanceListScreen), findsNothing);
      expect(
        tester.element(find.byKey(const ValueKey('custom-fields-close'))),
        same(customFieldsClose),
      );

      tester.view.physicalSize = const Size(1400, 900);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('custom-fields-close')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('collection-more-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('recently-deleted')));
      await tester.pumpAndSettle();
      final recentlyDeletedClose = tester.element(
        find.byKey(const ValueKey('recently-deleted-close')),
      );
      tester.view.physicalSize = const Size(800, 900);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('recently-deleted-close')),
        findsOneWidget,
      );
      expect(find.byType(DanceListScreen), findsNothing);
      expect(
        tester.element(find.byKey(const ValueKey('recently-deleted-close'))),
        same(recentlyDeletedClose),
      );
    });

    testWidgets('selecting a dance dismisses a Collection detail mode', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Dismiss Detail Mode'));

      await _pumpShell(tester, repos, size: const Size(1400, 900));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('collection-more-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('manage-custom-fields')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Dismiss Detail Mode'));
      await tester.pumpAndSettle();

      expect(find.byType(DanceDetailScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('custom-fields-close')), findsNothing);
    });

    testWidgets(
      'delete in wide detail pane refreshes list and clears selection',
      (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Delete Wide'));
        await repos.dances.create(_dance(id: 'd2', title: 'Keep Wide'));

        await _pumpShell(tester, repos, size: const Size(1400, 3000));
        await tester.pumpAndSettle();

        // Select d1
        await tester.tap(find.text('Delete Wide'));
        await tester.pumpAndSettle();

        expect(find.byType(DanceDetailScreen), findsOneWidget);

        // Delete from detail pane
        await tapDanceOverflowAction(tester, 'delete-dance');

        // Detail clears back to empty-state placeholder
        expect(find.text('Select a dance'), findsOneWidget);
        expect(find.byType(DanceDetailScreen), findsNothing);

        // List refreshed — deleted dance gone, other dance remains
        expect(find.text('Delete Wide'), findsNothing);
        expect(find.text('Keep Wide'), findsOneWidget);

        // Confirm soft-delete in storage
        final deleted = await repos.dances.getById('d1', includeDeleted: true);
        expect(deleted?.deletedAt, isNotNull);
      },
    );

    testWidgets('undo after wide-mode delete restores dance to list', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Undo Wide'));

      await _pumpShell(tester, repos, size: const Size(1400, 3000));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Undo Wide'));
      await tester.pumpAndSettle();

      await tapDanceOverflowAction(tester, 'delete-dance');

      // Dance is gone from list, placeholder shown
      expect(find.text('Undo Wide'), findsNothing);
      expect(find.text('Select a dance'), findsOneWidget);

      // Tap Undo — should restore and refresh the list
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      expect(find.text('Undo Wide'), findsOneWidget);

      // Storage confirms restore
      final dance = await repos.dances.getById('d1');
      expect(dance?.deletedAt, isNull);
    });

    testWidgets(
      'list pane remains visible and scrollable independently in split mode',
      (tester) async {
        final repos = openTestRepositories();
        // Create enough dances to require scrolling in the list pane
        for (var i = 1; i <= 5; i++) {
          await repos.dances.create(_dance(id: 'd$i', title: 'Dance $i'));
        }

        await _pumpShell(tester, repos, size: const Size(1400, 400));
        await tester.pumpAndSettle();

        // Both panes present — detail pane shows placeholder, list shows dances
        expect(find.byType(DanceListScreen), findsOneWidget);
        expect(find.text('Select a dance'), findsOneWidget);
      },
    );

    testWidgets('saving a new dance selects it in the detail pane', (
      tester,
    ) async {
      final repos = openTestRepositories();

      await _pumpShell(tester, repos, size: const Size(1400, 900));
      await tester.pumpAndSettle();

      // Empty-state placeholder is visible; no detail screen yet.
      expect(find.text('Select a dance'), findsOneWidget);
      expect(find.byType(DanceDetailScreen), findsNothing);

      // The Collection is empty, so New dance is the empty state's button
      // (the floating one waits for a list) — DanceEditorScreen is pushed.
      await tester.tap(
        find.byKey(const ValueKey('collection-empty-new-dance')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(DanceEditorScreen), findsOneWidget);

      // Enter a title (minimum required to pass form validation) and save.
      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Newly Created Dance',
      );
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      // Editor popped; detail pane now shows the new dance.
      expect(find.byType(DanceEditorScreen), findsNothing);
      final saved = (await repos.dances.listAll()).single;
      expect(
        tester
            .widget<DanceDetailScreen>(find.byType(DanceDetailScreen))
            .danceId,
        saved.id,
      );
      // Placeholder is gone — selection happened.
      expect(find.text('Select a dance'), findsNothing);
    });

    testWidgets('saving a new dance scrolls the list to its row', (
      tester,
    ) async {
      final repos = openTestRepositories();
      // Enough rows, sorted by title, that the new dance's row (last by
      // title) starts far below the list pane's viewport.
      for (var i = 1; i <= 40; i++) {
        final n = i.toString().padLeft(2, '0');
        await repos.dances.create(_dance(id: 'd$n', title: 'Aa Dance $n'));
      }

      await _pumpShell(tester, repos, size: const Size(1400, 700));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('new-dance')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Zz Newest Dance',
      );
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final saved = (await repos.dances.listAll()).singleWhere(
        (d) => d.title == 'Zz Newest Dance',
      );
      expect(
        _listRow(saved.id).hitTestable(),
        findsOneWidget,
        reason: 'the new row is scrolled into the list pane',
      );
      expect(
        tester
            .widget<DanceListTile>(
              find.descendant(
                of: _listRow(saved.id),
                matching: find.byType(DanceListTile),
              ),
            )
            .selected,
        isTrue,
      );
    });

    testWidgets('duplicating from the pane scrolls the list to the copy', (
      tester,
    ) async {
      final repos = openTestRepositories();
      for (var i = 1; i <= 40; i++) {
        final n = i.toString().padLeft(2, '0');
        await repos.dances.create(_dance(id: 'd$n', title: 'Aa Dance $n'));
      }

      await _pumpShell(tester, repos, size: const Size(1400, 700));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Aa Dance 01'));
      await tester.pumpAndSettle();
      // Scroll the list away from the original, whose copy sorts beside it.
      await tester.drag(
        // d03: a row clear of the New dance button over the list's foot.
        find.byKey(const ValueKey('slidable-d03')),
        const Offset(0, -3000),
      );
      await tester.pumpAndSettle();
      expect(_listRow('d01').hitTestable(), findsNothing);

      await tapDanceOverflowAction(tester, 'duplicate-dance');

      final copy = (await repos.dances.listAll()).singleWhere(
        (d) => d.id.length > 3,
      );
      expect(
        tester
            .widget<DanceDetailScreen>(find.byType(DanceDetailScreen))
            .danceId,
        copy.id,
      );
      expect(_listRow(copy.id).hitTestable(), findsOneWidget);
    });

    testWidgets('a new dance the search leaves out is selected, and a later '
        'search does not jump to it', (tester) async {
      final repos = openTestRepositories();
      for (var i = 1; i <= 40; i++) {
        final n = i.toString().padLeft(2, '0');
        await repos.dances.create(_dance(id: 'd$n', title: 'Aa Dance $n'));
      }

      await _pumpShell(tester, repos, size: const Size(1400, 700));
      await tester.pumpAndSettle();
      final search = find.byKey(const ValueKey('collection-search-field'));
      await tester.enterText(search, 'Dance 40');
      await _pumpPastSearchDebounce(tester);
      // The search is on: only the one dance it names is listed.
      expect(_listRow('d01'), findsNothing);
      expect(_listRow('d40'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('new-dance')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Zz Unrelated Title',
      );
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final saved = (await repos.dances.listAll()).singleWhere(
        (d) => d.title == 'Zz Unrelated Title',
      );
      expect(
        tester
            .widget<DanceDetailScreen>(find.byType(DanceDetailScreen))
            .danceId,
        saved.id,
      );
      expect(_listRow(saved.id), findsNothing);

      // Clearing the search lists the dance again, at the bottom; the request
      // the search turned away must not scroll the list down to it now.
      await tester.enterText(search, '');
      await _pumpPastSearchDebounce(tester);
      expect(_listRow('d01').hitTestable(), findsOneWidget);
      expect(_listRow(saved.id).hitTestable(), findsNothing);
    });

    testWidgets('a reveal asked for before its dance arrives is dropped when '
        'the search leaves the dance out', (tester) async {
      final repos = openTestRepositories();
      for (var i = 1; i <= 40; i++) {
        final n = i.toString().padLeft(2, '0');
        await repos.dances.create(_dance(id: 'd$n', title: 'Aa Dance $n'));
      }

      await _pumpShell(tester, repos, size: const Size(1400, 700));
      await tester.pumpAndSettle();
      final search = find.byKey(const ValueKey('collection-search-field'));
      await tester.enterText(search, 'Dance 40');
      await _pumpPastSearchDebounce(tester);
      expect(_listRow('d01'), findsNothing);
      expect(_listRow('d40'), findsOneWidget);

      // The request comes first, as a duplicate's does: the copy reaches the
      // list only when the database stream delivers it.
      (tester.state(find.byType(DanceListScreen)) as DanceListCommands)
          .revealDance('zz');
      await repos.dances.create(_dance(id: 'zz', title: 'Zz Elsewhere'));
      await tester.pumpAndSettle();
      expect(_listRow('zz'), findsNothing);

      await tester.enterText(search, '');
      await _pumpPastSearchDebounce(tester);
      expect(_listRow('d01').hitTestable(), findsOneWidget);
      expect(_listRow('zz').hitTestable(), findsNothing);
    });

    testWidgets('a reveal finds its row when a tag groups the list', (
      tester,
    ) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: 't1', name: 'Bouncy'));
      // Grouping puts the 40 tagged dances first, so the untagged dance that
      // sorts first by title is listed after all of them.
      for (var i = 1; i <= 40; i++) {
        final n = i.toString().padLeft(2, '0');
        await repos.dances.create(
          _dance(id: 't$n', title: 'Zz Tagged $n', tagIds: const ['t1']),
        );
      }
      await repos.dances.create(_dance(id: 'aa', title: 'Aa Untagged'));

      await _pumpShell(tester, repos, size: const Size(1400, 700));
      await tester.pumpAndSettle();
      // The list pane is too narrow for the Group by button; it is in ⋮.
      await tester.tap(find.byKey(const ValueKey('collection-more-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bouncy').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('group-header-tag')), findsOneWidget);
      expect(_listRow('aa').hitTestable(), findsNothing);

      (tester.state(find.byType(DanceListScreen)) as DanceListCommands)
          .revealDance('aa');
      await tester.pumpAndSettle();

      expect(_listRow('aa').hitTestable(), findsOneWidget);
    });

    testWidgets('a reveal whose dance is not listed within a few searches is '
        'dropped', (tester) async {
      final repos = openTestRepositories();
      for (var i = 1; i <= 40; i++) {
        final n = i.toString().padLeft(2, '0');
        await repos.dances.create(_dance(id: 'd$n', title: 'Aa Dance $n'));
      }

      await _pumpShell(tester, repos, size: const Size(1400, 700));
      await tester.pumpAndSettle();
      // A request for a dance that is not coming (deleted, say, before the
      // list ever held it).
      (tester.state(find.byType(DanceListScreen)) as DanceListCommands)
          .revealDance('zz');
      final search = find.byKey(const ValueKey('collection-search-field'));
      for (final text in ['Aa', 'Aa D', '']) {
        await tester.enterText(search, text);
        await _pumpPastSearchDebounce(tester);
      }

      // Much later the dance turns up (restored, say): the list stays put.
      await repos.dances.create(_dance(id: 'zz', title: 'Zz Much Later'));
      await tester.pumpAndSettle();
      expect(_listRow('d01').hitTestable(), findsOneWidget);
      expect(_listRow('zz').hitTestable(), findsNothing);
    });

    testWidgets('a pending reveal ends when the user taps a row or scrolls', (
      tester,
    ) async {
      final repos = openTestRepositories();
      for (var i = 1; i <= 40; i++) {
        final n = i.toString().padLeft(2, '0');
        await repos.dances.create(_dance(id: 'd$n', title: 'Aa Dance $n'));
      }

      await _pumpShell(tester, repos, size: const Size(1400, 700));
      await tester.pumpAndSettle();
      final list =
          tester.state(find.byType(DanceListScreen)) as DanceListCommands;

      // A tap on a row: the user has picked something else.
      list.revealDance('y1');
      await tester.tap(find.text('Aa Dance 02'));
      await tester.pumpAndSettle();
      await repos.dances.create(_dance(id: 'y1', title: 'Zz After A Tap'));
      await tester.pumpAndSettle();
      expect(_listRow('d01').hitTestable(), findsOneWidget);
      expect(_listRow('y1').hitTestable(), findsNothing);

      // A scroll: the user has taken the list over. Scrolled a little, not to
      // the end, so a reveal of the last row would have to move it.
      list.revealDance('y2');
      await tester.drag(
        // d03: a row clear of the New dance button over the list's foot.
        find.byKey(const ValueKey('slidable-d03')),
        const Offset(0, -120),
      );
      await tester.pumpAndSettle();
      final scrolledTo = tester.getTopLeft(_listRow('d05'));
      await repos.dances.create(_dance(id: 'y2', title: 'Zz After A Scroll'));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(_listRow('d05')), scrolledTo);
      expect(_listRow('y2').hitTestable(), findsNothing);
    });

    testWidgets('a reveal leaves a row already in full view where it is', (
      tester,
    ) async {
      final repos = openTestRepositories();
      for (var i = 1; i <= 40; i++) {
        final n = i.toString().padLeft(2, '0');
        await repos.dances.create(_dance(id: 'd$n', title: 'Aa Dance $n'));
      }

      await _pumpShell(tester, repos, size: const Size(1400, 700));
      await tester.pumpAndSettle();
      final before = tester.getTopLeft(_listRow('d03'));
      expect(_listRow('d03').hitTestable(), findsOneWidget);

      (tester.state(find.byType(DanceListScreen)) as DanceListCommands)
          .revealDance('d03');
      await tester.pumpAndSettle();

      expect(tester.getTopLeft(_listRow('d03')), before);
    });

    testWidgets('saving an edit keeps the edited dance selected', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Before Edit'));
      await repos.dances.create(_dance(id: 'd2', title: 'Another Dance'));

      await _pumpShell(tester, repos, size: const Size(1400, 900));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Before Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('edit-dance')));
      await tester.pumpAndSettle();
      expect(find.byType(DanceEditorScreen), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'After Edit',
      );
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      expect(find.byType(DanceEditorScreen), findsNothing);
      final detail = tester.widget<DanceDetailScreen>(
        find.byType(DanceDetailScreen),
      );
      expect(detail.danceId, 'd1');
      expect(find.text('Select a dance'), findsNothing);
    });

    testWidgets(
      'cancelling the new-dance editor leaves the previous selection unchanged',
      (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Existing Dance'));

        await _pumpShell(tester, repos, size: const Size(1400, 900));
        await tester.pumpAndSettle();

        // Select an existing dance first.
        await tester.tap(find.text('Existing Dance'));
        await tester.pumpAndSettle();
        expect(find.byType(DanceDetailScreen), findsOneWidget);

        // Open the new-dance editor.
        await tester.tap(find.byKey(const ValueKey('new-dance')));
        await tester.pumpAndSettle();
        expect(find.byType(DanceEditorScreen), findsOneWidget);

        // Cancel via real back navigation — goes through PopScope, matching
        // what a user can actually do.
        await tester.pageBack();
        await tester.pumpAndSettle();

        // Editor is gone; original selection is intact.
        expect(find.byType(DanceEditorScreen), findsNothing);
        expect(find.byType(DanceDetailScreen), findsOneWidget);
      },
    );
  });

  // ── import button + flow ─────────────────────────────────────────────────────

  group('import', () {
    testWidgets('Collection has no separate published collections action', (
      tester,
    ) async {
      final repos = openTestRepositories();

      await _pumpShell(tester, repos, size: const Size(1400, 900));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('published-collections')), findsNothing);
    });

    testWidgets('uses the requested Collection action icons', (tester) async {
      final repos = openTestRepositories();

      await _pumpShell(tester, repos, size: const Size(1400, 900));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<Icon>(
              find.descendant(
                of: find.byKey(const ValueKey('import-dances')),
                matching: find.byType(Icon),
              ),
            )
            .icon,
        Icons.file_download_outlined,
      );
      expect(
        tester
            .widget<Icon>(
              find.descendant(
                of: find.byKey(const ValueKey('collection-more-actions')),
                matching: find.byType(Icon),
              ),
            )
            .icon,
        Icons.more_vert,
      );
    });

    testWidgets(
      'keeps its toolbar glyphs when tags exist, without truncating title',
      (tester) async {
        final repos = openTestRepositories();
        expect(
          await repos.tags.upsert(Tag(id: 'category', name: 'Category')),
          'category',
        );
        await repos.dances.create(
          _dance(id: 'tagged', title: 'Tagged Dance', tagIds: ['category']),
        );

        await _pumpShell(tester, repos, size: const Size(1400, 900));
        await tester.pumpAndSettle();

        // Tags no longer collapse the bar into the ⋮ menu: Import stays an icon.
        expect(find.byKey(const ValueKey('import-dances')), findsOneWidget);
        final title = tester.renderObject<RenderParagraph>(
          find.text('Collection'),
        );
        expect(title.didExceedMaxLines, isFalse);
      },
    );

    testWidgets('published source selection shows the inline catalog and hands '
        'a verified collection to review', (tester) async {
      final repos = openTestRepositories();
      final archive = _archivePayload([
        _dance(id: 'published-dance', title: 'Published Dance'),
      ]);

      await _pumpShell(
        tester,
        repos,
        size: const Size(1400, 900),
        publishedCollectionService: _publishedCatalogService(archive),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('import-dances')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('inline-published-collection-catalog')),
        findsNothing,
      );

      await tester.tap(find.byKey(const ValueKey('import-source-select')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Published collections').last);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('inline-published-collection-catalog')),
        findsOneWidget,
      );

      await _selectGenericJsonSource(tester);
      expect(
        find.byKey(const ValueKey('inline-published-collection-catalog')),
        findsNothing,
      );

      await tester.tap(find.byKey(const ValueKey('import-source-select')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Published collections').last);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('inline-published-collection-catalog')),
        findsOneWidget,
      );
      expect(find.text('Sample published collection'), findsOneWidget);
      expect(find.byKey(const ValueKey('import-continue')), findsNothing);

      await tester.tap(find.text('Import collection'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('import-commit-button')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      final events = await repos.collectionImports.listAll();
      expect(events, hasLength(1));
      expect(events.single.collectionId, 'sample-1');
    });

    testWidgets(
      'button renders in the app bar, left of the more-actions menu',
      (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'A Dance'));

        await _pumpShell(tester, repos, size: const Size(1400, 900));
        await tester.pumpAndSettle();

        final importFinder = find.byKey(const ValueKey('import-dances'));
        final moreFinder = find.byKey(
          const ValueKey('collection-more-actions'),
        );
        expect(importFinder, findsOneWidget);
        expect(moreFinder, findsOneWidget);
        // Import sits to the LEFT of the ⋮ menu (which now holds Select dances)
        // in the same app bar row.
        expect(
          tester.getTopLeft(importFinder).dx,
          lessThan(tester.getTopLeft(moreFinder).dx),
        );
      },
    );

    testWidgets('button is available with an empty collection', (tester) async {
      final repos = openTestRepositories();

      await _pumpShell(tester, repos, size: const Size(1400, 900));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('import-dances')), findsOneWidget);
    });

    testWidgets('wide: tapping Import shows ImportReviewScreen in the detail '
        'pane (not a pushed route)', (tester) async {
      final repos = openTestRepositories();

      await _pumpShell(tester, repos, size: const Size(1400, 900));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('import-dances')));
      await tester.pumpAndSettle();

      // Import view is embedded: it appears WITH the list pane still visible
      // (a pushed route would cover the list) and shows the embedded close
      // affordance.
      expect(find.byType(ImportReviewScreen), findsOneWidget);
      expect(find.byType(DanceListScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('import-close')), findsOneWidget);
      expect(find.text('Select a dance'), findsNothing);
    });

    testWidgets('keeps embedded import mounted when resized narrow', (
      tester,
    ) async {
      final repos = openTestRepositories();

      await _pumpShell(tester, repos, size: const Size(1400, 900));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('import-dances')));
      await tester.pumpAndSettle();

      tester.view.physicalSize = const Size(800, 900);
      await tester.pumpAndSettle();

      expect(find.byType(ImportReviewScreen), findsOneWidget);
      expect(find.byType(DanceListScreen), findsNothing);
    });

    testWidgets('wide: selecting a dance exits import mode and shows detail', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Escape Dance'));

      await _pumpShell(tester, repos, size: const Size(1400, 3000));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('import-dances')));
      await tester.pumpAndSettle();
      expect(find.byType(ImportReviewScreen), findsOneWidget);

      await tester.tap(find.text('Escape Dance'));
      await tester.pumpAndSettle();

      // Import is gone; the selected dance's detail is shown instead.
      expect(find.byType(ImportReviewScreen), findsNothing);
      expect(find.byType(DanceDetailScreen), findsOneWidget);
    });

    // Every way to put something else in the pane from the list asks what the
    // import's own Close button asks, and closes it only on Discard.
    final waysOut =
        <String, (Future<void> Function(WidgetTester), Finder Function())>{
          'choosing a dance': (
            (tester) => tester.tap(_listRow('d1')),
            () => find.byType(DanceDetailScreen),
          ),
          'Custom fields': (
            (tester) => _chooseMoreAction(tester, 'manage-custom-fields'),
            () => find.byKey(const ValueKey('custom-fields-close')),
          ),
          'Recently deleted': (
            (tester) => _chooseMoreAction(tester, 'recently-deleted'),
            () => find.byKey(const ValueKey('recently-deleted-close')),
          ),
        };
    for (final MapEntry(key: name, value: (leave, destination))
        in waysOut.entries) {
      testWidgets('wide: $name asks before it replaces an open review', (
        tester,
      ) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Local Dance'));
        await _pumpOpenReview(tester, repos);

        await leave(tester);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('import-leave-dialog')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('discard-cancel')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('import-commit-button')),
          findsOneWidget,
        );
        expect(destination(), findsNothing);

        await leave(tester);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('discard-confirm')));
        await tester.pumpAndSettle();
        expect(find.byType(ImportReviewScreen), findsNothing);
        expect(destination(), findsOneWidget);
      });
    }

    testWidgets('wide: choosing an online result asks before it replaces an '
        'open review', (tester) async {
      final repos = openTestRepositories();
      await _pumpShell(
        tester,
        repos,
        size: const Size(1400, 900),
        importPicker: () async =>
            _archivePayload([_dance(id: 'x1', title: 'Incoming Dance')]),
        callersBoxOnline: _moneyMuskOnline(),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('advanced-panel')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('online-search-enable')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Money Musk');
      await _pumpPastSearchDebounce(tester);
      await _openReview(tester);

      final row = find.byKey(const ValueKey('online-result-10600'));
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('discard-cancel')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('import-commit-button')),
        findsOneWidget,
      );

      await tester.tap(row);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('discard-confirm')));
      await tester.pumpAndSettle();
      expect(find.byType(ImportReviewScreen), findsNothing);
      expect(find.byKey(const ValueKey('import-dance')), findsOneWidget);
    });

    /// Opens a review with a re-import of `d1` fetched and waiting under it.
    /// [beforeImport] runs while the re-import is still being fetched.
    Future<void> pumpReviewOverReimport(
      WidgetTester tester, {
      CallersBoxOnline? callersBoxOnline,
      Future<void> Function()? beforeImport,
    }) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Local Dance'));
      final slowFile = Completer<String?>();
      var picks = 0;
      final payload = _archivePayload([
        _dance(id: 'x1', title: 'Incoming Dance'),
      ]);
      await _pumpShell(
        tester,
        repos,
        size: const Size(1400, 900),
        importPicker: () =>
            picks++ == 0 ? slowFile.future : Future.value(payload),
        callersBoxOnline: callersBoxOnline,
      );
      await tester.pumpAndSettle();
      await tester.tap(_listRow('d1'));
      await tester.pumpAndSettle();
      await tapDanceOverflowAction(tester, 'reimport-dance');
      await tester.tap(find.byKey(const ValueKey('reimport-source-json')));
      await tester.pumpAndSettle();
      await beforeImport?.call();
      await _openReview(tester);

      slowFile.complete(payload);
      await tester.pumpAndSettle();
    }

    testWidgets('wide: a re-import that arrives while an import is open waits '
        'until it closes', (tester) async {
      await pumpReviewOverReimport(tester);
      expect(find.byKey(const ValueKey('import-leave-dialog')), findsNothing);
      expect(
        find.byKey(const ValueKey('import-commit-button')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('import-close')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('discard-confirm')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('reimport-preview-d1')), findsOneWidget);
    });

    testWidgets('wide: an online result chosen over a waiting re-import is the '
        'one shown', (tester) async {
      await pumpReviewOverReimport(
        tester,
        callersBoxOnline: _moneyMuskOnline(),
        beforeImport: () async {
          await tester.tap(find.byKey(const ValueKey('advanced-panel')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('online-search-enable')));
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField).first, 'Money Musk');
          await _pumpPastSearchDebounce(tester);
        },
      );

      final row = find.byKey(const ValueKey('online-result-10600'));
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('discard-confirm')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('reimport-preview-d1')), findsNothing);
      expect(
        find.byKey(const ValueKey('online-preview-10600')),
        findsOneWidget,
      );
    });

    testWidgets('wide: pressing Import again keeps the waiting re-import', (
      tester,
    ) async {
      await pumpReviewOverReimport(tester);

      await tester.tap(find.byKey(const ValueKey('import-dances')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('import-close')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('discard-confirm')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('reimport-preview-d1')), findsOneWidget);
    });

    testWidgets('wide: a new dance saved before anything is planned leaves '
        'the import open too', (tester) async {
      final repos = openTestRepositories();
      await _pumpShell(tester, repos, size: const Size(1400, 900));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('import-dances')));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('collection-empty-new-dance')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Saved Meanwhile',
      );
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      expect(find.byType(ImportReviewScreen), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('import-close')));
      await tester.pumpAndSettle();
      expect(find.byType(DanceDetailScreen), findsOneWidget);
    });

    testWidgets('wide: a dance chosen while an import is committing does not '
        'take its result away', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Local Dance'));
      await _pumpOpenReview(tester, repos);

      // Both taps land before a frame, so the import has started and not ended.
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.tap(_listRow('d1'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('import-leave-dialog')), findsNothing);
      // The result dialog would show even over a pane that had moved on.
      expect(find.byKey(const ValueKey('import-done-button')), findsOneWidget);
      expect(find.byType(ImportReviewScreen), findsOneWidget);
    });

    testWidgets('wide: a new dance saved over an open review leaves it open, '
        'and closing it shows the dance', (tester) async {
      final repos = openTestRepositories();
      await _pumpOpenReview(tester, repos);

      await tester.tap(
        find.byKey(const ValueKey('collection-empty-new-dance')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Saved Meanwhile',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('import-leave-dialog')), findsNothing);
      expect(
        find.byKey(const ValueKey('import-commit-button')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('import-close')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('discard-confirm')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(DanceDetailScreen),
          matching: find.text('Saved Meanwhile'),
        ),
        findsWidgets,
      );
    });

    testWidgets('wide: the close button returns to the empty detail state', (
      tester,
    ) async {
      final repos = openTestRepositories();

      await _pumpShell(tester, repos, size: const Size(1400, 900));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('import-dances')));
      await tester.pumpAndSettle();
      expect(find.byType(ImportReviewScreen), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('import-close')));
      await tester.pumpAndSettle();

      expect(find.byType(ImportReviewScreen), findsNothing);
      expect(find.text('Select a dance'), findsOneWidget);
    });

    testWidgets('narrow: tapping Import pushes the ImportReviewScreen route', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Narrow Dance'));

      await _pumpShell(tester, repos, size: const Size(600, 900));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('import-dances')));
      await tester.pumpAndSettle();

      // A full-screen route is pushed: the import screen is shown, the list is
      // covered (offstage), and there is no embedded close button (default back
      // arrow instead).
      expect(find.byType(ImportReviewScreen), findsOneWidget);
      expect(find.byType(DanceListScreen), findsNothing);
      expect(find.byKey(const ValueKey('import-close')), findsNothing);
    });

    testWidgets('wide: an end-to-end import commits and the dance appears in '
        'the list', (tester) async {
      final repos = openTestRepositories();
      // Injected picker returns a one-dance archive; no real file dialog.
      await _pumpShell(
        tester,
        repos,
        size: const Size(1400, 1600),
        importPicker: () async =>
            _archivePayload([_dance(id: 'imp1', title: 'Imported Reel')]),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('import-dances')));
      await tester.pumpAndSettle();

      // The screen now opens on The Caller's Box (#823 changed the default from
      // the generic-JSON source), so a Compendium archive has to be routed to
      // its own source explicitly.
      await _selectGenericJsonSource(tester);

      await tester.tap(find.byKey(const ValueKey('import-choose-file')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('import-continue')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      // Dismiss the result dialog (Done) — embedded, this closes import mode.
      await tester.tap(find.byKey(const ValueKey('import-done-button')));
      await tester.pumpAndSettle();

      // Import view closed and the committed dance now shows in the live list
      // (the Collection stream drove the reload).
      expect(find.byType(ImportReviewScreen), findsNothing);
      expect(find.text('Imported Reel'), findsOneWidget);

      final all = await repos.dances.listAll();
      expect(all.map((d) => d.title), contains('Imported Reel'));
    });

    testWidgets('wide: a multi-dance import shows the report and does NOT '
        'auto-open a dance', (tester) async {
      final repos = openTestRepositories();
      // A two-dance archive: the batch/URL import path must keep its result
      // summary + Done and never auto-open one of the dances (auto-open is
      // reserved for the single-dance online-search import).
      await _pumpShell(
        tester,
        repos,
        size: const Size(1400, 1600),
        importPicker: () async => _archivePayload([
          _dance(id: 'imp1', title: 'Imported Reel'),
          _dance(id: 'imp2', title: 'Imported Jig'),
        ]),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('import-dances')));
      await tester.pumpAndSettle();
      await _selectGenericJsonSource(tester);
      await tester.tap(find.byKey(const ValueKey('import-choose-file')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('import-continue')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      // The result summary is shown with its Done affordance (not an auto-open).
      expect(find.byKey(const ValueKey('import-done-button')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('import-done-button')));
      await tester.pumpAndSettle();

      // Import view closed and NO dance was auto-opened in the detail pane;
      // both imported dances land in the collection and show in the live list.
      expect(find.byType(ImportReviewScreen), findsNothing);
      expect(find.byType(DanceDetailScreen), findsNothing);
      final all = await repos.dances.listAll();
      expect(
        all.map((d) => d.title),
        containsAll(<String>['Imported Reel', 'Imported Jig']),
      );
    });
  });

  // 2026-10 behaviour audit, INTAKE-5: the split view's import snackbar offers
  // Undo, which also clears the detail pane it landed the dance in.
  testWidgets('wide: Undo on the online import snackbar removes the dance and '
      'clears the pane', (tester) async {
    final repos = openTestRepositories();
    final callers = CallersBoxOnline(
      searchFetcher: (_) async => '''
        <html><body>
        <p>Of 1 dances in the database, your query matches 1.</p>
        <table><tr>
          <td>&#x24bb;</td><td></td><td></td>
          <td><a href='dance.php?id=10600' target='_blank'>Money Musk</a></td>
          <td>Traditional</td><td>Triple Minor - Proper</td>
        </tr></table>
        </body></html>
      ''',
      jsonFetcher: (_) async => '''
        {
          "ID":"10600","Name":"Money Musk","Authors":["Traditional"],
          "InterpretedBy":[],"Permission":"full",
          "FormationBase":"Triple Minor - Proper","FormationDetail":"",
          "Progression":"Single","PhraseStructure":"","CallingNotes":[],
          "OtherNames":[],"Music":[],"Tunes":[],"Appearances":[],
          "phrases":[{"name":"A1","figures":["Actives balance and swing"]}]
        }
      ''',
    );
    await _pumpShell(
      tester,
      repos,
      size: const Size(1400, 900),
      callersBoxOnline: callers,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('advanced-panel')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('online-search-enable')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Money Musk');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    final row = find.byKey(const ValueKey('online-result-10600'));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('import-dance')));
    await tester.pumpAndSettle();

    expect(await repos.dances.listAll(), hasLength(1));
    expect(find.byType(DanceDetailScreen), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('online-import-undo')));
    await tester.pumpAndSettle();

    expect(await repos.dances.listAll(), isEmpty);
    expect(find.byType(DanceDetailScreen), findsNothing);
  });

  // FIX-A (screenshot review, 2026-12-21): turning online search off took the
  // online results away but left the preview of one in the detail pane.
  testWidgets('wide: following a tag out of online search clears the online '
      'preview', (tester) async {
    // Tag manager ▸ Show dances leaves online search too (FIX-A review).
    final repos = openTestRepositories();
    final filter = CollectionFilterController();
    addTearDown(filter.dispose);
    await _pumpShell(
      tester,
      repos,
      size: const Size(1400, 900),
      callersBoxOnline: _moneyMuskOnline(),
      filter: filter,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('advanced-panel')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('online-search-enable')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Money Musk');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    final row = find.byKey(const ValueKey('online-result-10600'));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('import-dance')), findsOneWidget);

    filter.filterByTag('t1');
    await tester.pumpAndSettle();

    expect(row, findsNothing);
    expect(find.byKey(const ValueKey('import-dance')), findsNothing);
  });

  testWidgets('a preview kept across a narrow window does not come back '
      'after online search is turned off there', (tester) async {
    final repos = openTestRepositories();
    await _pumpShell(
      tester,
      repos,
      size: const Size(1400, 900),
      callersBoxOnline: _moneyMuskOnline(),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('advanced-panel')));
    await tester.pumpAndSettle();
    final toggle = find.byKey(const ValueKey('online-search-enable'));
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Money Musk');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    final row = find.byKey(const ValueKey('online-result-10600'));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('import-dance')), findsOneWidget);

    tester.view.physicalSize = const Size(500, 900);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('import-dance')), findsNothing);
    if (toggle.evaluate().isEmpty) {
      await tester.tap(find.byKey(const ValueKey('advanced-panel')));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    tester.view.physicalSize = const Size(1400, 900);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('import-dance')), findsNothing);
  });

  testWidgets('wide: turning online search off clears the online preview', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpShell(
      tester,
      repos,
      size: const Size(1400, 900),
      callersBoxOnline: _moneyMuskOnline(),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('advanced-panel')));
    await tester.pumpAndSettle();
    final toggle = find.byKey(const ValueKey('online-search-enable'));
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Money Musk');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    final row = find.byKey(const ValueKey('online-result-10600'));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('import-dance')), findsOneWidget);

    if (toggle.evaluate().isEmpty) {
      await tester.tap(find.byKey(const ValueKey('advanced-panel')));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(row, findsNothing);
    expect(find.byKey(const ValueKey('import-dance')), findsNothing);
    // Only the search field still says Money Musk: the pane does not.
    expect(
      find
          .textContaining('Money Musk')
          .evaluate()
          .where(
            (e) => e.findAncestorWidgetOfExactType<DanceListScreen>() == null,
          ),
      isEmpty,
    );
  });

  group('rotation across the split-pane breakpoint (issue #895)', () {
    /// Same hazard as `programs_shell_test.dart`'s rotation group: the narrow
    /// branch builds a bare `DanceListScreen` (`collection_shell.dart:362`)
    /// while the wide branch nests one in `Row > SizedBox > ScaffoldMessenger`
    /// (`:381`) — different tree positions, so before the fix Flutter
    /// discards the old Element/State on a breakpoint crossing rather than
    /// reusing it, silently losing an in-list sort choice (and, more broadly,
    /// search text / facets / scroll — only sort is asserted here since only
    /// sort is in scope for #895).
    testWidgets(
      'an in-list sort choice survives crossing the breakpoint from wide to '
      'narrow',
      (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Zesty Reel'));
        await repos.dances.create(_dance(id: 'd2', title: 'Autumn Waltz'));

        await _pumpShell(tester, repos, size: const Size(1400, 900));
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.sort));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Author').last);
        await tester.pumpAndSettle();
        expect(
          tester.widget<PopupMenuButton<Object>>(_sortMenu).initialValue,
          CollectionSort.author,
        );

        tester.view.physicalSize = const Size(600, 1200);
        await tester.pumpAndSettle();

        expect(
          tester.widget<PopupMenuButton<Object>>(_sortMenu).initialValue,
          CollectionSort.author,
          reason:
              'Crossing the breakpoint must reparent the existing '
              'DanceListScreen State, not rebuild it from scratch — losing '
              'the in-list sort choice is exactly the "rotation resets the '
              'list" defect this guard exists to catch.',
        );
      },
    );

    testWidgets(
      'an in-list sort choice survives crossing the breakpoint from narrow '
      'to wide',
      (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Zesty Reel'));
        await repos.dances.create(_dance(id: 'd2', title: 'Autumn Waltz'));

        await _pumpShell(tester, repos, size: const Size(600, 1200));
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.sort));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Recently added').last);
        await tester.pumpAndSettle();
        expect(
          tester.widget<PopupMenuButton<Object>>(_sortMenu).initialValue,
          CollectionSort.recentlyAdded,
        );

        tester.view.physicalSize = const Size(1400, 900);
        await tester.pumpAndSettle();

        expect(
          tester.widget<PopupMenuButton<Object>>(_sortMenu).initialValue,
          CollectionSort.recentlyAdded,
          reason:
              'Same hazard in the other direction: narrow -> wide also '
              'swaps tree position (`collection_shell.dart:362` vs `:381`) '
              'and must reparent rather than rebuild.',
        );
      },
    );
  });

  // #3122 P7 (2): a dance saved while the search or filters leave it out says
  // so in the list, until the dance shows again or another is chosen. A
  // persistent line, not a snackbar, which times out (orchestrator's call).
  group('Not in these results', () {
    const notice = ValueKey('collection-saved-not-in-results');

    Future<Finder> searchFor(WidgetTester tester, String text) async {
      final search = find.byKey(const ValueKey('collection-search-field'));
      await tester.enterText(search, text);
      await _pumpPastSearchDebounce(tester);
      return search;
    }

    Future<void> saveNewDance(WidgetTester tester, String title) async {
      await tester.tap(find.byKey(const ValueKey('new-dance')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('title-field')), title);
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
    }

    testWidgets('a new dance the search leaves out is named in the list until '
        'it shows again', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Aa Dance 1'));
      await repos.dances.create(_dance(id: 'd2', title: 'Aa Dance 2'));
      await _pumpShell(tester, repos, size: const Size(1400, 700));
      await tester.pumpAndSettle();
      await searchFor(tester, 'Dance 1');
      expect(find.byKey(notice), findsNothing);

      await saveNewDance(tester, 'Zz Unrelated');
      expect(find.byKey(notice), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(notice),
          matching: find.textContaining('Zz Unrelated'),
        ),
        findsOneWidget,
      );

      await searchFor(tester, '');
      expect(find.byKey(notice), findsNothing);
    });

    testWidgets('staying in an open import keeps the notice', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Aa Dance 1'));
      await _pumpOpenReview(tester, repos);
      await searchFor(tester, 'Dance 1');
      await saveNewDance(tester, 'Zz Unrelated');
      expect(find.byKey(notice), findsOneWidget);

      await tester.tap(_listRow('d1'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('discard-cancel')));
      await tester.pumpAndSettle();
      expect(find.byKey(notice), findsOneWidget);

      await tester.tap(_listRow('d1'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('discard-confirm')));
      await tester.pumpAndSettle();
      expect(find.byKey(notice), findsNothing);
    });

    // Maintainer, 2026-12-19: when the list is scrolled, the notice can sit
    // above the rows in view. A screen reader is told; nothing visible
    // changes, and the list does not scroll to it.
    testWidgets('a screen reader is told once, even when the list is scrolled '
        'past the notice', (tester) async {
      final repos = openTestRepositories();
      for (var i = 0; i < 40; i++) {
        final n = '$i'.padLeft(2, '0');
        await repos.dances.create(_dance(id: 'd$n', title: 'Aa Dance $n'));
      }
      await _pumpShell(tester, repos, size: const Size(1400, 700));
      await tester.pumpAndSettle();
      await searchFor(tester, 'Dance');
      final list = find.descendant(
        of: find.byType(DanceListScreen),
        matching: find.byType(CustomScrollView),
      );
      await tester.drag(list.first, const Offset(0, -1500));
      await tester.pumpAndSettle();
      double offset() => tester
          .state<ScrollableState>(
            find.descendant(of: list.first, matching: find.byType(Scrollable)),
          )
          .position
          .pixels;
      final scrolled = offset();
      expect(scrolled, greaterThan(0));
      tester.takeAnnouncements();

      await saveNewDance(tester, 'Zz Unrelated');

      const message =
          'Not in these results: Zz Unrelated. '
          'Your search or filters leave it out.';
      expect(
        tester.takeAnnouncements().where((a) => a.message == message),
        hasLength(1),
      );
      // Nothing visible moved: the notice is there, above the rows in view,
      // and the list was not scrolled back to it.
      expect(find.byKey(notice, skipOffstage: false), findsOneWidget);
      expect(find.byKey(notice), findsNothing);
      expect(offset(), scrolled);
      expect(_listRow('d00'), findsNothing);
    });

    List<String> notices(WidgetTester tester) => [
      for (final a in tester.takeAnnouncements())
        if (a.message.startsWith('Not in these results')) a.message,
    ];

    String told(String title) =>
        'Not in these results: $title. Your search or filters leave it out.';

    testWidgets('a rename of a dance already left out is told with its new '
        'title, and a rename back into the results is not told', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Aa Dance 1'));
      await repos.dances.create(_dance(id: 'd2', title: 'Aa Dance 2'));
      await _pumpShell(tester, repos, size: const Size(1400, 700));
      await tester.pumpAndSettle();
      await searchFor(tester, 'Dance');
      await tester.tap(_listRow('d1'));
      await tester.pumpAndSettle();
      tester.takeAnnouncements();

      Future<void> rename(String title) async {
        await tester.tap(find.byKey(const ValueKey('edit-dance')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('title-field')),
          title,
        );
        await tester.tap(find.byKey(const ValueKey('save-dance')));
        await tester.pumpAndSettle();
      }

      await rename('Zz One');
      expect(notices(tester), [told('Zz One')]);
      await rename('Zz Two');
      expect(notices(tester), [told('Zz Two')]);
      await rename('Aa Dance back');
      expect(notices(tester), isEmpty);
      expect(find.byKey(notice), findsNothing);
    });

    testWidgets('on a phone it is told on coming back to the list, not under '
        'the page above it', (tester) async {
      final semantics = tester.ensureSemantics();
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Aa Dance 1'));
      await _pumpShell(tester, repos, size: const Size(400, 800));
      await tester.pumpAndSettle();
      await searchFor(tester, 'Dance 1');
      tester.takeAnnouncements();

      await saveNewDance(tester, 'Zz Unrelated');
      expect(find.byType(DanceDetailScreen), findsOneWidget);
      expect(notices(tester), isEmpty);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(notices(tester), [told('Zz Unrelated')]);
      // Told by the announcement only: a live region as well would say it
      // twice where it is in view.
      final node = tester.getSemantics(
        find.descendant(
          of: find.byKey(notice),
          matching: find.textContaining('Not in these results'),
        ),
      );
      var live = false;
      for (SemanticsNode? n = node; n != null; n = n.parent) {
        // ignore: deprecated_member_use
        if (n.hasFlag(SemanticsFlag.isLiveRegion)) live = true;
      }
      expect(live, isFalse);
      semantics.dispose();
    });

    testWidgets('a new dance the search lists gets no notice', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Aa Dance 1'));
      await _pumpShell(tester, repos, size: const Size(1400, 700));
      await tester.pumpAndSettle();
      await searchFor(tester, 'Dance');
      await saveNewDance(tester, 'Bb Dance');
      expect(find.byKey(notice), findsNothing);
    });

    testWidgets('choosing another dance takes the notice away', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Aa Dance 1'));
      await _pumpShell(tester, repos, size: const Size(1400, 700));
      await tester.pumpAndSettle();
      await searchFor(tester, 'Dance 1');
      await saveNewDance(tester, 'Zz Unrelated');
      expect(find.byKey(notice), findsOneWidget);

      await tester.tap(_listRow('d1'));
      await tester.pumpAndSettle();
      expect(find.byKey(notice), findsNothing);
    });

    testWidgets(
      'an edit that takes the open dance out of the results says so',
      (tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance(id: 'd1', title: 'Aa Dance 1'));
        await repos.dances.create(_dance(id: 'd2', title: 'Aa Dance 2'));
        await _pumpShell(tester, repos, size: const Size(1400, 700));
        await tester.pumpAndSettle();
        await searchFor(tester, 'Dance');
        await tester.tap(_listRow('d1'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('edit-dance')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('title-field')),
          'Zz Renamed',
        );
        await tester.tap(find.byKey(const ValueKey('save-dance')));
        await tester.pumpAndSettle();

        expect(_listRow('d1'), findsNothing);
        expect(
          find.descendant(
            of: find.byKey(notice),
            matching: find.textContaining('Zz Renamed'),
          ),
          findsOneWidget,
        );
      },
    );

    // FIX-A (screenshot review, 2026-12-21): the search after the save can
    // finish after the editor closes. The list it reveals into is then the
    // one from before the save, which still holds the dance, so the notice
    // must wait for a search that has seen the save.
    for (final size in const [Size(1400, 700), Size(400, 800)]) {
      testWidgets('an edit that takes the open dance out says so when the '
          'search after the save is slow (${size.width.toInt()} wide)', (
        tester,
      ) async {
        final db = openWidgetTestDatabase();
        final dances = _HeldSearchDances(db);
        final repos = CompendiumRepositories(
          db,
          shippedTaxonomies.anyForm,
          taxonomyForForm: shippedTaxonomies.forForm,
          dances: dances,
        );
        await repos.dances.create(_dance(id: 'd1', title: 'Aa Dance 1'));
        await repos.dances.create(_dance(id: 'd2', title: 'Aa Dance 2'));
        await _pumpShell(tester, repos, size: size);
        await tester.pumpAndSettle();
        await searchFor(tester, 'Dance');
        await tester.tap(_listRow('d1'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('edit-dance')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('title-field')),
          'Zz Renamed',
        );
        dances.hold();
        await tester.tap(find.byKey(const ValueKey('save-dance')));
        // Not pumpAndSettle: the held search's progress bar never settles.
        await _pumpWhileEditorOpen(tester);
        if (size.width < 600) {
          await tester.pageBack();
          await _pumpFrames(tester);
        }
        expect(dances.held, isNonZero);
        expect(find.byType(DanceEditorScreen), findsNothing);
        dances.release();
        await tester.pumpAndSettle();

        expect(_listRow('d1'), findsNothing);
        expect(
          find.descendant(
            of: find.byKey(notice),
            matching: find.textContaining('Zz Renamed'),
          ),
          findsOneWidget,
        );
      });
    }

    testWidgets('an edit that moves the dance down the list is scrolled to '
        'once a slow search lists it', (tester) async {
      final db = openWidgetTestDatabase();
      final dances = _HeldSearchDances(db);
      final repos = CompendiumRepositories(
        db,
        shippedTaxonomies.anyForm,
        taxonomyForForm: shippedTaxonomies.forForm,
        dances: dances,
      );
      for (var i = 0; i < 40; i++) {
        final n = '$i'.padLeft(2, '0');
        await repos.dances.create(_dance(id: 'd$n', title: 'Aa Dance $n'));
      }
      await _pumpShell(tester, repos, size: const Size(1400, 700));
      await tester.pumpAndSettle();
      await searchFor(tester, 'Dance');
      await tester.tap(_listRow('d00'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('edit-dance')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Zz Dance moved',
      );
      dances.hold();
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await _pumpWhileEditorOpen(tester);
      expect(dances.held, isNonZero);
      dances.release();
      await tester.pumpAndSettle();

      // Still listed, now last: in view, with no notice.
      expect(_listRow('d00'), findsOneWidget);
      expect(find.byKey(notice), findsNothing);
    });

    testWidgets('a scroll by the user before a slow search lands is not '
        'undone by it', (tester) async {
      final db = openWidgetTestDatabase();
      final dances = _HeldSearchDances(db);
      final repos = CompendiumRepositories(
        db,
        shippedTaxonomies.anyForm,
        taxonomyForForm: shippedTaxonomies.forForm,
        dances: dances,
      );
      for (var i = 0; i < 40; i++) {
        final n = '$i'.padLeft(2, '0');
        await repos.dances.create(_dance(id: 'd$n', title: 'Aa Dance $n'));
      }
      await _pumpShell(tester, repos, size: const Size(1400, 700));
      await tester.pumpAndSettle();
      await searchFor(tester, 'Dance');
      await tester.tap(_listRow('d00'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('edit-dance')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Zz Dance moved',
      );
      dances.hold();
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await _pumpWhileEditorOpen(tester);
      final list = find.descendant(
        of: find.byType(DanceListScreen),
        matching: find.byType(CustomScrollView),
      );
      await tester.drag(list.first, const Offset(0, -300));
      await _pumpFrames(tester);
      double offset() => tester
          .state<ScrollableState>(
            find.descendant(of: list.first, matching: find.byType(Scrollable)),
          )
          .position
          .pixels;
      final scrolled = offset();
      expect(scrolled, greaterThan(0));
      dances.release();
      await tester.pumpAndSettle();

      expect(offset(), scrolled);
      expect(_listRow('d00'), findsNothing);
    });

    testWidgets('choosing another dance before a slow search lands takes '
        'away the notice it would have shown', (tester) async {
      final db = openWidgetTestDatabase();
      final dances = _HeldSearchDances(db);
      final repos = CompendiumRepositories(
        db,
        shippedTaxonomies.anyForm,
        taxonomyForForm: shippedTaxonomies.forForm,
        dances: dances,
      );
      await repos.dances.create(_dance(id: 'd1', title: 'Aa Dance 1'));
      await repos.dances.create(_dance(id: 'd2', title: 'Aa Dance 2'));
      await _pumpShell(tester, repos, size: const Size(1400, 700));
      await tester.pumpAndSettle();
      await searchFor(tester, 'Dance');
      await tester.tap(_listRow('d1'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('edit-dance')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Zz Renamed',
      );
      dances.hold();
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await _pumpWhileEditorOpen(tester);
      // The list still shows the search from before the save.
      await tester.tap(_listRow('d2'));
      await _pumpFrames(tester);
      dances.release();
      await tester.pumpAndSettle();

      expect(_listRow('d1'), findsNothing);
      expect(find.byKey(notice), findsNothing);
    });

    testWidgets('choosing another dance while the save is still being read '
        'back takes away the notice too', (tester) async {
      final db = openWidgetTestDatabase();
      final dances = _HeldSearchDances(db);
      final repos = CompendiumRepositories(
        db,
        shippedTaxonomies.anyForm,
        taxonomyForForm: shippedTaxonomies.forForm,
        dances: dances,
      );
      await repos.dances.create(_dance(id: 'd1', title: 'Aa Dance 1'));
      await repos.dances.create(_dance(id: 'd2', title: 'Aa Dance 2'));
      await _pumpShell(tester, repos, size: const Size(1400, 700));
      await tester.pumpAndSettle();
      await searchFor(tester, 'Dance');
      await tester.tap(_listRow('d1'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('edit-dance')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Zz Renamed',
      );
      dances.hold();
      // Reads from now on wait, the list's read-back of the save among them.
      dances.holdReads();
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await _pumpWhileEditorOpen(tester);
      await tester.tap(_listRow('d2'));
      await _pumpFrames(tester);
      dances.releaseReads();
      await _pumpFrames(tester);
      dances.release();
      await tester.pumpAndSettle();

      expect(_listRow('d1'), findsNothing);
      expect(find.byKey(notice), findsNothing);
    });

    testWidgets('an edit that keeps the dance listed after a slow search '
        'gets no notice', (tester) async {
      final db = openWidgetTestDatabase();
      final dances = _HeldSearchDances(db);
      final repos = CompendiumRepositories(
        db,
        shippedTaxonomies.anyForm,
        taxonomyForForm: shippedTaxonomies.forForm,
        dances: dances,
      );
      await repos.dances.create(_dance(id: 'd1', title: 'Aa Dance 1'));
      await _pumpShell(tester, repos, size: const Size(1400, 700));
      await tester.pumpAndSettle();
      await searchFor(tester, 'Dance');
      await tester.tap(_listRow('d1'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('edit-dance')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Aa Dance renamed',
      );
      dances.hold();
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await _pumpWhileEditorOpen(tester);
      expect(dances.held, isNonZero);
      dances.release();
      await tester.pumpAndSettle();
      expect(_listRow('d1'), findsOneWidget);
      expect(find.byKey(notice), findsNothing);
    });

    testWidgets('a duplicate opened on a phone still says when an edit takes '
        'it out', (tester) async {
      // Duplicate replaces the dance's page with the copy's, which must keep
      // telling the list what it saved.
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Aa Dance 1'));
      await _pumpShell(tester, repos, size: const Size(400, 800));
      await tester.pumpAndSettle();
      await searchFor(tester, 'Dance 1');
      await tester.tap(_listRow('d1'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('dance-actions-overflow')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('duplicate-dance')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('edit-dance')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Zz Copy',
      );
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(notice),
          matching: find.textContaining('Zz Copy'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('on a phone the notice is there on coming back to the list', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance(id: 'd1', title: 'Aa Dance 1'));
      await _pumpShell(tester, repos, size: const Size(400, 800));
      await tester.pumpAndSettle();
      await searchFor(tester, 'Dance 1');
      await saveNewDance(tester, 'Zz Unrelated');
      // The new dance's page is on top; back to the list.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byKey(notice), findsOneWidget);
    });
  });
}

/// The collection list's Sort menu (its items are typed `Object` since the
/// picker's Suggested entry, #2343, so other menus share the widget type).
final Finder _sortMenu = find.descendant(
  of: find.byType(CollectionSortMenuButton),
  matching: find.byType(PopupMenuButton<Object>),
);

/// Pumps fake-clock frames until the dance editor has closed, or fails.
Future<void> _pumpWhileEditorOpen(WidgetTester tester) async {
  for (var i = 0; i < 50; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (find.byType(DanceEditorScreen).evaluate().isEmpty) {
      return _pumpFrames(tester);
    }
  }
  fail('the dance editor did not close');
}

/// Lets a route transition finish on the fake clock without settling.
Future<void> _pumpFrames(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// A [DanceRepository] whose searches, once [hold] is called, wait until
/// [release], so a test can finish a save before the search after it.
class _HeldSearchDances extends DanceRepository {
  _HeldSearchDances(CompendiumDatabase db)
    : super(
        db,
        shippedTaxonomies.anyForm,
        taxonomyForForm: shippedTaxonomies.forForm,
      );

  Completer<void>? _gate;
  Completer<void>? _readGate;

  /// Searches that waited on the gate since the last [hold].
  int held = 0;

  /// Holds each [getById] until [releaseReads], like [hold] for searches.
  void holdReads() => _readGate = Completer<void>();

  void releaseReads() {
    final gate = _readGate;
    _readGate = null;
    gate?.complete();
  }

  @override
  Future<Dance?> getById(
    String id, {
    bool includeDeleted = false,
    bool includeDeletedAuthors = false,
  }) async {
    if (_readGate case final gate?) await gate.future;
    return super.getById(
      id,
      includeDeleted: includeDeleted,
      includeDeletedAuthors: includeDeletedAuthors,
    );
  }

  void hold() {
    _gate = Completer<void>();
    held = 0;
  }

  void release() {
    final gate = _gate;
    _gate = null;
    gate?.complete();
  }

  @override
  Future<List<String>> search(
    DanceFilter filter, {
    SearchSort sort = SearchSort.title,
    SortDirection? direction,
    Dialect? dialect,
    SearchEnrichment? enrichment,
    bool ignoreLeadingArticles = false,
    String? callerFilter,
    bool performedOnly = false,
    bool requireEventDate = false,
    CallingHistoryTracking tracking = CallingHistoryTracking.defaults,
    String? currentProgramId,
  }) async {
    if (_gate case final gate?) {
      held++;
      await gate.future;
    }
    return super.search(
      filter,
      sort: sort,
      direction: direction,
      dialect: dialect,
      enrichment: enrichment,
      ignoreLeadingArticles: ignoreLeadingArticles,
      callerFilter: callerFilter,
      performedOnly: performedOnly,
      requireEventDate: requireEventDate,
      tracking: tracking,
      currentProgramId: currentProgramId,
    );
  }
}

/// A Caller's Box service whose search finds Money Musk (id 10600) and whose
/// record fetch returns it, so no test reaches the network.
CallersBoxOnline _moneyMuskOnline() => CallersBoxOnline(
  searchFetcher: (_) async => '''
    <html><body>
    <p>Of 1 dances in the database, your query matches 1.</p>
    <table><tr>
      <td>&#x24bb;</td><td></td><td></td>
      <td><a href='dance.php?id=10600' target='_blank'>Money Musk</a></td>
      <td>Traditional</td><td>Triple Minor - Proper</td>
    </tr></table>
    </body></html>
  ''',
  jsonFetcher: (_) async => '''
    {
      "ID":"10600","Name":"Money Musk","Authors":["Traditional"],
      "InterpretedBy":[],"Permission":"full",
      "FormationBase":"Triple Minor - Proper","FormationDetail":"",
      "Progression":"Single","PhraseStructure":"","CallingNotes":[],
      "OtherNames":[],"Music":[],"Tunes":[],"Appearances":[],
      "phrases":[{"name":"A1","figures":["Actives balance and swing"]}]
    }
  ''',
);
