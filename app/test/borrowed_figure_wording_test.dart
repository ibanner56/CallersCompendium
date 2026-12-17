import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/display_defaults.dart'
    show kCanonicalFigureTextKey;
import 'package:compendium_app/src/data/dialect_library_controller.dart';
import 'package:compendium_app/src/data/dialect_library_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/editor/figure_draft.dart';
import 'package:compendium_app/src/screens/dance_detail_screen.dart';
import 'package:compendium_app/src/screens/dance_editor_screen.dart';
import 'package:compendium_app/src/screens/perform_dance_screen.dart';
import 'package:compendium_app/src/screens/perform_program_screen.dart';
import 'package:compendium_app/src/search/collection_data.dart';
import 'package:compendium_app/src/widgets/borrowed_figures_scope.dart';
import 'package:compendium_app/src/widgets/figure_list_editor.dart';

import 'support/l10n_harness.dart';
import 'support/test_repositories.dart';

/// ADR-010 §4.7: a figure a contra dance borrows from English country dance
/// is named and worded by the English dialect, and takes the contra
/// dialect's role terms. Shipped dialects rename no figures, so these use
/// custom dialects that do; the shipped contra one would read "larks set".
final _now = DateTime.utc(2026, 1, 1);

/// English words: a mad robin renamed, and a set worded anew.
final _englishWords = Dialect(
  name: 'English words',
  roles: const {'role1': RoleTerm('gent'), 'role2': RoleTerm('lady')},
  moves: const {'ecd_mad_robin': 'crazy robin'},
  moveWordings: const {'ecd_set': '{who} set prettily'},
);

/// Contra words: role terms of its own, and nothing for English figures.
final _contraWords = Dialect(
  name: 'Contra words',
  roles: const {'role1': RoleTerm('heron'), 'role2': RoleTerm('egret')},
);

Dance _borrowingDance() => Dance(
  id: 'd1',
  title: 'Borrowed Robin',
  figures: [
    Figure(
      move: 'ecd_set',
      params: {
        'who': ['role1s'],
        'beats': 4,
      },
    ),
    Figure(move: 'ecd_mad_robin', params: {'beats': 8}),
  ],
  status: DanceStatus.active,
  createdAt: _now,
  updatedAt: _now,
);

void main() {
  testWidgets('the dance detail names a contra dance\'s borrowed English '
      'figure in the English dialect, with the contra role terms', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repos = openTestRepositories();
    await repos.dances.create(_borrowingDance());
    final dialects = ValueNotifier(
      DialectsByForm({
        DanceForm.contra: _contraWords,
        DanceForm.ecd: _englishWords,
      }),
    );
    addTearDown(dialects.dispose);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => RepositoriesScope(
          repositories: repos,
          child: ActiveDialectScope.byForm(dialects: dialects, child: child!),
        ),
        home: const DanceDetailScreen(danceId: 'd1'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('herons set prettily'), findsOneWidget);
    expect(find.textContaining('crazy robin'), findsOneWidget);
    expect(find.textContaining('gents'), findsNothing);
  });

  testWidgets('a program that picks a dialect by a name both forms have '
      'still names the borrowed English figure from the active English '
      'dialect', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1400, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repos = openTestRepositories();
    await repos.ensureMigrated();
    final library = DialectLibraryController(repos.settings);
    await library.load();
    addTearDown(library.dispose);
    await repos.dances.create(_borrowingDance());
    final data = await CollectionData.load(repos);
    // The active contra dialect is Larks/Robins; the program picks
    // Leads/Follows by name, which English dances resolve too. The active
    // English dialect, not the program's English pick, names the borrowed
    // figures (the maintainer's decision of 13 December 2026, ADR-010 §9).
    final dialects = ValueNotifier(
      DialectsByForm({
        DanceForm.contra: Dialect.larksRobins,
        DanceForm.ecd: _englishWords,
      }),
    );
    addTearDown(dialects.dispose);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => RepositoriesScope(
          repositories: repos,
          child: DialectLibraryScope(
            libraries: DialectLibraries.withContra(library),
            child: ActiveDialectScope.byForm(dialects: dialects, child: child!),
          ),
        ),
        home: PerformProgramScreen(
          program: Program(
            id: 'p1',
            title: 'Spring Dance',
            slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
            dialectName: 'Leads/Follows',
            createdAt: _now,
            updatedAt: _now,
          ),
          data: data,
          renderer: FigureRenderer(shippedTaxonomies.anyForm),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The program's pick gives the role terms; the English dialect the
    // borrowed figures' words.
    expect(find.textContaining('leads set prettily'), findsOneWidget);
    expect(find.textContaining('crazy robin'), findsOneWidget);
    expect(find.textContaining('larks'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('dialect-quick-switch')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('dialect-quick-switch-Canonical')),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('role1s set prettily'), findsOneWidget);
    expect(find.textContaining('crazy robin'), findsOneWidget);
    expect(library.activeName, isNull);
  });

  testWidgets('Perform for one dance names a borrowed English figure in the '
      'English dialect, with the contra role terms', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1400, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repos = openTestRepositories();
    final libraries = DialectLibraries(repos.settings);
    await libraries.load();
    addTearDown(libraries.dispose);
    final dialects = ValueNotifier(
      DialectsByForm({
        DanceForm.contra: _contraWords,
        DanceForm.ecd: _englishWords,
      }),
    );
    addTearDown(dialects.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => RepositoriesScope(
          repositories: repos,
          child: DialectLibraryScope(
            libraries: libraries,
            child: ActiveDialectScope.byForm(dialects: dialects, child: child!),
          ),
        ),
        home: PerformDanceScreen(
          dance: _borrowingDance(),
          renderer: FigureRenderer(shippedTaxonomies.anyForm),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('herons set prettily'), findsOneWidget);
    expect(find.textContaining('crazy robin'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('dialect-quick-switch')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('dialect-quick-switch-Canonical')),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('role1s set prettily'), findsOneWidget);
    expect(find.textContaining('crazy robin'), findsOneWidget);
    expect(libraries.contra.activeName, isNull);
  });

  testWidgets('the dance editor\'s rows name a borrowed English figure in the '
      'English dialect, with the contra role terms', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 3600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repos = openTestRepositories();
    await repos.dances.create(_borrowingDance());
    final dialects = ValueNotifier(
      DialectsByForm({
        DanceForm.contra: _contraWords,
        DanceForm.ecd: _englishWords,
      }),
    );
    addTearDown(dialects.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => RepositoriesScope(
          repositories: repos,
          child: ActiveDialectScope.byForm(dialects: dialects, child: child!),
        ),
        home: const DanceEditorScreen(danceId: 'd1'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('herons set prettily'), findsOneWidget);
    expect(find.textContaining('crazy robin'), findsOneWidget);
  });

  testWidgets('a figure list\'s wording override preview names a borrowed '
      'figure as its row does', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final drafts = [
      FigureDraft.fromFigure(
        Figure(
          move: 'ecd_set',
          params: {
            'who': ['role1s'],
            'beats': 4,
          },
        ),
      ),
    ];
    final wording = DialectsByForm({
      DanceForm.contra: _contraWords,
      DanceForm.ecd: _englishWords,
    }).wordingFor(DanceForm.contra);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: BorrowedFiguresScope(
              danceForm: DanceForm.contra,
              entryTaxonomy: shippedTaxonomies.forForm(DanceForm.contra),
              wordingDialect: wording,
              child: FigureListEditor(
                drafts: drafts,
                taxonomy: shippedCounterparts.figureTaxonomy(DanceForm.contra),
                phraseStructure: PhraseStructure.standard,
                dialect: _contraWords,
                showWordingOverride: true,
                onChanged: () {},
                onAdd: () {},
                onDelete: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('figure-0-add-wording-override')),
    );
    await tester.pumpAndSettle();

    final preview = find.byKey(
      const ValueKey('figure-0-wording-override-preview'),
    );
    expect(preview, findsOneWidget);
    expect(tester.widget<Text>(preview).data, contains('herons set prettily'));
  });

  testWidgets('a meanwhile side\'s wording override preview names a borrowed '
      'figure as its row does', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 3600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final drafts = [
      FigureDraft.fromFigure(
        Figure.meanwhile(
          figures: [
            Figure(
              move: 'ecd_set',
              params: {
                'who': ['role1s'],
                'beats': 4,
              },
            ),
            Figure(move: 'swing', params: {'who': 'partners', 'beats': 4}),
          ],
          beats: 4,
        ),
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: BorrowedFiguresScope(
              danceForm: DanceForm.contra,
              entryTaxonomy: shippedTaxonomies.forForm(DanceForm.contra),
              wordingDialect: DialectsByForm({
                DanceForm.contra: _contraWords,
                DanceForm.ecd: _englishWords,
              }).wordingFor(DanceForm.contra),
              child: FigureListEditor(
                drafts: drafts,
                taxonomy: shippedCounterparts.figureTaxonomy(DanceForm.contra),
                phraseStructure: PhraseStructure.standard,
                dialect: _contraWords,
                showWordingOverride: true,
                onChanged: () {},
                onAdd: () {},
                onDelete: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
    await tester.pumpAndSettle();
    final add = find.byKey(
      const ValueKey('figure-0-side-0-add-wording-override'),
    );
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();

    final preview = find.byKey(
      const ValueKey('figure-0-side-0-wording-override-preview'),
    );
    expect(preview, findsOneWidget);
    expect(tester.widget<Text>(preview).data, contains('herons set prettily'));
  });

  group('with one form\'s dialect Canonical, the Canonical switch', () {
    final toggle = find.byKey(const ValueKey('dialect-toggle'));

    /// English words for English figures: a name (mad robin, and swat the
    /// flea's target, box the gnat) and a wording (set). Nothing for cast.
    final englishWords = _englishWords.copyWith(
      moves: {..._englishWords.moves, 'ecd_box_the_gnat': 'gnat swat'},
    );

    Dance contraDance(String id, List<Figure> figures) => Dance(
      id: id,
      title: 'Dance $id',
      figures: figures,
      status: DanceStatus.active,
      createdAt: _now,
      updatedAt: _now,
    );

    Future<void> pumpDetail(
      WidgetTester tester,
      Dance dance, {
      DialectsByForm? dialects,
    }) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repos = openTestRepositories();
      await repos.settings.set(kCanonicalFigureTextKey, true);
      await repos.dances.create(dance);
      final notifier = ValueNotifier(
        dialects ??
            DialectsByForm({
              DanceForm.contra: Dialect.canonical,
              DanceForm.ecd: englishWords,
            }),
      );
      addTearDown(notifier.dispose);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => RepositoriesScope(
            repositories: repos,
            child: ActiveDialectScope.byForm(dialects: notifier, child: child!),
          ),
          home: DanceDetailScreen(danceId: dance.id),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(dance.title), findsWidgets);
    }

    testWidgets('is hidden on a dance that borrows nothing', (tester) async {
      await pumpDetail(
        tester,
        contraDance('plain', [
          Figure(move: 'swing', params: {'who': 'partners', 'beats': 16}),
        ]),
      );
      expect(toggle, findsNothing);
    });

    testWidgets('is hidden on a dance whose borrowed figure the English '
        'dialect has no words for', (tester) async {
      await pumpDetail(
        tester,
        contraDance('cast', [
          Figure(move: 'ecd_cast', params: {'beats': 8}),
        ]),
      );
      expect(toggle, findsNothing);
    });

    testWidgets('shows on a dance whose borrowed figure reads in other words, '
        'and turns that figure canonical', (tester) async {
      await pumpDetail(tester, _borrowingDance());
      expect(find.textContaining('crazy robin'), findsOneWidget);
      expect(toggle, findsOneWidget);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.textContaining('crazy robin'), findsNothing);
      expect(find.textContaining('prettily'), findsNothing);
      expect(find.textContaining('mad robin'), findsOneWidget);
    });

    testWidgets('shows for a borrowed figure renamed only', (tester) async {
      await pumpDetail(
        tester,
        contraDance('renamed', [
          Figure(move: 'ecd_mad_robin', params: {'beats': 8}),
        ]),
      );
      expect(toggle, findsOneWidget);
    });

    testWidgets('shows for a borrowed figure reworded only', (tester) async {
      await pumpDetail(
        tester,
        contraDance('reworded', [
          Figure(
            move: 'ecd_set',
            params: {
              'who': ['role1s'],
              'beats': 4,
            },
          ),
        ]),
      );
      expect(toggle, findsOneWidget);
    });

    testWidgets('shows for a borrowed figure reworded only through a wording '
        'branch (a contra figure in an English dance)', (tester) async {
      await pumpDetail(
        tester,
        contraDance('branch', [
          Figure(
            move: 'promenade',
            params: {'who': 'partners', 'singleFile': true, 'beats': 8},
          ),
        ]).copyWith(form: DanceForm.ecd),
        dialects: DialectsByForm({
          DanceForm.contra: Dialect(
            name: 'Contra branches',
            moveWordingBranches: const {
              'promenade': {
                'ordinary':
                    'STROLL {who} {move} {direction} {where} {destination}',
                'singleFile':
                    'FILE {prefix} {move} {direction} {where} {destination}',
              },
            },
          ),
          DanceForm.ecd: Dialect.canonical,
        }),
      );
      expect(find.textContaining('FILE'), findsOneWidget);
      expect(toggle, findsOneWidget);
    });

    testWidgets('shows for a reworded borrowed figure inside a container '
        'only', (tester) async {
      await pumpDetail(
        tester,
        contraDance('container', [
          Figure.meanwhile(
            figures: [
              Figure(move: 'ecd_mad_robin', params: {'beats': 8}),
              Figure(move: 'swing', params: {'who': 'partners', 'beats': 8}),
            ],
            beats: 8,
          ),
        ]),
      );
      expect(find.textContaining('crazy robin'), findsOneWidget);
      expect(toggle, findsOneWidget);
    });

    testWidgets('shows for a borrowed alias whose target is renamed', (
      tester,
    ) async {
      await pumpDetail(
        tester,
        contraDance('alias', [
          Figure(move: 'ecd_swat_the_flea', params: {'beats': 4}),
        ]),
      );
      expect(toggle, findsOneWidget);
    });
  });
}
