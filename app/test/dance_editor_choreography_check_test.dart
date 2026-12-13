import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart' show testFigure;
import 'package:compendium_rubric/compendium_rubric.dart'
    show FigureDidNotFit, Verification, Works, WorksIfProgressionAssumed;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:compendium_app/l10n/app_localizations_en.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/check_choreography_scope.dart';
import 'package:compendium_app/src/data/choreography_check.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/dance_editor_screen.dart';

import 'support/dance_editor_setup.dart';
import 'support/l10n_harness.dart';
import 'support/test_repositories.dart';

/// The experimental choreography check in the dance editor (#1031): the chip
/// under the figure list checks the dance as Save would store it now.

final _l10n = AppLocalizationsEn();
final _now = DateTime.utc(2026, 1, 1);
const _chip = ValueKey('editor-choreography-check');

Figure _swing(String who) =>
    testFigure(move: 'swing', params: {'who': who, 'beats': 8});

Future<CompendiumRepositories> _reposWith(Dance dance) async {
  final repos = openTestRepositories();
  await repos.dances.create(dance);
  return repos;
}

Dance _dance({DanceForm form = DanceForm.contra}) => Dance(
  id: 'd1',
  title: 'Original',
  form: form,
  figures: [_swing('neighbors'), _swing('partners')],
  createdAt: _now,
  updatedAt: _now,
);

Future<void> _pumpEditor(
  WidgetTester tester,
  CompendiumRepositories repos, {
  required bool checkChoreography,
}) async {
  await tester.binding.setSurfaceSize(const Size(1200, 3600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
  addTearDown(dialect.dispose);
  final check = ValueNotifier<bool>(checkChoreography);
  addTearDown(check.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: ActiveDialectScope(
          notifier: dialect,
          child: CheckChoreographyScope(notifier: check, child: child!),
        ),
      ),
      home: const DanceEditorScreen(danceId: 'd1'),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  late ChoreographyCheckRunner realRunner;
  setUp(() => realRunner = choreographyCheckRunner);
  tearDown(() => choreographyCheckRunner = realRunner);

  /// Answers every check with [result] and records the dances asked about.
  List<Dance> answer(Verification result) {
    final asked = <Dance>[];
    choreographyCheckRunner = (dance) async {
      asked.add(dance);
      return result;
    };
    return asked;
  }

  testWidgets('no chip while the switch is off', (tester) async {
    final asked = answer(const Works());
    await _pumpEditor(
      tester,
      await _reposWith(_dance()),
      checkChoreography: false,
    );
    expect(find.byKey(_chip), findsNothing);
    expect(asked, isEmpty);
  });

  testWidgets('no chip for a dance that is not a contra', (tester) async {
    final asked = answer(const Works());
    await _pumpEditor(
      tester,
      await _reposWith(_dance(form: DanceForm.square)),
      checkChoreography: true,
    );
    expect(find.byKey(_chip), findsNothing);
    expect(asked, isEmpty);
  });

  testWidgets('checks the draft, and says what it found', (tester) async {
    final asked = answer(const Works());
    await _pumpEditor(
      tester,
      await _reposWith(_dance()),
      checkChoreography: true,
    );
    expect(find.byKey(_chip), findsOneWidget);
    expect(find.text(_l10n.danceCheckWorks), findsOneWidget);
    expect(asked, hasLength(1));
    expect(asked.single.form, DanceForm.contra);
    expect(
      [for (final figure in decodedFiguresOf(asked.single)) figure.move],
      ['swing', 'swing'],
    );
  });

  testWidgets('a title edit is not checked again; marking the progression '
      'is', (tester) async {
    final asked = answer(const WorksIfProgressionAssumed([0]));
    await _pumpEditor(
      tester,
      await _reposWith(_dance()),
      checkChoreography: true,
    );
    expect(asked, hasLength(1));

    await tester.enterText(find.byKey(const ValueKey('title-field')), 'New');
    await tester.pumpAndSettle();
    expect(asked, hasLength(1));

    await tester.tap(find.byKey(const ValueKey('figure-1-summary')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-1-progression')));
    await tester.pumpAndSettle();
    expect(asked, hasLength(2));
    expect(
      [for (final f in decodedFiguresOf(asked.last)) f.progression],
      [false, true],
    );
  });

  testWidgets('an empty title or an unfinished phrase structure still '
      'checks, and the editor stays up', (tester) async {
    final asked = answer(const Works());
    await _pumpEditor(
      tester,
      await _reposWith(_dance()),
      checkChoreography: true,
    );
    await tester.enterText(find.byKey(const ValueKey('title-field')), '');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(_chip), findsOneWidget);

    await openDanceEditorSetup(tester);
    final phrase = find.byKey(const ValueKey('phrase-field'));
    await tester.ensureVisible(phrase);
    await tester.enterText(phrase, '4*');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(_chip), findsOneWidget);
    expect(find.text(_l10n.danceCheckWorks), findsOneWidget);
    // Neither edit changes what Rubric reads.
    expect(asked, hasLength(1));
  });

  testWidgets('the sheet names the figure that did not fit', (tester) async {
    answer(const FigureDidNotFit(1));
    await _pumpEditor(
      tester,
      await _reposWith(_dance()),
      checkChoreography: true,
    );
    await tester.ensureVisible(find.byKey(_chip));
    await tester.tap(
      find.descendant(
        of: find.byKey(_chip),
        matching: find.byKey(const ValueKey('choreography-check-chip')),
      ),
    );
    await tester.pumpAndSettle();
    final sheet = find.byKey(const ValueKey('choreography-check-sheet'));
    expect(sheet, findsOneWidget);
    final texts = [
      for (final text in tester.widgetList<Text>(
        find.descendant(of: sheet, matching: find.byType(Text)),
      ))
        text.data ?? '',
    ];
    // The dance's second figure, under its part, as the figure list words
    // it: both swings fill A1 in the default structure.
    expect(texts, contains('A1: partner swing'));
    expect(texts, isNot(contains('A1: neighbor swing')));
  });
}

/// The figures of [dance], which the editor always builds decoded.
List<Figure> decodedFiguresOf(Dance dance) =>
    (dance.figuresSource as DecodedFigures).figures;
