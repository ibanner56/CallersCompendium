import 'dart:convert';

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/import_io.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/import_review_screen.dart';
import 'package:compendium_app/src/widgets/figure_diff_view.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

/// An import's question about figures that use a phrase of the tune again
/// (ADR-014 §7), in the review screen.
void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  String dance(String title, {String heading = 'Last time'}) =>
      '## $title\n\nby Pat Example\nType: English\n\n'
      '- A1  lead up (16 beats)\n- A2  fall back (16 beats)\n'
      '- B1  set (16 beats)\n- B2  turn single (16 beats)\n\n'
      '### $heading\n\n- B2  honor your partner (16 beats)\n\n';

  Future<CompendiumRepositories> review(
    WidgetTester tester,
    String text, {
    List<Figure>? existing,
    Dialect? dialect,
  }) async {
    await tester.binding.setSurfaceSize(const Size(1000, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repos = openTestRepositories();
    if (existing != null) {
      await tester.runAsync(() async {
        // ignore: unused_result
        await repos.choreographers.upsert(
          Choreographer(id: 'pat', name: 'Pat Example'),
        );
        await repos.dances.create(
          Dance(
            id: 'mine',
            title: 'Winter Reel',
            form: DanceForm.ecd,
            authorIds: const ['pat'],
            figures: existing,
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        );
      });
    }
    final active = ValueNotifier<Dialect>(dialect ?? Dialect.larksRobins);
    addTearDown(active.dispose);
    final bytes = Uint8List.fromList(utf8.encode('# My dances\n\n$text'));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => RepositoriesScope(
          repositories: repos,
          child: ActiveDialectScope(notifier: active, child: child!),
        ),
        home: ImportReviewScreen(
          sources: [
            ImportSource(
              kind: ImportSourceKind.textDocument,
              adapterFactory: CsvAdapter.new,
              bytePicker: () async => bytes,
            ),
          ],
          picker: () async => '',
          bytePicker: () async => bytes,
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final key in [
      'import-choose-usr-file',
      'import-continue',
      'csv-continue',
    ]) {
      final button = find.byKey(ValueKey(key));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }
    return repos;
  }

  Finder question(int row, [int passage = 0]) =>
      find.byKey(ValueKey('import-row-$row-passage-$passage'));

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<Map<String, List<Figure>>> imported(
    WidgetTester tester,
    CompendiumRepositories repos,
  ) async {
    await tap(tester, find.byKey(const ValueKey('import-commit-button')));
    final dances = (await tester.runAsync(repos.dances.listAll))!;
    return {
      for (final dance in dances)
        dance.title: (dance.figuresSource as DecodedFigures).figures,
    };
  }

  testWidgets('counts them unless their box is ticked', (tester) async {
    final repos = await review(
      tester,
      '${dance('Winter Reel')}${dance('Paper Lantern')}',
    );
    expect(find.text(l10n.importReviewLeaveOutPassage(1)), findsNWidgets(2));
    expect(
      find.text(l10n.importReviewLeaveOutPassageHint('Last time', 'B2')),
      findsNWidgets(2),
    );
    expect(find.text(l10n.importReviewPassagesNotice(2)), findsOneWidget);
    bool ticked(int row) =>
        tester.widget<CheckboxListTile>(question(row)).value!;
    expect([ticked(0), ticked(1)], [false, false]);

    await tap(tester, question(0));
    expect([ticked(0), ticked(1)], [true, false]);
    await tap(tester, question(1));
    await tap(tester, question(1));
    expect([ticked(0), ticked(1)], [true, false]);

    final dances = await imported(tester, repos);
    expect(dances['Winter Reel']!.last.isUncounted, isTrue);
    expect(dances['Winter Reel']!.where((f) => f.isUncounted), hasLength(1));
    expect(dances['Paper Lantern']!.any((f) => f.isUncounted), isFalse);
  });

  testWidgets('asks nothing of a dance with none', (tester) async {
    await review(tester, dance('Winter Reel', heading: 'Part 2'));
    expect(question(0), findsNothing);
    expect(find.byKey(const ValueKey('import-passages-notice')), findsNothing);
  });

  testWidgets('goes when the dance is skipped, and keeps its answer', (
    tester,
  ) async {
    final repos = await review(tester, dance('Winter Reel'));
    await tap(tester, question(0));
    await tap(tester, find.byKey(const ValueKey('import-row-0-skip')));
    expect(question(0), findsNothing);
    expect(find.byKey(const ValueKey('import-passages-notice')), findsNothing);
    await tap(tester, find.byKey(const ValueKey('import-row-0-create')));
    expect(tester.widget<CheckboxListTile>(question(0)).value, isTrue);
    final dances = await imported(tester, repos);
    expect(dances['Winter Reel']!.last.isUncounted, isTrue);
  });

  testWidgets("shows a long heading's first words, in the reader's terms", (
    tester,
  ) async {
    await review(
      tester,
      dance('Winter Reel', heading: 'When *larks* wait, ${'once more ' * 9}'),
      dialect: Dialect.leadsFollows,
    );
    final hint = tester
        .widgetList<Text>(
          find.descendant(of: question(0), matching: find.byType(Text)),
        )
        .last
        .data!;
    expect(hint, contains('"When leads wait, once'));
    expect(hint, contains('…"'));
    expect(hint, isNot(contains('*')));
    expect(hint, isNot(contains('once more ' * 6)));
  });

  testWidgets('compares the dance with yours as it will be imported', (
    tester,
  ) async {
    final passage = dance('Winter Reel');
    late List<Figure> read;
    {
      final repos = await review(tester, passage);
      await tap(tester, question(0));
      read = (await imported(tester, repos))['Winter Reel']!;
    }
    await tester.pumpWidget(const SizedBox());
    await review(tester, passage, existing: read);
    // A dance you may have already is skipped until you say what to do.
    expect(question(0), findsNothing);
    await tap(
      tester,
      find.byKey(const ValueKey('import-row-0-variation-mine')),
    );
    expect(find.byType(FigureDiffView), findsOneWidget);
    await tap(tester, question(0));
    // Now the two are alike. What was chosen is still what is shown.
    expect(find.byType(FigureDiffView), findsNothing);
    expect(
      find.byKey(const ValueKey('import-row-0-variation-mine')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('import-row-0-variation-linkback')),
      findsOneWidget,
    );
    await tap(tester, question(0));
    expect(find.byType(FigureDiffView), findsOneWidget);
    await tap(tester, question(0));
    // Another choice, and there is no variation of a dance just like it.
    await tap(tester, find.byKey(const ValueKey('import-row-0-link-mine')));
    expect(
      find.byKey(const ValueKey('import-row-0-variation-mine')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('import-row-0-variation-linkback')),
      findsNothing,
    );
  });
}
