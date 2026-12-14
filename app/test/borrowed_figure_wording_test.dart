import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/dialect_library_controller.dart';
import 'package:compendium_app/src/data/dialect_library_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/dance_detail_screen.dart';
import 'package:compendium_app/src/screens/perform_program_screen.dart';
import 'package:compendium_app/src/search/collection_data.dart';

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

  testWidgets('a program that picks a contra dialect by name still names the '
      'borrowed English figure from the active English dialect', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repos = openTestRepositories();
    await repos.ensureMigrated();
    final library = DialectLibraryController(repos.settings);
    await library.load();
    addTearDown(library.dispose);
    await library.upsert(_contraWords);
    await repos.dances.create(_borrowingDance());
    final data = await CollectionData.load(repos);
    // The active contra dialect is Larks/Robins; the program picks Contra
    // words by name. The active English dialect names the borrowed figures.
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
            dialectName: 'Contra words',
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
    expect(find.textContaining('herons set prettily'), findsOneWidget);
    expect(find.textContaining('crazy robin'), findsOneWidget);
    expect(find.textContaining('larks'), findsNothing);
  });
}
