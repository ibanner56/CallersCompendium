import 'dart:async';
import 'dart:typed_data';

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/export/calling_card_layout.dart';
import 'package:compendium_app/src/export/calling_card_pdf.dart';
import 'package:compendium_app/src/widgets/calling_card_sheets_prompt_dialog.dart';
import 'package:compendium_app/src/widgets/dances_calling_cards_print_action.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../support/batch_screen_harness.dart';
import '../support/pdf_probe.dart';
import '../support/test_repositories.dart';

final _now = DateTime.utc(2026, 1, 1);

Dance _dance(String id, String title, {List<String> authorIds = const []}) =>
    Dance(
      id: id,
      title: title,
      authorIds: authorIds,
      figures: [
        Figure(move: 'swing', params: {'who': 'partners', 'beats': 16}),
      ],
      createdAt: _now,
      updatedAt: _now,
    );

const _on = CallingCardSettings(enabled: true);

/// A print-dialog stand-in that stays open (its future pending) until the
/// test lays the document out on Letter paper, as the real dialog would.
class _Capture {
  LayoutCallback? onLayout;
  String? name;
  final _closed = Completer<void>();

  Future<void> call({required String name, required LayoutCallback onLayout}) {
    this.name = name;
    this.onLayout = onLayout;
    return _closed.future;
  }

  Future<Uint8List> letter(WidgetTester tester) async {
    final pdf = (await tester.runAsync(
      () async => onLayout!(PdfPageFormat.letter),
    ))!;
    _closed.complete();
    await tester.pumpAndSettle();
    return pdf;
  }
}

Future<void> _openMore(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('batch-more')));
  await tester.pumpAndSettle();
}

Future<void> _printSelected(WidgetTester tester) async {
  await _openMore(tester);
  await tester.tap(find.byKey(const ValueKey('batch-print-calling-cards')));
  await tester.pumpAndSettle();
}

Future<void> _confirm(WidgetTester tester) async {
  await tester.tap(
    find.byKey(const ValueKey('calling-card-sheets-prompt-confirm')),
  );
  // The dances and their people load from the database: real async.
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
}

/// Collection selection mode, More batch actions ▸ Print calling cards.
void main() {
  group('callingCardEntriesForDances', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    List<CallingCardEntry> entries(
      List<Dance> dances, [
      Map<String, String> people = const {},
    ]) => callingCardEntriesForDances(
      dances,
      l10n: l10n,
      peopleNames: people,
      sourcesById: const {},
      levelsById: const {},
      dialects: DialectsByForm.defaults,
      renderer: FigureRenderer(shippedTaxonomies.anyForm),
      canonicalizeDiscouragedTerms: false,
    );

    test('orders the cards by title, accents folded, and numbers none', () {
      final result = entries([
        _dance('d1', 'Charlie'),
        _dance('d2', 'École'),
        _dance('d3', 'alpha'),
      ]);
      expect(result.map((e) => e.dance.title), ['alpha', 'Charlie', 'École']);
      expect(result.map((e) => e.number), everyElement(''));
    });

    test('names the authors it knows, in credit order, and no others', () {
      final result = entries(
        [
          _dance('d1', 'Alpha', authorIds: ['c2', 'gone', 'c1', 'blank']),
        ],
        {'c1': 'Pat Author', 'c2': 'Sam Writer', 'blank': ''},
      );
      expect(result.single.labels.authorNames, ['Sam Writer', 'Pat Author']);
    });
  });

  testWidgets('is not offered while calling cards are off', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance('d1', 'Alpha'));
    await pumpBatchScreen(tester, repos);
    await tester.longPress(find.text('Alpha'));
    await tester.pumpAndSettle();
    await _openMore(tester);
    expect(
      find.byKey(const ValueKey('batch-print-calling-cards')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('batch-export-csv')), findsOneWidget);
  });

  testWidgets('sits directly above Export as CSV', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance('d1', 'Alpha'));
    await pumpBatchScreen(tester, repos, callingCards: _on);
    await tester.longPress(find.text('Alpha'));
    await tester.pumpAndSettle();
    await _openMore(tester);
    final print = tester.getRect(
      find.byKey(const ValueKey('batch-print-calling-cards')),
    );
    final csv = tester.getRect(find.byKey(const ValueKey('batch-export-csv')));
    expect(print.bottom, lessThanOrEqualTo(csv.top));
    expect(csv.top - print.bottom, lessThan(1), reason: 'nothing between');
  });

  testWidgets('prints a card for each selected dance, including one the '
      'search hides, and keeps selection mode open', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance('d1', 'Charlie'));
    await repos.dances.create(_dance('d2', 'Bravo'));
    await repos.dances.create(_dance('d3', 'Alpha'));
    final capture = _Capture();
    await pumpBatchScreen(
      tester,
      repos,
      callingCards: _on,
      callingCardsPdfLayouter: capture.call,
    );

    await tester.longPress(find.text('Charlie'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('batch-checkbox-d3')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('collection-search-field')),
      'Alpha',
    );
    await tester.pumpAndSettle();
    expect(find.text('Charlie'), findsNothing, reason: 'the search hides it');

    await _printSelected(tester);
    expect(
      find.byKey(const ValueKey('calling-card-sheets-prompt')),
      findsOneWidget,
    );
    expect(capture.onLayout, isNull, reason: 'the prompt comes first');
    await _confirm(tester);

    final pdf = await capture.letter(tester);
    expect(pdfPageCount(pdf), 2, reason: 'two of the three dances');
    expect(pdfMediaBox(pdf), (360, 216), reason: 'one card per page');
    expect(capture.name, 'Calling_cards', reason: 'a noun, not a command');
    expect(find.text('2 selected'), findsOneWidget);
  });

  testWidgets('choosing several to a page tiles them on the paper', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance('d1', 'Alpha'));
    await repos.dances.create(_dance('d2', 'Bravo'));
    final capture = _Capture();
    await pumpBatchScreen(
      tester,
      repos,
      callingCards: _on,
      callingCardsPdfLayouter: capture.call,
    );
    await tester.longPress(find.text('Alpha'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('batch-checkbox-d2')));
    await tester.pumpAndSettle();

    await _printSelected(tester);
    await tester.tap(
      find.byKey(const ValueKey('calling-card-sheets-prompt-tiled')),
    );
    await tester.pumpAndSettle();
    await _confirm(tester);

    final pdf = await capture.letter(tester);
    expect(pdfMediaBox(pdf), (612, 792));
    expect(pdfPageCount(pdf), 1);
  });

  testWidgets('cancelling the prompt prints nothing', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance('d1', 'Alpha'));
    final capture = _Capture();
    await pumpBatchScreen(
      tester,
      repos,
      callingCards: _on,
      callingCardsPdfLayouter: capture.call,
    );
    await tester.longPress(find.text('Alpha'));
    await tester.pumpAndSettle();
    await _printSelected(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(capture.onLayout, isNull);
    expect(find.text('1 selected'), findsOneWidget);
  });

  testWidgets('one selected dance prints under its own title', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance('d1', 'Alpha'));
    final capture = _Capture();
    await pumpBatchScreen(
      tester,
      repos,
      callingCards: _on,
      callingCardsPdfLayouter: capture.call,
    );
    await tester.longPress(find.text('Alpha'));
    await tester.pumpAndSettle();
    await _printSelected(tester);
    await _confirm(tester);
    expect(capture.name, 'Alpha');
    expect(pdfPageCount(await capture.letter(tester)), 1);
  });

  testWidgets('says so, and prints nothing, when every selected dance was '
      'deleted meanwhile', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance('d1', 'Alpha'));
    final capture = _Capture();
    await pumpBatchScreen(
      tester,
      repos,
      callingCards: _on,
      callingCardsPdfLayouter: capture.call,
    );
    await tester.longPress(find.text('Alpha'));
    await tester.pumpAndSettle();
    await _printSelected(tester);
    // Deleted while the prompt is open, as a sync from another device might.
    await tester.runAsync(() => repos.dances.softDeleteMany(['d1'], at: _now));
    await _confirm(tester);
    expect(capture.onLayout, isNull);
    expect(
      find.text(
        "None of these dances is in your collection any more, so there's "
        'nothing to print.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a second run does nothing while the print dialog is open', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance('d1', 'Alpha'));
    final capture = _Capture();
    await pumpBatchScreen(
      tester,
      repos,
      callingCards: _on,
      callingCardsPdfLayouter: capture.call,
    );
    await tester.longPress(find.text('Alpha'));
    await tester.pumpAndSettle();
    await _printSelected(tester);
    await _confirm(tester);
    expect(capture.onLayout, isNotNull, reason: 'the dialog is open');

    await _printSelected(tester);
    expect(
      find.byKey(const ValueKey('calling-card-sheets-prompt')),
      findsNothing,
    );

    // Once the dialog closes, printing works again.
    await capture.letter(tester);
    await _printSelected(tester);
    expect(
      find.byKey(const ValueKey('calling-card-sheets-prompt')),
      findsOneWidget,
    );
  });

  testWidgets('the prompt fits a small phone at the largest text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    // On the platform, not a MediaQuery around `home`: the dialog's route
    // builds above `home` and would not see one there.
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => CallingCardSheetsPromptDialog.show(
                context,
                initialOnSheets: false,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final dialog = find.byKey(const ValueKey('calling-card-sheets-prompt'));
    expect(
      MediaQuery.textScalerOf(tester.element(dialog)).scale(10),
      30,
      reason: 'the dialog itself is at 3× text',
    );
    expect(tester.takeException(), isNull, reason: 'no overflow');
    await tester.ensureVisible(
      find.byKey(const ValueKey('calling-card-sheets-prompt-one-per-page')),
    );
    expect(
      find.byKey(const ValueKey('calling-card-sheets-prompt-confirm')),
      findsOneWidget,
    );
  });
}
