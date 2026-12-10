import 'dart:async';

import 'package:compendium_app/src/data/callersbox_online.dart';
import 'package:compendium_app/src/data/contradb_online.dart';
import 'package:compendium_app/src/data/contradb_program_search.dart';
import 'package:compendium_app/src/data/display_defaults.dart';
import 'package:compendium_app/src/data/import_io.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/contradb_program_import_screen.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/program_template_seed.dart';
import '../support/test_repositories.dart';
import '../support/l10n_harness.dart';

/// A minimal, but real-shaped, ContraDB program page: two linked dances with a
/// note between them.
const String _programHtml = '''
<html><body>
<div class="programs-show-content"><div class="container"><h1>Barn Dance</h1></div></div>
<div id="activity-1" class="activity-breakdown">
  <h2 class="activity-breakdown-dance-title"><a href="/dances/185">Courageous Soul</a></h2>
</div>
<div id="activity-2" class="activity-breakdown">
  <h2 class="activity-breakdown-text"><div class='contra-markdown-block'><p>Waltz</p></div></h2>
</div>
<div id="activity-3" class="activity-breakdown">
  <h2 class="activity-breakdown-dance-title"><a href="/dances/173">Boys From Urbana</a></h2>
</div>
</body></html>
''';

/// A minimal ContraDB dance page the `ContraDbHtmlAdapter` can parse. The title
/// is derived from the id so each imported dance is distinct.
String _danceHtml(String id) =>
    '<html><body>'
    '<h1 class="dance-show-title">ContraDB Dance $id</h1>'
    '<p class="dance-show-formation">formation: improper</p>'
    '<table class="contra-table-nonfluid">'
    '<tr><td>A1</td><td class="dance-show-beats">16</td>'
    '<td><div class="show-figure">neighbors balance &amp; swing</div></td></tr>'
    '</table>'
    '</body></html>';

Future<void> _pump(
  WidgetTester tester,
  CompendiumRepositories repos, {
  required Future<String> Function(String) programFetcher,
  required ContraDbOnline contraDb,
  CallersBoxOnline? callersBox,
  ContraDbProgramSearch? programSearch,
  String? initialUrl,
}) async {
  await tester.binding.setSurfaceSize(const Size(600, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) =>
          RepositoriesScope(repositories: repos, child: child!),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).push<String>(
                MaterialPageRoute<String>(
                  builder: (_) => ContraDbProgramImportScreen(
                    programFetcher: programFetcher,
                    contraDbOnline: contraDb,
                    callersBoxOnline: callersBox,
                    programSearch: programSearch,
                    initialUrl: initialUrl,
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('fetches, previews, and imports a ContraDB program in order, '
      'taking nothing from the Default template (#2337)', (tester) async {
    final repos = openTestRepositories();
    await seedDefaultProgramTemplate(repos);
    // ContraDB per-dance scrape is seam-backed: return a page keyed on the id.
    final contraDb = ContraDbOnline(
      htmlFetcher: (url) async {
        final id = RegExp(r'/dances/(\d+)').firstMatch(url)!.group(1)!;
        return _danceHtml(id);
      },
    );

    await _pump(
      tester,
      repos,
      programFetcher: (_) async => _programHtml,
      contraDb: contraDb,
    );

    // Before fetching, the empty-preview hint shows and Import is disabled.
    expect(
      find.byKey(const ValueKey('contradb-program-empty-preview')),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const ValueKey('contradb-program-url')),
      'https://contradb.com/programs/33',
    );
    await tester.tap(find.byKey(const ValueKey('contradb-program-fetch')));
    await tester.pumpAndSettle();

    // Title pre-filled from the page; preview lists 3 activities in order.
    expect(find.text('Barn Dance'), findsWidgets);
    expect(find.text('3 activities (2 dances, 1 note)'), findsOneWidget);
    expect(find.text('Courageous Soul'), findsOneWidget);
    expect(find.text('Waltz'), findsOneWidget);
    expect(find.text('Boys From Urbana'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('contradb-program-commit')));
    await tester.pumpAndSettle();

    final programs = await repos.programs.listAll();
    expect(programs, hasLength(1));
    final program = programs.single;
    expect(program.title, 'Barn Dance');
    // Order preserved: dance, note, dance.
    expect(program.slots.map((s) => s.position).toList(), [0, 1, 2]);
    expect(program.slots[0].danceId, isNotNull);
    expect(program.slots[1].danceId, isNull);
    expect(program.slots[1].text, 'Waltz');
    expect(program.slots[2].danceId, isNotNull);
    expect(program.slots, hasLength(3));
    expect(hasSeededTemplateSlot(program), isFalse);

    // Two distinct ContraDB dances were actually imported.
    final dances = await repos.dances.listAll();
    expect(dances, hasLength(2));

    expect(
      find.byKey(const ValueKey('contradb-program-committed-snackbar')),
      findsOneWidget,
    );
  });

  testWidgets(
    'issue #340: committing a ContraDB program writes imported dances into the '
    'collection database',
    (tester) async {
      final repos = openTestRepositories();
      final contraDb = ContraDbOnline(
        htmlFetcher: (url) async {
          final id = RegExp(r'/dances/(\d+)').firstMatch(url)!.group(1)!;
          return _danceHtml(id);
        },
      );
      await _pump(
        tester,
        repos,
        programFetcher: (_) async => _programHtml,
        contraDb: contraDb,
      );

      await tester.enterText(
        find.byKey(const ValueKey('contradb-program-url')),
        'https://contradb.com/programs/33',
      );
      await tester.tap(find.byKey(const ValueKey('contradb-program-fetch')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('contradb-program-commit')));
      await tester.pumpAndSettle();

      // Two dances were imported into the collection.
      expect((await repos.dances.listAll()), hasLength(2));
    },
  );

  testWidgets(
    'an unexpected fetch failure shows a generic message and never leaks the '
    'raw exception (CWE-209)',
    (tester) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        // A non-UrlFetchException error: its text must NOT reach the UI.
        programFetcher: (_) async =>
            throw Exception('offline: /Users/secret/db'),
        contraDb: ContraDbOnline(htmlFetcher: (_) async => ''),
      );

      await tester.enterText(
        find.byKey(const ValueKey('contradb-program-url')),
        '33',
      );
      await tester.tap(find.byKey(const ValueKey('contradb-program-fetch')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('contradb-program-fetch-error')),
        findsOneWidget,
      );
      // The clean, generic message is shown…
      expect(
        find.text('Couldn\'t fetch that program. Try again.'),
        findsOneWidget,
      );
      // …with a way forward, not a dead end.
      expect(find.byKey(const ValueKey('load-error-retry')), findsOneWidget);
      // …and none of the raw caught-exception text leaks into the UI.
      expect(find.textContaining('offline'), findsNothing);
      expect(find.textContaining('/Users/secret'), findsNothing);
      expect(await repos.programs.listAll(), isEmpty);
    },
  );

  testWidgets(
    'a fetch failure surfaces the curated UrlFetchException message',
    (tester) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        // UrlFetchException reasons map to curated, localized, safe-to-show
        // messages, preserved (as plain text) below the generic first line.
        programFetcher: (_) async =>
            throw const UrlFetchException(UrlFetchFailureReason.insecureScheme),
        contraDb: ContraDbOnline(htmlFetcher: (_) async => ''),
      );

      await tester.enterText(
        find.byKey(const ValueKey('contradb-program-url')),
        '33',
      );
      await tester.tap(find.byKey(const ValueKey('contradb-program-fetch')));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Couldn\'t fetch that program.\n'
          'Imports must use a secure https:// URL.',
        ),
        findsOneWidget,
      );
      expect(await repos.programs.listAll(), isEmpty);
    },
  );

  testWidgets('searches by name and imports the picked program', (
    tester,
  ) async {
    const indexHtml = '''
<html><body>
  <a href="/programs/33">Barn Dance Night</a>
  <a href="/programs/99">Spring Fling</a>
</body></html>
''';
    final repos = openTestRepositories();
    final contraDb = ContraDbOnline(
      htmlFetcher: (url) async {
        final id = RegExp(r'/dances/(\d+)').firstMatch(url)!.group(1)!;
        return _danceHtml(id);
      },
    );

    await _pump(
      tester,
      repos,
      // The program page is fetched by id ('33') through the existing seam.
      programFetcher: (_) async => _programHtml,
      contraDb: contraDb,
      programSearch: ContraDbProgramSearch(fetch: (_) async => indexHtml),
    );

    // Switch to search mode; the index loads and the prompt shows.
    await tester.tap(find.text('Search by name'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('contradb-program-search-prompt')),
      findsOneWidget,
    );

    // Type a name → only the matching program is listed.
    await tester.enterText(
      find.byKey(const ValueKey('contradb-program-search-field')),
      'barn',
    );
    await tester.pumpAndSettle();
    expect(find.text('Barn Dance Night'), findsOneWidget);
    expect(find.text('Spring Fling'), findsNothing);

    // Pick it → reuses the existing fetch+preview pipeline for /programs/33.
    await tester.tap(find.text('Barn Dance Night'));
    await tester.pumpAndSettle();
    expect(find.text('3 activities (2 dances, 1 note)'), findsOneWidget);
    expect(find.text('Courageous Soul'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('contradb-program-commit')));
    await tester.pumpAndSettle();

    final programs = await repos.programs.listAll();
    expect(programs, hasLength(1));
    expect(programs.single.title, 'Barn Dance');
    expect(await repos.dances.listAll(), hasLength(2));
  });

  testWidgets('refining the query after a pick returns to the results list', (
    tester,
  ) async {
    const indexHtml = '''
<html><body>
  <a href="/programs/33">Barn Dance Night</a>
  <a href="/programs/99">Spring Fling</a>
</body></html>
''';
    final repos = openTestRepositories();
    final contraDb = ContraDbOnline(
      htmlFetcher: (url) async {
        final id = RegExp(r'/dances/(\d+)').firstMatch(url)!.group(1)!;
        return _danceHtml(id);
      },
    );

    await _pump(
      tester,
      repos,
      programFetcher: (_) async => _programHtml,
      contraDb: contraDb,
      programSearch: ContraDbProgramSearch(fetch: (_) async => indexHtml),
    );

    await tester.tap(find.text('Search by name'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('contradb-program-search-field')),
      'barn',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Barn Dance Night'));
    await tester.pumpAndSettle();

    // Preview is showing after the pick.
    expect(
      find.byKey(const ValueKey('contradb-program-preview')),
      findsOneWidget,
    );

    // Editing the query clears the preview and shows results again.
    await tester.enterText(
      find.byKey(const ValueKey('contradb-program-search-field')),
      'spring',
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('contradb-program-preview')),
      findsNothing,
    );
    expect(find.text('Spring Fling'), findsOneWidget);
  });

  testWidgets('switching to search after a URL fetch reveals the results UI', (
    tester,
  ) async {
    const indexHtml =
        '<html><body><a href="/programs/33">Barn Dance Night</a></body></html>';
    final repos = openTestRepositories();
    final contraDb = ContraDbOnline(
      htmlFetcher: (url) async {
        final id = RegExp(r'/dances/(\d+)').firstMatch(url)!.group(1)!;
        return _danceHtml(id);
      },
    );

    await _pump(
      tester,
      repos,
      programFetcher: (_) async => _programHtml,
      contraDb: contraDb,
      programSearch: ContraDbProgramSearch(fetch: (_) async => indexHtml),
    );

    // Fetch a program via the URL flow first.
    await tester.enterText(
      find.byKey(const ValueKey('contradb-program-url')),
      '33',
    );
    await tester.tap(find.byKey(const ValueKey('contradb-program-fetch')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('contradb-program-preview')),
      findsOneWidget,
    );

    // Switching to search mode clears the preview so the results UI is reachable.
    await tester.tap(find.text('Search by name'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('contradb-program-preview')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('contradb-program-search-prompt')),
      findsOneWidget,
    );
  });

  testWidgets('a program-index load failure shows an error with retry', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pump(
      tester,
      repos,
      programFetcher: (_) async => _programHtml,
      contraDb: ContraDbOnline(htmlFetcher: (_) async => ''),
      programSearch: ContraDbProgramSearch(
        fetch: (_) async =>
            throw const UrlFetchException(UrlFetchFailureReason.unreachable),
      ),
    );

    await tester.tap(find.text('Search by name'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('contradb-program-search-error')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('load-error-retry')), findsOneWidget);
  });

  group('caller precedence (#350/#351)', () {
    ContraDbOnline danceSeam() => ContraDbOnline(
      htmlFetcher: (url) async {
        final id = RegExp(r'/dances/(\d+)').firstMatch(url)!.group(1)!;
        return _danceHtml(id);
      },
    );

    Future<Program> importAndRead(
      WidgetTester tester, {
      required String html,
      String? defaultCaller,
    }) async {
      final repos = openTestRepositories();
      if (defaultCaller != null) {
        await repos.settings.set(kDefaultProgramCallerKey, defaultCaller);
      }
      await _pump(
        tester,
        repos,
        programFetcher: (_) async => html,
        contraDb: danceSeam(),
      );
      await tester.enterText(
        find.byKey(const ValueKey('contradb-program-url')),
        'https://contradb.com/programs/33',
      );
      await tester.tap(find.byKey(const ValueKey('contradb-program-fetch')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('contradb-program-commit')));
      await tester.pumpAndSettle();
      return (await repos.programs.listAll()).single;
    }

    testWidgets('contributor wins over the user default caller', (
      tester,
    ) async {
      final program = await importAndRead(
        tester,
        html: _programWith(
          contributorHref: '/users/67',
          contributor: 'Karl Senseman',
        ),
        defaultCaller: 'My Default',
      );
      expect(program.caller, 'Karl Senseman');
    });

    testWidgets('falls back to the default caller when no contributor', (
      tester,
    ) async {
      final program = await importAndRead(
        tester,
        html: _programWith(),
        defaultCaller: 'My Default',
      );
      expect(program.caller, 'My Default');
    });

    testWidgets('leaves the caller blank when neither is present', (
      tester,
    ) async {
      final program = await importAndRead(tester, html: _programWith());
      expect(program.caller, isNull);
    });
  });

  group('event-date auto-detect (#351)', () {
    ContraDbOnline danceSeam() => ContraDbOnline(
      htmlFetcher: (url) async {
        final id = RegExp(r'/dances/(\d+)').firstMatch(url)!.group(1)!;
        return _danceHtml(id);
      },
    );

    testWidgets('high-confidence ISO title populates the date + hint', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        programFetcher: (_) async =>
            _programWith(title: '2024-03-15 Barn Dance'),
        contraDb: danceSeam(),
      );
      await tester.enterText(
        find.byKey(const ValueKey('contradb-program-url')),
        'https://contradb.com/programs/33',
      );
      await tester.tap(find.byKey(const ValueKey('contradb-program-fetch')));
      await tester.pumpAndSettle();

      // The detection hint is shown so the guess is transparent.
      expect(
        find.byKey(const ValueKey('contradb-program-date-detected-hint')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('contradb-program-commit')));
      await tester.pumpAndSettle();
      final program = (await repos.programs.listAll()).single;
      expect(program.eventDate, DateTime.utc(2024, 3, 15));
    });

    testWidgets('a free-form title leaves the date unset (no over-match)', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        programFetcher: (_) async => _programWith(title: "Spring Fling '24"),
        contraDb: danceSeam(),
      );
      await tester.enterText(
        find.byKey(const ValueKey('contradb-program-url')),
        'https://contradb.com/programs/33',
      );
      await tester.tap(find.byKey(const ValueKey('contradb-program-fetch')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('contradb-program-date-detected-hint')),
        findsNothing,
      );

      await tester.tap(find.byKey(const ValueKey('contradb-program-commit')));
      await tester.pumpAndSettle();
      expect((await repos.programs.listAll()).single.eventDate, isNull);
    });

    testWidgets('a detected date is clearable before commit', (tester) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        programFetcher: (_) async =>
            _programWith(title: '2024-03-15 Barn Dance'),
        contraDb: danceSeam(),
      );
      await tester.enterText(
        find.byKey(const ValueKey('contradb-program-url')),
        'https://contradb.com/programs/33',
      );
      await tester.tap(find.byKey(const ValueKey('contradb-program-fetch')));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('contradb-program-clear-date')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('contradb-program-date-detected-hint')),
        findsNothing,
      );

      await tester.tap(find.byKey(const ValueKey('contradb-program-commit')));
      await tester.pumpAndSettle();
      expect((await repos.programs.listAll()).single.eventDate, isNull);
    });
  });

  testWidgets(
    'issue #343: initialUrl pre-fills the URL field and auto-fetches the '
    'program preview without any manual entry',
    (tester) async {
      final repos = openTestRepositories();
      final contraDb = ContraDbOnline(
        htmlFetcher: (url) async {
          final id = RegExp(r'/dances/(\d+)').firstMatch(url)!.group(1)!;
          return _danceHtml(id);
        },
      );

      await tester.binding.setSurfaceSize(const Size(600, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) =>
              RepositoriesScope(repositories: repos, child: child!),
          home: ContraDbProgramImportScreen(
            initialUrl: 'https://contradb.com/programs/33',
            programFetcher: (_) async => _programHtml,
            contraDbOnline: contraDb,
          ),
        ),
      );
      // No manual enterText / fetch tap: the shared URL drives the fetch on the
      // first frame, dropping the user straight onto the preview.
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('contradb-program-url')),
        findsOneWidget,
      );
      // The shared URL was pre-filled into the field (shown as its text).
      expect(find.text('https://contradb.com/programs/33'), findsOneWidget);
      // The preview populated from the auto-fetch.
      expect(find.text('3 activities (2 dances, 1 note)'), findsOneWidget);
      expect(find.text('Courageous Soul'), findsOneWidget);
    },
  );

  testWidgets(
    'issue #586: importing a ContraDB program stores its id as provenance',
    (tester) async {
      final repos = openTestRepositories();
      final contraDb = ContraDbOnline(
        htmlFetcher: (url) async {
          final id = RegExp(r'/dances/(\d+)').firstMatch(url)!.group(1)!;
          return _danceHtml(id);
        },
      );

      await _pump(
        tester,
        repos,
        programFetcher: (_) async => _programHtml,
        contraDb: contraDb,
      );

      await tester.enterText(
        find.byKey(const ValueKey('contradb-program-url')),
        'https://contradb.com/programs/33',
      );
      await tester.tap(find.byKey(const ValueKey('contradb-program-fetch')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('contradb-program-commit')));
      await tester.pumpAndSettle();

      final program = (await repos.programs.listAll()).single;
      expect(program.provenance, isNotNull);
      expect(program.provenance!.source, ProvenanceSource.contradb);
      expect(program.provenance!.externalId, '33');
    },
  );

  testWidgets(
    'issue #586: an already-imported program shows the firm "Imported" marker '
    'in the search list',
    (tester) async {
      const indexHtml = '''
<html><body>
  <a href="/programs/33">Barn Dance Night</a>
  <a href="/programs/99">Spring Fling</a>
</body></html>
''';
      final repos = openTestRepositories();
      // Seed a local program imported from ContraDB program id 33.
      await repos.programs.create(
        Program(
          id: uuidV4(),
          title: 'Barn Dance Night',
          createdAt: DateTime.utc(2026, 5, 3),
          updatedAt: DateTime.utc(2026, 5, 3),
          provenance: Provenance(
            source: ProvenanceSource.contradb,
            externalId: '33',
            importedAt: DateTime.utc(2026, 5, 3),
          ),
        ),
      );

      await _pump(
        tester,
        repos,
        programFetcher: (_) async => _programHtml,
        contraDb: ContraDbOnline(htmlFetcher: (_) async => _danceHtml('1')),
        programSearch: ContraDbProgramSearch(fetch: (_) async => indexHtml),
      );

      await tester.tap(find.text('Search by name'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('contradb-program-search-field')),
        'a',
      );
      await tester.pumpAndSettle();

      // Program 33 was imported → firm "Imported" marker; 99 was not.
      expect(
        find.byKey(const ValueKey('contradb-program-marker-imported')),
        findsOneWidget,
      );
      expect(find.text('Imported'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('contradb-program-marker-possible')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'issue #586: a same-titled program with no ContraDB id shows the softer '
    '"Possibly imported" marker',
    (tester) async {
      const indexHtml = '''
<html><body>
  <a href="/programs/33">Barn Dance Night</a>
</body></html>
''';
      final repos = openTestRepositories();
      // A local program with the same title but NO ContraDB provenance (e.g.
      // hand-created, or imported before provenance capture).
      await repos.programs.create(
        Program(
          id: uuidV4(),
          title: 'Barn Dance Night',
          createdAt: DateTime.utc(2026, 5, 3),
          updatedAt: DateTime.utc(2026, 5, 3),
        ),
      );

      await _pump(
        tester,
        repos,
        programFetcher: (_) async => _programHtml,
        contraDb: ContraDbOnline(htmlFetcher: (_) async => _danceHtml('1')),
        programSearch: ContraDbProgramSearch(fetch: (_) async => indexHtml),
      );

      await tester.tap(find.text('Search by name'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('contradb-program-search-field')),
        'barn',
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('contradb-program-marker-possible')),
        findsOneWidget,
      );
      expect(find.text('Possibly imported'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('contradb-program-marker-imported')),
        findsNothing,
      );
    },
  );

  // ── 2026-10 audit, batch F12 (INTAKE-4, FAIL-2) ──────────────────────────

  /// A Caller's Box fallback that counts its searches and finds nothing, so a
  /// test can show the fallback was (or was not) asked.
  CallersBoxOnline countingCallersBox(List<String> searched) =>
      CallersBoxOnline(
        searchFetcher: (url) async {
          searched.add(url);
          return '<html><body><p>your query matches 0.</p><table></table>'
              '</body></html>';
        },
        jsonFetcher: (_) async => throw StateError('should not fetch json'),
      );

  Future<void> fetchProgram(WidgetTester tester) async {
    await tester.enterText(
      find.byKey(const ValueKey('contradb-program-url')),
      'https://contradb.com/programs/33',
    );
    await tester.tap(find.byKey(const ValueKey('contradb-program-fetch')));
    await tester.pumpAndSettle();
  }

  testWidgets('offline, Import stops at the first dance, says so, and creates '
      'nothing', (tester) async {
    final repos = openTestRepositories();
    final danceFetches = <String>[];
    final tcbSearches = <String>[];
    final contraDb = ContraDbOnline(
      htmlFetcher: (url) async {
        danceFetches.add(url);
        throw const UrlFetchException(
          UrlFetchFailureReason.contraDbUnreachable,
        );
      },
    );
    await _pump(
      tester,
      repos,
      programFetcher: (_) async => _programHtml,
      contraDb: contraDb,
      callersBox: countingCallersBox(tcbSearches),
    );
    await fetchProgram(tester);

    await tester.tap(find.byKey(const ValueKey('contradb-program-commit')));
    await tester.pumpAndSettle();

    expect(danceFetches, hasLength(1));
    expect(tcbSearches, isEmpty);
    expect(await repos.programs.listAll(), isEmpty);
    expect(await repos.dances.listAll(), isEmpty);
    expect(
      find.byKey(const ValueKey('contradb-program-offline-snackbar')),
      findsOneWidget,
    );
    expect(
      find.text(
        "Couldn't reach the online archives, so nothing was imported. Try "
        "again once you're online.",
      ),
      findsOneWidget,
    );
    // Still on the screen, ready to retry.
    expect(find.byKey(const ValueKey('contradb-program-commit')), findsOne);
  });

  testWidgets('a dance page that answers 404 still falls back to The '
      "Caller's Box", (tester) async {
    final repos = openTestRepositories();
    final tcbSearches = <String>[];
    final contraDb = ContraDbOnline(
      htmlFetcher: (_) async => throw const UrlFetchException(
        UrlFetchFailureReason.httpStatus,
        statusCode: 404,
      ),
    );
    await _pump(
      tester,
      repos,
      programFetcher: (_) async => _programHtml,
      contraDb: contraDb,
      callersBox: countingCallersBox(tcbSearches),
    );
    await fetchProgram(tester);

    await tester.tap(find.byKey(const ValueKey('contradb-program-commit')));
    await tester.pumpAndSettle();

    // Both dances were tried on the fallback, and kept as notes.
    expect(tcbSearches, hasLength(2));
    final program = (await repos.programs.listAll()).single;
    expect(program.slots.map((s) => s.danceId), everyElement(isNull));
  });

  testWidgets('Undo removes the program and the dances imported for it', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final contraDb = ContraDbOnline(
      htmlFetcher: (url) async {
        final id = RegExp(r'/dances/(\d+)').firstMatch(url)!.group(1)!;
        return _danceHtml(id);
      },
    );
    await _pump(
      tester,
      repos,
      programFetcher: (_) async => _programHtml,
      contraDb: contraDb,
    );
    await fetchProgram(tester);
    await tester.tap(find.byKey(const ValueKey('contradb-program-commit')));
    await tester.pumpAndSettle();
    expect(await repos.dances.listAll(), hasLength(2));

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(await repos.programs.listAll(), isEmpty);
    expect(await repos.dances.listAll(), isEmpty);
  });

  testWidgets('an Undo whose rollback fails says so', (tester) async {
    final repos = openTestRepositories();
    final contraDb = ContraDbOnline(
      htmlFetcher: (url) async {
        final id = RegExp(r'/dances/(\d+)').firstMatch(url)!.group(1)!;
        return _danceHtml(id);
      },
    );
    await _pump(
      tester,
      repos,
      programFetcher: (_) async => _programHtml,
      contraDb: contraDb,
    );
    await fetchProgram(tester);
    await tester.tap(find.byKey(const ValueKey('contradb-program-commit')));
    await tester.pumpAndSettle();
    // Taking the imported dances back fails (a full disk, a locked database).
    for (final event in const ['UPDATE', 'DELETE']) {
      await repos.db.customStatement(
        'CREATE TRIGGER fail_dance_$event BEFORE $event ON dances '
        "BEGIN SELECT RAISE(ABORT, 'simulated write failure'); END",
      );
    }

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(
      find.text("Couldn't undo that. Check the result, then try again."),
      findsOneWidget,
    );
    expect(await repos.dances.listAll(), hasLength(2));
  });

  testWidgets('Undo of a re-import leaves the dances the first import added', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final contraDb = ContraDbOnline(
      htmlFetcher: (url) async {
        final id = RegExp(r'/dances/(\d+)').firstMatch(url)!.group(1)!;
        return _danceHtml(id);
      },
    );
    Future<void> importOnce() async {
      await _pump(
        tester,
        repos,
        programFetcher: (_) async => _programHtml,
        contraDb: contraDb,
      );
      await fetchProgram(tester);
      await tester.tap(find.byKey(const ValueKey('contradb-program-commit')));
      await tester.pumpAndSettle();
    }

    await importOnce();
    final first = (await repos.dances.listAll()).map((d) => d.id).toSet();
    expect(first, hasLength(2));
    // Let the first snackbar go, so the Undo below is the second import's.
    ScaffoldMessenger.of(
      tester.element(find.text('open')),
    ).removeCurrentSnackBar();
    await tester.pumpAndSettle();

    await importOnce();
    expect(await repos.programs.listAll(), hasLength(2));
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(await repos.programs.listAll(), hasLength(1));
    expect((await repos.dances.listAll()).map((d) => d.id).toSet(), first);
  });

  testWidgets('a failed program write takes back the dances imported for it', (
    tester,
  ) async {
    final (:repos, :programs) = openTestRepositoriesWithFailingPrograms();
    final contraDb = ContraDbOnline(
      htmlFetcher: (url) async {
        final id = RegExp(r'/dances/(\d+)').firstMatch(url)!.group(1)!;
        return _danceHtml(id);
      },
    );
    await _pump(
      tester,
      repos,
      programFetcher: (_) async => _programHtml,
      contraDb: contraDb,
    );
    await fetchProgram(tester);
    await tester.tap(find.byKey(const ValueKey('contradb-program-commit')));
    await tester.pumpAndSettle();

    expect(programs.attempts, 1);
    expect(
      find.byKey(const ValueKey('contradb-program-error-snackbar')),
      findsOneWidget,
    );
    expect(await repos.dances.listAll(), isEmpty);
  });

  testWidgets('Import shows progress, and Cancel stops it and keeps nothing', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final fetched = <String>[];
    final gate = Completer<String>();
    final contraDb = ContraDbOnline(
      htmlFetcher: (url) {
        fetched.add(url);
        final id = RegExp(r'/dances/(\d+)').firstMatch(url)!.group(1)!;
        return fetched.length == 1 ? gate.future : Future.value(_danceHtml(id));
      },
    );
    await _pump(
      tester,
      repos,
      programFetcher: (_) async => _programHtml,
      contraDb: contraDb,
    );
    await fetchProgram(tester);

    await tester.tap(find.byKey(const ValueKey('contradb-program-commit')));
    await tester.pump();
    expect(find.text('Importing dance 0 of 2…'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('contradb-program-cancel')));
    await tester.pump();
    gate.complete(_danceHtml('185'));
    await tester.pumpAndSettle();

    expect(fetched, hasLength(1));
    expect(await repos.programs.listAll(), isEmpty);
    expect(await repos.dances.listAll(), isEmpty);
    expect(find.text('Import canceled — nothing was added.'), findsOneWidget);
    expect(find.byKey(const ValueKey('contradb-program-cancel')), findsNothing);
  });

  testWidgets('leaving mid-import stops it, creates no program, and keeps no '
      'dance', (tester) async {
    final repos = openTestRepositories();
    final fetched = <String>[];
    final gate = Completer<String>();
    final contraDb = ContraDbOnline(
      htmlFetcher: (url) {
        fetched.add(url);
        final id = RegExp(r'/dances/(\d+)').firstMatch(url)!.group(1)!;
        return fetched.length == 1 ? gate.future : Future.value(_danceHtml(id));
      },
    );
    await _pump(
      tester,
      repos,
      programFetcher: (_) async => _programHtml,
      contraDb: contraDb,
    );
    await fetchProgram(tester);
    await tester.tap(find.byKey(const ValueKey('contradb-program-commit')));
    await tester.pump();

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);

    gate.complete(_danceHtml('185'));
    await tester.pumpAndSettle();

    expect(fetched, hasLength(1));
    expect(await repos.programs.listAll(), isEmpty);
    expect(await repos.dances.listAll(), isEmpty);
  });

  testWidgets('leaving while the last dance imports never writes the program', (
    tester,
  ) async {
    // Counts create attempts, so "created, then deleted again" cannot pass.
    final (:repos, :programs) = openTestRepositoriesWithFailingPrograms();
    programs.failWrites = false;
    final fetched = <String>[];
    final gate = Completer<String>();
    final contraDb = ContraDbOnline(
      htmlFetcher: (url) {
        fetched.add(url);
        final id = RegExp(r'/dances/(\d+)').firstMatch(url)!.group(1)!;
        return fetched.length == 2 ? gate.future : Future.value(_danceHtml(id));
      },
    );
    await _pump(
      tester,
      repos,
      programFetcher: (_) async => _programHtml,
      contraDb: contraDb,
    );
    await fetchProgram(tester);
    await tester.tap(find.byKey(const ValueKey('contradb-program-commit')));
    await tester.pump();
    await tester.pump();
    expect(fetched, hasLength(2));

    await tester.pageBack();
    await tester.pumpAndSettle();
    gate.complete(_danceHtml('173'));
    await tester.pumpAndSettle();

    expect(programs.attempts, 0);
    expect(await repos.programs.listAll(), isEmpty);
    expect(await repos.dances.listAll(), isEmpty);
  });

  group('leaving with input', () {
    Future<void> back(WidgetTester tester) async {
      await tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .maybePop();
      await tester.pumpAndSettle();
    }

    testWidgets('back with a typed URL asks first; empty leaves freely', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        programFetcher: (_) async => _programHtml,
        contraDb: ContraDbOnline(htmlFetcher: (_) async => ''),
      );
      await tester.enterText(
        find.byKey(const ValueKey('contradb-program-url')),
        'https://contradb.com/programs/33',
      );
      await tester.pumpAndSettle();

      await back(tester);
      expect(find.byKey(const ValueKey('discard-cancel')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('discard-cancel')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('contradb-program-url')), findsOne);

      // Fetching a program is input worth keeping too.
      await tester.tap(find.byKey(const ValueKey('contradb-program-fetch')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('contradb-program-url')),
        '',
      );
      await tester.pumpAndSettle();
      await back(tester);
      expect(find.byKey(const ValueKey('discard-cancel')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('discard-confirm')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('contradb-program-url')), findsNothing);
    });

    testWidgets('back from a shared link asks first', (tester) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        programFetcher: (_) async => _programHtml,
        contraDb: ContraDbOnline(htmlFetcher: (_) async => ''),
        initialUrl: 'https://contradb.com/programs/33',
      );
      await back(tester);
      expect(find.byKey(const ValueKey('discard-cancel')), findsOneWidget);
    });

    testWidgets('back with nothing entered leaves without asking', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        programFetcher: (_) async => _programHtml,
        contraDb: ContraDbOnline(htmlFetcher: (_) async => ''),
      );
      await back(tester);
      expect(find.byKey(const ValueKey('discard-cancel')), findsNothing);
      expect(find.byKey(const ValueKey('contradb-program-url')), findsNothing);
    });
  });
}

/// Builds a minimal ContraDB program page with a configurable [title] and an
/// optional contributor `user:` link.
String _programWith({
  String title = 'Barn Dance',
  String? contributorHref,
  String? contributor,
}) {
  final userLine = (contributorHref != null && contributor != null)
      ? '<p>user: <strong><a href="$contributorHref">$contributor</a></strong></p>'
      : '';
  return '''
<html><body>
<div class="programs-show-content"><div class="container">
  <h1>$title</h1>
  $userLine
</div></div>
<div id="activity-1" class="activity-breakdown">
  <h2 class="activity-breakdown-dance-title"><a href="/dances/185">Courageous Soul</a></h2>
</div>
</body></html>
''';
}
