import 'dart:convert';

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/import_io.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/export/export_labels_l10n.dart';
import 'package:compendium_app/src/screens/import_review_screen.dart';
import 'package:compendium_app/src/search/facet_labels.dart';
import 'package:compendium_app/src/widgets/app_dropdown_field.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../figures_support.dart';
import '../support/dropdown.dart';
import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

const _markdown = '''
# My dances

## Rory's Reel

by Pat Example
Formation: Becket (CW)
Music: Any reel

- A1 (8) Neighbor balance & swing
- (8) Long lines forward and back

## Second Dance

Formation: Improper

1. A1 (16) Neighbor swing
''';

/// Import ▸ your own text or Markdown file (#2330), end to end in the review
/// screen.
void main() {
  Future<CompendiumRepositories> pump(
    WidgetTester tester,
    Uint8List bytes, {
    ValueListenable<Locale>? locale,
  }) async {
    await tester.binding.setSurfaceSize(const Size(1000, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repos = openTestRepositories();
    final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
    addTearDown(dialect.dispose);
    Widget app(Locale? appLocale) => MaterialApp(
      locale: appLocale,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: ActiveDialectScope(notifier: dialect, child: child!),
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
    );
    await tester.pumpWidget(
      locale == null
          ? app(null)
          : ValueListenableBuilder<Locale>(
              valueListenable: locale,
              builder: (context, value, _) => app(value),
            ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('import-choose-usr-file')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('import-continue')));
    await tester.pumpAndSettle();
    return repos;
  }

  CsvColumnMapping? columnValue(WidgetTester tester, int i) => tester
      .widget<AppDropdownField<CsvColumnMapping>>(
        find.byKey(ValueKey('csv-column-$i')),
      )
      .initialValue;

  testWidgets('maps the labels, keeps an unmapped one in the notes with its '
      'label, and imports with no provenance', (tester) async {
    final repos = await pump(
      tester,
      Uint8List.fromList(utf8.encode(_markdown)),
    );

    expect(find.text('Map labels'), findsOneWidget);
    // The separator and header row are fixed for a text file.
    expect(find.byKey(const ValueKey('csv-separator')), findsNothing);
    expect(find.byKey(const ValueKey('csv-has-header')), findsNothing);
    // Title, Author, Formation, Music, Calling notes, Figures.
    expect(
      columnValue(tester, 0),
      const CsvColumnMapping(CsvColumnTarget.title),
    );
    expect(
      columnValue(tester, 1),
      const CsvColumnMapping(CsvColumnTarget.authors),
    );
    expect(
      columnValue(tester, 2),
      const CsvColumnMapping(CsvColumnTarget.formation),
    );
    expect(columnValue(tester, 3), CsvColumnMapping.labelledNotes);
    expect(find.text('Calling notes, with the label'), findsOneWidget);
    expect(
      columnValue(tester, 5),
      const CsvColumnMapping(CsvColumnTarget.figures),
    );

    await chooseType(tester);
    await tester.tap(find.byKey(const ValueKey('csv-continue')));
    await tester.pumpAndSettle();
    expect(find.text("Rory's Reel"), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    await tester.pumpAndSettle();

    final dances = (await tester.runAsync(repos.dances.listAll))!;
    expect(
      dances.map((d) => d.title),
      unorderedEquals(["Rory's Reel", 'Second Dance']),
    );
    final rory = dances.firstWhere((d) => d.title == "Rory's Reel");
    expect(rory.formation.shape, FormationShape.becketCw);
    expect(rory.callingNotes, 'Music: Any reel');
    expect(rory.provenance, isNull);
    expect(figuresOf(rory), hasLength(2));
    expect(figuresOf(rory).where((f) => f.isCustom), isEmpty);
  });

  testWidgets('choosing where dances start reads the file again: one '
      'dance in ## parts comes in as that one dance', (tester) async {
    const parts =
        "# Rory's Reel\n\n## Figures\n(8) Neighbor swing\n\n"
        '## Variations\n(8) Long lines\n';
    final repos = await pump(tester, Uint8List.fromList(utf8.encode(parts)));
    AppDropdownField<int> start() => tester.widget<AppDropdownField<int>>(
      find.byKey(const ValueKey('text-dance-start')),
    );
    // The guess reads the parts as dances; the file's own choices are its
    // heading levels and blank lines.
    expect(start().initialValue, 2);
    expect(find.text('A ## heading'), findsOneWidget);

    await pickDropdownEntry(
      tester,
      find.byKey(const ValueKey('text-dance-start')),
      'A # heading',
    );
    expect(start().initialValue, 1);

    await chooseType(tester);
    await tester.tap(find.byKey(const ValueKey('csv-continue')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    await tester.pumpAndSettle();
    final dance = (await tester.runAsync(repos.dances.listAll))!.single;
    expect(dance.title, "Rory's Reel");
    // The part that isn't the list of figures keeps its heading.
    final [swing, heading, longLines] = figuresOf(dance);
    expect([swing.move, longLines.move], ['swing', 'long_lines']);
    expect(heading, figureLineOf(FigureLineKind.heading, text: 'Variations'));
  });

  testWidgets('a label the caller mapped keeps its choice when the file is '
      'read from another starting point', (tester) async {
    const parts =
        "# Rory's Reel\nMusic: Any reel\n\n## Figures\n(8) Swing\n\n"
        '## Variations\nMusic: Any jig\n(8) Gypsy\n';
    await pump(tester, Uint8List.fromList(utf8.encode(parts)));
    // Title, Music, Calling notes, Figures.
    expect(columnValue(tester, 1), CsvColumnMapping.labelledNotes);
    await pickDropdownEntry(
      tester,
      find.byKey(const ValueKey('csv-column-1')),
      'Ignore',
    );
    expect(columnValue(tester, 1), CsvColumnMapping.ignore);
    await pickDropdownEntry(
      tester,
      find.byKey(const ValueKey('text-dance-start')),
      'A # heading',
    );
    expect(columnValue(tester, 1), CsvColumnMapping.ignore);
  });

  testWidgets('a label named like a fixed column leaves the fixed columns '
      'alone when the file is read again', (tester) async {
    const parts =
        "# Rory's Reel\n\n## Figures\nTitle: Rory's Reel (2019)\nFigures:\n"
        '(8) Swing\n\n## Variations\n(8) Gypsy\n';
    await pump(tester, Uint8List.fromList(utf8.encode(parts)));
    // Title, Title (label), Figures (label), Calling notes, Figures.
    expect(columnValue(tester, 1), CsvColumnMapping.labelledNotes);
    await pickDropdownEntry(
      tester,
      find.byKey(const ValueKey('csv-column-2')),
      'Ignore',
    );
    await pickDropdownEntry(
      tester,
      find.byKey(const ValueKey('text-dance-start')),
      'A # heading',
    );
    expect(
      columnValue(tester, 0),
      const CsvColumnMapping(CsvColumnTarget.title),
    );
    expect(columnValue(tester, 2), CsvColumnMapping.ignore);
    expect(
      columnValue(tester, 4),
      const CsvColumnMapping(CsvColumnTarget.figures),
    );
    await chooseType(tester);
    expect(
      tester
          .widget<ButtonStyleButton>(find.byKey(const ValueKey('csv-continue')))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('a file with no headings offers no choice of where dances '
      'start', (tester) async {
    await pump(
      tester,
      Uint8List.fromList(utf8.encode('Chorus Jig\n(8) Swing\n')),
    );
    expect(find.byKey(const ValueKey('csv-mapping')), findsOneWidget);
    expect(find.byKey(const ValueKey('text-dance-start')), findsNothing);
  });

  testWidgets('a choice that reads past the dance cap is refused with a '
      'message, and the last reading stays', (tester) async {
    // Three # dances whose notes, read as titles after blank lines, would
    // be one dance more than the cap.
    const perDance = (kMaxTextDocumentDances + 1) ~/ 3 + 1;
    final text = [
      for (var d = 0; d < 3; d++) ...[
        '# Dance $d',
        for (var i = 0; i < perDance; i++) 'N$i\n',
      ],
    ].join('\n');
    await pump(tester, Uint8List.fromList(utf8.encode(text)));
    AppDropdownField<int> start() => tester.widget<AppDropdownField<int>>(
      find.byKey(const ValueKey('text-dance-start')),
    );
    expect(start().initialValue, 1);
    await pickDropdownEntry(
      tester,
      find.byKey(const ValueKey('text-dance-start')),
      'A title after a blank line',
    );
    expect(
      find.byKey(const ValueKey('import-text-unreadable')),
      findsOneWidget,
    );
    // The field shows the reading in use again, not the refused choice.
    final field = tester.state<FormFieldState<int>>(
      find.byKey(const ValueKey('text-dance-start')),
    );
    expect(field.value, 1);
    expect(find.byKey(const ValueKey('csv-mapping')), findsOneWidget);
  });

  testWidgets('a file that is not UTF-8 is refused with a message, and '
      'nothing is mapped', (tester) async {
    await pump(
      tester,
      Uint8List.fromList([0x54, 0x0A, 0x63, 0x61, 0x66, 0xE9]),
    );
    expect(
      find.byKey(const ValueKey('import-text-unreadable')),
      findsOneWidget,
    );
    expect(find.textContaining('UTF-8 text'), findsOneWidget);
    expect(find.byKey(const ValueKey('csv-mapping')), findsNothing);
  });

  testWidgets('a file with too many dances is refused with a message', (
    tester,
  ) async {
    final text = List.generate(
      kMaxTextDocumentDances + 1,
      (i) => '## D$i',
    ).join('\n');
    await pump(tester, Uint8List.fromList(utf8.encode(text)));
    expect(
      find.byKey(const ValueKey('import-text-unreadable')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('csv-mapping')), findsNothing);
  });

  test('the picker offers .txt and .md only, and the file names map to '
      'this source', () {
    final group = importTextDocumentTypeGroup(isLinux: false);
    expect(group.extensions, ['txt', 'md']);
    expect(
      importSourceKindForFileName('Dances.MD'),
      ImportSourceKind.textDocument,
    );
    expect(
      importSourceKindForFileName('notes.txt'),
      ImportSourceKind.textDocument,
    );
    expect(importSourceKindForFileName('notes.docx'), isNull);
  });

  // The text card's Type line read back by the notes import (#2602), in each
  // language the app is in: the card is written in the UI language, and the
  // import reads that language's labels and type names (and English ones). A triple minor and a
  // square are formations two types share, so only the Type line can say
  // which; a type the import did not read would ask for one.
  for (final locale in AppLocalizations.supportedLocales) {
    for (final (form, formation) in const [
      (DanceForm.ecd, Formation(FormationShape.tripleMinor)),
      (DanceForm.square, Formation(FormationShape.square)),
      (DanceForm.contra, Formation(FormationShape.tripleMinor)),
    ]) {
      testWidgets("a ${form.name} dance's text card in $locale comes back as "
          'that type, asking nothing', (tester) async {
        final l10n = lookupAppLocalizations(locale);
        final dance = Dance(
          id: 'd',
          title: 'Rory',
          form: form,
          formation: formation,
          figures: [
            testFigure(
              move: 'swing',
              params: const {'beats': 6},
              note: 'Slowly',
            ),
          ],
          // Of an English dance, whose card then counts in bars of 2 beats.
          meter: '9/8',
          beatsPerBar: 2,
          callingNotes: 'Smile.\n\nAnd bow.',
          walkthrough: 'Walk it.\n\nTwice.',
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        );
        final text = danceToPlainText(
          dance,
          dialect: Dialect.larksRobins,
          authorNames: const [],
          formationLabel: formationLabel(l10n, formation),
          levelLabel: '',
          statusLabel: danceStatusLabel(l10n, dance.status),
          labels: danceExportLabels(l10n),
        );
        final appLocale = ValueNotifier(locale);
        addTearDown(appLocale.dispose);
        // The Type line itself: a square's formation line alone can carry
        // the same word as its type.
        final labels = danceExportLabels(l10n);
        expect(
          text,
          contains('${labels.labelled(labels.form)}${labels.formName(form)}'),
          reason: 'the card has its Type line: $text',
        );
        final repos = await pump(
          tester,
          Uint8List.fromList(utf8.encode(text)),
          locale: appLocale,
        );
        expect(
          find.byKey(const ValueKey('csv-default-form')),
          findsNothing,
          reason: 'the Type line is read, so no type is asked for: $text',
        );
        await tester.tap(find.byKey(const ValueKey('csv-continue')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pumpAndSettle();
        final back = (await tester.runAsync(repos.dances.listAll))!.single;
        expect(back.title, 'Rory');
        expect(back.form, form);
        expect(back.formation.shape, formation.shape);
        expect((back.meter, back.beatsPerBar), ('9/8', dance.beatsPerBar));
        expect(back.callingNotes, endsWith('Smile.\n\nAnd bow.'));
        expect(back.walkthrough, 'Walk it.\n\nTwice.');
        expect(
          [for (final f in figuresOf(back)) (f.beats, f.note)],
          [(6, 'Slowly')],
          reason: text,
        );
      });
    }
  }

  testWidgets('a type read in one language is asked for again when the app '
      'changes to one that does not read it', (tester) async {
    final locale = ValueNotifier(const Locale('da'));
    addTearDown(locale.dispose);
    await pump(
      tester,
      Uint8List.fromList(
        utf8.encode('# Rory\n\nType: Engelsk (ECD)\n\n- (8) Swing\n'),
      ),
      locale: locale,
    );
    expect(find.byKey(const ValueKey('csv-default-form')), findsNothing);
    // French reads its own labels and English, not Danish.
    locale.value = const Locale('fr');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('csv-default-form')), findsOneWidget);
    expect(
      tester
          .widget<ButtonStyleButton>(find.byKey(const ValueKey('csv-continue')))
          .onPressed,
      isNull,
    );
    // And back: Danish reads it again.
    locale.value = const Locale('da');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('csv-default-form')), findsNothing);
  });
}

/// Answers the map-columns step's "Type of dances that don't say" (#2602)
/// with Contra, failing if the step does not ask.
Future<void> chooseType(WidgetTester tester) async {
  final field = find.byKey(const ValueKey('csv-default-form'));
  expect(field, findsOneWidget, reason: 'a file that gives no type asks');
  await tester.ensureVisible(field);
  await tester.tap(field);
  await tester.pumpAndSettle();
  await tester.tap(
    find.byKey(const ValueKey('csv-default-form-option-contra')).last,
  );
  await tester.pumpAndSettle();
}
