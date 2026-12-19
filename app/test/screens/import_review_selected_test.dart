import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/import_io.dart';
import 'package:compendium_app/src/data/import_work_runner.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/import_review_screen.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

/// The import review's cues for what is left to decide (#3131, part 3): a
/// "Review selected" view of the dances an Import would bring in, and a note
/// that dances already brought in with Import and edit stay if you leave.

Dance _dance(String id, String title) => Dance(
  id: id,
  title: title,
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
);

String _archive(List<String> titles) => encodeArchive(
  CompendiumArchive(
    exportedAt: DateTime.utc(2026, 7, 15),
    dances: [for (final (i, t) in titles.indexed) _dance('d$i', t)],
  ),
);

/// Scopes above the Navigator, so Import and edit can push the real editor.
Future<CompendiumRepositories> _pump(
  WidgetTester tester,
  String payload,
) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final repos = openTestRepositories();
  final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
  addTearDown(dialect.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: ActiveDialectScope(notifier: dialect, child: child!),
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              key: const ValueKey('open-import'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ImportReviewScreen(
                    sources: [
                      ImportSource(
                        kind: ImportSourceKind.genericJson,
                        adapterFactory: GenericJsonAdapter.new,
                      ),
                    ],
                    picker: () async => payload,
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey('open-import')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('import-choose-file')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('import-continue')));
  await tester.pumpAndSettle();
  return repos;
}

Finder _row(int i) => find.byKey(ValueKey('import-row-$i'));

void main() {
  setUp(() => importWorkRunner = runImportWorkInline);
  tearDown(() => importWorkRunner = runImportWorkOnWorker);

  testWidgets('Review selected narrows the list to the dances an Import would '
      'bring in, and Show all brings the rest back', (tester) async {
    await _pump(tester, _archive(['Rory', 'Anna', 'Petronella']));
    // Everything is selected: there is nothing to narrow.
    expect(find.byKey(const ValueKey('import-review-selected')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('import-row-1-skip')));
    await tester.pumpAndSettle();
    expect(find.text('Review selected (2)'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('import-review-selected')));
    await tester.pumpAndSettle();
    expect(_row(0), findsOneWidget);
    expect(_row(1), findsNothing);
    expect(_row(2), findsOneWidget);
    // The Import button still counts the whole batch.
    expect(find.text('Will import: 2 dances (of 3)'), findsOneWidget);

    // A row changed while narrowed stays in view, so it can be changed back.
    await tester.tap(find.byKey(const ValueKey('import-row-0-skip')));
    await tester.pumpAndSettle();
    expect(_row(0), findsOneWidget);
    expect(find.text('Will import: 1 dance (of 3)'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('import-review-show-all')));
    await tester.pumpAndSettle();
    expect(_row(1), findsOneWidget);
    expect(find.byKey(const ValueKey('import-review-show-all')), findsNothing);
  });

  testWidgets('a dance brought in with Import and edit is noted, and leaving '
      'says it stays', (tester) async {
    final repos = await _pump(tester, _archive(['Rory', 'Anna']));
    expect(
      find.byKey(const ValueKey('import-already-imported-note')),
      findsNothing,
    );

    await tester.tap(find.byKey(const ValueKey('import-row-0-edit')));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(
      find.text("1 already imported · leaving won't remove it"),
      findsOneWidget,
    );

    // Leaving asks, and says the imported dance stays.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('import-leave-dialog')),
        matching: find.textContaining(
          'The 1 dance you already imported stays in your collection.',
        ),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    final titles = (await tester.runAsync(
      repos.dances.listAll,
    ))!.map((d) => d.title).toList();
    expect(titles, ['Rory']);
  });

  testWidgets('while narrowed, the tools that choose rows wait for Show all', (
    tester,
  ) async {
    // A title in a script the duplicate check can't compare brings up the
    // bulk controls (#3119).
    await _pump(tester, _archive(['Rory', 'ジグ', 'Anna']));
    const bulk = ValueKey('import-bulk-skip-ambiguous');
    expect(find.byKey(bulk), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('import-row-2-skip')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('import-review-selected')));
    await tester.pumpAndSettle();
    expect(find.byKey(bulk), findsNothing);

    await tester.tap(find.byKey(const ValueKey('import-review-show-all')));
    await tester.pumpAndSettle();
    expect(find.byKey(bulk), findsOneWidget);
  });

  testWidgets('keyboard focus moves between Review selected and Show all', (
    tester,
  ) async {
    await _pump(tester, _archive(['Rory', 'Anna']));
    await tester.tap(find.byKey(const ValueKey('import-row-1-skip')));
    await tester.pumpAndSettle();

    bool focused(String key) => Focus.of(
      tester.element(
        find
            .descendant(
              of: find.byKey(ValueKey(key)),
              matching: find.byType(Text),
            )
            .first,
      ),
    ).hasFocus;

    // Reach the button from the keyboard, as a keyboard user would.
    final button = find.byKey(const ValueKey('import-review-selected'));
    Focus.of(
      tester.element(
        find.descendant(of: button, matching: find.byType(Text)).first,
      ),
    ).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(focused('import-review-show-all'), isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('import-review-show-all')), findsNothing);
    expect(focused('import-review-selected'), isTrue);
  });

  testWidgets('Review selected is not offered when it would hide only dances '
      'already imported', (tester) async {
    await _pump(tester, _archive(['Rory', 'Anna', 'Petronella']));
    await tester.tap(find.byKey(const ValueKey('import-row-0-edit')));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('import-row-0-imported')), findsOneWidget);
    expect(find.byKey(const ValueKey('import-review-selected')), findsNothing);
  });
}
