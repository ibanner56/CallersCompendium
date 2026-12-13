// Settings ▸ Collection ▸ Figure counts (#2231): one row per dance form,
// offering that form's formats, and a choice that shows at once and is kept.
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:compendium_app/src/data/figure_count_format.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/settings/collection_section.dart';

import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

void main() {
  late PreferenceNotifierSet formats;
  setUp(() => formats = PreferenceNotifierSet());
  tearDown(() => formats.dispose());

  Future<CompendiumRepositories> pump(WidgetTester tester) async {
    final repos = openTestRepositories();
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => RepositoriesScope(
          repositories: repos,
          child: FigureCountFormatScope(
            contra: formats.contra,
            square: formats.square,
            ecd: formats.ecd,
            child: child!,
          ),
        ),
        home: const Scaffold(body: CollectionSection()),
      ),
    );
    await tester.pumpAndSettle();
    return repos;
  }

  Future<void> choose(WidgetTester tester, String form, String wire) async {
    final field = find.byKey(ValueKey('collection-figure-count-$form-field'));
    await tester.ensureVisible(field);
    await tester.tap(field);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(ValueKey('collection-figure-count-$form-$wire')).last,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('each form offers its own formats, its default chosen', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('Figure counts'), findsOneWidget);
    for (final (form, label) in [
      ('contra', 'Beats: 8 beats'),
      ('square', 'In brackets: (8)'),
      ('ecd', 'Bars: 4 bars'),
    ]) {
      expect(
        find.descendant(
          of: find.byKey(ValueKey('collection-figure-count-$form-field')),
          matching: find.text(label),
        ),
        findsWidgets,
        reason: '$form defaults to "$label"',
      );
    }

    final ecd = find.byKey(const ValueKey('collection-figure-count-ecd-field'));
    await tester.ensureVisible(ecd);
    await tester.tap(ecd);
    await tester.pumpAndSettle();
    for (final wire in ['bars', 'beats', 'bar_range']) {
      expect(
        find.byKey(ValueKey('collection-figure-count-ecd-$wire')),
        findsWidgets,
      );
    }
    expect(
      find.byKey(const ValueKey('collection-figure-count-ecd-number')),
      findsNothing,
      reason: 'an English dance is counted in bars or beats, not bare numbers',
    );
  });

  testWidgets('a choice shows at once and is stored for that form only', (
    tester,
  ) async {
    final repos = await pump(tester);
    await choose(tester, 'contra', 'parenthesized');
    expect(formats.contra.value, FigureCountFormat.parenthesized);
    expect(formats.square.value, FigureCountFormat.parenthesized);
    expect(formats.ecd.value, FigureCountFormat.bars);
    expect(
      await repos.settings.get(kFigureCountFormatContraKey),
      'parenthesized',
    );
    expect(await repos.settings.get(kFigureCountFormatSquareKey), isNull);

    await choose(tester, 'ecd', 'bar_range');
    expect(formats.ecd.value, FigureCountFormat.barRange);
    expect(await repos.settings.get(kFigureCountFormatEcdKey), 'bar_range');
  });

  group('a stored format', () {
    test('reads back as the format it names', () {
      for (final form in DanceForm.values) {
        for (final format in figureCountFormatsFor(form)) {
          expect(figureCountFormatFromStored(form, format.wireName), format);
        }
      }
    });

    test('that the form does not offer, or that is not one, is the form\'s '
        'default', () {
      expect(
        figureCountFormatFromStored(DanceForm.ecd, 'number'),
        FigureCountFormat.bars,
      );
      expect(
        figureCountFormatFromStored(DanceForm.contra, 'bar_range'),
        FigureCountFormat.beats,
      );
      expect(
        figureCountFormatFromStored(DanceForm.square, 7),
        FigureCountFormat.parenthesized,
      );
      expect(
        figureCountFormatFromStored(DanceForm.contra, null),
        FigureCountFormat.beats,
      );
    });

    test('each form has its own key', () {
      expect({
        for (final form in DanceForm.values) figureCountFormatKey(form),
      }, hasLength(DanceForm.values.length));
    });
  });
}

/// The three forms' notifiers, as the app holds them.
class PreferenceNotifierSet {
  final contra = figureCountFormatNotifier(DanceForm.contra);
  final square = figureCountFormatNotifier(DanceForm.square);
  final ecd = figureCountFormatNotifier(DanceForm.ecd);

  void dispose() {
    contra.dispose();
    square.dispose();
    ecd.dispose();
  }
}
