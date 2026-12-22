import 'dart:async';
import 'dart:typed_data';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/import_work_runner.dart';
import 'package:compendium_app/src/data/import_io.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/venue_entity_mode_scope.dart';
import 'package:compendium_app/src/screens/import_review_screen.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/dropdown.dart';
import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

/// The Dance Organiser review (#2806, maintainer decision 1): it opens with
/// no dances selected, and its filters select the rows they match.
///
/// The rows are synthetic, as every Dance Organiser fixture must be.
const String _rtf = r'{\rtf1 A1: Circle left.\par }';

final List<Map<String, Object?>> _rows = [
  {
    'Title': 'Alpha Reel',
    'Format': 'Longways duple',
    'Style': 'American',
    'Instructions': _rtf,
    'Called': 0,
    'Lvl': 3,
  },
  {
    'Title': 'Bravo Square',
    'Format': 'Square',
    'Style': 'American',
    'Called': 12,
  },
  {
    'Title': 'Charlie Air',
    'Format': 'Longways duple',
    'Style': 'Playford',
    'Instructions': _rtf,
    'Called': 3,
  },
  {
    'Title': 'Delta Circle',
    'Format': 'Sicilian Circle',
    'Style': 'General',
    'Called': 0,
  },
];

Future<void> _toReview(
  WidgetTester tester,
  CompendiumRepositories repos, {
  List<Map<String, Object?>> events = const [],
  bool venueRecords = false,
  List<Map<String, Object?>>? rows,
  Locale locale = const Locale('en'),
  List<String> hintFragments = const [],
}) async {
  await tester.binding.setSurfaceSize(const Size(1000, 5000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final bytes = Uint8List.fromList([1, 2, 3]);
  final dialect = ValueNotifier(Dialect.larksRobins);
  addTearDown(dialect.dispose);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) =>
          ActiveDialectScope(notifier: dialect, child: child!),
      home: RepositoriesScope(
        repositories: repos,
        child: VenueEntityModeScope(
          notifier: ValueNotifier(venueRecords),
          child: ImportReviewScreen(
            sources: [
              ImportSource(
                kind: ImportSourceKind.danceOrganiser,
                adapterFactory: () => DanceOrganiserAdapter(
                  reader: (_) async => DanceOrganiserDatabase(
                    dances: rows ?? _rows,
                    events: events,
                  ),
                ),
                bytePicker: () async => bytes,
              ),
            ],
            picker: () async => 'unused',
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  for (final fragment in hintFragments) {
    expect(find.textContaining(fragment), findsOneWidget);
  }
  await tester.tap(find.byKey(const ValueKey('import-choose-usr-file')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('import-continue')));
  await tester.pumpAndSettle();
}

/// Each row's chosen action, read from its radio group, in row order.
List<String> _choices(WidgetTester tester) => [
  for (var i = 0; i < _rows.length; i++)
    tester
        .widget<RadioGroup<String>>(
          find
              .ancestor(
                of: find.byKey(ValueKey('import-row-$i-skip')),
                matching: find.byType(RadioGroup<String>),
              )
              .first,
        )
        .groupValue!,
];

/// The rows selected to import, by index.
Set<int> _selected(WidgetTester tester) => {
  for (final (i, c) in _choices(tester).indexed)
    if (c != 'skip') i,
};

Future<void> _selectMatching(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('do-filter-select')));
  await tester.pumpAndSettle();
}

Future<void> _pick(WidgetTester tester, String dropdown, String value) =>
    pickDropdownEntry(tester, find.byKey(ValueKey(dropdown)), value);

void main() {
  // Under fake time a worker isolate's reply never arrives; build in place.
  setUp(() => importWorkRunner = runImportWorkInline);
  tearDown(() => importWorkRunner = runImportWorkOnWorker);
  group('events (#2807)', _eventTests);
  const hints = {
    'en': [
      'No dances are selected initially.',
      'Events are selected if present; untick them if you imported them before.',
    ],
    'da': [
      'Ingen danse er valgt fra start.',
      'Begivenheder er valgt, hvis der er nogen; fjern markeringen, hvis du har importeret dem før.',
    ],
    'de': [
      'Anfangs sind keine Tänze ausgewählt.',
      'Vorhandene Veranstaltungen sind ausgewählt; entferne das Häkchen, wenn du sie schon importiert hast.',
    ],
    'fr': [
      'Aucune danse n’est sélectionnée au départ.',
      'Les événements sont sélectionnés s’il y en a ; décochez-les si vous les avez déjà importés.',
    ],
    'nl': [
      'Er zijn aanvankelijk geen dansen geselecteerd.',
      'Evenementen zijn geselecteerd als ze aanwezig zijn; vink ze uit als je ze al eerder hebt geïmporteerd.',
    ],
    'ja': [
      '最初はダンスは選択されていません。',
      'イベントがある場合は選択されています。以前にインポートした場合は、チェックを外してください。',
    ],
  };
  for (final entry in hints.entries) {
    testWidgets('source hint explains both selections in ${entry.key}', (
      tester,
    ) async {
      await _toReview(
        tester,
        openTestRepositories(),
        locale: Locale(entry.key),
        hintFragments: entry.value,
      );
    });
  }
  testWidgets('the review opens with no dances selected', (tester) async {
    await _toReview(tester, openTestRepositories());
    expect(find.byKey(const ValueKey('do-filters')), findsOneWidget);
    expect(_choices(tester), everyElement('skip'));
    expect(find.text('0 of 4 selected'), findsOneWidget);
    expect(find.text('Will import: 0 dances (of 4)'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('import-commit-button')),
          )
          .onPressed,
      isNull,
    );
    // Each row names the source it came from, not a spreadsheet.
    expect(
      find.textContaining('a Dance Organiser database'),
      findsNWidgets(_rows.length),
    );
    // With no filter set there is nothing to select by.
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('do-filter-select')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('"has instructions" selects the rows with instructions', (
    tester,
  ) async {
    await _toReview(tester, openTestRepositories());
    await tester.tap(find.byKey(const ValueKey('do-filter-instructions')));
    await tester.pumpAndSettle();
    await _selectMatching(tester);
    expect(_selected(tester), {0, 2});
    expect(find.text('2 of 4 selected'), findsOneWidget);
  });

  testWidgets('"called at least N times" selects the rows called that often', (
    tester,
  ) async {
    await _toReview(tester, openTestRepositories());
    await tester.enterText(
      find.byKey(const ValueKey('do-filter-min-called')),
      '3',
    );
    await tester.pumpAndSettle();
    await _selectMatching(tester);
    expect(_selected(tester), {1, 2});
  });

  testWidgets('format and style select the rows that have them', (
    tester,
  ) async {
    await _toReview(tester, openTestRepositories());
    await _pick(tester, 'do-filter-format', 'Longways duple');
    await _selectMatching(tester);
    expect(_selected(tester), {0, 2});

    await _pick(tester, 'do-filter-style', 'Playford');
    await _selectMatching(tester);
    // A narrower filter unselects what it no longer matches.
    expect(_selected(tester), {2});

    await _pick(tester, 'do-filter-format', 'Any');
    await _pick(tester, 'do-filter-style', 'General');
    await _selectMatching(tester);
    expect(_selected(tester), {3});
  });

  testWidgets('Select none clears the selection, and Import writes only what '
      'is selected', (tester) async {
    final repos = openTestRepositories();
    await _toReview(tester, repos);
    await tester.tap(find.byKey(const ValueKey('do-filter-instructions')));
    await tester.pumpAndSettle();
    await _selectMatching(tester);
    await tester.tap(find.byKey(const ValueKey('do-filter-select-none')));
    await tester.pumpAndSettle();
    expect(_selected(tester), isEmpty);

    await _selectMatching(tester);
    // Nothing reached the collection before the caller confirms.
    expect(await repos.dances.listAll(), isEmpty);
    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    await tester.pumpAndSettle();
    final written = await repos.dances.listAll();
    expect(
      written.map((d) => d.title),
      unorderedEquals(['Alpha Reel', 'Charlie Air']),
    );
    expect(written.every((d) => d.provenance == null), isTrue);
    final level = (await repos.customFieldDefs.listAll()).single;
    expect(level.key, kDanceOrganiserLevelFieldKey);
    expect(
      written.firstWhere((d) => d.title == 'Alpha Reel').customFields.single,
      isA<CustomFieldValue>()
          .having((v) => v.fieldId, 'fieldId', level.id)
          .having((v) => v.value, 'value', 3),
    );
  });
}

/// Two synthetic events: one long past (Performed) and one far ahead (a
/// Draft), so the review's counts do not depend on today's date.
List<Map<String, Object?>> _events() => [
  {
    'EDate': DateTime.utc(2001, 5, 1),
    'Event': 'Club Night',
    'Org': 'Example Club',
    'Venue': 'Example Hall',
    'Town': 'Exampleton',
    'Programme': '\u00B7D|Alpha Reel|Longways duple|American',
  },
  {
    'EDate': DateTime.utc(2099, 5, 1),
    'Event': 'Spring Dance',
    'Org': 'Example Club',
    'Venue': 'Other Hall',
    'Town': 'Exampleton',
  },
];

void _eventTests() {
  for (final scenario in ['one', 'both', 'existing', 'events-only']) {
    testWidgets('namesake history respects source identity ($scenario)', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final bothSelected = scenario == 'both';
      final existingMatch = scenario == 'existing';
      final eventsOnly = scenario == 'events-only';
      if (existingMatch || eventsOnly) {
        final author = Choreographer(
          id: 'existing-author',
          name: existingMatch ? 'Bob Sample' : 'Ann Example',
        );
        final _ = await repos.choreographers.upsert(author);
        await repos.dances.create(
          Dance(
            id: 'existing-dance',
            title: 'Alpha Reel',
            authorIds: [author.id],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        );
      }
      await _toReview(
        tester,
        repos,
        rows: [
          {..._rows.first, 'Author': 'Ann Example'},
          {
            'Title': 'Alpha Reel',
            'Author': 'Bob Sample',
            'Format': 'Square',
            'Style': 'Playford',
          },
        ],
        events: [
          {
            ..._events().first,
            'Programme':
                '\u00B7D|Alpha Reel|Longways duple|American'
                '\u00B7D| alpha reel | square | PLAYFORD',
          },
        ],
      );
      if (!eventsOnly) {
        await tester.tap(
          find.byKey(
            ValueKey('import-row-0-${existingMatch ? 'duplicate' : 'create'}'),
          ),
        );
        await tester.pumpAndSettle();
      }
      if (bothSelected) {
        await tester.tap(find.byKey(const ValueKey('import-row-1-create')));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();
      final dances = await repos.dances.listAll();
      expect(dances, hasLength(bothSelected || existingMatch ? 2 : 1));
      final ann = (await repos.choreographers.listAll()).singleWhere(
        (c) => c.name == 'Ann Example',
      );
      final selected = dances.singleWhere((d) => d.authorIds.contains(ann.id));
      final program = (await repos.programs.listAll()).single;
      expect(program.status, ProgramStatus.performed);
      expect(program.slots.first.danceId, selected.id);
      expect(
        program.slots.last.danceId,
        bothSelected || existingMatch
            ? dances.singleWhere((d) => d.id != selected.id).id
            : isNull,
      );
      expect(
        program.slots.last.text,
        bothSelected || existingMatch ? isNull : 'alpha reel',
      );
      final history = await repos.programs.callingHistoryForDance(
        selected.id,
        performedOnly: true,
      );
      expect(history, hasLength(1));
      if (bothSelected || existingMatch) {
        final otherHistory = await repos.programs.callingHistoryForDance(
          program.slots.last.danceId!,
          performedOnly: true,
        );
        expect(otherHistory, hasLength(1));
      }
    });
  }

  testWidgets('the events card counts what the events become, and Import '
      'writes them as programs', (tester) async {
    final repos = openTestRepositories();
    await _toReview(tester, repos, events: _events());
    expect(find.byKey(const ValueKey('do-events')), findsOneWidget);
    expect(find.text('Bring its 2 events across as programs'), findsOneWidget);
    expect(
      find.text(
        'Already held, marked performed: 1. Still to come, as drafts: 1.',
      ),
      findsOneWidget,
    );
    // Venue records are off: venues stay text, contacts are not imported.
    expect(
      find.byKey(const ValueKey('do-events-venues-as-text')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('do-events-notes')), findsOneWidget);
    expect(_selected(tester), isEmpty);
    expect(
      tester
          .widget<CheckboxListTile>(
            find.byKey(const ValueKey('do-events-import')),
          )
          .value,
      isTrue,
    );
    expect(find.text('Will import: 0 dances (of 4)'), findsOneWidget);
    expect(find.text('Programs to import: 2 programs'), findsOneWidget);
    // No dances selected, but the events still count as something to import.
    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    await tester.pumpAndSettle();
    final programs = await repos.programs.listAll();
    expect(programs.map((p) => p.title).toSet(), {
      'Example Club: Club Night',
      'Example Club: Spring Dance',
    });
    expect(await repos.venues.listAll(), isEmpty);
  });

  testWidgets('unticking the events writes no programs', (tester) async {
    final repos = openTestRepositories();
    await _toReview(tester, repos, events: _events());
    await tester.tap(find.byKey(const ValueKey('do-events-import')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('do-filter-instructions')));
    await tester.pumpAndSettle();
    await _selectMatching(tester);
    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    await tester.pumpAndSettle();
    expect(await repos.dances.listAll(), isNotEmpty);
    expect(await repos.programs.listAll(), isEmpty);
  });

  testWidgets('with venue records on, it lists the venues to create and the '
      'ones already there', (tester) async {
    final repos = openTestRepositories();
    await repos.venues.upsert(
      Venue(id: 'mine', name: 'Example Hall', city: 'Exampleton'),
    );
    await _toReview(tester, repos, events: _events(), venueRecords: true);
    // With the town, so two halls of one name read as two.
    expect(find.text('New venue: Other Hall (Exampleton)'), findsOneWidget);
    expect(
      find.text('Venue you already have: Example Hall (Exampleton)'),
      findsOneWidget,
    );
  });

  testWidgets('a file imported again for its events links each slot to the '
      'dance its first import wrote', (tester) async {
    final repos = openTestRepositories();
    // First import: the dances alone.
    await _toReview(tester, repos);
    await tester.tap(find.byKey(const ValueKey('do-filter-instructions')));
    await tester.pumpAndSettle();
    await _selectMatching(tester);
    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    await tester.pumpAndSettle();
    final alpha = (await repos.dances.listAll()).firstWhere(
      (d) => d.title == 'Alpha Reel',
    );
    // Again, for the events, on a fresh screen: every row stays at Skip.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await _toReview(tester, repos, events: _events());
    expect(_selected(tester), isEmpty);
    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    await tester.pumpAndSettle();
    final club = (await repos.programs.listAll()).firstWhere(
      (p) => p.title == 'Example Club: Club Night',
    );
    expect(club.slots.single.danceId, alpha.id);
    final history = await repos.programs.callingHistoryForDance(
      alpha.id,
      performedOnly: true,
    );
    expect(history.map((h) => h.programId), [club.id]);
  });

  testWidgets('a slot is not linked to another author\'s dance of the same '
      'title', (tester) async {
    final repos = openTestRepositories();
    final _ = await repos.choreographers.upsert(
      Choreographer(id: 'other', name: 'Someone Else'),
    );
    await repos.dances.create(
      Dance(
        id: 'theirs',
        title: 'Alpha Reel',
        authorIds: const ['other'],
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    );
    await _toReview(
      tester,
      repos,
      events: _events(),
      rows: [
        {..._rows.first, 'Author': 'Ann Example'},
      ],
    );
    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    await tester.pumpAndSettle();
    final club = (await repos.programs.listAll()).firstWhere(
      (p) => p.title == 'Example Club: Club Night',
    );
    expect(club.slots.single.danceId, isNull);
    expect(club.slots.single.text, 'Alpha Reel');
  });

  testWidgets('a file with events and no dances offers its events, and '
      'Import writes them', (tester) async {
    final repos = openTestRepositories();
    await _toReview(tester, repos, events: _events(), rows: const []);
    expect(find.byKey(const ValueKey('do-events')), findsOneWidget);
    expect(find.text('Bring its 2 events across as programs'), findsOneWidget);
    final commit = find.byKey(const ValueKey('import-commit-button'));
    expect(tester.widget<FilledButton>(commit).onPressed, isNotNull);
    expect(
      tester
          .widget<CheckboxListTile>(
            find.byKey(const ValueKey('do-events-import')),
          )
          .value,
      isTrue,
    );
    expect(find.byKey(const ValueKey('import-count-label')), findsNothing);
    expect(find.textContaining('0 of 0'), findsNothing);
    // Unticked, there is nothing to import.
    await tester.tap(find.byKey(const ValueKey('do-events-import')));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(commit).onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('do-events-import')));
    await tester.pumpAndSettle();
    await tester.tap(commit);
    await tester.pumpAndSettle();
    expect(await repos.dances.listAll(), isEmpty);
    final programs = await repos.programs.listAll();
    expect(programs.map((p) => p.title).toSet(), {
      'Example Club: Club Night',
      'Example Club: Spring Dance',
    });
    // No dance to link to: the slot keeps its title.
    final club = programs.firstWhere(
      (p) => p.title == 'Example Club: Club Night',
    );
    expect(club.slots.single.text, 'Alpha Reel');
  });

  testWidgets('leaving the events-only review asks to discard it', (
    tester,
  ) async {
    await _toReview(
      tester,
      openTestRepositories(),
      events: _events(),
      rows: const [],
    );
    await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('import-leave-dialog')), findsOneWidget);
  });

  testWidgets('an events-only commit shows a spinner, not "0 / 0", while '
      'the events are built', (tester) async {
    final gate = Completer<void>();
    var runs = 0;
    // The review's card builds at once; the commit's build waits on [gate].
    importWorkRunner = <T>(T Function() work) async {
      if (++runs > 1) await gate.future;
      return work();
    };
    final repos = openTestRepositories();
    await _toReview(tester, repos, events: _events(), rows: const []);
    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    for (var i = 0; i < 5; i++) {
      await tester.pump();
    }
    expect(runs, 2);
    expect(find.byKey(const ValueKey('import-committing')), findsOneWidget);
    expect(find.byKey(const ValueKey('import-commit-progress')), findsNothing);
    expect(find.byKey(const ValueKey('import-commit-finishing')), findsNothing);
    gate.complete();
    await tester.pumpAndSettle();
    expect(await repos.programs.listAll(), hasLength(2));
  });

  testWidgets('the events-only review can go back to choose another file', (
    tester,
  ) async {
    await _toReview(
      tester,
      openTestRepositories(),
      events: _events(),
      rows: const [],
    );
    await tester.tap(find.byKey(const ValueKey('import-back-to-input')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('import-leave-dialog')), findsNothing);
    expect(find.byKey(const ValueKey('do-events')), findsNothing);
    final next = find.byKey(const ValueKey('import-continue'));
    expect(tester.widget<FilledButton>(next).onPressed, isNotNull);
  });

  testWidgets('once the dances are written, the commit shows a spinner, not '
      'a finished count, while the events are built', (tester) async {
    final gate = Completer<void>();
    var runs = 0;
    importWorkRunner = <T>(T Function() work) async {
      if (++runs > 1) await gate.future;
      return work();
    };
    final repos = openTestRepositories();
    await _toReview(tester, repos, events: _events());
    await tester.tap(find.byKey(const ValueKey('do-filter-instructions')));
    await tester.pumpAndSettle();
    await _selectMatching(tester);
    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    for (var i = 0; i < 10 && runs < 2; i++) {
      await tester.pump();
    }
    await tester.pump();
    expect(runs, 2);
    expect(await repos.dances.listAll(), hasLength(2));
    expect(find.byKey(const ValueKey('import-committing')), findsOneWidget);
    expect(find.byKey(const ValueKey('import-commit-progress')), findsNothing);
    // Still announced, so a screen reader is not left silent.
    expect(find.text('Finishing the import…'), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(await repos.programs.listAll(), hasLength(2));
  });

  testWidgets('a file whose dances cannot be read still offers its events', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _toReview(
      tester,
      repos,
      events: _events(),
      rows: const [
        {'Title': '', 'Format': 'Square', 'Style': 'American'},
      ],
    );
    expect(find.byKey(const ValueKey('import-batch-errors')), findsOneWidget);
    // No dance is imported, so not "the rest can still be imported".
    expect(
      find.text(
        "1 dance couldn't be read; the programs can still be imported:",
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('do-events')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    await tester.pumpAndSettle();
    expect(await repos.dances.listAll(), isEmpty);
    expect(await repos.programs.listAll(), hasLength(2));
  });

  testWidgets('the events card and the commit build the programs on the '
      'events worker', (tester) async {
    var runs = 0;
    importWorkRunner = <T>(T Function() work) {
      runs++;
      return runImportWorkInline(work);
    };
    final repos = openTestRepositories();
    await _toReview(tester, repos, events: _events());
    expect(runs, 1);
    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    await tester.pumpAndSettle();
    expect(runs, 2);
    expect(await repos.programs.listAll(), hasLength(2));
  });

  testWidgets('a file with no events shows no events card', (tester) async {
    await _toReview(tester, openTestRepositories());
    expect(find.byKey(const ValueKey('do-events')), findsNothing);
  });
}
