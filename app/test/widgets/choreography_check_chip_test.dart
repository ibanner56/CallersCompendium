import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_rubric/compendium_rubric.dart'
    show
        CannotCheckReason,
        CannotCheckYet,
        DoesNotProgress,
        FigureDidNotFit,
        Verification,
        Works,
        WorksIfProgressionAssumed;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:material_ui/material_ui.dart';

import 'package:compendium_app/l10n/app_localizations_en.dart';
import 'package:compendium_app/src/data/choreography_check.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/theme/app_theme_extension.dart';
import 'package:compendium_app/src/widgets/choreography_check_chip.dart';
import 'package:compendium_app/src/widgets/program_status_chip.dart';

import '../support/figure_lines.dart';
import '../support/l10n_harness.dart';

final _l10n = AppLocalizationsEn();

final _now = DateTime.utc(2026, 1, 1);

Dance _dance(String id) =>
    Dance(id: id, title: id, createdAt: _now, updatedAt: _now);

String? _describe(int index) => index < 3 ? 'figure ${index + 1} words' : null;

Future<void> _pump(
  WidgetTester tester,
  Dance dance, {
  FigureDescriber describe = _describe,
  bool canEdit = true,
  ThemeData? theme,
}) => tester.pumpWidget(
  MaterialApp(
    theme: theme,
    localizationsDelegates: testLocalizationsDelegates,
    supportedLocales: testSupportedLocales,
    home: Scaffold(
      body: ChoreographyCheckChip(
        dance: dance,
        describeFigure: describe,
        canEdit: canEdit,
      ),
    ),
  ),
);

Icon _iconOf(WidgetTester tester) => tester.widget<Icon>(
  find.descendant(
    of: find.byKey(const ValueKey('choreography-check-chip')),
    matching: find.byType(Icon),
  ),
);

/// Opens the sheet and returns its paragraphs' text, in order.
Future<List<String>> _sheetText(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('choreography-check-chip')));
  await tester.pumpAndSettle();
  final sheet = find.byKey(const ValueKey('choreography-check-sheet'));
  expect(sheet, findsOneWidget);
  return [
    for (final text in tester.widgetList<Text>(
      find.descendant(of: sheet, matching: find.byType(Text)),
    ))
      text.data!,
  ];
}

void main() {
  late ChoreographyCheckRunner realRunner;
  setUp(() => realRunner = choreographyCheckRunner);
  tearDown(() => choreographyCheckRunner = realRunner);

  void answer(Verification result) =>
      choreographyCheckRunner = (_) async => result;

  testWidgets('says it is checking until the answer arrives', (tester) async {
    final pending = Completer<Verification>();
    choreographyCheckRunner = (_) => pending.future;
    await _pump(tester, _dance('d1'));
    expect(find.text(_l10n.danceCheckRunning), findsOneWidget);
    expect(find.byKey(const ValueKey('choreography-check-chip')), findsNothing);

    pending.complete(const Works());
    await tester.pump();
    expect(find.text(_l10n.danceCheckRunning), findsNothing);
    expect(find.text(_l10n.danceCheckWorks), findsOneWidget);
  });

  testWidgets('Works explains itself and says it is experimental', (
    tester,
  ) async {
    answer(const Works());
    await _pump(tester, _dance('d1'));
    await tester.pump();
    expect(find.byTooltip(_l10n.danceCheckTooltip), findsOneWidget);
    expect(await _sheetText(tester), [
      _l10n.danceCheckTooltip,
      _l10n.danceCheckWorks,
      _l10n.danceCheckWorksBody,
      _l10n.danceCheckExperimentalNote,
    ]);
  });

  testWidgets('an assumed progression names each figure it assumed', (
    tester,
  ) async {
    answer(const WorksIfProgressionAssumed([1, 2]));
    await _pump(tester, _dance('d1'));
    await tester.pump();
    expect(
      find.text(_l10n.danceCheckWorksIfProgressionAssumed),
      findsOneWidget,
    );
    expect(await _sheetText(tester), [
      _l10n.danceCheckTooltip,
      _l10n.danceCheckWorksIfProgressionAssumed,
      _l10n.danceCheckWorksIfProgressionAssumedBody,
      _l10n.danceCheckAssumedNote,
      'figure 2 words',
      'figure 3 words',
      _l10n.danceCheckAssumedHint,
      _l10n.danceCheckExperimentalNote,
    ]);
  });

  testWidgets('Doesn\'t progress on a marked progression assumes nothing', (
    tester,
  ) async {
    answer(const DoesNotProgress());
    await _pump(tester, _dance('d1'));
    await tester.pump();
    expect(find.text(_l10n.danceCheckDoesNotProgress), findsOneWidget);
    final text = await _sheetText(tester);
    expect(text, contains(_l10n.danceCheckDoesNotProgressBody));
    expect(text, isNot(contains(_l10n.danceCheckAssumedNote)));
  });

  testWidgets('A figure didn\'t fit names the figure', (tester) async {
    answer(const FigureDidNotFit(2));
    await _pump(tester, _dance('d1'));
    await tester.pump();
    expect(await _sheetText(tester), [
      _l10n.danceCheckTooltip,
      _l10n.danceCheckFigureDidNotFit,
      _l10n.danceCheckFigureDidNotFitBody,
      'figure 3 words',
      _l10n.danceCheckExperimentalNote,
    ]);
  });

  testWidgets('A figure didn\'t fit with no figure blames the progression', (
    tester,
  ) async {
    answer(const FigureDidNotFit(null));
    await _pump(tester, _dance('d1'));
    await tester.pump();
    final text = await _sheetText(tester);
    expect(text, contains(_l10n.danceCheckNoFigurePerformsProgression));
    expect(text, isNot(contains(_l10n.danceCheckFigureDidNotFitBody)));
  });

  testWidgets('a figure the dance no longer has is not named, not invented', (
    tester,
  ) async {
    answer(const FigureDidNotFit(7));
    await _pump(tester, _dance('d1'));
    await tester.pump();
    expect(await _sheetText(tester), [
      _l10n.danceCheckTooltip,
      _l10n.danceCheckFigureDidNotFit,
      _l10n.danceCheckFigureDidNotFitUnnamedBody,
      _l10n.danceCheckExperimentalNote,
    ]);
  });

  testWidgets('an unmarked progression has no editor hint where the dance '
      'cannot be edited', (tester) async {
    answer(const CannotCheckYet(CannotCheckReason.progressionNotMarked));
    await _pump(tester, _dance('d1'), canEdit: false);
    await tester.pump();
    final text = await _sheetText(tester);
    expect(text, contains(_l10n.danceCheckNoProgressionBody));
    expect(text, isNot(contains(_l10n.danceCheckNoProgressionHint)));
  });

  testWidgets('where the dance cannot be edited, no editor hint', (
    tester,
  ) async {
    answer(const WorksIfProgressionAssumed([0]));
    await _pump(tester, _dance('d1'), canEdit: false);
    await tester.pump();
    final text = await _sheetText(tester);
    expect(text, contains(_l10n.danceCheckAssumedNote));
    expect(text, isNot(contains(_l10n.danceCheckAssumedHint)));
  });

  testWidgets('an assumed progression never shares Works\'s icon', (
    tester,
  ) async {
    answer(const Works());
    await _pump(tester, _dance('w'));
    await tester.pump();
    final works = _iconOf(tester).icon;
    answer(const WorksIfProgressionAssumed([0]));
    await _pump(tester, _dance('a').copyWith(progression: Progression.double));
    await tester.pumpAndSettle();
    expect(_iconOf(tester).icon, isNot(works));
  });

  testWidgets('the label wraps at large text rather than cutting off', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    answer(const WorksIfProgressionAssumed([0]));
    await _pump(tester, _dance('d1'));
    await tester.pump();
    final label = find.text(_l10n.danceCheckWorksIfProgressionAssumed);
    expect(label, findsOneWidget);
    expect(tester.takeException(), isNull);
    // Two lines or more: the whole label is laid out, none faded away.
    final paragraph = tester.renderObject<RenderParagraph>(label);
    expect(paragraph.didExceedMaxLines, isFalse);
    expect(tester.getSize(label).height, greaterThan(40));
  });

  testWidgets('the sheet names figures as they were when it opened', (
    tester,
  ) async {
    answer(const FigureDidNotFit(0));
    var calls = 0;
    await _pump(
      tester,
      _dance('d1'),
      describe: (index) {
        calls++;
        return 'figure ${index + 1} words';
      },
    );
    await tester.pump();
    await _sheetText(tester);
    final opened = calls;
    expect(opened, greaterThan(0));
    // A rebuild of the open sheet does not ask the details screen again.
    tester.view.physicalSize = const Size(900, 700);
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();
    expect(calls, opened);
  });

  group('Can\'t check yet says why', () {
    final cases = <CannotCheckYet, List<String>>{
      const CannotCheckYet(CannotCheckReason.freeText): [
        _l10n.danceCheckFreeTextBody,
      ],
      const CannotCheckYet(CannotCheckReason.freeText, figure: 1): [
        _l10n.danceCheckFreeTextFigureBody,
        'figure 2 words',
      ],
      const CannotCheckYet(CannotCheckReason.freeText, figure: 9): [
        _l10n.danceCheckFreeTextBody,
      ],
      const CannotCheckYet(CannotCheckReason.noFigures): [
        _l10n.danceCheckNoFiguresBody,
      ],
      const CannotCheckYet(CannotCheckReason.unreadable): [
        _l10n.danceCheckUnreadableBody,
      ],
      const CannotCheckYet(CannotCheckReason.internalError): [
        _l10n.danceCheckInternalErrorBody,
      ],
      const CannotCheckYet(CannotCheckReason.deferred, figure: 1): [
        _l10n.danceCheckNotYetFigureBody,
        'figure 2 words',
      ],
      const CannotCheckYet(CannotCheckReason.unsupported, figure: 0): [
        _l10n.danceCheckNotYetFigureBody,
        'figure 1 words',
      ],
      const CannotCheckYet(CannotCheckReason.deferred): [
        _l10n.danceCheckNotYetDanceBody,
      ],
      const CannotCheckYet(CannotCheckReason.progressionNotMarked): [
        _l10n.danceCheckNoProgressionBody,
        _l10n.danceCheckNoProgressionHint,
      ],
      const CannotCheckYet(CannotCheckReason.unsupported, figure: 9): [
        _l10n.danceCheckNotYetDanceBody,
      ],
      const CannotCheckYet(CannotCheckReason.noProgression): [
        _l10n.danceCheckProgressionNoneBody(_l10n.commonProgressionNone),
      ],
    };
    test('every reason has a case', () {
      expect({
        for (final result in cases.keys) result.reason,
      }, CannotCheckReason.values.toSet());
    });
    for (final MapEntry(key: result, value: body) in cases.entries) {
      testWidgets('$result', (tester) async {
        answer(result);
        await _pump(tester, _dance('d1'));
        await tester.pump();
        expect(find.text(_l10n.danceCheckCannotCheckYet), findsOneWidget);
        expect(await _sheetText(tester), [
          _l10n.danceCheckTooltip,
          _l10n.danceCheckCannotCheckYet,
          ...body,
          _l10n.danceCheckExperimentalNote,
        ]);
      });
    }
  });

  testWidgets('a new dance is checked again, and a stale answer is dropped', (
    tester,
  ) async {
    final asked = <String>[];
    final pending = <String, Completer<Verification>>{};
    choreographyCheckRunner = (dance) {
      asked.add(dance.id);
      return (pending[dance.id] = Completer<Verification>()).future;
    };
    await _pump(tester, _dance('first'));
    // Other choreography: a dance with only another id is the same check.
    await _pump(
      tester,
      _dance('second').copyWith(progression: Progression.double),
    );
    expect(asked, ['first', 'second']);

    pending['first']!.complete(const DoesNotProgress());
    await tester.pumpAndSettle();
    expect(find.text(_l10n.danceCheckRunning), findsOneWidget);
    expect(find.text(_l10n.danceCheckDoesNotProgress), findsNothing);

    pending['second']!.complete(const Works());
    await tester.pumpAndSettle();
    expect(asked, ['first', 'second']);
    expect(find.text(_l10n.danceCheckWorks), findsOneWidget);
  });

  testWidgets('an equal dance handed over again is not checked again', (
    tester,
  ) async {
    var calls = 0;
    choreographyCheckRunner = (_) async {
      calls++;
      return const Works();
    };
    await _pump(tester, _dance('d1'));
    await tester.pump();
    // A new object with the same contents, as the details screen gets on
    // every write it watches.
    await _pump(tester, _dance('d1'), describe: (_) => null);
    await tester.pump();
    expect(calls, 1);
    expect(find.text(_l10n.danceCheckWorks), findsOneWidget);
  });

  testWidgets('an edit to what Rubric does not read is not checked again', (
    tester,
  ) async {
    var calls = 0;
    choreographyCheckRunner = (_) async {
      calls++;
      return const Works();
    };
    await _pump(tester, _dance('d1'));
    await tester.pump();
    // As the editor hands over on every keystroke: a new draft, with a new
    // id and timestamp, whose title and notes changed.
    await _pump(
      tester,
      _dance('d2').copyWith(
        title: 'Renamed',
        callingNotes: 'Notes',
        updatedAt: _now.add(const Duration(minutes: 1)),
      ),
    );
    await tester.pump();
    expect(calls, 1);
    expect(find.text(_l10n.danceCheckWorks), findsOneWidget);
  });

  group('sameChoreography', () {
    final base = _dance('base').copyWith(
      figures: [Figure(move: 'swing')],
      phraseStructure: '4*8*2',
    );
    test('ignores what Rubric does not read', () {
      expect(
        sameChoreography(
          base,
          base.copyWith(
            title: 'Other',
            callingNotes: 'Notes',
            phraseStructure: '2*8*2',
            updatedAt: _now.add(const Duration(days: 1)),
          ),
        ),
        isTrue,
      );
    });
    final changes = <String, Dance>{
      'form': base.copyWith(form: DanceForm.square),
      'formation': base.copyWith(
        formation: const Formation(FormationShape.becketCw),
      ),
      'progression': base.copyWith(progression: Progression.double),
      'figures': base.copyWith(figures: [Figure(move: 'circle')]),
      'figure note': base.copyWith(
        figures: [Figure(move: 'swing', note: 'long')],
      ),
      'provenance': base.copyWith(
        provenance: Provenance(
          source: ProvenanceSource.callersbox,
          importedAt: _now,
        ),
      ),
    };
    for (final MapEntry(key: field, value: changed) in changes.entries) {
      test('sees a change to the $field', () {
        expect(sameChoreography(base, changed), isFalse);
      });
    }
  });

  group('the chip is tinted by result', () {
    final results = <String, (Verification, Color Function(AppThemeExtension))>{
      'Verified': (const Works(), (e) => e.statusFinalized),
      'Verified, progression assumed': (
        const WorksIfProgressionAssumed([0]),
        (e) => e.statusFinalized,
      ),
      "Doesn't progress": (const DoesNotProgress(), (e) => e.statusBroken),
      "A figure didn't fit": (const FigureDidNotFit(0), (e) => e.statusBroken),
      "Can't check yet": (
        const CannotCheckYet(CannotCheckReason.freeText),
        (e) => e.statusDeprecated,
      ),
    };
    for (final themeEntry in {
      'light': AppTheme.light,
      'dark': AppTheme.dark,
      'high contrast': AppTheme.highContrast,
    }.entries) {
      for (final MapEntry(key: name, value: (result, token))
          in results.entries) {
        testWidgets('$name, ${themeEntry.key}', (tester) async {
          answer(result);
          final theme = themeEntry.value;
          await _pump(tester, _dance('d'), theme: theme);
          await tester.pump();
          final ext = theme.extension<AppThemeExtension>()!;
          final color = token(ext);
          final button = tester.widget<ButtonStyleButton>(
            find.byKey(const ValueKey('choreography-check-chip')),
          );
          final style = button.style!;
          expect(
            style.backgroundColor!.resolve({}),
            color.withValues(alpha: AppThemeExtension.statusTintAlpha),
          );
          expect(style.side!.resolve({})!.color, color);
          expect(
            style.foregroundColor!.resolve({}),
            theme.colorScheme.onSurface,
          );
          // Hover and press lighten toward the surface, the overlay
          // palette_contrast_test.dart holds to AA.
          for (final state in [WidgetState.hovered, WidgetState.pressed]) {
            expect(
              style.overlayColor!.resolve({state})!.withValues(alpha: 1),
              theme.colorScheme.surface.withValues(alpha: 1),
            );
          }
          expect(
            _iconOf(tester).color,
            AppThemeExtension.statusIconColor(color, theme.colorScheme),
          );
        });
      }
    }

    testWidgets('the check while it runs is not tinted', (tester) async {
      choreographyCheckRunner = (_) => Completer<Verification>().future;
      await _pump(tester, _dance('d'), theme: AppTheme.light);
      final button = tester.widget<ButtonStyleButton>(
        find.byKey(const ValueKey('choreography-check-running')),
      );
      expect(button.style, isNull);
    });

    testWidgets('each kind of result has its own icon', (tester) async {
      final icons = <IconData?>{};
      for (final (i, result) in results.values.map((r) => r.$1).indexed) {
        answer(result);
        await _pump(
          tester,
          _dance('d').copyWith(
            progression: Progression.values[i % Progression.values.length],
          ),
        );
        await tester.pumpAndSettle();
        icons.add(_iconOf(tester).icon);
      }
      expect(icons, hasLength(results.length));
    });

    testWidgets('a refusal does not wear the dance\'s Broken or Deprecated '
        'icon', (tester) async {
      final l10n = AppLocalizationsEn();
      final statusIcons = {
        for (final status in [DanceStatus.broken, DanceStatus.deprecated])
          danceStatusPresentation(status, l10n).icon,
      };
      for (final (i, result) in [
        const DoesNotProgress(),
        const FigureDidNotFit(0),
        const CannotCheckYet(CannotCheckReason.freeText),
      ].indexed) {
        answer(result);
        await _pump(
          tester,
          _dance('d').copyWith(
            progression: Progression.values[i % Progression.values.length],
          ),
        );
        await tester.pumpAndSettle();
        expect(
          statusIcons,
          isNot(contains(_iconOf(tester).icon)),
          reason: '$result',
        );
      }
    });
  });

  testWidgets('a figure is numbered without the headings and comments before '
      'it (ADR-014)', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    // Free form, so its figures have no phrases to be named by.
    final dance = _dance('d').copyWith(
      form: DanceForm.square,
      squareKind: SquareKind.patter,
      figures: [
        headingLine('Opener'),
        Figure(move: 'swing', params: const {'beats': 8}),
        commentLine('All home'),
        Figure(move: 'circle', params: const {'beats': 8}),
      ],
    );
    expect(dance.isFreeForm, isTrue);
    final named = [
      for (final index in [1, 3])
        describeCheckedFigure(context, dance, Dialect.larksRobins, index),
    ];
    expect(named, [startsWith('Figure 1: '), startsWith('Figure 2: ')]);
  });

  test('the check applies to contra dances only', () {
    expect(choreographyCheckApplies(_dance('c')), isTrue);
    for (final form in DanceForm.values.where((f) => f != DanceForm.contra)) {
      expect(
        choreographyCheckApplies(_dance('x').copyWith(form: form)),
        isFalse,
        reason: '$form',
      );
    }
  });
}
