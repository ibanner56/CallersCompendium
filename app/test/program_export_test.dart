import 'dart:convert';
import 'dart:io';

import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';

import 'package:compendium_app/src/export/program_pdf.dart';
import 'package:compendium_app/src/export/share_sanitization.dart';
import 'package:compendium_app/src/export/json_export.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:compendium_app/src/data/dance_share_fields_scope.dart';
import 'package:compendium_app/src/data/date_format_scope.dart';
import 'package:compendium_app/src/data/regional_formats.dart';
import 'package:compendium_app/src/diagnostics/crash_reporter.dart';
import 'package:compendium_app/src/diagnostics/error_log.dart';
import 'package:compendium_app/src/widgets/program_export_menu.dart';

import 'support/l10n_harness.dart';
import 'support/pdf_probe.dart';
import 'support/test_repositories.dart';
import 'figures_support.dart';

final _now = DateTime.utc(2026, 1, 1);

Program _program({
  String title = 'Friday Contra',
  String? venueId,
  List<ProgramSlot> slots = const [],
  bool hideAlternates = false,
}) => Program(
  id: 'p1',
  title: title,
  eventDate: DateTime.utc(2026, 3, 9),
  venue: 'Town Hall',
  venueId: venueId,
  band: 'The Ripplers',
  caller: 'Isaac',
  dancerLevel: 'All',
  notes: 'Bring water.',
  slots: slots,
  hideAlternates: hideAlternates,
  createdAt: _now,
  updatedAt: _now,
);

/// A fully-populated linked venue used to prove export-side resolution and the
/// richer PDF venue block.
final _venue = Venue(
  id: 'v1',
  name: 'Grange Hall',
  address1: '123 Main St',
  address2: 'Room 2',
  city: 'Montpelier',
  stateProv: 'VT',
  country: 'USA',
  postalCode: '05602',
  plus4: '1234',
  website: 'https://grange.example',
  sponsor: 'Capital City Grange',
  genericSchedule: '2nd Saturdays',
  price: '\$12',
  contact1Name: 'Pat Caller',
  contact1Phone: '555-0100',
  contact1Email: 'pat@example.com',
);

String? _titles(String id) =>
    const {'d1': 'Rory O\'More', 'd2': 'The Nice Combination'}[id];

final _dances = <String, Dance>{
  'd1': Dance(
    id: 'd1',
    title: 'Rory O\'More',
    authorIds: const [],
    figures: [
      Figure(move: 'swing', params: {'beats': 16, 'who': 'partners'}),
    ],
    sourceCitations: const [],
    customFields: const [],
    createdAt: _now,
    updatedAt: _now,
  ),
  'd2': Dance(
    id: 'd2',
    title: 'The Nice Combination',
    authorIds: const [],
    figures: const [],
    sourceCitations: const [],
    customFields: const [],
    createdAt: _now,
    updatedAt: _now,
  ),
};

Dance? _danceFor(String id) => _dances[id];

Future<void> _pumpMenu(
  WidgetTester tester,
  Program program, {
  Map<String, Venue> venuesById = const {},
  DateFormatSetting? dateFormat,
}) async {
  final notifier = ValueNotifier<DateFormatSetting>(
    dateFormat ?? DateFormatSetting.system,
  );
  addTearDown(notifier.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: DateFormatScope(
        notifier: notifier,
        child: Scaffold(
          appBar: AppBar(
            actions: [
              ProgramExportMenu(
                program: program,
                titleFor: _titles,
                venuesById: venuesById,
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Builds a bundle-capable [ProgramExportMenu] wired with test seams: the bundle
/// is written to [dir] and the share call is captured via [onShare] instead of
/// hitting the OS share sheet.
Widget _shareBundleMenu(
  Program program,
  Map<String, Venue> venuesById,
  Directory dir,
  void Function(ShareParams) onShare, {
  JsonExportChoice? choice = JsonExportChoice.share,
  Future<JsonSaveResult?> Function(String json, String fileName)? saveInvoker,
  JsonClipboardWriter? clipboardWriter,
  DifficultyLevel? Function(String danceId)? difficultyLevelFor,
}) => MaterialApp(
  localizationsDelegates: testLocalizationsDelegates,
  supportedLocales: testSupportedLocales,
  home: Scaffold(
    appBar: AppBar(
      actions: [
        ProgramExportMenu(
          program: program,
          titleFor: _titles,
          venuesById: venuesById,
          danceFor: _danceFor,
          difficultyLevelFor: difficultyLevelFor,
          bundleFileWriter: (json, fileName) async {
            final file = File('${dir.path}/$fileName');
            file.writeAsStringSync(json);
            return XFile(file.path, mimeType: 'application/json');
          },
          shareInvoker: (params) async => onShare(params),
          jsonExportDelivery: JsonExportDelivery(
            choicePicker: (_) async => choice,
            saveInvoker: saveInvoker,
            clipboardWriter: clipboardWriter,
          ),
        ),
      ],
    ),
  ),
);

/// Builds a PDF-capable [ProgramExportMenu] whose print/save call is captured
/// via [onExport] (instead of hitting the OS print dialog), so a test can assert
/// whether a PDF would actually be generated. The real [buildProgramPdf] is not
/// invoked — gating is what these tests verify; the *content* of the sanitized
/// venue fed to the builder is asserted at the unit level over
/// `venuesWithSanitizedContact` / `sanitizeVenueForShare`.
Widget _pdfMenu(
  Program program,
  Map<String, Venue> venuesById,
  void Function() onExport,
) => MaterialApp(
  localizationsDelegates: testLocalizationsDelegates,
  supportedLocales: testSupportedLocales,
  home: Scaffold(
    appBar: AppBar(
      actions: [
        ProgramExportMenu(
          program: program,
          titleFor: _titles,
          venuesById: venuesById,
          pdfLayouter: ({required name, required onLayout}) async => onExport(),
        ),
      ],
    ),
  ),
);

void main() {
  // Pin the platform seam: `Platform.isLinux` is true on a Linux runner, which
  // would route every share below to Save As.
  final realBundleShareUnsupported = isBundleShareUnsupported;
  setUp(() => isBundleShareUnsupported = () => false);
  tearDown(() => isBundleShareUnsupported = realBundleShareUnsupported);

  group('ProgramExportMenu on Linux', () {
    setUp(() => isBundleShareUnsupported = () => true);

    Future<void> openMenu(WidgetTester tester, Widget menu) async {
      await tester.pumpWidget(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
    }

    testWidgets('the program bundle action saves a file instead of sharing', (
      tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('linux_save_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final saved = <String>[];
      await openMenu(
        tester,
        _shareBundleMenu(
          _program(),
          const {},
          dir,
          (_) => fail('share_plus cannot carry files on Linux'),
          saveInvoker: (json, fileName) async {
            saved.add(fileName);
            return JsonSaveResult(
              path: '${dir.path}/$fileName',
              fileName: fileName,
            );
          },
        ),
      );
      expect(find.text('Share program and dances'), findsNothing);
      await tester.tap(find.text('Save program file…'));
      await tester.pumpAndSettle();

      expect(saved, ['Friday_Contra_2026-03-09.ccshare']);
      expect(
        find.text(
          '"Friday_Contra_2026-03-09.ccshare" saved to ${dir.path}/Friday_Contra_2026-03-09.ccshare.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a cancelled Save As shows no snackbar or error', (
      tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('linux_cancel_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      var saves = 0;
      await openMenu(
        tester,
        _shareBundleMenu(
          _program(),
          const {},
          dir,
          (_) => fail('share_plus cannot carry files on Linux'),
          saveInvoker: (json, fileName) async {
            saves++;
            return null;
          },
        ),
      );
      await tester.tap(find.text('Save program file…'));
      await tester.pumpAndSettle();

      expect(saves, 1);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('JSON › Share saves a file instead of sharing', (tester) async {
      final dir = Directory.systemTemp.createTempSync('linux_json_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final saved = <String>[];
      await openMenu(
        tester,
        _shareBundleMenu(
          _program(),
          const {},
          dir,
          (_) => fail('share_plus cannot carry files on Linux'),
          choice: JsonExportChoice.share,
          saveInvoker: (json, fileName) async {
            saved.add(fileName);
            return JsonSaveResult(
              path: '${dir.path}/$fileName',
              fileName: fileName,
            );
          },
        ),
      );
      await tester.tap(find.text('Export as JSON file'));
      await tester.pumpAndSettle();

      expect(saved, ['Friday_Contra_2026-03-09.json']);
      expect(find.byType(SnackBar), findsOneWidget);
    });
  });

  group('ProgramExportMenu', () {
    testWidgets('is present and labeled in an app bar', (tester) async {
      await _pumpMenu(tester, _program());

      final menu = find.byKey(const ValueKey('program-export-menu'));
      expect(menu, findsOneWidget);
      // Labeled (icon + accessible tooltip), not icon-only-color.
      expect(find.byTooltip('Export'), findsOneWidget);
    });

    testWidgets('offers share, copy, and PDF actions', (tester) async {
      await _pumpMenu(tester, _program());

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();

      expect(find.text('Share set list (text)'), findsOneWidget);
      expect(find.text('Copy set list'), findsOneWidget);
      expect(find.text('Export / print PDF'), findsOneWidget);
    });

    testWidgets('Copy set list puts the rendered text on the clipboard', (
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
        _program(
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy set list'));
      await tester.pumpAndSettle();

      expect(clipboardText, isNotNull);
      expect(clipboardText, contains('Friday Contra'));
      expect(clipboardText, contains('1. Rory O\'More'));
      expect(find.text('Set list copied to clipboard.'), findsOneWidget);
    });

    testWidgets('Copy set list names each form when the program mixes '
        'them (ADR-006 S5)', (tester) async {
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
      Future<String?> copy(
        DanceForm secondForm, {
        DanceForm? thirdForm,
        bool thirdDeleted = false,
      }) async {
        clipboardText = null;
        final dances = {
          'd1': _dances['d1']!.copyWith(figures: const []),
          'd2': _dances['d2']!.copyWith(form: secondForm),
          if (thirdForm != null)
            'd3': _dances['d2']!.copyWith(
              title: 'Gone Dance',
              form: thirdForm,
              deletedAt: thirdDeleted ? DateTime.utc(2026, 1, 1) : null,
            ),
        };
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: Scaffold(
              appBar: AppBar(
                actions: [
                  ProgramExportMenu(
                    key: ValueKey((secondForm, thirdForm, thirdDeleted)),
                    program: _program(
                      slots: [
                        ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
                        ProgramSlot(id: 's2', position: 1, danceId: 'd2'),
                        if (thirdForm != null)
                          ProgramSlot(id: 's3', position: 2, danceId: 'd3'),
                      ],
                    ),
                    titleFor: (id) => id == 'd3' ? 'Gone Dance' : _titles(id),
                    danceFor: (id) => dances[id],
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Copy set list'));
        await tester.pumpAndSettle();
        return clipboardText;
      }

      final mixed = await copy(DanceForm.ecd);
      expect(mixed, contains("1. Rory O'More (Contra)"));
      expect(mixed, contains('2. The Nice Combination (English (ECD))'));
      final single = await copy(DanceForm.contra);
      expect(single, contains("1. Rory O'More\n"));
      expect(single, isNot(contains('(Contra)')));

      // A dance in Recently deleted counts for nothing, as on the program
      // screens: it makes no mix of its own…
      final deletedOnly = await copy(
        DanceForm.contra,
        thirdForm: DanceForm.ecd,
        thirdDeleted: true,
      );
      expect(deletedOnly, contains("1. Rory O'More\n"));
      expect(deletedOnly, isNot(contains('(Contra)')));
      expect(deletedOnly, isNot(contains('(English (ECD))')));
      // …and in a program that mixes without it, it names no form.
      final mixedWithDeleted = await copy(
        DanceForm.ecd,
        thirdForm: DanceForm.ecd,
        thirdDeleted: true,
      );
      expect(mixedWithDeleted, contains("1. Rory O'More (Contra)"));
      expect(
        mixedWithDeleted,
        contains('2. The Nice Combination (English (ECD))'),
      );
      expect(mixedWithDeleted, contains('3. Gone Dance'));
      expect(mixedWithDeleted, isNot(contains('Gone Dance (')));
    });

    for (final (setting, expected) in [
      (DateFormatSetting(DateFormatPref.ymd), '2026-03-09'),
      (DateFormatSetting(DateFormatPref.dmy), '09/03/2026'),
      // System default carries the year (PLAT-12).
      (DateFormatSetting.system, '3/9/2026'),
    ]) {
      testWidgets('Copy set list renders the event date per the Date format '
          'setting (${setting.pref.name})', (tester) async {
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

        await _pumpMenu(tester, _program(), dateFormat: setting);
        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Copy set list'));
        await tester.pumpAndSettle();

        expect(clipboardText, contains(expected));
      });
    }

    testWidgets('Copy set list resolves a linked venue name over free text', (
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
        _program(venueId: 'v1'),
        venuesById: {'v1': _venue},
      );

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy set list'));
      await tester.pumpAndSettle();

      expect(clipboardText, isNotNull);
      // The linked venue wins over the free text, but only its public name
      // travels: `Venue.displayName` is `name, address1, city, stateProv,
      // country`, and those seven address columns are classified deviceLocal
      // in the privacy registry, so the export routes the venue through
      // `sanitizeVenueForShare` first (issue #853).
      expect(clipboardText, contains('Grange Hall'));
      expect(clipboardText, isNot(contains('Town Hall')));
      for (final leaked in const [
        '123 Main St',
        'Room 2',
        'Montpelier',
        'VT',
        'USA',
        '05602',
        '1234',
      ]) {
        expect(
          clipboardText,
          isNot(contains(leaked)),
          reason: 'venue address field "$leaked" must not reach a set list',
        );
      }
    });

    testWidgets('Copy set list falls back to free text when link unresolved', (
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

      // venueId set but not present in the loaded map → free text wins.
      await _pumpMenu(tester, _program(venueId: 'v1'));

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy set list'));
      await tester.pumpAndSettle();

      expect(clipboardText, contains('Town Hall'));
    });

    testWidgets('Copy set list omits ALTs when hideAlternates is set', (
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
        _program(
          hideAlternates: true,
          slots: [
            ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
            ProgramSlot(id: 's2', position: 1, danceId: 'd2', isAlt: true),
          ],
        ),
      );

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy set list'));
      await tester.pumpAndSettle();

      expect(clipboardText, isNotNull);
      expect(clipboardText, contains('1. Rory O\'More'));
      expect(clipboardText, isNot(contains('ALT:')));
      expect(clipboardText, isNot(contains('The Nice Combination')));
    });

    testWidgets('surfaces a SnackBar when sharing throws', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            appBar: AppBar(
              actions: [
                ProgramExportMenu(
                  program: _program(),
                  titleFor: _titles,
                  shareInvoker: (params) async =>
                      throw Exception('no share target'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share set list (text)'));
      await tester.pumpAndSettle();

      expect(
        find.text("Couldn't share this set list. Try again."),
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
                ProgramExportMenu(
                  program: _program(),
                  titleFor: _titles,
                  shareInvoker: (params) async => captured = params,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share set list (text)'));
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
                ProgramExportMenu(
                  program: _program(),
                  titleFor: _titles,
                  pdfLayouter: ({required name, required onLayout}) async =>
                      throw Exception('no printer'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export / print PDF'));
      await tester.pumpAndSettle();

      expect(
        find.text("Couldn't export this set list. Try again."),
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
                  ProgramExportMenu(
                    program: _program(),
                    titleFor: _titles,
                    shareInvoker: (params) async =>
                        throw StateError('no share target'),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Share set list (text)'));
        await tester.pumpAndSettle();

        expect(
          find.text("Couldn't share this set list. Try again."),
          findsOneWidget,
        );
        expect(sink.sources, ['program_export_menu._guard']);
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
                  ProgramExportMenu(
                    program: _program(),
                    titleFor: _titles,
                    pdfLayouter: ({required name, required onLayout}) async =>
                        throw StateError('no printer'),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Export / print PDF'));
        await tester.pumpAndSettle();

        expect(
          find.text("Couldn't export this set list. Try again."),
          findsOneWidget,
        );
        expect(sink.sources, ['program_export_menu._guard']);
      },
    );

    testWidgets(
      'offers "Share program and dances" only when danceFor is given',
      (tester) async {
        // Without danceFor: no bundle action.
        await _pumpMenu(tester, _program());
        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        expect(find.text('Share program and dances'), findsNothing);
        // Close the menu.
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();

        // With danceFor: the bundle action appears.
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: Scaffold(
              appBar: AppBar(
                actions: [
                  ProgramExportMenu(
                    program: _program(),
                    titleFor: _titles,
                    danceFor: _danceFor,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        expect(find.text('Share program and dances'), findsOneWidget);
      },
    );

    testWidgets(
      'shares a single .ccshare bundle file with the program + deduped dances',
      (tester) async {
        final dir = Directory.systemTemp.createTempSync('share_bundle_test');
        addTearDown(() => dir.deleteSync(recursive: true));

        ShareParams? captured;
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: Scaffold(
              appBar: AppBar(
                actions: [
                  ProgramExportMenu(
                    program: _program(
                      slots: [
                        ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
                        ProgramSlot(id: 's2', position: 1, text: 'Break'),
                        ProgramSlot(id: 's3', position: 2, danceId: 'd2'),
                        ProgramSlot(id: 's4', position: 3, danceId: 'd1'),
                      ],
                    ),
                    titleFor: _titles,
                    danceFor: _danceFor,
                    bundleFileWriter: (json, fileName) async {
                      final file = File('${dir.path}/$fileName');
                      file.writeAsStringSync(json);
                      return XFile(file.path, mimeType: 'application/json');
                    },
                    shareInvoker: (params) async => captured = params,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Share program and dances'));
        await tester.pumpAndSettle();

        expect(captured, isNotNull);
        expect(captured!.sharePositionOrigin, isNotNull);
        final files = captured!.files!;
        expect(files, hasLength(1));
        expect(files.single.mimeType, 'application/json');
        expect(files.single.path, endsWith('.ccshare'));

        final archive = decodeArchive(
          File(files.single.path).readAsStringSync(),
        ).archive;
        expect(archive.programs.single.id, 'p1');
        expect(archive.dances.map((d) => d.id).toSet(), {'d1', 'd2'});
        expect(archive.dances, hasLength(2));
      },
    );

    group('private custom fields in the program bundle', () {
      final privateField = CustomFieldDef(
        id: 'f-private',
        key: 'secret',
        label: 'Secret',
        type: CustomFieldType.text,
        shareable: false,
      );
      final privateDance = Dance(
        id: 'dp',
        title: 'Has A Secret',
        figures: [
          Figure(move: 'swing', params: {'beats': 16, 'who': 'partners'}),
        ],
        sourceCitations: const [],
        customFields: [
          CustomFieldValue(fieldId: 'f-private', value: 'PRIVATE-VALUE'),
        ],
        createdAt: _now,
        updatedAt: _now,
      );

      Future<({List<String> written, ShareParams? shared})> share(
        WidgetTester tester, {
        CustomFieldDef? Function(String)? customFieldFor,
      }) async {
        final written = <String>[];
        ShareParams? shared;
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: Scaffold(
              appBar: AppBar(
                actions: [
                  ProgramExportMenu(
                    program: _program(
                      slots: [
                        ProgramSlot(id: 's1', position: 0, danceId: 'dp'),
                      ],
                    ),
                    titleFor: _titles,
                    danceFor: (id) => id == 'dp' ? privateDance : null,
                    customFieldFor: customFieldFor,
                    bundleFileWriter: (json, fileName) async {
                      written.add(json);
                      return XFile.fromData(
                        utf8.encode(json),
                        mimeType: 'application/json',
                        name: fileName,
                      );
                    },
                    shareInvoker: (params) async => shared = params,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Share program and dances'));
        await tester.pumpAndSettle();
        return (written: written, shared: shared);
      }

      testWidgets('a resolved private field is omitted from the file', (
        tester,
      ) async {
        final result = await share(
          tester,
          customFieldFor: (id) => id == 'f-private' ? privateField : null,
        );

        expect(result.shared, isNotNull);
        expect(result.written.single, isNot(contains('PRIVATE-VALUE')));
        expect(result.written.single, contains('Has A Secret'));
      });

      testWidgets('without a definition resolver nothing is written', (
        tester,
      ) async {
        final result = await share(tester);

        expect(result.written, isEmpty);
        expect(result.shared, isNull);
        expect(
          find.text(
            "Couldn't share this program. Your program is unchanged. Try again.",
          ),
          findsOneWidget,
        );
      });
    });

    testWidgets('surfaces a SnackBar when the bundle share throws', (
      tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('share_bundle_test');
      addTearDown(() => dir.deleteSync(recursive: true));

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            appBar: AppBar(
              actions: [
                ProgramExportMenu(
                  program: _program(
                    slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
                  ),
                  titleFor: _titles,
                  danceFor: _danceFor,
                  bundleFileWriter: (json, fileName) async {
                    final file = File('${dir.path}/$fileName');
                    file.writeAsStringSync(json);
                    return XFile(file.path, mimeType: 'application/json');
                  },
                  shareInvoker: (params) async =>
                      throw Exception('no share target'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share program and dances'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          "Couldn't share this program. Your program is unchanged. Try again.",
        ),
        findsOneWidget,
      );
    });

    for (final jsonExport in [false, true]) {
      testWidgets(
        '${jsonExport ? 'Export as JSON file' : 'Share program and dances'} '
        'carries a custom level that only an alternate uses, with '
        'hideAlternates',
        (tester) async {
          final dir = Directory.systemTemp.createTempSync('alt_level_test');
          addTearDown(() => dir.deleteSync(recursive: true));
          final customLevel = DifficultyLevel(
            id: 'custom-x',
            label: 'Spicy',
            position: 9,
          );
          _dances['d2x'] = Dance(
            id: 'd2x',
            title: 'Alt Only',
            authorIds: const [],
            figures: const [],
            sourceCitations: const [],
            customFields: const [],
            difficultyLevelId: 'custom-x',
            createdAt: _now,
            updatedAt: _now,
          );
          addTearDown(() => _dances.remove('d2x'));

          ShareParams? captured;
          String? savedJson;
          await tester.pumpWidget(
            _shareBundleMenu(
              _program(
                hideAlternates: true,
                slots: [
                  ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
                  ProgramSlot(
                    id: 's2',
                    position: 1,
                    danceId: 'd2x',
                    isAlt: true,
                  ),
                ],
              ),
              const {},
              dir,
              (p) => captured = p,
              choice: JsonExportChoice.save,
              saveInvoker: (json, fileName) async {
                savedJson = json;
                return JsonSaveResult(
                  path: '${dir.path}/$fileName',
                  fileName: fileName,
                );
              },
              difficultyLevelFor: (danceId) =>
                  danceId == 'd2x' ? customLevel : null,
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('program-export-menu')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.text(
              jsonExport ? 'Export as JSON file' : 'Share program and dances',
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.text(
              "Couldn't share this program. Your program is unchanged. Try again.",
            ),
            findsNothing,
          );
          expect(find.textContaining("Couldn't"), findsNothing);
          final json = jsonExport
              ? savedJson
              : File(captured!.files!.single.path).readAsStringSync();
          expect(json, isNotNull);
          final archive = decodeArchive(json!).archive;
          expect(archive.dances.map((d) => d.id), containsAll(['d1', 'd2x']));
          expect(archive.difficultyLevels.map((l) => l.id), ['custom-x']);
        },
      );
    }

    testWidgets(
      'venue with contacts: consent dialog defaults off; contacts omitted',
      (tester) async {
        final dir = Directory.systemTemp.createTempSync('share_bundle_test');
        addTearDown(() => dir.deleteSync(recursive: true));

        ShareParams? captured;
        await tester.pumpWidget(
          _shareBundleMenu(
            _program(
              venueId: 'v1',
              slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
            ),
            {'v1': _venue},
            dir,
            (p) => captured = p,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Share program and dances'));
        await tester.pumpAndSettle();

        // The dialog offers only the populated contact fields (contact 1),
        // and nothing is shared while it is open.
        expect(
          find.byKey(const ValueKey('venue-contact-share-dialog')),
          findsOneWidget,
        );
        expect(find.text('Contact 1 name'), findsOneWidget);
        expect(find.text('Contact 1 phone'), findsOneWidget);
        expect(find.text('Contact 1 email'), findsOneWidget);
        expect(find.text('Contact 2 name'), findsNothing);
        expect(captured, isNull);

        // Confirm without checking anything -> all contacts cleared.
        await tester.tap(
          find.byKey(const ValueKey('venue-contact-share-confirm')),
        );
        await tester.pumpAndSettle();

        expect(captured, isNotNull);
        final archive = decodeArchive(
          File(captured!.files!.single.path).readAsStringSync(),
        ).archive;
        final venue = archive.venues.single;
        expect(venue.name, 'Grange Hall');
        expect(venue.contact1Name, isNull);
        expect(venue.contact1Phone, isNull);
        expect(venue.contact1Email, isNull);
      },
    );

    testWidgets('venue with contacts: only checked fields are included', (
      tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('share_bundle_test');
      addTearDown(() => dir.deleteSync(recursive: true));

      ShareParams? captured;
      await tester.pumpWidget(
        _shareBundleMenu(
          _program(
            venueId: 'v1',
            slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
          ),
          {'v1': _venue},
          dir,
          (p) => captured = p,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share program and dances'));
      await tester.pumpAndSettle();

      // Opt only the email in.
      await tester.tap(
        find.byKey(const ValueKey('venue-contact-contact1Email')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('venue-contact-share-confirm')),
      );
      await tester.pumpAndSettle();

      expect(captured, isNotNull);
      final venue = decodeArchive(
        File(captured!.files!.single.path).readAsStringSync(),
      ).archive.venues.single;
      expect(venue.contact1Email, 'pat@example.com');
      expect(venue.contact1Name, isNull);
      expect(venue.contact1Phone, isNull);
    });

    testWidgets('venue with contacts: Cancel aborts the share', (tester) async {
      final dir = Directory.systemTemp.createTempSync('share_bundle_test');
      addTearDown(() => dir.deleteSync(recursive: true));

      ShareParams? captured;
      await tester.pumpWidget(
        _shareBundleMenu(
          _program(
            venueId: 'v1',
            slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
          ),
          {'v1': _venue},
          dir,
          (p) => captured = p,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share program and dances'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('venue-contact-share-dialog')),
        findsNothing,
      );
      expect(captured, isNull, reason: 'Cancel aborts the share');
    });

    testWidgets('venue with contacts: dismissing aborts the share', (
      tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('share_bundle_test');
      addTearDown(() => dir.deleteSync(recursive: true));

      ShareParams? captured;
      await tester.pumpWidget(
        _shareBundleMenu(
          _program(
            venueId: 'v1',
            slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
          ),
          {'v1': _venue},
          dir,
          (p) => captured = p,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share program and dances'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('venue-contact-share-dialog')),
        findsOneWidget,
      );

      // Tap the barrier (outside the dialog) to dismiss it.
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('venue-contact-share-dialog')),
        findsNothing,
      );
      expect(captured, isNull, reason: 'dismiss aborts like Cancel');
    });

    testWidgets(
      'venue without contacts: no dialog, venue embedded and shared',
      (tester) async {
        final dir = Directory.systemTemp.createTempSync('share_bundle_test');
        addTearDown(() => dir.deleteSync(recursive: true));

        ShareParams? captured;
        await tester.pumpWidget(
          _shareBundleMenu(
            _program(
              venueId: 'v2',
              slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
            ),
            {
              'v2': Venue(
                id: 'v2',
                name: 'Bare Hall',
                city: 'Montpelier',
                eventName: 'Second Saturday Contra',
              ),
            },
            dir,
            (p) => captured = p,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Share program and dances'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('venue-contact-share-dialog')),
          findsNothing,
        );
        expect(captured, isNotNull);
        final venue = decodeArchive(
          File(captured!.files!.single.path).readAsStringSync(),
        ).archive.venues.single;
        expect(venue.name, 'Bare Hall');
        // Descriptive fields are `shareable` and travel.
        expect(venue.eventName, 'Second Saturday Contra');
        // The address block is classified deviceLocal, so it is stripped
        // unconditionally — there is no consent path for it (issue #853).
        expect(venue.city, isNull);
      },
    );

    testWidgets('no venueId: no dialog and no venue embedded', (tester) async {
      final dir = Directory.systemTemp.createTempSync('share_bundle_test');
      addTearDown(() => dir.deleteSync(recursive: true));

      ShareParams? captured;
      await tester.pumpWidget(
        _shareBundleMenu(
          _program(
            slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
          ),
          const {},
          dir,
          (p) => captured = p,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share program and dances'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('venue-contact-share-dialog')),
        findsNothing,
      );
      expect(captured, isNotNull);
      final archive = decodeArchive(
        File(captured!.files!.single.path).readAsStringSync(),
      ).archive;
      expect(archive.venues, isEmpty);
    });

    testWidgets(
      'PDF export: venue with contacts shows the consent dialog and gates it',
      (tester) async {
        var exports = 0;
        await tester.pumpWidget(
          _pdfMenu(_program(venueId: 'v1'), {'v1': _venue}, () => exports++),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Export / print PDF'));
        await tester.pumpAndSettle();

        // The consent dialog gates the export — no PDF is generated yet, and it
        // offers only the venue's populated contact fields (contact 1).
        expect(
          find.byKey(const ValueKey('venue-contact-share-dialog')),
          findsOneWidget,
        );
        expect(find.text('Contact 1 name'), findsOneWidget);
        expect(find.text('Contact 2 name'), findsNothing);
        expect(exports, 0);

        // Confirm without checking anything -> export proceeds (with a venue
        // whose contacts are all cleared; see the unit tests for the redaction).
        await tester.tap(
          find.byKey(const ValueKey('venue-contact-share-confirm')),
        );
        await tester.pumpAndSettle();
        expect(exports, 1);
      },
    );

    testWidgets('PDF export: opting a field in still proceeds', (tester) async {
      var exports = 0;
      await tester.pumpWidget(
        _pdfMenu(_program(venueId: 'v1'), {'v1': _venue}, () => exports++),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export / print PDF'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('venue-contact-contact1Email')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('venue-contact-share-confirm')),
      );
      await tester.pumpAndSettle();

      expect(exports, 1);
    });

    testWidgets('PDF export: Cancel aborts (no PDF generated)', (tester) async {
      var exports = 0;
      await tester.pumpWidget(
        _pdfMenu(_program(venueId: 'v1'), {'v1': _venue}, () => exports++),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export / print PDF'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('venue-contact-share-dialog')),
        findsNothing,
      );
      expect(exports, 0, reason: 'Cancel aborts the PDF export');
    });

    testWidgets('PDF export: dismissing aborts (no PDF generated)', (
      tester,
    ) async {
      var exports = 0;
      await tester.pumpWidget(
        _pdfMenu(_program(venueId: 'v1'), {'v1': _venue}, () => exports++),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export / print PDF'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('venue-contact-share-dialog')),
        findsOneWidget,
      );

      // Tap the barrier (outside the dialog) to dismiss it.
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('venue-contact-share-dialog')),
        findsNothing,
      );
      expect(exports, 0, reason: 'dismiss aborts like Cancel');
    });

    testWidgets(
      'PDF export: venue without contacts skips the dialog and exports',
      (tester) async {
        var exports = 0;
        await tester.pumpWidget(
          _pdfMenu(_program(venueId: 'v2'), {
            'v2': Venue(id: 'v2', name: 'Bare Hall', city: 'Montpelier'),
          }, () => exports++),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Export / print PDF'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('venue-contact-share-dialog')),
          findsNothing,
        );
        expect(exports, 1);
      },
    );

    testWidgets('PDF export: no venueId skips the dialog and exports', (
      tester,
    ) async {
      var exports = 0;
      await tester.pumpWidget(_pdfMenu(_program(), const {}, () => exports++));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export / print PDF'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('venue-contact-share-dialog')),
        findsNothing,
      );
      expect(exports, 1);
    });
  });

  group('Export as JSON file (issue #853)', () {
    testWidgets('menu lists it between Copy set list and Export / print PDF', (
      tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('share_json_test');
      addTearDown(() => dir.deleteSync(recursive: true));

      await tester.pumpWidget(
        _shareBundleMenu(_program(), const {}, dir, (_) {}),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();

      // Document order of the menu's ListTiles is the order the user sees.
      // The issue specifies the JSON action's position exactly, so assert the
      // whole sequence rather than mere presence.
      final titles = tester
          .widgetList<ListTile>(find.byType(ListTile))
          .map((t) => (t.title! as Text).data)
          .toList();
      expect(titles, const [
        'Share set list (text)',
        'Share program and dances',
        'Copy set list',
        'Export as JSON file',
        'Export / print PDF',
        // Last, because the program has a date (#2351).
        'Add to calendar (.ics)',
      ]);
    });

    testWidgets('is omitted when there is no dance resolver', (tester) async {
      // Same gate as the bundle action: nothing to embed without `danceFor`.
      await _pumpMenu(tester, _program());

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();

      expect(find.text('Export as JSON file'), findsNothing);
    });

    testWidgets('shares a .json file carrying the program and its dances', (
      tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('share_json_test');
      addTearDown(() => dir.deleteSync(recursive: true));

      ShareParams? captured;
      await tester.pumpWidget(
        _shareBundleMenu(
          _program(
            slots: [
              ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
              ProgramSlot(id: 's2', position: 1, text: 'Break'),
              ProgramSlot(id: 's3', position: 2, danceId: 'd2'),
            ],
          ),
          const {},
          dir,
          (params) => captured = params,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export as JSON file'));
      await tester.pumpAndSettle();

      expect(captured, isNotNull);
      final files = captured!.files!;
      expect(files, hasLength(1));
      expect(files.single.mimeType, 'application/json');
      expect(files.single.path, endsWith('.json'));
      expect(files.single.path, isNot(endsWith('.ccshare')));
      expect(captured!.fileNameOverrides, ['Friday_Contra_2026-03-09.json']);

      final archive = decodeArchive(
        File(files.single.path).readAsStringSync(),
      ).archive;
      expect(archive.programs.single.id, 'p1');
      expect(archive.dances.map((d) => d.id).toSet(), {'d1', 'd2'});
    });

    testWidgets('Save delivers exact JSON and reports the destination', (
      tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('save_json_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      String? savedJson;
      String? savedName;
      var shares = 0;
      await tester.pumpWidget(
        _shareBundleMenu(
          _program(),
          const {},
          dir,
          (_) => shares++,
          choice: JsonExportChoice.save,
          saveInvoker: (json, fileName) async {
            savedJson = json;
            savedName = fileName;
            return JsonSaveResult(
              path: '${dir.path}/$fileName',
              fileName: fileName,
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export as JSON file'));
      await tester.pumpAndSettle();

      expect(savedName, 'Friday_Contra_2026-03-09.json');
      expect(jsonDecode(savedJson!)['programs'], isNotEmpty);
      expect(shares, 0);
      expect(
        find.text(
          '"Friday_Contra_2026-03-09.json" saved to ${dir.path}/Friday_Contra_2026-03-09.json.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('Save uses a generic confirmation without a display filename', (
      tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('save_json_generic_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      await tester.pumpWidget(
        _shareBundleMenu(
          _program(),
          const {},
          dir,
          (_) {},
          choice: JsonExportChoice.save,
          saveInvoker: (json, fileName) async =>
              const JsonSaveResult(path: '/document/msf:123', fileName: null),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export as JSON file'));
      await tester.pumpAndSettle();

      expect(find.text('JSON file saved.'), findsOneWidget);
      expect(find.text('"Export JSON" saved.'), findsNothing);
    });

    testWidgets('Copy delivers raw JSON without sharing', (tester) async {
      final dir = Directory.systemTemp.createTempSync('copy_json_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      String? copiedJson;
      var shares = 0;
      await tester.pumpWidget(
        _shareBundleMenu(
          _program(),
          const {},
          dir,
          (_) => shares++,
          choice: JsonExportChoice.copy,
          clipboardWriter: (json) async => copiedJson = json,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export as JSON file'));
      await tester.pumpAndSettle();

      expect(copiedJson, isNotNull);
      expect(copiedJson, startsWith('{'));
      expect(copiedJson, contains('"programs"'));
      expect(shares, 0);
      expect(find.text('JSON copied to clipboard.'), findsOneWidget);
    });

    testWidgets('Cancel produces no JSON delivery side effect', (tester) async {
      final dir = Directory.systemTemp.createTempSync('cancel_json_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      var saves = 0;
      var copies = 0;
      var shares = 0;
      await tester.pumpWidget(
        _shareBundleMenu(
          _program(),
          const {},
          dir,
          (_) => shares++,
          choice: null,
          saveInvoker: (json, fileName) async {
            saves++;
            return null;
          },
          clipboardWriter: (_) async => copies++,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export as JSON file'));
      await tester.pumpAndSettle();

      expect(saves, 0);
      expect(copies, 0);
      expect(shares, 0);
      expect(find.text('JSON copied to clipboard.'), findsNothing);
    });

    testWidgets('Copy failure is surfaced as a localized error', (
      tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('copy_failure_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      await tester.pumpWidget(
        _shareBundleMenu(
          _program(),
          const {},
          dir,
          (_) {},
          choice: JsonExportChoice.copy,
          clipboardWriter: (_) async => throw Exception('clipboard failed'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export as JSON file'));
      await tester.pumpAndSettle();

      expect(find.text("Couldn't copy this JSON. Try again."), findsOneWidget);
    });

    testWidgets('emits the same payload as the .ccshare action', (
      tester,
    ) async {
      // The whole point of the action is a second *file name* for the existing
      // bytes. If the two payloads ever diverge, a second program JSON format
      // has been introduced by accident — which is exactly what this asserts
      // against.
      final dir = Directory.systemTemp.createTempSync('share_json_test');
      addTearDown(() => dir.deleteSync(recursive: true));

      // Every entity kind the bundle can carry must actually be present, or
      // the comparison is vacuous for the missing ones: a payload fork that
      // dropped, say, the choreographers would compare equal against a fixture
      // whose dances have no authors. So: two dances, one of them credited,
      // a resolvable choreographer, and a linked venue.
      final authored = Dance(
        id: 'd3',
        title: 'Ada\'s Whim',
        authorIds: const ['c1'],
        figures: [
          Figure(move: 'swing', params: const {'beats': 16, 'who': 'partners'}),
        ],
        sourceCitations: const [],
        customFields: const [],
        createdAt: _now,
        updatedAt: _now,
      );
      final choreographer = Choreographer(
        id: 'c1',
        name: 'Ada Caller',
        website: 'https://ada.example',
      );
      final program = _program(
        venueId: 'v1',
        slots: [
          ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
          ProgramSlot(id: 's2', position: 1, danceId: 'd3'),
        ],
      );

      Future<Map<String, Object?>> payloadFor(String menuLabel) async {
        ShareParams? captured;
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: Scaffold(
              appBar: AppBar(
                actions: [
                  ProgramExportMenu(
                    program: program,
                    titleFor: _titles,
                    venuesById: {'v1': _venue},
                    danceFor: (id) => id == 'd3' ? authored : _danceFor(id),
                    choreographerFor: (id) => id == 'c1' ? choreographer : null,
                    bundleFileWriter: (json, fileName) async {
                      final file = File('${dir.path}/$fileName');
                      file.writeAsStringSync(json);
                      return XFile(file.path, mimeType: 'application/json');
                    },
                    shareInvoker: (params) async => captured = params,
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
        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(menuLabel));
        await tester.pumpAndSettle();
        // The venue has contact fields, so the consent dialog appears; confirm
        // with nothing ticked, identically for both actions.
        await tester.tap(
          find.byKey(const ValueKey('venue-contact-share-confirm')),
        );
        await tester.pumpAndSettle();

        final raw = File(captured!.files!.single.path).readAsStringSync();
        return jsonDecode(raw) as Map<String, Object?>
          // `exportedAt` is stamped at build time, so it necessarily differs
          // between two separate invocations; everything else must match.
          ..remove('exportedAt');
      }

      final bundle = await payloadFor('Share program and dances');
      final json = await payloadFor('Export as JSON file');

      // Guard the guard: a comparison of two empty-ish payloads would pass
      // whatever the code did, so assert the fixture really exercised every
      // entity list before comparing them.
      expect((bundle['programs']! as List), hasLength(1));
      expect((bundle['dances']! as List), hasLength(2));
      expect((bundle['choreographers']! as List), hasLength(1));
      expect((bundle['venues']! as List), hasLength(1));

      expect(json, equals(bundle));
    });
  });

  group('buildProgramPdf', () {
    testWidgets('produces a non-empty PDF document', (tester) async {
      final bytes = await buildProgramPdf(
        _program(
          slots: [
            ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
            ProgramSlot(id: 's2', position: 1, danceId: 'd2', isAlt: true),
            ProgramSlot(id: 's3', position: 2, text: 'Waltz break'),
          ],
        ),
        titleFor: _titles,
      );

      expect(bytes, isNotEmpty);
      // A valid PDF begins with the "%PDF" magic header.
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    testWidgets('handles an empty program', (tester) async {
      final bytes = await buildProgramPdf(
        _program(title: 'Empty Night'),
        titleFor: _titles,
      );
      expect(bytes, isNotEmpty);
    });

    testWidgets('draws the linked venue into the document', (tester) async {
      final program = _program(
        venueId: 'v1',
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
      );
      final withVenue = await buildProgramPdf(
        program,
        titleFor: _titles,
        venuesById: {'v1': _venue},
      );
      final withoutVenue = await buildProgramPdf(program, titleFor: _titles);
      expect(
        withVenue.length,
        greaterThan(withoutVenue.length),
        reason:
            'the venue block and header label must add content to the PDF; '
            'equal length means the venue never reached the page',
      );
    });

    // The text is font-encoded inside the PDF, so the content check goes
    // through the seam `buildProgramPdf` draws its venue text from.
    test('buildProgramPdf renders a raw venue as its sanitised form', () {
      final text = programPdfVenueText(_program(venueId: 'v1'), {
        'v1': _venue,
      }, const ProgramExportLabels());
      final printed = [?text.headerLabel, ...text.blockLines].join('\n');

      for (final leak in const [
        '123 Main St',
        'Room 2',
        'Montpelier',
        '05602',
        'Pat Caller',
        '555-0100',
        'pat@example.com',
      ]) {
        expect(printed, isNot(contains(leak)), reason: leak);
      }
      expect(printed, contains('Grange Hall'));
      expect(printed, contains('https://grange.example'));
    });

    test('buildProgramPdf prints only the consented contact field', () {
      final text = programPdfVenueText(
        _program(venueId: 'v1'),
        {'v1': _venue},
        const ProgramExportLabels(),
        includeVenueContact: {VenueContactField.contact1Email},
      );
      final printed = text.blockLines.join('\n');

      expect(printed, contains('pat@example.com'));
      expect(printed, isNot(contains('555-0100')));
      expect(printed, isNot(contains('Pat Caller')));
      expect(printed, isNot(contains('123 Main St')));
    });

    test('a venue with only a name prints its name and no detail block', () {
      final text = programPdfVenueText(_program(venueId: 'v2'), {
        'v2': Venue(id: 'v2', name: 'Bare Hall'),
      }, const ProgramExportLabels());

      expect(text.headerLabel, contains('Bare Hall'));
      expect(text.blockLines, isEmpty);
    });

    testWidgets(
      'authorNamesFor adds content to the numbered slot line, independent '
      'of appendDances (issue #1434)',
      (tester) async {
        final withAuthor = await buildProgramPdf(
          _program(
            slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
          ),
          titleFor: _titles,
          authorNamesFor: (id) => id == 'd1' ? const ['Jane Smith'] : const [],
        );
        final withoutAuthor = await buildProgramPdf(
          _program(
            slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
          ),
          titleFor: _titles,
        );
        expect(
          withAuthor.length,
          greaterThan(withoutAuthor.length),
          reason:
              'the author suffix must add content to the slot line even '
              'with no figure appendix at all (appendDances is null in both '
              'calls here) — equal length means authorNamesFor never reached '
              '_slotLine',
        );
      },
    );
  });

  group('buildProgramPdf with a purged dance', () {
    testWidgets('exports a program whose dance was purged, without corruption '
        '(#459 export coverage)', (tester) async {
      // End-to-end regression for the purge → export path (#429/#459): a
      // dance-only slot's dance is soft-deleted and then hard-purged by the
      // retention sweep, which tombstones the slot with the dance title. The
      // affected program must still render to PDF — the dance itself is gone,
      // so the exporter's title lookup misses it, yet the tombstone caption
      // carries the slot.
      final repos = openTestRepositories();
      await repos.dances.create(
        Dance(
          id: 'gone',
          title: 'Purged Reel',
          authorIds: const [],
          figures: const [],
          sourceCitations: const [],
          customFields: const [],
          createdAt: _now,
          updatedAt: _now,
          deletedAt: DateTime.utc(2026, 1, 1),
        ),
      );
      await repos.programs.create(
        _program(
          slots: [
            ProgramSlot(id: 's1', position: 0, danceId: 'gone'),
            ProgramSlot(id: 's2', position: 1, text: 'Waltz break'),
          ],
        ),
      );

      await repos.dances.purgeDeleted(now: DateTime.utc(2026, 4, 1));

      final purged = await repos.programs.getById('p1');
      expect(purged, isNotNull);
      // The tombstone survived and the dance is truly gone.
      expect(purged!.slots.first.danceId, isNull);
      expect(purged.slots.first.text, 'Purged Reel');
      expect(purged.slots.first.isPurgedDance, isTrue);

      // A real exporter's title lookup now misses the purged dance.
      final bytes = await buildProgramPdf(purged, titleFor: (_) => null);

      expect(bytes, isNotEmpty);
      // A valid PDF begins with the "%PDF" magic header.
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });
  });

  // ---------------------------------------------------------------------------
  // Figures-inclusion prompt (issue #853, asks 2 & 3)
  // ---------------------------------------------------------------------------
  // Guard: a dance fixture used here MUST have non-empty figures so the tests
  // are not vacuous. Each test asserts this individually before using it.
  final danceWithFigures = _dances['d1']!;

  group('figures-inclusion prompt', () {
    /// Builds a menu that has a danceFor resolver, so _hasFigures can fire.
    Widget figuresMenu({
      required Program program,
      required void Function(ShareParams) onShare,
      void Function()? onPdf,
    }) => MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: Scaffold(
        appBar: AppBar(
          actions: [
            ProgramExportMenu(
              program: program,
              titleFor: _titles,
              danceFor: _danceFor,
              shareInvoker: (params) async => onShare(params),
              pdfLayouter: ({required name, required onLayout}) async =>
                  onPdf?.call(),
            ),
          ],
        ),
      ),
    );

    testWidgets('prompt shown when program has dances with figures', (
      tester,
    ) async {
      // Mutation that would catch a regression: if the _hasFigures guard is
      // removed and the prompt is never shown, find.byKey returns nothing.
      assert(
        figuresOf(danceWithFigures).isNotEmpty,
        'guard: fixture must have figures',
      );
      ShareParams? captured;
      await tester.pumpWidget(
        figuresMenu(
          program: _program(
            slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
          ),
          onShare: (p) => captured = p,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share set list (text)'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('program-figures-prompt-dialog')),
        findsOneWidget,
      );
      // Dialog is open — share not yet invoked.
      expect(captured, isNull);
    });

    testWidgets(
      'prompt NOT shown when no dances have figures → proceeds as set-list-only',
      (tester) async {
        // d2 has no figures. Mutation: if _hasFigures always returns true, the
        // dialog appears → share is not invoked → captured stays null → assertion
        // on captured being non-null fails.
        ShareParams? captured;
        await tester.pumpWidget(
          figuresMenu(
            program: _program(
              slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd2')],
            ),
            onShare: (p) => captured = p,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Share set list (text)'));
        await tester.pumpAndSettle();

        // No dialog; share proceeds immediately.
        expect(
          find.byKey(const ValueKey('program-figures-prompt-dialog')),
          findsNothing,
        );
        expect(captured, isNotNull);
        // Output is set-list-only (no figure cards).
        expect(captured!.text, isNotNull);
        expect(captured!.text, contains('The Nice Combination'));
        expect(captured!.text, isNot(contains('---')));
      },
    );

    group('a dance with notes or a walkthrough but no figures (OUT-10)', () {
      final notesOnly = Dance(
        id: 'd3',
        title: 'Notes Only Reel',
        figures: const [],
        callingNotes: 'Watch the neighbour slide.',
        walkthrough: 'Circle left, then pass through.',
        createdAt: _now,
        updatedAt: _now,
      );

      /// Shares the set list as text with [fields] selected; returns the
      /// shared text, or `null` when the figures prompt never let it through.
      Future<({String? text, bool prompted})> shareText(
        WidgetTester tester,
        Set<DanceShareField> fields, {
        bool chooseCards = true,
      }) async {
        ShareParams? captured;
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: DanceShareFieldsScope(
              notifier: ValueNotifier(fields),
              child: Scaffold(
                appBar: AppBar(
                  actions: [
                    ProgramExportMenu(
                      program: _program(
                        slots: [
                          ProgramSlot(id: 's1', position: 0, danceId: 'd3'),
                        ],
                      ),
                      titleFor: (_) => notesOnly.title,
                      danceFor: (_) => notesOnly,
                      shareInvoker: (params) async => captured = params,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Share set list (text)'));
        await tester.pumpAndSettle();
        final prompted = find
            .byKey(const ValueKey('program-figures-prompt-dialog'))
            .evaluate()
            .isNotEmpty;
        if (prompted) {
          await tester.tap(
            find.byKey(
              const ValueKey('program-figures-prompt-set-list-and-figures'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('program-figures-prompt-confirm')),
          );
          await tester.pumpAndSettle();
        }
        return (text: captured?.text, prompted: prompted);
      }

      testWidgets('gets a card in "Set list and figures"', (tester) async {
        final result = await shareText(tester, DanceShareField.allExceptTunes);
        expect(result.prompted, isTrue);
        expect(result.text, contains('---'));
        expect(result.text, contains('Watch the neighbour slide.'));
        expect(result.text, contains('Circle left, then pass through.'));
      });

      testWidgets('is not asked about when both fields are deselected', (
        tester,
      ) async {
        final result = await shareText(tester, {DanceShareField.formation});
        expect(result.prompted, isFalse);
        expect(result.text, isNot(contains('---')));
      });

      testWidgets('shows only the selected field on its card', (tester) async {
        final result = await shareText(tester, {DanceShareField.walkthrough});
        expect(result.prompted, isTrue);
        expect(result.text, contains('Circle left, then pass through.'));
        expect(result.text, isNot(contains('Watch the neighbour slide.')));
      });
    });

    group('hook and sources on a set-list card (OUT-6)', () {
      final cited = Dance(
        id: 'd4',
        title: 'Cited Reel',
        figures: const [],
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

      Future<({String? text, bool prompted})> shareText(
        WidgetTester tester,
        Set<DanceShareField> fields,
      ) async {
        ShareParams? captured;
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: DanceShareFieldsScope(
              notifier: ValueNotifier(fields),
              child: Scaffold(
                appBar: AppBar(
                  actions: [
                    ProgramExportMenu(
                      program: _program(
                        slots: [
                          ProgramSlot(id: 's1', position: 0, danceId: 'd4'),
                        ],
                      ),
                      titleFor: (_) => cited.title,
                      danceFor: (_) => cited,
                      publishedSourceFor: (id) => id == 'src1' ? book : null,
                      shareInvoker: (params) async => captured = params,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Share set list (text)'));
        await tester.pumpAndSettle();
        final prompted = find
            .byKey(const ValueKey('program-figures-prompt-dialog'))
            .evaluate()
            .isNotEmpty;
        if (prompted) {
          await tester.tap(
            find.byKey(
              const ValueKey('program-figures-prompt-set-list-and-figures'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('program-figures-prompt-confirm')),
          );
          await tester.pumpAndSettle();
        }
        return (text: captured?.text, prompted: prompted);
      }

      testWidgets('are off by default: no prompt, no card', (tester) async {
        final result = await shareText(tester, DanceShareField.allExceptTunes);
        expect(result.prompted, isFalse);
        expect(result.text, isNot(contains('Opens with a pass-through.')));
        expect(result.text, isNot(contains('Give-and-Take')));
      });

      testWidgets('appear on the card, with the source resolved, once '
          'selected', (tester) async {
        final result = await shareText(tester, DanceShareField.all);
        expect(result.prompted, isTrue);
        expect(result.text, contains('Hook: Opens with a pass-through.'));
        expect(result.text, contains('Sources:'));
        expect(
          result.text,
          contains('Give-and-Take — A. Author, 1990 (p. 12)'),
        );
      });
    });

    testWidgets('Cancel on prompt aborts the share — captured stays null', (
      tester,
    ) async {
      // Mutation: remove the null-check on _figuresConsent result → share
      // proceeds after cancel → captured becomes non-null → assertion fails.
      ShareParams? captured;
      await tester.pumpWidget(
        figuresMenu(
          program: _program(
            slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
          ),
          onShare: (p) => captured = p,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share set list (text)'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('program-figures-prompt-dialog')),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(captured, isNull);
    });

    testWidgets('"Set list only" → share text has no figure cards', (
      tester,
    ) async {
      // Mutation: make "set list only" fall through to _plainTextWithFigures →
      // text contains "---" separator → assertion fails.
      assert(
        figuresOf(danceWithFigures).isNotEmpty,
        'guard: fixture must have figures',
      );
      ShareParams? captured;
      await tester.pumpWidget(
        figuresMenu(
          program: _program(
            slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
          ),
          onShare: (p) => captured = p,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share set list (text)'));
      await tester.pumpAndSettle();

      // Confirm with default (set list only).
      await tester.tap(
        find.byKey(const ValueKey('program-figures-prompt-confirm')),
      );
      await tester.pumpAndSettle();

      expect(captured, isNotNull);
      expect(captured!.text, contains('Rory O\'More'));
      // No separator that marks an appended dance card.
      expect(captured!.text, isNot(contains('---')));
    });

    testWidgets(
      '"Set list and figures" → share text includes figure card for dance with figures',
      (tester) async {
        // Mutation: remove the figures append in _plainTextWithFigures → "---"
        // separator absent → assertion fails.
        assert(
          figuresOf(danceWithFigures).isNotEmpty,
          'guard: fixture must have figures',
        );
        ShareParams? captured;
        await tester.pumpWidget(
          figuresMenu(
            program: _program(
              slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
            ),
            onShare: (p) => captured = p,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Share set list (text)'));
        await tester.pumpAndSettle();

        // Choose "Set list and figures".
        await tester.tap(
          find.byKey(
            const ValueKey('program-figures-prompt-set-list-and-figures'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('program-figures-prompt-confirm')),
        );
        await tester.pumpAndSettle();

        expect(captured, isNotNull);
        expect(captured!.text, contains('Rory O\'More'));
        // Figure card separator and the dance title appear in the appendix.
        expect(captured!.text, contains('---'));
        // The set list's cards use the compact figure layout: the phrase
        // label on its own line, no beat count. Mutation: drop
        // `compactFigures: true` → "A1  partner swing (16 beats)".
        final figures = captured!.text!.split('Figures:\n').last.split('\n');
        expect(figures.take(2), ['A1', 'partner swing']);
        expect(captured!.text, isNot(contains('beats)')));
      },
    );

    testWidgets(
      'alternate dance labeled "Alternate" in set-list-and-figures share',
      (tester) async {
        // Mutation: remove the alternate label in _plainTextWithFigures →
        // "Alternate" absent from text → assertion fails.
        assert(
          figuresOf(danceWithFigures).isNotEmpty,
          'guard: fixture must have figures',
        );
        // Use a note-only primary so d1 (with figures) appears as the alternate.
        ShareParams? captured;
        await tester.pumpWidget(
          figuresMenu(
            program: _program(
              slots: [
                ProgramSlot(id: 's1', position: 0, text: 'opener'),
                ProgramSlot(id: 's2', position: 1, danceId: 'd1', isAlt: true),
              ],
            ),
            onShare: (p) => captured = p,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Share set list (text)'));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(
            const ValueKey('program-figures-prompt-set-list-and-figures'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('program-figures-prompt-confirm')),
        );
        await tester.pumpAndSettle();

        expect(captured, isNotNull);
        // The alternate dance should be labelled in the appendix, and the title
        // must appear exactly once in the figure appendix — the mark is on the
        // separator line ("--- Alternate") and danceToPlainText emits the title.
        // Mutation that would catch a regression: removing the isAlternate check
        // causes the separator to be plain "---" and "Alternate" is absent.
        // The exact-once count in the appendix catches the double-title bug where
        // "Alternate: <title>" was printed before the card that also opens with
        // the title.
        expect(captured!.text, contains('Alternate'));
        final appendix = captured!.text!.split('---').last;
        final titleOccurrences = 'Rory O\'More'.allMatches(appendix).length;
        expect(
          titleOccurrences,
          1,
          reason:
              'alternate title must appear exactly once in the figure appendix',
        );
      },
    );

    testWidgets(
      'PDF path: "Set list and figures" → appendDances reaches the PDF builder',
      (tester) async {
        // The previous version of this test only checked that the pdfLayouter
        // spy was invoked — which stayed GREEN when appendDances was removed,
        // because the spy ignored its onLayout argument entirely. Found by a
        // deliberate mutation audit of merged code.
        //
        // This version captures the onLayout closure from both the "set list
        // and figures" path and the "set list only" path, calls each, and
        // compares their byte sizes. Both closures are built through _exportPdf
        // with identical parameters (same program, same formatDate, same
        // labels), so the comparison is a true differential: any size difference
        // comes from appendDances alone.
        //
        // A bare buildProgramPdf call was considered as the baseline but
        // rejected: _exportPdf passes formatDate and programExportLabels, so a
        // bare call and the export-path call produce different byte counts even
        // with no appendix — any size delta wouldn't be attributable to
        // appendDances. Using two closures from the same _exportPdf call
        // eliminates that ambiguity.
        //
        // Mutation that would catch a regression: remove appendDances from the
        // buildProgramPdf call in _exportPdf. Both closures then call
        // buildProgramPdf with identical arguments and produce identical bytes:
        //   Expected: a value greater than <N>   (measured ~8894 at time of writing)
        //   Actual: <N>   (both paths produce identical bytes)
        assert(
          figuresOf(danceWithFigures).isNotEmpty,
          'guard: fixture must have figures',
        );
        final prog = _program(
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        );

        LayoutCallback? capturedWithFigures;
        LayoutCallback? capturedSetListOnly;

        final widget = MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            appBar: AppBar(
              actions: [
                ProgramExportMenu(
                  program: prog,
                  titleFor: _titles,
                  danceFor: _danceFor,
                  shareInvoker: (params) async {},
                  pdfLayouter: ({required name, required onLayout}) async {
                    // Called exactly twice: first tap → capturedWithFigures,
                    // second tap → capturedSetListOnly (order matches taps below).
                    // Fail loudly on a third call — a silent overwrite would let
                    // the test pass against the wrong closure, the same defect
                    // this PR exists to fix one level up.
                    if (capturedWithFigures == null) {
                      capturedWithFigures = onLayout;
                    } else if (capturedSetListOnly == null) {
                      capturedSetListOnly = onLayout;
                    } else {
                      fail(
                        'pdfLayouter called more than twice — unexpected invocation',
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        );
        await tester.pumpWidget(widget);
        await tester.pumpAndSettle();

        // ── First export: "Set list and figures" ──────────────────────────
        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Export / print PDF'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('program-figures-prompt-dialog')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(
            const ValueKey('program-figures-prompt-set-list-and-figures'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('program-figures-prompt-confirm')),
        );
        await tester.pumpAndSettle();

        // ── Second export: "Set list only" ────────────────────────────────
        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Export / print PDF'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('program-figures-prompt-dialog')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey('program-figures-prompt-set-list-only')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('program-figures-prompt-confirm')),
        );
        await tester.pumpAndSettle();

        expect(capturedWithFigures, isNotNull);
        expect(capturedSetListOnly, isNotNull);

        final withFiguresBytes = await capturedWithFigures!(PdfPageFormat.a4);
        final setListOnlyBytes = await capturedSetListOnly!(PdfPageFormat.a4);

        // A PDF with a figure appendix is larger than the set-list-only PDF
        // built through the identical construction path. Proves appendDances
        // reached buildProgramPdf, but does not verify appendix contents —
        // any additional bytes satisfy it. For the guarded regression
        // (appendDances dropped entirely), the comparison discriminates
        // correctly.
        expect(
          withFiguresBytes.length,
          greaterThan(setListOnlyBytes.length),
          reason:
              'PDF with figures must be larger than set-list-only PDF; '
              'equal length means appendDances was silently dropped',
        );
      },
    );

    testWidgets('PDF path: the set-list PDF is laid out on the paper the print '
        'dialog chose, not A4 (OUT-4)', (tester) async {
      final prog = _program(
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
      );
      LayoutCallback? captured;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            appBar: AppBar(
              actions: [
                ProgramExportMenu(
                  program: prog,
                  titleFor: _titles,
                  pdfLayouter: ({required name, required onLayout}) async =>
                      captured = onLayout,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export / print PDF'));
      await tester.pumpAndSettle();

      expect(captured, isNotNull);
      expect(pdfMediaBox(await captured!(PdfPageFormat.letter)), (612, 792));
      expect(pdfMediaBox(await captured!(PdfPageFormat.a4)), (595, 842));
    });

    testWidgets(
      'PDF path: onLayout still lays out the PDF after the export menu has '
      'unmounted',
      (tester) async {
        // Printing.layoutPdf may call onLayout again later (a page-format
        // change in the print dialog) after the menu has unmounted. Every
        // inherited value must be resolved before onLayout is built, as
        // _exportMatrixPdf does (CS-11). Mutation this test catches: reading any
        // `Scope.of(context)` inside the onLayout closure, which throws
        // "Looking up a deactivated widget's ancestor is unsafe" here.
        final prog = _program(
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        );
        LayoutCallback? captured;
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: Scaffold(
              appBar: AppBar(
                actions: [
                  ProgramExportMenu(
                    program: prog,
                    titleFor: _titles,
                    danceFor: _danceFor,
                    shareInvoker: (params) async {},
                    pdfLayouter: ({required name, required onLayout}) async {
                      captured = onLayout;
                    },
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Export / print PDF'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(
            const ValueKey('program-figures-prompt-set-list-and-figures'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('program-figures-prompt-confirm')),
        );
        await tester.pumpAndSettle();
        expect(captured, isNotNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();

        final bytes = await captured!(PdfPageFormat.letter);
        expect(bytes, isNotEmpty);
      },
    );

    testWidgets('PDF path: Cancel on figures prompt → pdf layouter NOT invoked', (
      tester,
    ) async {
      // Mutation: remove null-check on _figuresConsent → PDF is invoked after
      // cancel → pdfInvoked flips to true → assertion fails.
      // Note: this test asserts on invocation, not content — that's correct
      // here because the question is "did cancel abort the export", not "what
      // did the PDF contain". Checked by mutation audit: goes RED when the
      // null-guard is removed. The content question is covered by the test above.
      var pdfInvoked = false;
      await tester.pumpWidget(
        figuresMenu(
          program: _program(
            slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
          ),
          onShare: (_) {},
          onPdf: () => pdfInvoked = true,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export / print PDF'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(pdfInvoked, isFalse);
    });
  });

  group('DanceShareField picker (issue #1434)', () {
    String? titlesWithD3(String id) => id == 'd3' ? 'Money Musk' : _titles(id);
    final choreographers = <String, Choreographer>{
      'c1': Choreographer(id: 'c1', name: 'Jane Smith'),
    };
    final dancesWithAuthor = <String, Dance>{
      ..._dances,
      // Deliberately no figures: this is the literal issue #1434 scenario —
      // the base set-list share for a dance that never entered figures.
      'd3': Dance(
        id: 'd3',
        title: 'Money Musk',
        authorIds: const ['c1'],
        figures: const [],
        sourceCitations: const [],
        customFields: const [],
        createdAt: _now,
        updatedAt: _now,
      ),
    };

    Future<String?> pumpAndCopy(
      WidgetTester tester,
      Program program, {
      required Set<DanceShareField> fields,
      Choreographer? Function(String id)? choreographerFor,
      List<String>? Function(String danceId)? authorNamesOverrideFor,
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

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: DanceShareFieldsScope(
            notifier: ValueNotifier(fields),
            child: Scaffold(
              appBar: AppBar(
                actions: [
                  ProgramExportMenu(
                    program: program,
                    titleFor: titlesWithD3,
                    danceFor: (id) => dancesWithAuthor[id],
                    choreographerFor:
                        choreographerFor ?? (id) => choreographers[id],
                    authorNamesOverrideFor: authorNamesOverrideFor,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('program-export-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy set list'));
      await tester.pumpAndSettle();
      return clipboardText;
    }

    testWidgets(
      'the base set-list line shows the author suffix for a dance with no '
      'figures at all — the literal issue #1434 scenario, unreachable via '
      'the figures-appendix opt-in',
      (tester) async {
        final text = await pumpAndCopy(
          tester,
          _program(
            slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd3')],
          ),
          fields: DanceShareField.allExceptTunes,
        );
        expect(text, contains('1. Money Musk — by Jane Smith'));
        // Confirms this dance never reached the figures-appendix path.
        expect(text, isNot(contains('Figures:')));
      },
    );

    testWidgets(
      'a dance with an author in Recently deleted gets its names, by name only',
      (tester) async {
        final text = await pumpAndCopy(
          tester,
          _program(
            slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd3')],
          ),
          fields: DanceShareField.allExceptTunes,
          // The collection does not list a deleted author.
          choreographerFor: (_) => null,
          authorNamesOverrideFor: (id) => id == 'd3' ? ['Jane Smith'] : null,
        );
        expect(text, contains('1. Money Musk — by Jane Smith'));
      },
    );

    group('English credits and tune details', () {
      final english = Dance(
        id: 'd4',
        title: 'Hole in the Wall',
        form: DanceForm.ecd,
        formation: const Formation(FormationShape.dupleMinor),
        authorIds: const ['c1'],
        composedOn: PartialDate(1951),
        interpreterIds: const ['i1'],
        interpretedOn: PartialDate(1916),
        meter: '3/2',
        musicalKey: 'D minor',
        barnesReference: 'BI p. 63',
        figures: [
          Figure(move: 'swing', params: {'who': 'partners', 'beats': 8}),
        ],
        createdAt: _now,
        updatedAt: _now,
      );
      final people = <String, Choreographer>{
        'c1': Choreographer(id: 'c1', name: 'Jane Smith'),
        'i1': Choreographer(id: 'i1', name: 'Cecil Sharp'),
      };

      Future<String?> copy(
        WidgetTester tester,
        Set<DanceShareField> fields, {
        bool withFigures = false,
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
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: DanceShareFieldsScope(
              notifier: ValueNotifier(fields),
              child: Scaffold(
                appBar: AppBar(
                  actions: [
                    ProgramExportMenu(
                      program: _program(
                        slots: [
                          ProgramSlot(id: 's1', position: 0, danceId: 'd4'),
                        ],
                      ),
                      titleFor: (id) => id == 'd4' ? english.title : null,
                      danceFor: (id) => id == 'd4' ? english : null,
                      choreographerFor: (id) => people[id],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Copy set list'));
        await tester.pumpAndSettle();
        if (withFigures) {
          await tester.tap(
            find.byKey(
              const ValueKey('program-figures-prompt-set-list-and-figures'),
            ),
          );
          await tester.pumpAndSettle();
        }
        await tester.tap(
          find.byKey(const ValueKey('program-figures-prompt-confirm')),
        );
        await tester.pumpAndSettle();
        return clipboardText;
      }

      testWidgets('the set-list line carries the meter and key', (
        tester,
      ) async {
        final text = await copy(tester, DanceShareField.allExceptTunes);
        expect(
          text,
          contains(
            '1. Hole in the Wall — by Jane Smith '
            '(Meter: 3/2 · Key: D minor)',
          ),
        );
        // The set-list line stays short: no years, interpreters or Barnes.
        expect(text, isNot(contains('1951')));
        expect(text, isNot(contains('Cecil Sharp')));
        expect(text, isNot(contains('Barnes')));
      });

      testWidgets('the set-list line leaves them off with their field', (
        tester,
      ) async {
        final text = await copy(
          tester,
          {...DanceShareField.allExceptTunes}..remove(DanceShareField.music),
        );
        expect(text, contains('1. Hole in the Wall — by Jane Smith'));
        expect(text, isNot(contains('Meter')));
      });

      testWidgets('the appended card carries the years, interpreters, meter, '
          'key and Barnes', (tester) async {
        final text = await copy(
          tester,
          DanceShareField.allExceptTunes,
          withFigures: true,
        );
        final card = text!.split('---').last.split('\n');
        expect(card, contains('Jane Smith (1951)'));
        expect(card, contains('Interpreted by Cecil Sharp (1916)'));
        expect(card, contains('Meter: 3/2 · Key: D minor'));
        expect(card, contains('Barnes: BI p. 63'));
      });
    });

    testWidgets('omits the author suffix when authors is deselected', (
      tester,
    ) async {
      final text = await pumpAndCopy(
        tester,
        _program(
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd3')],
        ),
        fields: {...DanceShareField.allExceptTunes}
          ..remove(DanceShareField.authors),
      );
      expect(text, contains('1. Money Musk'));
      expect(text, isNot(contains('Jane Smith')));
      expect(text, isNot(contains('by ')));
    });

    testWidgets(
      'PDF: a larger field selection produces a larger PDF than a smaller '
      'one, for the identical program/dance (issue #1434)',
      (tester) async {
        // Same byte-size-differential technique as the existing "appendDances
        // reaches the PDF builder" test above: PDF bytes aren't otherwise
        // inspectable in this suite, but two closures built through the
        // identical _exportPdf call path, differing only in the live
        // DanceShareFieldsScope value at capture time, isolate the field
        // selection as the only variable.
        //
        // Mutation this catches: dropping `cardLabelsFor`/`fields` from the
        // buildProgramPdf call in _exportPdf. Both closures would then
        // produce identical (title+figures-only) bytes and the comparison
        // would fail.
        // A richer fixture than the shared `_dances` map (whose 'd1' has only
        // a default formation — every other field is empty/false/active, so
        // "all fields" would add nothing beyond "formation only" and the
        // differential would be vacuous regardless of whether the wiring
        // works).
        final richDance = Dance(
          id: 'd1',
          title: 'Rory O\'More',
          authorIds: const ['c1'],
          figures: [
            Figure(move: 'swing', params: {'beats': 16, 'who': 'partners'}),
          ],
          mixer: true,
          status: DanceStatus.deprecated,
          phraseStructure: '6*8*2',
          callingNotes: 'Teach the box the gnat first.',
          walkthrough: 'Everyone forms a big circle.',
          tunes: const ['Rakes of Kildare'],
          sourceCitations: const [],
          customFields: const [],
          createdAt: _now,
          updatedAt: _now,
        );
        final prog = _program(
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        );
        final notifier = ValueNotifier<Set<DanceShareField>>({
          DanceShareField.formation,
        });
        addTearDown(notifier.dispose);

        LayoutCallback? capturedSmallFields;
        LayoutCallback? capturedAllFields;

        final widget = MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: DanceShareFieldsScope(
            notifier: notifier,
            child: Scaffold(
              appBar: AppBar(
                actions: [
                  ProgramExportMenu(
                    program: prog,
                    titleFor: _titles,
                    danceFor: (id) => id == 'd1' ? richDance : _danceFor(id),
                    choreographerFor: (_) =>
                        Choreographer(id: 'c1', name: 'Jane Smith'),
                    shareInvoker: (params) async {},
                    pdfLayouter: ({required name, required onLayout}) async {
                      if (capturedSmallFields == null) {
                        capturedSmallFields = onLayout;
                      } else if (capturedAllFields == null) {
                        capturedAllFields = onLayout;
                      } else {
                        fail('pdfLayouter called more than twice');
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpWidget(widget);
        await tester.pumpAndSettle();

        Future<void> exportWithFigures() async {
          await tester.tap(find.byKey(const ValueKey('program-export-menu')));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Export / print PDF'));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(
              const ValueKey('program-figures-prompt-set-list-and-figures'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('program-figures-prompt-confirm')),
          );
          await tester.pumpAndSettle();
        }

        // ── First export: only "formation" selected ───────────────────────
        await exportWithFigures();

        // ── Widen the selection, then export again ─────────────────────────
        notifier.value = DanceShareField.all;
        await exportWithFigures();

        expect(capturedSmallFields, isNotNull);
        expect(capturedAllFields, isNotNull);

        final smallBytes = await capturedSmallFields!(PdfPageFormat.a4);
        final allBytes = await capturedAllFields!(PdfPageFormat.a4);

        expect(
          allBytes.length,
          greaterThan(smallBytes.length),
          reason:
              'the full field selection (author/level/mixer/status/phrase/'
              'tunes) must add content beyond the small selection; equal '
              'length means the picker never reached buildProgramPdf',
        );
      },
    );

    testWidgets(
      'PDF: selecting hook or sources adds them to the appendix card (OUT-6)',
      (tester) async {
        // Same byte-size-differential technique as the test above. Mutation
        // this catches: dropping the hook or the resolved `sourceLines` from
        // the card handed to buildProgramPdf — the appendix would then be the
        // same size as the formation-only one.
        final cited = Dance(
          id: 'd1',
          title: 'Cited Reel',
          hook: 'Opens with a long pass-through and a swing.',
          figures: [
            Figure(move: 'swing', params: {'beats': 16, 'who': 'partners'}),
          ],
          sourceCitations: [
            SourceCitation(sourceId: 'src1', page: '12', number: 'A1'),
          ],
          createdAt: _now,
          updatedAt: _now,
        );
        final book = PublishedSource(
          id: 'src1',
          title: 'Give-and-Take, the long-titled collection of contra dances',
          author: 'A. Author',
          year: 1990,
        );
        final notifier = ValueNotifier<Set<DanceShareField>>({
          DanceShareField.formation,
        });
        addTearDown(notifier.dispose);
        final layouts = <LayoutCallback>[];

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: DanceShareFieldsScope(
              notifier: notifier,
              child: Scaffold(
                appBar: AppBar(
                  actions: [
                    ProgramExportMenu(
                      program: _program(
                        slots: [
                          ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
                        ],
                      ),
                      titleFor: _titles,
                      danceFor: (_) => cited,
                      publishedSourceFor: (id) => id == 'src1' ? book : null,
                      shareInvoker: (params) async {},
                      pdfLayouter: ({required name, required onLayout}) async =>
                          layouts.add(onLayout),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        Future<int> exportBytes(Set<DanceShareField> fields) async {
          notifier.value = fields;
          await tester.tap(find.byKey(const ValueKey('program-export-menu')));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Export / print PDF'));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(
              const ValueKey('program-figures-prompt-set-list-and-figures'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('program-figures-prompt-confirm')),
          );
          await tester.pumpAndSettle();
          return (await layouts.last(PdfPageFormat.a4)).length;
        }

        final base = await exportBytes({DanceShareField.formation});
        final withHook = await exportBytes({
          DanceShareField.formation,
          DanceShareField.hook,
        });
        final withSources = await exportBytes({
          DanceShareField.formation,
          DanceShareField.sources,
        });
        expect(
          withHook,
          greaterThan(base),
          reason: 'hook never reached the PDF',
        );
        expect(
          withSources,
          greaterThan(base),
          reason: 'sources never reached the PDF',
        );
      },
    );

    testWidgets(
      'the "Set list and figures" per-dance card respects a deselected '
      'field (formation)',
      (tester) async {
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

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: DanceShareFieldsScope(
              notifier: ValueNotifier(
                {...DanceShareField.allExceptTunes}
                  ..remove(DanceShareField.formation),
              ),
              child: Scaffold(
                appBar: AppBar(
                  actions: [
                    ProgramExportMenu(
                      program: _program(
                        slots: [
                          ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
                        ],
                      ),
                      titleFor: _titles,
                      danceFor: _danceFor,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('program-export-menu')));
        await tester.pumpAndSettle();
        // d1 has figures, so this dialog is offered; choose the card mode.
        await tester.tap(find.text('Copy set list'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(
            const ValueKey('program-figures-prompt-set-list-and-figures'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('program-figures-prompt-confirm')),
        );
        await tester.pumpAndSettle();

        expect(clipboardText, isNotNull);
        expect(clipboardText, contains('Figures:'));
        expect(clipboardText, isNot(contains('Formation:')));
      },
    );
  });
}

/// Records the `source` of every logged caught error.
class _RecordingSink implements CrashLogSink {
  final List<String> sources = [];

  @override
  void record(Object error, StackTrace? stack, {required String source}) =>
      sources.add(source);
}
