import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import 'package:compendium_app/src/export/dance_pdf.dart';
import 'package:compendium_app/src/export/json_export.dart';
import 'package:compendium_app/src/export/share_file.dart';
import 'package:compendium_app/src/diagnostics/crash_reporter.dart';
import 'package:compendium_app/src/diagnostics/error_log.dart';
import 'package:compendium_app/src/widgets/dance_export_menu.dart';

import 'support/l10n_harness.dart';

final _now = DateTime.utc(2026, 1, 1);

/// A [FigureRenderer] spy that counts calls to [render] vs [renderSummary] while
/// delegating to the real implementation, so a test can assert which path an
/// export takes (#457 regression guard).
class _SpyRenderer extends FigureRenderer {
  _SpyRenderer() : super(contraTaxonomy);

  int renderCalls = 0;
  int renderSummaryCalls = 0;

  @override
  String render(Figure figure, Dialect dialect, {bool decimals = false}) {
    renderCalls++;
    return super.render(figure, dialect, decimals: decimals);
  }

  @override
  String renderSummary(
    Figure figure,
    Dialect dialect, {
    bool verbose = false,
    bool decimals = false,
  }) {
    renderSummaryCalls++;
    return super.renderSummary(
      figure,
      dialect,
      verbose: verbose,
      decimals: decimals,
    );
  }
}

/// A [FigureRenderer] spy that records every string passed to
/// [renderFreeText] (issue #619 regression guard: the figure-note PDF path
/// must call renderFreeText on the note, not print it verbatim).
class _FreeTextSpyRenderer extends FigureRenderer {
  _FreeTextSpyRenderer() : super(contraTaxonomy);

  final List<String> freeTextCalls = [];

  @override
  String renderFreeText(String text, Dialect dialect) {
    freeTextCalls.add(text);
    return super.renderFreeText(text, dialect);
  }
}

Dance _dance({
  String title = 'Rory O\'More',
  List<String> authorIds = const [],
  List<Figure> figures = const [],
  String callingNotes = '',
  DanceStatus status = DanceStatus.active,
}) => Dance(
  id: 'd1',
  title: title,
  authorIds: authorIds,
  figures: figures,
  callingNotes: callingNotes,
  status: status,
  createdAt: _now,
  updatedAt: _now,
);

Future<void> _pumpMenu(
  WidgetTester tester,
  Dance dance, {
  Dialect? dialect,
  List<String> authorNames = const [],
  String statusLabel = 'Active',
  Set<DanceShareField> fields = DanceShareField.allExceptTunes,
  Map<String, PublishedSource> sourcesById = const {},
}) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: Scaffold(
        appBar: AppBar(
          actions: [
            DanceExportMenu(
              dance: dance,
              dialect: dialect ?? Dialect.canonical,
              authorNames: authorNames,
              formationLabel: 'Duple improper',
              levelLabel: 'Intermediate',
              statusLabel: statusLabel,
              fields: fields,
              sourcesById: sourcesById,
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Copies the dance card via the menu and returns the text placed on the
/// clipboard (the same [danceToPlainText] output the share action uses).
Future<String?> _copyAndReadClipboard(
  WidgetTester tester,
  Dance dance, {
  String statusLabel = 'Active',
}) async {
  String? clipboardText;
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboardText = (call.arguments as Map)['text'] as String?;
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );

  await _pumpMenu(tester, dance, statusLabel: statusLabel);
  await tester.tap(find.byKey(const ValueKey('dance-export-menu')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Copy dance'));
  await tester.pumpAndSettle();
  return clipboardText;
}

void main() {
  // Pin the platform seam: `Platform.isLinux` is true on a Linux runner.
  final realBundleShareUnsupported = isBundleShareUnsupported;
  setUp(() => isBundleShareUnsupported = () => false);
  tearDown(() => isBundleShareUnsupported = realBundleShareUnsupported);

  group('DanceExportMenu on Linux', () {
    setUp(() => isBundleShareUnsupported = () => true);

    Future<List<String>> pumpAndPick(
      WidgetTester tester,
      String item, {
      JsonExportChoice choice = JsonExportChoice.share,
    }) async {
      final saved = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            appBar: AppBar(
              actions: [
                DanceExportMenu(
                  dance: _dance(title: 'Linux dance'),
                  dialect: Dialect.canonical,
                  authorNames: const [],
                  formationLabel: 'Duple improper',
                  statusLabel: 'Active',
                  shareInvoker: (_) async =>
                      fail('share_plus cannot carry files on Linux'),
                  jsonExportDelivery: JsonExportDelivery(
                    choicePicker: (_) async => choice,
                    saveInvoker: (json, fileName) async {
                      saved.add(fileName);
                      return JsonSaveResult(
                        path: '/Documents/$fileName',
                        fileName: fileName,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('dance-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(item));
      await tester.pumpAndSettle();
      return saved;
    }

    testWidgets('the dance file action saves a file instead of sharing', (
      tester,
    ) async {
      final saved = await pumpAndPick(tester, 'Save dance file…');

      expect(saved, ['Linux_dance.ccshare']);
      expect(find.byType(SnackBar), findsOneWidget);
    });

    testWidgets('JSON › Share saves a file instead of sharing', (tester) async {
      final saved = await pumpAndPick(tester, 'Export dance as JSON');

      expect(saved, ['Linux_dance.json']);
      expect(find.byType(SnackBar), findsOneWidget);
    });
  });

  group('DanceExportMenu', () {
    testWidgets('is present and labeled in an app bar', (tester) async {
      await _pumpMenu(tester, _dance());

      final menu = find.byKey(const ValueKey('dance-export-menu'));
      expect(menu, findsOneWidget);
      expect(find.byTooltip('Export'), findsOneWidget);
    });

    testWidgets('the control is reachable to assistive tech', (tester) async {
      await _pumpMenu(tester, _dance());

      // Assert accessibility via the semantics tree, not onPressed != null:
      // the export button exposes the "Export" label and a tap action.
      final semantics = tester.getSemantics(find.byTooltip('Export'));
      expect(
        semantics,
        isSemantics(tooltip: 'Export', isButton: true, hasTapAction: true),
      );
    });

    testWidgets('offers share, copy, PDF, and file actions', (tester) async {
      await _pumpMenu(tester, _dance());

      await tester.tap(find.byKey(const ValueKey('dance-export-menu')));
      await tester.pumpAndSettle();

      expect(find.text('Share dance (text)'), findsOneWidget);
      expect(find.text('Share dance file'), findsOneWidget);
      expect(find.text('Copy dance'), findsOneWidget);
      expect(find.text('Export dance as JSON'), findsOneWidget);
      expect(find.text('Export / print PDF'), findsOneWidget);
    });

    testWidgets('file actions stage and share the canonical payload', (
      tester,
    ) async {
      final staged = <String, String>{};
      final shared = <ShareParams>[];
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            appBar: AppBar(
              actions: [
                DanceExportMenu(
                  dance: _dance(title: 'A dance / with unsafe:name'),
                  dialect: Dialect.canonical,
                  authorNames: const [],
                  formationLabel: 'Duple improper',
                  statusLabel: 'Active',
                  bundleFileWriter: (json, fileName) async {
                    staged[fileName] = json;
                    return XFile('/tmp/$fileName');
                  },
                  shareInvoker: (params) async => shared.add(params),
                  jsonExportDelivery: JsonExportDelivery(
                    choicePicker: (_) async => JsonExportChoice.share,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final menu = find.byKey(const ValueKey('dance-export-menu'));
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share dance file'));
      await tester.pumpAndSettle();
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export dance as JSON'));
      await tester.pumpAndSettle();

      expect(
        staged.keys,
        containsAll(<String>[
          'A_dance___with_unsafe_name.ccshare',
          'A_dance___with_unsafe_name.json',
        ]),
      );
      final ccSharePayload =
          jsonDecode(staged['A_dance___with_unsafe_name.ccshare']!)
              as Map<String, dynamic>;
      final jsonPayload =
          jsonDecode(staged['A_dance___with_unsafe_name.json']!)
              as Map<String, dynamic>;
      ccSharePayload.remove('exportedAt');
      jsonPayload.remove('exportedAt');
      expect(ccSharePayload, jsonPayload);
      expect(shared, hasLength(2));
      expect(shared[0].files!.single.path, endsWith('.ccshare'));
      expect(shared[1].files!.single.path, endsWith('.json'));
      expect(shared[0].fileNameOverrides, [
        'A_dance___with_unsafe_name.ccshare',
      ]);
      expect(shared[1].fileNameOverrides, ['A_dance___with_unsafe_name.json']);
      expect(shared[0].sharePositionOrigin, isNotNull);
      expect(shared[1].sharePositionOrigin, isNotNull);
    });

    testWidgets('wide dance export embeds a custom difficulty level', (
      tester,
    ) async {
      final custom = DifficultyLevel(
        id: 'custom-level',
        label: 'Workshop',
        position: 3,
      );
      final staged = <String, String>{};
      final dance = _dance().copyWith(difficultyLevelId: custom.id);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            appBar: AppBar(
              actions: [
                DanceExportMenu(
                  dance: dance,
                  dialect: Dialect.canonical,
                  authorNames: const [],
                  formationLabel: 'Duple improper',
                  statusLabel: 'Active',
                  difficultyLevelFor: (_) => custom,
                  bundleFileWriter: (json, fileName) async {
                    staged[fileName] = json;
                    return XFile('/tmp/$fileName');
                  },
                  shareInvoker: (_) async {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('dance-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share dance file'));
      await tester.pumpAndSettle();

      final payload = jsonDecode(staged.values.single) as Map<String, dynamic>;
      expect(payload['difficultyLevels'], [
        {'id': 'custom-level', 'label': 'Workshop', 'position': 3},
      ]);
    });

    testWidgets('Copy dance puts the rendered card on the clipboard', (
      tester,
    ) async {
      String? clipboardText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboardText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await _pumpMenu(
        tester,
        _dance(
          figures: [
            Figure(move: 'swing', params: {'who': 'role1s', 'beats': 16}),
          ],
        ),
        dialect: Dialect.larksRobins,
        authorNames: const ['Carol Ormand'],
      );

      await tester.tap(find.byKey(const ValueKey('dance-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy dance'));
      await tester.pumpAndSettle();

      expect(clipboardText, isNotNull);
      expect(clipboardText, contains('Rory O\'More'));
      expect(clipboardText, contains('Carol Ormand'));
      // Dialect is applied to the copied card (role token substituted).
      expect(clipboardText, contains('larks swing'));
      expect(find.text('Dance copied to clipboard.'), findsOneWidget);
    });

    testWidgets('Copy dance respects a deselected field (issue #1434)', (
      tester,
    ) async {
      String? clipboardText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboardText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await _pumpMenu(
        tester,
        _dance(),
        authorNames: const ['Carol Ormand'],
        fields: {...DanceShareField.allExceptTunes}
          ..remove(DanceShareField.authors),
      );

      await tester.tap(find.byKey(const ValueKey('dance-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy dance'));
      await tester.pumpAndSettle();

      expect(clipboardText, isNotNull);
      expect(clipboardText, contains('Rory O\'More'));
      expect(clipboardText, isNot(contains('Carol Ormand')));
    });

    group('hook and sources on the dance card (OUT-6)', () {
      final cited = Dance(
        id: 'd1',
        title: 'Cited Reel',
        hook: 'Opens with a pass-through.',
        sourceCitations: [SourceCitation(sourceId: 'src1', page: '12')],
        createdAt: _now,
        updatedAt: _now,
      );
      final book = PublishedSource(
        id: 'src1',
        title: 'Give-and-Take',
        author: 'A. Author',
        year: 1990,
      );

      Future<String?> copy(
        WidgetTester tester,
        Set<DanceShareField> fields,
      ) async {
        String? clipboardText;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              clipboardText = (call.arguments as Map)['text'] as String?;
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        await _pumpMenu(
          tester,
          cited,
          fields: fields,
          sourcesById: {'src1': book},
        );
        await tester.tap(find.byKey(const ValueKey('dance-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Copy dance'));
        await tester.pumpAndSettle();
        return clipboardText;
      }

      testWidgets('are absent by default', (tester) async {
        final text = await copy(tester, DanceShareField.allExceptTunes);
        expect(text, contains('Cited Reel'));
        expect(text, isNot(contains('Opens with a pass-through.')));
        expect(text, isNot(contains('Give-and-Take')));
      });

      testWidgets('appear once selected, with the source resolved', (
        tester,
      ) async {
        final text = await copy(tester, DanceShareField.all);
        expect(text, contains('Hook: Opens with a pass-through.'));
        expect(text, contains('Sources:'));
        expect(text, contains('Give-and-Take — A. Author, 1990 (p. 12)'));
      });
    });

    testWidgets('Export / print PDF carries a selected source (OUT-6)', (
      tester,
    ) async {
      // Byte-size differential, as elsewhere in this suite: the two pumps
      // differ only in whether `sources` is selected. Mutation this catches:
      // dropping `sourceLines` from the buildDancePdf call in exportPdf.
      final cited = Dance(
        id: 'd1',
        title: 'Cited Reel',
        sourceCitations: [SourceCitation(sourceId: 'src1', page: '12')],
        createdAt: _now,
        updatedAt: _now,
      );
      final book = PublishedSource(
        id: 'src1',
        title: 'Give-and-Take, the long-titled collection of contra dances',
        author: 'A. Author',
        year: 1990,
      );

      Future<int> pdfBytes(Set<DanceShareField> fields) async {
        LayoutCallback? layout;
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: Scaffold(
              appBar: AppBar(
                actions: [
                  DanceExportMenu(
                    dance: cited,
                    dialect: Dialect.canonical,
                    authorNames: const [],
                    formationLabel: 'Duple improper',
                    statusLabel: 'Active',
                    fields: fields,
                    sourcesById: {'src1': book},
                    pdfLayouter: ({required name, required onLayout}) async =>
                        layout = onLayout,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('dance-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Export / print PDF'));
        await tester.pumpAndSettle();
        return (await layout!(PdfPageFormat.a4)).length;
      }

      final without = await pdfBytes({DanceShareField.formation});
      final withSources = await pdfBytes({
        DanceShareField.formation,
        DanceShareField.sources,
      });
      expect(withSources, greaterThan(without));
    });

    testWidgets('an active dance omits the Status line from the export', (
      tester,
    ) async {
      final text = await _copyAndReadClipboard(
        tester,
        _dance(status: DanceStatus.active),
        statusLabel: 'Active',
      );

      expect(text, isNotNull);
      // Mirrors the on-screen card, which only banners a non-active status.
      expect(text, isNot(contains('Status:')));
    });

    testWidgets('a non-active dance includes the Status line in the export', (
      tester,
    ) async {
      final text = await _copyAndReadClipboard(
        tester,
        _dance(status: DanceStatus.deprecated),
        statusLabel: 'Deprecated',
      );

      expect(text, isNotNull);
      expect(text, contains('Status: Deprecated'));
    });

    testWidgets('surfaces a SnackBar when sharing throws', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            appBar: AppBar(
              actions: [
                DanceExportMenu(
                  dance: _dance(),
                  dialect: Dialect.canonical,
                  authorNames: const [],
                  formationLabel: 'Duple improper',
                  statusLabel: 'Active',
                  shareInvoker: (params) async =>
                      throw Exception('no share target'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('dance-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share dance (text)'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          "Couldn't share this dance. Your dance is unchanged. Try again.",
        ),
        findsOneWidget,
      );
    });

    testWidgets('surfaces a SnackBar when a referenced tag is missing', (
      tester,
    ) async {
      await _pumpMenu(tester, _dance().copyWith(tagIds: const ['missing-tag']));

      await tester.tap(find.byKey(const ValueKey('dance-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share dance file'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          "Couldn't share this dance. Your dance is unchanged. Try again.",
        ),
        findsOneWidget,
      );
    });

    testWidgets('guards JSON export when a referenced tag is missing', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            appBar: AppBar(
              actions: [
                DanceExportMenu(
                  dance: _dance().copyWith(tagIds: const ['missing-tag']),
                  dialect: Dialect.canonical,
                  authorNames: const [],
                  formationLabel: 'Duple improper',
                  statusLabel: 'Active',
                  jsonExportDelivery: JsonExportDelivery(
                    choicePicker: (_) async => JsonExportChoice.copy,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('dance-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export dance as JSON'));
      await tester.pumpAndSettle();

      expect(
        find.text("Couldn't share this JSON file. Try again."),
        findsOneWidget,
      );
    });

    testWidgets('share receives a non-null sharePositionOrigin', (
      tester,
    ) async {
      ShareParams? captured;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            appBar: AppBar(
              actions: [
                DanceExportMenu(
                  dance: _dance(),
                  dialect: Dialect.canonical,
                  authorNames: const [],
                  formationLabel: 'Duple improper',
                  statusLabel: 'Active',
                  shareInvoker: (params) async => captured = params,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('dance-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share dance (text)'));
      await tester.pumpAndSettle();

      expect(captured, isNotNull);
      expect(captured!.sharePositionOrigin, isNotNull);
    });

    testWidgets('surfaces a SnackBar when the PDF export throws', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            appBar: AppBar(
              actions: [
                DanceExportMenu(
                  dance: _dance(),
                  dialect: Dialect.canonical,
                  authorNames: const [],
                  formationLabel: 'Duple improper',
                  statusLabel: 'Active',
                  pdfLayouter: ({required name, required onLayout}) async =>
                      throw Exception('no printer'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('dance-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export / print PDF'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          "Couldn't export this dance. Your dance is unchanged. Try again.",
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'surfaces a SnackBar when sharing throws an Error, not an Exception',
      (tester) async {
        final sink = _RecordingSink();
        installCaughtErrorLog(sink);
        addTearDown(resetCaughtErrorLogForTesting);

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: Scaffold(
              appBar: AppBar(
                actions: [
                  DanceExportMenu(
                    dance: _dance(),
                    dialect: Dialect.canonical,
                    authorNames: const [],
                    formationLabel: 'Duple improper',
                    statusLabel: 'Active',
                    shareInvoker: (params) async =>
                        throw StateError('no share target'),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('dance-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Share dance (text)'));
        await tester.pumpAndSettle();

        expect(
          find.text(
            "Couldn't share this dance. Your dance is unchanged. Try again.",
          ),
          findsOneWidget,
        );
        expect(sink.sources, ['dance_export_actions.shareText']);
      },
    );

    testWidgets(
      'surfaces a SnackBar when the PDF export throws an Error, not an Exception',
      (tester) async {
        final sink = _RecordingSink();
        installCaughtErrorLog(sink);
        addTearDown(resetCaughtErrorLogForTesting);

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: Scaffold(
              appBar: AppBar(
                actions: [
                  DanceExportMenu(
                    dance: _dance(),
                    dialect: Dialect.canonical,
                    authorNames: const [],
                    formationLabel: 'Duple improper',
                    statusLabel: 'Active',
                    pdfLayouter: ({required name, required onLayout}) async =>
                        throw StateError('no printer'),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('dance-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Export / print PDF'));
        await tester.pumpAndSettle();

        expect(
          find.text(
            "Couldn't export this dance. Your dance is unchanged. Try again.",
          ),
          findsOneWidget,
        );
        expect(sink.sources, ['dance_export_actions.exportPdf']);
      },
    );

    testWidgets('sanitizes the dance title in the PDF print-job name', (
      tester,
    ) async {
      String? capturedName;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            appBar: AppBar(
              actions: [
                DanceExportMenu(
                  dance: _dance(title: 'Rory/O\u0007More: 3\\9'),
                  dialect: Dialect.canonical,
                  authorNames: const [],
                  formationLabel: 'Duple improper',
                  statusLabel: 'Active',
                  pdfLayouter: ({required name, required onLayout}) async =>
                      capturedName = name,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('dance-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export / print PDF'));
      await tester.pumpAndSettle();

      // Path separators and control characters never reach the print-job name.
      expect(capturedName, 'Rory_O_More__3_9');
      expect(capturedName, isNot(contains('/')));
      expect(capturedName, isNot(contains('\\')));
    });

    testWidgets('falls back to "dance" when the title has no safe content', (
      tester,
    ) async {
      String? capturedName;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            appBar: AppBar(
              actions: [
                DanceExportMenu(
                  dance: _dance(title: '///'),
                  dialect: Dialect.canonical,
                  authorNames: const [],
                  formationLabel: 'Duple improper',
                  statusLabel: 'Active',
                  pdfLayouter: ({required name, required onLayout}) async =>
                      capturedName = name,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('dance-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export / print PDF'));
      await tester.pumpAndSettle();

      expect(capturedName, 'dance');
    });
  });

  group('buildDancePdf', () {
    testWidgets('produces a non-empty PDF document', (tester) async {
      final bytes = await buildDancePdf(
        _dance(
          authorIds: ['a1'],
          figures: [
            Figure(move: 'swing', params: {'who': 'partners', 'beats': 16}),
            Figure(move: 'do_si_do', params: {'who': 'partners', 'beats': 8}),
          ],
          callingNotes: 'Teach the swing first.',
        ),
        dialect: Dialect.larksRobins,
        authorNames: const ['Carol Ormand'],
        formationLabel: 'Duple improper',
        levelLabel: 'Intermediate',
        statusLabel: 'Active',
      );

      expect(bytes, isNotEmpty);
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    // Regression (#457): the PDF figure path must use renderSummary(), not the
    // terse render(), so on-screen modifiers survive to the printed card. A bare
    // down-the-hall carries a default turn-couple ender that renderSummary
    // surfaces and render() drops, so the two genuinely differ; a spy renderer
    // asserts the export invoked renderSummary and never render() for the figure.
    // This FAILS if dance_pdf.dart reverts the call site back to render().
    testWidgets('renders figures via renderSummary so modifiers survive (#457)', (
      tester,
    ) async {
      final figure = Figure(move: 'down_the_hall', params: {'beats': 8});
      // Guard: the chosen figure must actually differ between the two renderers,
      // otherwise the spy assertions below would prove nothing.
      final plain = FigureRenderer(contraTaxonomy);
      expect(
        plain.renderSummary(figure, Dialect.canonical),
        isNot(equals(plain.render(figure, Dialect.canonical))),
      );

      final spy = _SpyRenderer();
      final bytes = await buildDancePdf(
        _dance(title: 'Hall Dance', figures: [figure]),
        dialect: Dialect.canonical,
        authorNames: const [],
        formationLabel: 'Duple improper',
        statusLabel: 'Active',
        renderer: spy,
      );

      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      expect(spy.renderSummaryCalls, greaterThan(0));
      expect(spy.renderCalls, 0);
    });

    // #594: a `meanwhile` container (#590) is one figure list element, so the
    // PDF must call renderSummary() exactly ONCE for the whole container (not
    // once per concurrent side) and must build without throwing; the resulting
    // text — asserted separately in the renderer/dance_text unit tests since
    // PDF bytes aren't grep-able — joins the sides with "while" and shows the
    // shared beat count once.
    testWidgets(
      'renders a meanwhile container as a single figure (one renderSummary '
      'call, not one per side)',
      (tester) async {
        final container = Figure.meanwhile(
          figures: [
            Figure(move: 'allemande', params: const {'who': 'role1s'}),
            Figure(move: 'orbit', params: const {'who': 'role2s'}),
          ],
          beats: 8,
        );
        final spy = _SpyRenderer();
        final bytes = await buildDancePdf(
          _dance(title: 'Meanwhile Dance', figures: [container]),
          dialect: Dialect.larksRobins,
          authorNames: const [],
          formationLabel: 'Duple improper',
          statusLabel: 'Active',
          renderer: spy,
        );

        expect(String.fromCharCodes(bytes.take(4)), '%PDF');
        // Exactly one figure list element → exactly one renderSummary call for
        // the whole container's figure row (the container's own text is what
        // the summary walk sees; the recursive per-side render happens inside
        // FigureRenderer._render, not via a second top-level call).
        expect(spy.renderSummaryCalls, 1);
      },
    );

    testWidgets('handles a figureless, note-less dance', (tester) async {
      final bytes = await buildDancePdf(
        _dance(title: 'Stub'),
        dialect: Dialect.canonical,
        authorNames: const [],
        formationLabel: 'Duple improper',
        statusLabel: 'Active',
      );
      expect(bytes, isNotEmpty);
    });

    // The PDF's rendered text is glyph-encoded and stream-compressed, so it
    // can't be grep'd for "Status:". Instead we hold every input constant
    // except the dance's status and pass the SAME non-empty statusLabel to
    // both: the guard omits the Status line for an active dance but keeps it
    // for a non-active one, so the non-active PDF must be strictly larger.
    // If the guard were dropped (active also printing "Status: Active"), the
    // two documents would render identically and this test would fail.
    testWidgets('omits the Status line for an active dance in the PDF', (
      tester,
    ) async {
      Future<int> pdfLen(DanceStatus status) async {
        final bytes = await buildDancePdf(
          _dance(title: 'Rory O\'More', status: status),
          dialect: Dialect.canonical,
          authorNames: const [],
          formationLabel: 'Duple improper',
          statusLabel: 'Deprecated',
        );
        expect(String.fromCharCodes(bytes.take(4)), '%PDF');
        return bytes.length;
      }

      final activeLen = await pdfLen(DanceStatus.active);
      final nonActiveLen = await pdfLen(DanceStatus.deprecated);

      expect(nonActiveLen, greaterThan(activeLen));
    });

    // The PDF text is glyph-encoded + stream-compressed, so it can't be grep'd
    // for "(assumed)". Mirroring the Status-line strategy: hold every input
    // constant except the figure's assumedSubject flag. The assumed PDF embeds
    // the extra "(assumed)" marker text, so it must be strictly larger — proof
    // the marker reaches the PDF surface (#460). A robustness check too: an
    // untrusted assumed figure must never crash the export.
    testWidgets('a parser-assumed subject enlarges the PDF export (#460)', (
      tester,
    ) async {
      Future<int> pdfLen({required bool assumed}) async {
        final bytes = await buildDancePdf(
          _dance(
            figures: [
              Figure(
                move: 'allemande',
                params: const {'who': 'neighbors', 'hand': 'left', 'beats': 8},
                assumedSubject: assumed,
              ),
            ],
          ),
          dialect: Dialect.canonical,
          authorNames: const [],
          formationLabel: 'Duple improper',
          statusLabel: 'Active',
        );
        expect(String.fromCharCodes(bytes.take(4)), '%PDF');
        return bytes.length;
      }

      final statedLen = await pdfLen(assumed: false);
      final assumedLen = await pdfLen(assumed: true);

      expect(assumedLen, greaterThan(statedLen));
    });

    // Regression for issue #619: figure.note is the only free-text field not
    // routed through renderFreeText, so a canonical role token leaked verbatim
    // into the printed PDF instead of following the export's active dialect.
    // The PDF text itself can't be grep'd (glyph-encoded + compressed), so a
    // spy renderer asserts the note string actually reaches renderFreeText.
    testWidgets('renders the figure note via renderFreeText (#619)', (
      tester,
    ) async {
      final spy = _FreeTextSpyRenderer();
      final bytes = await buildDancePdf(
        _dance(
          figures: [
            Figure(
              move: 'allemande',
              params: {'who': 'role2s', 'travel': 1.0},
              note: 'role2s scoop them up',
            ),
          ],
        ),
        dialect: Dialect.larksRobins,
        authorNames: const [],
        formationLabel: 'Duple improper',
        statusLabel: 'Active',
        renderer: spy,
      );

      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      expect(spy.freeTextCalls, contains('role2s scoop them up'));
    });
  });
}

/// Records the `source` of every logged caught error.
class _RecordingSink implements CrashLogSink {
  final List<String> sources = [];

  @override
  void record(Object error, StackTrace? stack, {required String source}) =>
      sources.add(source);
}
