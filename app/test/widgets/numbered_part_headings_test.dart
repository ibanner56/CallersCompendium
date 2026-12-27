import 'dart:convert';
import 'dart:io';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/calling_card_settings_scope.dart';
import 'package:compendium_app/src/data/numbered_part_headings_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/export/json_export.dart';
import 'package:compendium_app/src/screens/dance_detail_screen.dart';
import 'package:compendium_app/src/screens/perform_card.dart';
import 'package:compendium_app/src/widgets/dance_export_menu.dart';
import 'package:compendium_app/src/widgets/dances_calling_cards_print_action.dart';
import 'package:compendium_app/src/widgets/program_export_menu.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../support/figure_lines.dart';
import '../support/l10n_harness.dart';
import '../support/source_scan.dart';
import '../support/test_repositories.dart';

/// "Show numbered headings one way" (ADR-014 §3.2) on every surface that shows
/// a dance to be read, and on none that passes its words on.
void main() {
  final now = DateTime.utc(2026);

  /// A dance with [headings], each above a step.
  Dance danceWith(List<String> headings) => Dance(
    id: 'd1',
    title: 'The Paper Lantern',
    form: DanceForm.ecd,
    phraseStructure: '2*8*3',
    figures: [
      for (final heading in headings) ...[headingLine(heading), leadStep(24)],
    ],
    createdAt: now,
    updatedAt: now,
  );
  final written = danceWith(['First Figure', 'II']);
  final oneWay = danceWith(['Part 1', 'Part 2']);

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    required bool on,
    CompendiumRepositories? repositories,
    Size size = const Size(1200, 1600),
    ValueNotifier<bool>? setting,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    final notifier = setting ?? ValueNotifier(on);
    if (setting == null) addTearDown(notifier.dispose);
    final cards = ValueNotifier(const CallingCardSettings(enabled: true));
    addTearDown(cards.dispose);
    final dialects = ValueNotifier(DialectsByForm.all(Dialect.larksRobins));
    addTearDown(dialects.dispose);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => RepositoriesScope(
          repositories: repositories ?? openTestRepositories(),
          child: ActiveDialectScope.byForm(
            dialects: dialects,
            child: CallingCardSettingsScope(
              notifier: cards,
              child: NumberedPartHeadingsScope(
                notifier: notifier,
                child: child!,
              ),
            ),
          ),
        ),
        home: child,
      ),
    );
    await tester.pumpAndSettle();
  }

  void expectHeadings(List<String> shown, List<String> notShown) {
    for (final text in shown) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    for (final text in notShown) {
      expect(find.text(text), findsNothing, reason: text);
    }
  }

  testWidgets('Perform', (tester) async {
    Widget card(Dance dance) => Scaffold(
      body: PerformCard(
        dance: dance,
        renderer: FigureRenderer(shippedTaxonomies.anyForm),
        dialect: Dialect.larksRobins,
        textScale: 1,
      ),
    );
    await pump(tester, card(written), on: false);
    expectHeadings(['First Figure', 'II'], ['Part 1', 'Part 2']);
    await pump(tester, card(written), on: true);
    expectHeadings(['Part 1', 'Part 2'], ['First Figure', 'II']);
    // Misnumbered, so as written.
    await pump(tester, card(danceWith(['First Figure', 'III'])), on: true);
    expectHeadings(['First Figure', 'III'], ['Part 1', 'Part 3']);
  });

  testWidgets('Perform fits its text again when the setting changes', (
    tester,
  ) async {
    final long = danceWith([
      for (final number in ['First', 'Second', 'Third', 'Fourth'])
        'The $number Figure',
    ]);
    final card = Scaffold(
      body: PerformCard(
        dance: long,
        renderer: FigureRenderer(shippedTaxonomies.anyForm),
        dialect: Dialect.larksRobins,
        textScale: 1,
        autoSize: true,
      ),
    );
    double stepHeight() =>
        tester.getSize(find.textContaining('lead').first).height;
    const phone = Size(400, 800);
    await pump(tester, card, on: false, size: phone);
    final whenOff = stepHeight();
    await pump(tester, card, on: true, size: phone);
    final whenOn = stepHeight();
    // Else the two would fit alike, and this would show nothing.
    expect(whenOn, isNot(moreOrLessEquals(whenOff)));

    final setting = ValueNotifier(true);
    addTearDown(setting.dispose);
    await pump(tester, card, on: true, size: phone, setting: setting);
    expect(stepHeight(), moreOrLessEquals(whenOn));
    setting.value = false;
    await tester.pumpAndSettle();
    expect(find.text('The First Figure'), findsOneWidget);
    expect(stepHeight(), moreOrLessEquals(whenOff));
  });

  testWidgets("a dance's page, and what is stored stays", (tester) async {
    final repositories = openTestRepositories();
    await repositories.dances.create(written);
    const page = DanceDetailScreen(danceId: 'd1');
    await pump(tester, page, on: false, repositories: repositories);
    expectHeadings(['First Figure', 'II'], ['Part 1', 'Part 2']);
    await pump(tester, page, on: true, repositories: repositories);
    expectHeadings(['Part 1', 'Part 2'], ['First Figure', 'II']);
    final stored = await repositories.dances.getById('d1');
    expect(
      [
        for (final figure in (stored!.figuresSource as DecodedFigures).figures)
          if (!figure.isStep) figure.lineText,
      ],
      ['First Figure', 'II'],
    );
  });

  /// What [pdf] draws on its pages: every stream it can unpack.
  List<String> drawn(Uint8List pdf) {
    final found = <String>[];
    for (final m in RegExp(
      r'stream\r?\n([\s\S]*?)\r?\nendstream',
    ).allMatches(latin1.decode(pdf))) {
      try {
        found.add(
          latin1.decode(ZLibDecoder().convert(latin1.encode(m.group(1)!))),
        );
      } on Object {
        // Not a deflate stream.
      }
    }
    return found;
  }

  /// Runs [choose] over [menu], and gives what the document it prints draws.
  Future<List<String>> printed(
    WidgetTester tester,
    Widget Function(
      Future<void> Function({
        required String name,
        required LayoutCallback onLayout,
      })
      layouter,
    )
    menu,
    Future<void> Function() choose, {
    required bool on,
    CompendiumRepositories? repositories,
    Size size = const Size(1200, 1600),
  }) async {
    LayoutCallback? layout;
    await pump(
      tester,
      Scaffold(
        body: menu(({required name, required onLayout}) async {
          layout = onLayout;
        }),
      ),
      on: on,
      repositories: repositories,
      size: size,
    );
    await choose();
    await tester.pumpAndSettle();
    return drawn(
      (await tester.runAsync(() async => layout!(PdfPageFormat.letter)))!,
    );
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// [print] with the setting on makes what a dance with the headings written
  /// one way makes with it off, and with it off prints the author's.
  Future<void> expectPrinted(
    Future<List<String>> Function(Dance dance, {required bool on}) print,
  ) async {
    final expected = await print(oneWay, on: false);
    expect(expected, isNotEmpty);
    expect(await print(written, on: false), isNot(expected));
    expect(await print(written, on: true), expected);
  }

  DanceExportMenu danceMenu(
    Dance dance, {
    Future<void> Function({
      required String name,
      required LayoutCallback onLayout,
    })?
    layouter,
    JsonExportDelivery? delivery,
  }) => DanceExportMenu(
    dance: dance,
    dialect: Dialect.larksRobins,
    authorNames: const [],
    formationLabel: 'Longways',
    statusLabel: 'Active',
    pdfLayouter: layouter,
    jsonExportDelivery: delivery,
  );

  /// The menu of a program with [dance] in it.
  ProgramExportMenu programMenu(
    Dance dance, {
    Future<void> Function({
      required String name,
      required LayoutCallback onLayout,
    })?
    layouter,
    JsonExportDelivery? delivery,
  }) => ProgramExportMenu(
    program: Program(
      id: 'p1',
      title: 'Friday',
      slots: [ProgramSlot(id: 's1', position: 0, danceId: dance.id)],
      createdAt: now,
      updatedAt: now,
    ),
    titleFor: (_) => dance.title,
    danceFor: (_) => dance,
    pdfLayouter: layouter,
    jsonExportDelivery: delivery,
  );

  group('print', () {
    for (final item in ['Export / print PDF', 'Print calling card']) {
      testWidgets("a dance's menu: $item", (tester) async {
        await expectPrinted(
          (dance, {required on}) => printed(
            tester,
            (layouter) => danceMenu(dance, layouter: layouter),
            () async {
              await tap(
                tester,
                find.byKey(const ValueKey('dance-export-menu')),
              );
              await tap(tester, find.text(item));
            },
            on: on,
          ),
        );
      });
    }

    for (final (item, figures, confirm) in [
      (
        'Export / print PDF',
        'program-figures-prompt-set-list-and-figures',
        'program-figures-prompt-confirm',
      ),
      ('Print calling cards', null, 'calling-card-sheets-prompt-confirm'),
    ]) {
      testWidgets("a program's menu: $item", (tester) async {
        await expectPrinted(
          (dance, {required on}) => printed(
            tester,
            (layouter) => programMenu(dance, layouter: layouter),
            () async {
              await tap(
                tester,
                find.byKey(const ValueKey('program-export-menu')),
              );
              await tap(tester, find.text(item));
              if (figures case final key?) {
                await tap(tester, find.byKey(ValueKey(key)));
              }
              await tap(tester, find.byKey(ValueKey(confirm)));
            },
            on: on,
          ),
        );
      });
    }

    testWidgets("a selection's calling cards", (tester) async {
      await expectPrinted((dance, {required on}) async {
        final repositories = openTestRepositories();
        await repositories.dances.create(dance);
        return printed(
          tester,
          (layouter) => Builder(
            builder: (context) => TextButton(
              onPressed: () => printDancesCallingCards(
                context,
                danceIds: const ['d1'],
                source: 'test',
                pdfLayouter: layouter,
              ),
              child: const Text('go'),
            ),
          ),
          () async {
            await tap(tester, find.text('go'));
            await tap(
              tester,
              find.byKey(const ValueKey('calling-card-sheets-prompt-confirm')),
            );
          },
          on: on,
          repositories: repositories,
        );
      });
    });

    testWidgets("a dance's page on a phone", (tester) async {
      await expectPrinted((dance, {required on}) async {
        final repositories = openTestRepositories();
        await repositories.dances.create(dance);
        return printed(
          tester,
          (layouter) => DanceDetailScreen(danceId: 'd1', pdfLayouter: layouter),
          () async {
            await tap(
              tester,
              find.byKey(const ValueKey('dance-actions-overflow')),
            );
            await tap(
              tester,
              find.byKey(const ValueKey('overflow-export-pdf')),
            );
          },
          size: const Size(360, 1200),
          on: on,
          repositories: repositories,
        );
      });
    });
  });

  // What goes to be read back has the author's words, and so do the editor and
  // a comparison of two copies. Those are many ways out, so this holds the ways
  // in: every place that rewords headings is one that shows or prints a dance.
  test('nothing else rewords headings', () {
    const shows = {
      'lib/src/data/numbered_part_headings_scope.dart': 1, // figuresFor
      'lib/src/screens/dance_detail_screen.dart': 2, // the page, its printing
      'lib/src/screens/perform_card.dart': 2, // Perform, and how it fits
      'lib/src/screens/settings/collection_section.dart': 1, // the switch
      'lib/src/widgets/calling_card_print.dart': 1,
      'lib/src/widgets/dance_export_actions.dart': 1, // _exportPdf
      'lib/src/widgets/dance_export_menu.dart': 1, // hands it to the one above
      'lib/src/widgets/dances_calling_cards_print_action.dart': 1,
      'lib/src/widgets/program_export_menu.dart': 3, // its PDF, its cards
    };
    // By name, so a function handed on (`map(danceWith…)`) counts too.
    final use = RegExp(
      r'\b(?:withNumberedPartHeadings|danceWithNumberedPartHeadings'
      r'|partHeadingNumber'
      r'|NumberedPartHeadingsScope\s*\.\s*(?:of|figuresFor))\b',
    );
    final found = <String, int>{};
    for (final lib in [
      'lib',
      for (final package in Directory('../packages').listSync())
        '${package.path}/lib',
    ]) {
      if (!Directory(lib).existsSync()) continue;
      for (final file in Directory(lib).listSync(recursive: true)) {
        final path = file.path.replaceAll(r'\', '/');
        if (file is! File || !path.endsWith('.dart')) continue;
        // Where they are defined.
        if (path.endsWith('compendium_core/lib/src/model/part_headings.dart')) {
          continue;
        }
        final uses = use.allMatches(codeOnly(file.readAsStringSync())).length;
        if (uses > 0) found[path] = uses;
      }
    }
    expect(found, shows);
  });

  testWidgets("a program's copied text has the author's words", (tester) async {
    final copied = _copied(tester);
    await pump(tester, Scaffold(body: programMenu(written)), on: true);
    await tap(tester, find.byKey(const ValueKey('program-export-menu')));
    await tap(tester, find.text('Copy set list'));
    await tap(
      tester,
      find.byKey(const ValueKey('program-figures-prompt-set-list-and-figures')),
    );
    await tap(
      tester,
      find.byKey(const ValueKey('program-figures-prompt-confirm')),
    );
    expect(copied(), contains('First Figure'));
    expect(copied(), isNot(contains('Part 1')));
  });

  testWidgets("copied text can be read back, so it has the author's words", (
    tester,
  ) async {
    final copied = _copied(tester);
    await pump(tester, Scaffold(body: danceMenu(written)), on: true);
    await tap(tester, find.byKey(const ValueKey('dance-export-menu')));
    await tap(tester, find.text('Copy dance'));
    expect(copied(), contains('First Figure'));
    expect(copied(), isNot(contains('Part 1')));
  });

  group("a file to share goes to be stored, so it has the author's words", () {
    // Where a share sheet can't carry a file it is saved, which a test can read.
    setUp(() {
      final before = isBundleShareUnsupported;
      isBundleShareUnsupported = () => true;
      addTearDown(() => isBundleShareUnsupported = before);
    });

    /// The figures of the dance in the file that [item] of the menu at [key]
    /// saves.
    Future<List<Figure>> shared(
      WidgetTester tester,
      Widget Function(JsonExportDelivery delivery) menu, {
      required String key,
      required String item,
    }) async {
      String? saved;
      final delivery = JsonExportDelivery(
        saveInvoker: (json, fileName) async {
          saved = json;
          return JsonSaveResult(path: '', fileName: fileName);
        },
      );
      await pump(tester, Scaffold(body: menu(delivery)), on: true);
      await tap(tester, find.byKey(ValueKey(key)));
      await tap(tester, find.text(item));
      final dance = decodeArchive(saved!).archive.dances.single;
      return (dance.figuresSource as DecodedFigures).figures;
    }

    testWidgets("a dance's", (tester) async {
      final figures = await shared(
        tester,
        (delivery) => danceMenu(written, delivery: delivery),
        key: 'dance-export-menu',
        item: 'Save dance file…',
      );
      expect(figures, (written.figuresSource as DecodedFigures).figures);
    });

    testWidgets("a program's", (tester) async {
      final figures = await shared(
        tester,
        (delivery) => programMenu(written, delivery: delivery),
        key: 'program-export-menu',
        item: 'Save program file…',
      );
      expect(figures, (written.figuresSource as DecodedFigures).figures);
    });
  });
}

/// Gives the text last put on the clipboard.
String? Function() _copied(WidgetTester tester) {
  String? copied;
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      copied = (call.arguments as Map)['text'] as String?;
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return () => copied;
}
